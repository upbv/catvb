import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme.dart';
import '../providers/app_state.dart';

class UserAvatar extends StatelessWidget {
  final String userId;
  final String username;
  final double size;
  const UserAvatar({super.key, required this.userId, required this.username, this.size = 32});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final user = app.allUsers.where((u) => u.id == userId).firstOrNull;
    final av = user?.avatarPath;
    final s = size;

    if (av != null && av.isNotEmpty && av.startsWith('http')) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: CachedNetworkImage(imageUrl: av, width: s, height: s, fit: BoxFit.cover,
          errorWidget: (_, __, ___) => _letter(s)),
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
