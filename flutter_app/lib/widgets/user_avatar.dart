import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme.dart';
import '../providers/app_state.dart';
import '../services/avatar_cache.dart';

class UserAvatar extends StatelessWidget {
  final String userId;
  final String username;
  final double size;
  const UserAvatar({super.key, required this.userId, required this.username, this.size = 32});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final user = app.allUsers.where((u) => u.id == userId).firstOrNull;
    final fromUser = user?.avatarPath?.trim() ?? '';
    // 用户列表可能还没刷新到最新头像，回退到统一的头像地址缓存。
    final av = fromUser.isNotEmpty ? fromUser : AvatarCache.get(userId);
    final s = size;

    if (av != null && av.isNotEmpty && av.startsWith('http')) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: CachedNetworkImage(
          imageUrl: av,
          width: s,
          height: s,
          fit: BoxFit.cover,
          fadeInDuration: const Duration(milliseconds: 150),
          placeholder: (_, __) => _letter(s),
          errorWidget: (_, __, ___) => _letter(s),
        ),
      );
    }
    return ClipRRect(borderRadius: BorderRadius.circular(8), child: _letter(s));
  }

  Widget _letter(double s) => Container(
    width: s, height: s, color: AppTheme.black,
    child: Center(child: Text(username[0].toUpperCase(),
      style: TextStyle(color: AppTheme.white, fontSize: s * 0.4, fontWeight: FontWeight.w600))),
  );
}
