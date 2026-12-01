import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import '../theme.dart';
import '../providers/app_state.dart';
import '../services/avatar_cache.dart';
import '../widgets/cached_image.dart';
import 'profile_settings.dart';

class ProfileScreen extends StatefulWidget {
  final String? userId;
  const ProfileScreen({super.key, this.userId});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _fetched = false;
  String? _otherAvatar;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_fetched) {
      _fetched = true;
      final app = context.read<AppState>();
      if (widget.userId == null) {
        app.fetchMyProfile();
      } else {
        _fetchOtherProfile(app, widget.userId!);
      }
    }
  }

  Future<void> _fetchOtherProfile(AppState app, String uid) async {
    try {
      final res = await http.get(
        Uri.parse('${app.api.baseUrl}/api/user/profile?username=$uid'),
        headers: {'Authorization': 'Bearer ${app.token}'},
      );
      final body = jsonDecode(res.body);
      if (body['code'] == 200 && body['data'] != null) {
        final av = body['data']['avatar_path']?.toString();
        final bg = body['data']['bg_path']?.toString();
        if (mounted) setState(() {
          _otherAvatar = av;
          if (av != null && av.isNotEmpty) AvatarCache.set(uid, av);
          app.updateUserFields(uid, avatarPath: av, bgImagePath: bg);
        });
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final uid = widget.userId ?? app.userId;
    final me = app.allUsers.where((u) => u.id == uid).firstOrNull;
    if (me == null) return const SizedBox.shrink();
    final isMe = uid == app.userId;

    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: Stack(children: [
        ListView(padding: EdgeInsets.zero, children: [
          // Header
          SizedBox(height: 200, child: Stack(clipBehavior: Clip.none, children: [
            Container(
              width: double.infinity, height: 140,
              decoration: _bgDecoration(app, me.bgImagePath, isMe: isMe),
            ),
            Positioned(left: 0, right: 0, bottom: 60, child: Container(height: 1, decoration: BoxDecoration(boxShadow: [BoxShadow(color: AppTheme.black.withAlpha(25), blurRadius: 4)]))),
            Positioned(left: 20, bottom: 0, child: Container(
              width: 72, height: 72,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.white, width: 3),
                boxShadow: [BoxShadow(color: AppTheme.black.withAlpha(20), blurRadius: 8)],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(11),
                child: AppImage(
                  path: isMe ? app.avatarPath : (_otherAvatar ?? me.avatarPath),
                  localCache: isMe ? app.avatarLocalFile : null,
                  placeholder: Container(color: AppTheme.black, child: Center(child: Text(me.username[0].toUpperCase(), style: TextStyle(color: AppTheme.white, fontSize: 28, fontWeight: FontWeight.w600)))),
                ),
              ),
            )),
            Positioned(left: 104, bottom: 18, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(me.username, style: TextStyle(color: AppTheme.textPrimary, fontSize: 16, fontWeight: FontWeight.w700)),
              SizedBox(height: 2),
              Text('ID: ${me.id}', style: TextStyle(color: AppTheme.textTertiary, fontSize: 12)),
            ])),
          ])),

          SizedBox(height: 20),

          // Info rows
          _row(Icons.email_outlined, me.email.isNotEmpty ? me.email : '-'),
          _row(Icons.phone_outlined, me.phone.isNotEmpty ? me.phone : '-'),
          _row(Icons.location_on_outlined, me.address.isNotEmpty ? me.address : '-'),
          _row(Icons.bookmark_outline, me.bio.isNotEmpty ? me.bio : '-'),

          SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Container(height: 1, color: AppTheme.border.withAlpha(120)),
          ),

          // Social buttons — only when viewing another user
          if (!isMe) ...[
            SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: _socialButtons(app, uid),
            ),
          ],

          SizedBox(height: 40),
        ]),

        // Back button — only when viewing another user
        if (!isMe)
        Positioned(
          top: MediaQuery.of(context).padding.top + 8,
          left: 8,
          child: GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 34, height: 34,
              decoration: BoxDecoration(color: AppTheme.black.withAlpha(50), shape: BoxShape.circle),
              child: Icon(Icons.arrow_back_ios_new, color: AppTheme.white, size: 16),
            ),
          ),
        ),
        // Gear - only for own profile
        if (isMe)
        Positioned(
          top: MediaQuery.of(context).padding.top + 8,
          right: 8,
          child: GestureDetector(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileSettingsScreen())),
            child: Container(
              width: 34, height: 34,
              decoration: BoxDecoration(color: AppTheme.black.withAlpha(50), shape: BoxShape.circle),
              child: Icon(Icons.settings_outlined, color: AppTheme.white, size: 18),
            ),
          ),
        ),
      ]),
    );
  }

  BoxDecoration _bgDecoration(AppState app, String? savedPath, {bool isMe = true}) {
    // 优先使用本地缓存（仅限自己），秒级显示
    if (isMe) {
      final localPath = app.cachedBgFile;
      if (localPath != null && localPath.isNotEmpty && File(localPath).existsSync()) {
        return BoxDecoration(
          image: DecorationImage(
            image: FileImage(File(localPath)),
            fit: BoxFit.fitWidth,
            colorFilter: ColorFilter.mode(AppTheme.black.withAlpha(100), BlendMode.darken),
          ),
        );
      }
    }
    // 其次用服务器上的路径
    if (savedPath != null && savedPath.isNotEmpty) {
      return BoxDecoration(
        image: DecorationImage(
          image: savedPath.startsWith('http')
              ? NetworkImage(savedPath) as ImageProvider
              : FileImage(File(savedPath)),
          fit: BoxFit.fitWidth,
          colorFilter: ColorFilter.mode(AppTheme.black.withAlpha(100), BlendMode.darken),
        ),
      );
    }
    return BoxDecoration(color: AppTheme.card);
  }

  Widget _socialButtons(AppState app, String uid) {
    final isFriend = app.isFriendWith(uid);
    final isPending = app.hasPendingRequestTo(uid);
    final isFollowing = app.isFollowing(uid);
    return Row(children: [
      Expanded(
        child: isFriend
            ? OutlinedButton(
                onPressed: () { Navigator.pop(context); },
                style: OutlinedButton.styleFrom(foregroundColor: AppTheme.black, side: BorderSide(color: AppTheme.border), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                child: Text('Message', style: TextStyle(fontSize: 13)),
              )
            : ElevatedButton(
                onPressed: isPending ? null : () { app.sendFriendRequest(uid); setState(() {}); },
                style: ElevatedButton.styleFrom(backgroundColor: AppTheme.black, foregroundColor: AppTheme.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                child: Text(isPending ? 'Pending' : 'Add Friend', style: TextStyle(fontSize: 13)),
              ),
      ),
      SizedBox(width: 10),
      Expanded(
        child: OutlinedButton(
          onPressed: () { app.toggleFollow(uid); setState(() {}); },
          style: OutlinedButton.styleFrom(foregroundColor: AppTheme.black, side: BorderSide(color: isFollowing ? AppTheme.black : AppTheme.border), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
          child: Text(isFollowing ? 'Following' : 'Follow', style: TextStyle(fontSize: 13)),
        ),
      ),
    ]);
  }

  Widget _row(IconData icon, String text) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
    child: Row(children: [
      Icon(icon, color: AppTheme.textTertiary, size: 16),
      SizedBox(width: 12),
      Text(text, style: TextStyle(color: AppTheme.textPrimary, fontSize: 13)),
    ]),
  );
}

class _LinedPaperPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFE0D8CC)
      ..strokeWidth = 0.6;
    double y = 28.0;
    while (y <= size.height + 28.0) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
      y += 28.0;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
