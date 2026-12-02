class ChatUser {
  final String id;
  final String account;
  final String username;
  final String email;
  final String gender;
  final String phone;
  final String address;
  final String bio;
  final String? bgImagePath;
  final String? avatarPath;
  final bool isAdmin;
  final bool banned;
  final DateTime? bannedUntil;
  final DateTime createdAt;

  ChatUser({
    required this.id,
    required this.username,
    this.account = '',
    this.email = '',
    this.gender = '',
    this.phone = '',
    this.address = '',
    this.bio = '',
    this.bgImagePath,
    this.avatarPath,
    this.isAdmin = false,
    this.banned = false,
    this.bannedUntil,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  bool get isBanned {
    if (!banned) return false;
    if (bannedUntil == null) return true; // permanent
    return DateTime.now().isBefore(bannedUntil!);
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'account': account,
    'username': username,
    'email': email,
    'gender': gender,
    'phone': phone,
    'bio': bio,
    'bgImagePath': bgImagePath,
    'avatarPath': avatarPath,
    'isAdmin': isAdmin,
    'banned': banned,
    'bannedUntil': bannedUntil?.toIso8601String(),
    'createdAt': createdAt.toIso8601String(),
  };

  factory ChatUser.fromJson(Map<String, dynamic> j) => ChatUser(
    id: j['id'] as String,
    account: j['account'] as String? ?? '',
    username: j['username'] as String,
    email: j['email'] as String? ?? '',
    gender: j['gender'] as String? ?? '',
    phone: j['phone'] as String? ?? '',
    bio: j['bio'] as String? ?? '',
    bgImagePath: (j['bg_path'] ?? j['bgImagePath']) as String?,
    avatarPath: (j['avatar_path'] ?? j['avatarPath']) as String?,
    isAdmin: j['isAdmin'] as bool? ?? false,
    banned: j['banned'] as bool? ?? false,
    bannedUntil: j['bannedUntil'] != null
        ? DateTime.parse(j['bannedUntil'] as String)
        : null,
    createdAt: j['createdAt'] != null
        ? DateTime.parse(j['createdAt'] as String)
        : null,
  );
}

class FriendRequest {
  final String id;
  final String fromUserId;
  final String fromUsername;
  final String toUserId;
  bool accepted;
  final DateTime createdAt;

  FriendRequest({
    required this.id,
    required this.fromUserId,
    required this.fromUsername,
    required this.toUserId,
    this.accepted = false,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
    'id': id,
    'fromUserId': fromUserId,
    'fromUsername': fromUsername,
    'toUserId': toUserId,
    'accepted': accepted,
    'createdAt': createdAt.toIso8601String(),
  };

  factory FriendRequest.fromJson(Map<String, dynamic> j) => FriendRequest(
    id: j['id'] as String,
    fromUserId: j['fromUserId'] as String,
    fromUsername: j['fromUsername'] as String,
    toUserId: j['toUserId'] as String,
    accepted: j['accepted'] as bool? ?? false,
    createdAt: j['createdAt'] != null
        ? DateTime.parse(j['createdAt'] as String)
        : null,
  );
}

enum ChatMsgStatus { sending, sent, failed }

class ChatMsg {
  final String id; // 服务端消息 ID；发送中时为本地临时 ID
  final String clientId; // 客户端生成，用于把乐观消息与服务端事件对账
  final String fromUserId;
  final String fromUsername;
  final String toId; // userId or teamId
  final String text;
  final DateTime time;
  final ChatMsgStatus status;

  ChatMsg({
    required this.id,
    String? clientId,
    required this.fromUserId,
    required this.fromUsername,
    required this.toId,
    required this.text,
    DateTime? time,
    this.status = ChatMsgStatus.sent,
  }) : clientId = clientId ?? id,
       time = time ?? DateTime.now();

  ChatMsg copyWith({String? id, DateTime? time, ChatMsgStatus? status}) =>
      ChatMsg(
        id: id ?? this.id,
        clientId: clientId,
        fromUserId: fromUserId,
        fromUsername: fromUsername,
        toId: toId,
        text: text,
        time: time ?? this.time,
        status: status ?? this.status,
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'clientId': clientId,
    'fromUserId': fromUserId,
    'fromUsername': fromUsername,
    'toId': toId,
    'text': text,
    'time': time.toIso8601String(),
    'status': status.name,
  };

  factory ChatMsg.fromJson(Map<String, dynamic> j) => ChatMsg(
    id: j['id'] as String,
    clientId: j['clientId'] as String?,
    fromUserId: j['fromUserId'] as String,
    fromUsername: j['fromUsername'] as String,
    toId: j['toId'] as String,
    text: j['text'] as String,
    time: j['time'] != null ? DateTime.parse(j['time'] as String) : null,
    status: ChatMsgStatus.values.firstWhere(
      (s) => s.name == j['status'],
      orElse: () => ChatMsgStatus.sent,
    ),
  );
}
