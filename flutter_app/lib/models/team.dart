class Team {
  final String id;
  final String name;
  final String avatarPath;
  final String createdBy;
  final int memberCount;
  final String createdAt;

  Team({
    required this.id, required this.name, this.avatarPath = '',
    required this.createdBy, this.memberCount = 0, this.createdAt = '',
  });

  factory Team.fromJson(Map<String, dynamic> j) => Team(
    id: j['id'] ?? '', name: j['name'] ?? '',
    avatarPath: j['avatar_path'] ?? '',
    createdBy: j['created_by'] ?? '',
    memberCount: (j['member_count'] ?? 0).toInt(),
    createdAt: j['created_at'] ?? '',
  );
}

class TeamMember {
  final String userId;
  final String username;
  final String role;
  TeamMember({required this.userId, required this.username, this.role = 'member'});
  factory TeamMember.fromJson(Map<String, dynamic> j) => TeamMember(
    userId: j['user_id'] ?? '', username: j['username'] ?? '', role: j['role'] ?? 'member',
  );
}

class TeamInvite {
  final String id;
  final String teamId;
  final String teamName;
  final String fromUserId;
  final String fromUsername;
  final bool accepted;
  final String createdAt;
  TeamInvite({required this.id, required this.teamId, required this.teamName, required this.fromUserId, this.fromUsername = '', this.accepted = false, this.createdAt = ''});
  factory TeamInvite.fromJson(Map<String, dynamic> j) => TeamInvite(
    id: j['id'] ?? '', teamId: j['team_id'] ?? '', teamName: j['team_name'] ?? '',
    fromUserId: j['from_user_id'] ?? '', fromUsername: j['from_username'] ?? '',
    accepted: j['accepted'] == true || j['accepted'] == 1,
    createdAt: j['created_at'] ?? '',
  );
}
