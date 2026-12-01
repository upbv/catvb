import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme.dart';
import '../providers/app_state.dart';
import '../widgets/user_avatar.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    context.read<AppState>().loadTeams();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final incoming = app.incomingForMe;
    final teamInvites = app.teamInvites.where((i) => !i.accepted).toList();

    if (incoming.isEmpty && teamInvites.isEmpty) {
      return Scaffold(
        backgroundColor: AppTheme.bg,
        body: Center(child: Text('No notifications', style: TextStyle(color: AppTheme.textSecondary, fontSize: 13))),
      );
    }

    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: ListView(padding: const EdgeInsets.all(20), children: [
        if (teamInvites.isNotEmpty) ...[
          Text('Team Invites', style: TextStyle(color: AppTheme.textTertiary, fontSize: 10, fontWeight: FontWeight.w600, letterSpacing: 0.5)),
          SizedBox(height: 8),
          for (final inv in teamInvites) _teamCard(inv, app),
          SizedBox(height: 16),
        ],
        if (incoming.isNotEmpty) ...[
          Text('Friend Requests', style: TextStyle(color: AppTheme.textTertiary, fontSize: 10, fontWeight: FontWeight.w600, letterSpacing: 0.5)),
          SizedBox(height: 8),
          for (final req in incoming) _friendCard(req, app),
        ],
      ]),
    );
  }

  Widget _teamCard(inv, AppState app) => Container(
    margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(14), decoration: AppTheme.cardDecoration(),
    child: Row(children: [
      Container(width: 32, height: 32, decoration: BoxDecoration(color: AppTheme.black, borderRadius: BorderRadius.circular(8)), child: Center(child: Text(inv.teamName[0].toUpperCase(), style: TextStyle(color: AppTheme.white, fontSize: 14, fontWeight: FontWeight.w600)))),
      SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${inv.fromUsername} invited you to ${inv.teamName}', style: TextStyle(color: AppTheme.black, fontSize: 13)),
        SizedBox(height: 2),
        Text('Team invitation', style: TextStyle(color: AppTheme.textTertiary, fontSize: 11)),
      ])),
      TextButton(onPressed: () => app.acceptTeamInvite(inv.id, inv.teamId), child: Text('Accept', style: TextStyle(color: AppTheme.black, fontSize: 12, fontWeight: FontWeight.w600))),
      TextButton(onPressed: () => app.declineTeamInvite(inv.id), child: Text('Decline', style: TextStyle(color: AppTheme.textTertiary, fontSize: 12))),
    ]),
  );

  Widget _friendCard(req, AppState app) => Container(
    margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(14), decoration: AppTheme.cardDecoration(),
    child: Row(children: [
      UserAvatar(userId: req.fromUserId, username: req.fromUsername, size: 32),
      SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${req.fromUsername} sent a friend request', style: TextStyle(color: AppTheme.black, fontSize: 13)),
        SizedBox(height: 2),
        Text('Tap to respond', style: TextStyle(color: AppTheme.textTertiary, fontSize: 11)),
      ])),
      if (!req.accepted) ...[
        TextButton(onPressed: () => app.acceptFriendRequest(req.id), child: Text('Accept', style: TextStyle(color: AppTheme.black, fontSize: 12, fontWeight: FontWeight.w600))),
        TextButton(onPressed: () => app.declineFriendRequest(req.id), child: Text('Decline', style: TextStyle(color: AppTheme.textTertiary, fontSize: 12))),
      ] else
        Text('Accepted', style: TextStyle(color: AppTheme.textTertiary, fontSize: 11)),
    ]),
  );
}
