import '../models/team.dart';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/models.dart';
import '../models/chat.dart';
import '../theme.dart';
import '../services/api.dart';
import '../services/avatar_cache.dart';
import '../services/fcm.dart';
import '../services/notifications.dart';
import '../services/ws.dart';

class _VCode {
  final String code;
  final DateTime expires;
  _VCode({required this.code, required this.expires});
}

class AppState extends ChangeNotifier {
  final ApiService api;
  final WsService ws;

  bool _loading = false;
  bool _loggedIn = false;
  String _username = '';
  String? _avatarPath;
  String _userId = '';
  List<Device> _devices = [];
  Map<String, Metric> _latestMetrics = {};
  Map<String, bool> _onlineStatus = {};
  String? _error;

  final List<ChatUser> _users = [];
  final List<FriendRequest> _friends = [];
  final List<FriendRequest> _incoming = [];
  final Set<String> _following = {};
  final Map<String, List<ChatMsg>> _chats = {};

  AppState({required this.api, required this.ws});

  bool get loading => _loading;
  bool get loggedIn => _loggedIn;
  String get username => _username;
  String get userId => _userId;
  List<Device> get devices => _devices;
  List<Incident> _incidents = [];
  List<Incident> get incidents => _incidents;
  Metric? latestMetric(String id) => _latestMetrics[id];
  bool isOnline(String id) => _onlineStatus[id] ?? false;
  void setDeviceOnline(String id, bool v) { _onlineStatus[id] = v; notifyListeners(); }
  String? get error => _error;
  String? get avatarPath => _avatarPath;
  String? get token => api.token;

  bool _isAdmin = false;
  bool get isAdmin => _isAdmin;
  bool get isDark => AppTheme.isDark;

  void toggleTheme() async {
    AppTheme.isDark = !AppTheme.isDark;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('dark_mode', AppTheme.isDark);
    notifyListeners();
  }

  String _account = '';
  String get account => _account;

  List<ChatUser> get allUsers => _users;
  void updateUserFields(String id, {String? avatarPath, String? bgImagePath}) {
    final idx = _users.indexWhere((u) => u.id == id);
    if (idx == -1) return;
    final u = _users[idx];
    _users[idx] = ChatUser(id: u.id, account: u.account, username: u.username, email: u.email,
      bio: u.bio, gender: u.gender, phone: u.phone, address: u.address,
      avatarPath: avatarPath ?? u.avatarPath, bgImagePath: bgImagePath ?? u.bgImagePath,
      isAdmin: u.isAdmin, banned: u.banned, bannedUntil: u.bannedUntil, createdAt: u.createdAt);
    notifyListeners();
  }
  List<FriendRequest> get friends => _friends.where((f) => f.accepted).toList();
  bool hasPendingRequestTo(String uid) => _friends.any((f) => f.toUserId == uid && !f.accepted);
  bool isFriendWith(String uid) => _friends.any((f) => (f.fromUserId == uid || f.toUserId == uid) && f.accepted);
  List<FriendRequest> get incomingRequests => _incoming.where((f) => !f.accepted).toList();
  List<FriendRequest> get incomingForMe => _incoming.where((f) => f.toUserId == _userId).toList();
  List<ChatUser> get friendUsers => _users.where((u) => friends.any((f) => f.fromUserId == u.id || f.toUserId == u.id)).toList();

  String? _cachedBgFile;
  String? _cachedAvatarFile;
  void setCachedBg(String localPath) { _cachedBgFile = localPath; SharedPreferences.getInstance().then((p) => p.setString(_cacheKey('bg_local'), localPath)); }
  String? get cachedBgFile => _cachedBgFile;
  void setCachedAvatar(String localPath) { _cachedAvatarFile = localPath; SharedPreferences.getInstance().then((p) => p.setString(_cacheKey('avatar_local'), localPath)); }
  String? get avatarLocalFile => _cachedAvatarFile;

  final Map<String, String> _smtp = {'host': '', 'port': '587', 'user': '', 'pass': '', 'from': '', 'sender': 'catvb'};
  Map<String, String> get smtpConfig => _smtp;
  void setSmtp(String key, String value) async { _smtp[key] = value; if (key == 'user') _smtp['from'] = value; notifyListeners(); try { await http.post(Uri.parse('${api.baseUrl}/api/smtp/config'), headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer ${api.token}'}, body: jsonEncode(_smtp)); } catch (_) {} }

  /// 从服务器加载已有 SMTP 配置，避免表单用默认端口覆盖服务器设置。
  Future<void> loadSmtpConfig() async {
    try {
      final res = await http.get(Uri.parse('${api.baseUrl}/api/smtp/config'),
          headers: {'Authorization': 'Bearer ${api.token}'});
      final body = jsonDecode(res.body);
      if (body['code'] == 200 && body['data'] != null) {
        final d = body['data'] as Map<String, dynamic>;
        _smtp['host'] = (d['host'] ?? '').toString();
        _smtp['port'] = (d['port'] ?? '587').toString();
        _smtp['user'] = (d['user'] ?? '').toString();
        _smtp['pass'] = (d['pass'] ?? '').toString();
        _smtp['from'] = (d['from'] ?? '').toString();
        _smtp['sender'] = (d['sender'] ?? 'catvb').toString();
        notifyListeners();
      }
    } catch (_) {}
  }
  void setAvatarLocal(String path) { _avatarPath = path; SharedPreferences.getInstance().then((p) => p.setString('avatar', path)); notifyListeners(); }
  void setAvatar(String path) {
    setAvatarLocal(path);
    AvatarCache.set(_userId, path);
    updateUserFields(_userId, avatarPath: path);
    _syncProfile({'avatar_path': path});
  }

  Future<bool> _syncProfile(Map<String, dynamic> data) async {
    try { final res = await api.updateProfile(data); return res['code'] == 200; } catch (_) { return false; }
  }

  Future<bool> syncProfile(Map<String, dynamic> data) async {
    final ok = await _syncProfile(data);
    final idx = _users.indexWhere((u) => u.id == _userId);
    if (idx != -1) {
      final u = _users[idx];
      final newAvatar = (data['avatar_path'] ?? u.avatarPath)?.toString() ?? '';
      _users[idx] = ChatUser(id: u.id, username: u.username, account: u.account,
        email: data['email'] ?? u.email, gender: data['gender'] ?? u.gender,
        phone: data['phone'] ?? u.phone, address: data['address'] ?? u.address,
        bio: data['bio'] ?? u.bio, isAdmin: u.isAdmin, banned: u.banned, bannedUntil: u.bannedUntil,
        createdAt: u.createdAt, bgImagePath: data['bg_path'] ?? u.bgImagePath, avatarPath: newAvatar);
      if (newAvatar.isNotEmpty) {
        AvatarCache.set(u.id, newAvatar);
        if (u.id == _userId) _avatarPath = newAvatar;
      }
      notifyListeners(); _cacheProfile();
    }
    return ok;
  }

  Future<bool> login(String username, String password) async {
    _loading = true; _error = null; notifyListeners();
    Map<String, dynamic> res;
    try { res = await api.login(username, password); } catch (e) {
      _loading = false; _error = 'Cannot reach server: ${api.baseUrl}'; notifyListeners(); return false;
    }
    _loading = false;
    if (res['code'] == 200 && res['data'] != null) {
      final d = res['data'];
      await _saveLogin(api.baseUrl, d['token'], d['username'], isAdmin: d['is_admin'] == true,
        email: d['email'] ?? '', avatarPath: d['avatar_path'] ?? '', bgPath: d['bg_path'] ?? '',
        account: d['account'] ?? username, userId: d['user_id']?.toString() ?? '');
      if (_isAdmin) await loadSmtpConfig();
      return true;
    } else { _error = res['message'] ?? 'Login failed'; notifyListeners(); return false; }
  }

  Future<void> tryAutoLogin() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token');
    final uname = prefs.getString('username');
    final serverUrl = prefs.getString('server_url');
    if (token != null && uname != null && serverUrl != null) {
      api.baseUrl = serverUrl; api.setToken(token);
      _username = uname; _avatarPath = prefs.getString('avatar');
      _account = prefs.getString('account') ?? uname;
      _isAdmin = prefs.getBool('isAdmin') ?? false;
      AppTheme.isDark = prefs.getBool('dark_mode') ?? false;
      _userId = prefs.getString('userId') ?? ''; _loggedIn = true;
      if (_isAdmin) await loadSmtpConfig();
      _initUser(); await prefs.setString('userId', _userId);
      await _restoreFromCache(); ws.connect(serverUrl, token);
      ws.addListener(_onWsMessage); await SystemNotifications.init(); _registerFcm(); notifyListeners();
      await loadDevices();
      fetchUsers().then((_) { _cacheProfile(); loadFriends(); loadChatHistory(); loadTeams(); });
    }
  }

  Future<void> _saveLogin(String serverUrl, String token, String username,
      {bool isAdmin = false, String email = '', String avatarPath = '', String bgPath = '', String account = '', String userId = ''}) async {
    api.setToken(token); _loggedIn = true; _error = null;
    _isAdmin = isAdmin; _account = account.isNotEmpty ? account : username;
    _username = _account; _userId = userId.isNotEmpty ? userId : _nextUserId();
    _avatarPath = avatarPath;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('server_url', serverUrl); await prefs.setString('token', token);
    await prefs.setString('username', _username); await prefs.setString('account', _account);
    await prefs.setBool('isAdmin', _isAdmin); await prefs.setString('userId', _userId);
    if (avatarPath.isNotEmpty) await prefs.setString('avatar', avatarPath);
    _initUser(email: email); await _restoreFromCache();
    ws.connect(serverUrl, token); ws.addListener(_onWsMessage); await SystemNotifications.init();
    notifyListeners();
    loadDevices(); loadIncidents();
    fetchUsers().then((_) { _cacheProfile(); loadFriends(); loadChatHistory(); loadTeams(); });
  }

  String _cacheKey(String k) => '${_userId}_$k';

  Future<void> _cacheProfile() async {
    final prefs = await SharedPreferences.getInstance();
    final me = _users.where((u) => u.id == _userId).firstOrNull;
    if (me != null) {
      await prefs.setString(_cacheKey('email'), me.email); await prefs.setString(_cacheKey('bio'), me.bio);
      await prefs.setString(_cacheKey('phone'), me.phone); await prefs.setString(_cacheKey('address'), me.address);
      await prefs.setString(_cacheKey('bg'), me.bgImagePath ?? ''); await prefs.setString(_cacheKey('avatar'), _avatarPath ?? '');
    }
  }

  Future<void> _restoreFromCache() async {
    final prefs = await SharedPreferences.getInstance();
    _cachedBgFile = prefs.getString(_cacheKey('bg_local'));
    _cachedAvatarFile = prefs.getString(_cacheKey('avatar_local'));
    final cachedAvatar = prefs.getString(_cacheKey('avatar'));
    if (cachedAvatar != null && cachedAvatar.isNotEmpty) _avatarPath = cachedAvatar;
    final idx = _users.indexWhere((u) => u.id == _userId);
    if (idx != -1) {
      final u = _users[idx];
      _users[idx] = ChatUser(id: u.id, account: u.account, username: u.username,
        email: prefs.getString(_cacheKey('email')) ?? u.email, bio: prefs.getString(_cacheKey('bio')) ?? u.bio,
        phone: prefs.getString(_cacheKey('phone')) ?? u.phone, address: prefs.getString(_cacheKey('address')) ?? u.address,
        bgImagePath: prefs.getString(_cacheKey('bg')), avatarPath: u.avatarPath,
        isAdmin: u.isAdmin, banned: u.banned, bannedUntil: u.bannedUntil, createdAt: u.createdAt);
      notifyListeners();
    }
  }

  Future<void> fetchMyProfile() async {
    try {
      final res = await http.get(Uri.parse('${api.baseUrl}/api/user/profile'), headers: {'Authorization': 'Bearer ${api.token}'});
      final body = jsonDecode(res.body);
      if (body['code'] == 200 && body['data'] != null) {
        final d = body['data'];
        _username = (d['account'] ?? d['username']) ?? _username;
        if (d['avatar_path'] != null && d['avatar_path'].toString().isNotEmpty) _avatarPath = d['avatar_path'].toString();
        final idx = _users.indexWhere((u) => u.id == _userId);
        if (idx != -1) {
          final u = _users[idx];
          _users[idx] = ChatUser(id: u.id, username: _username, account: d['account'] ?? u.account,
            email: d['email'] ?? u.email, bio: d['bio'] ?? u.bio, address: d['address'] ?? u.address,
            gender: d['gender'] ?? u.gender, phone: d['phone'] ?? u.phone,
            bgImagePath: d['bg_path'] ?? u.bgImagePath, avatarPath: d['avatar_path'] ?? u.avatarPath,
            isAdmin: u.isAdmin, banned: u.banned, bannedUntil: u.bannedUntil, createdAt: u.createdAt);
        }
        notifyListeners();
      }
    } catch (_) {}
  }

  void logout() async {
    _loggedIn = false; _username = ''; _avatarPath = null; _userId = ''; _account = '';
    _isAdmin = false; _devices.clear(); _latestMetrics.clear(); _onlineStatus.clear();
    _users.clear(); _friends.clear(); _incoming.clear(); _following.clear(); _chats.clear();
    AvatarCache.clear();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('token'); await prefs.remove('server_url'); notifyListeners();
  }

  Future<void> loadDevices() async {
    _devices = await api.getDevices();
    for (final d in _devices) { final m = await api.getLatest(d.id); if (m != null) _latestMetrics[d.id] = m; _onlineStatus[d.id] = d.online; }
    notifyListeners();
  }

  Future<bool> addDevice(String name, String host) async {
    final res = await api.addDevice(name, host);
    if (res['code'] == 200) { await loadDevices(); return true; }
    _error = res['message']; notifyListeners(); return false;
  }

  Future<bool> updateDevice(String id, String name, String host) async { final ok = await api.updateDevice(id, name, host); if (ok) await loadDevices(); return ok; }
  Future<bool> deleteDevice(String id) async { final ok = await api.deleteDevice(id); if (ok) await loadDevices(); return ok; }

  Future<void> loadIncidents() async { _incidents = await api.getIncidents(); notifyListeners(); }

  Future<void> fetchUsers() async {
    try {
      final users = await api.getUsers();
      for (final u in users) {
        final id = u['id']?.toString() ?? ''; final uname = u['username']?.toString() ?? '';
        final acct = u['account']?.toString() ?? uname; final existing = _users.indexWhere((x) => x.id == id);
        final av = u['avatar_path']?.toString() ?? '';
        if (id.isNotEmpty) AvatarCache.set(id, av);
        if (id == _userId && av.isNotEmpty) _avatarPath = av;
        final chatUser = ChatUser(id: id, username: acct.isNotEmpty ? acct : uname, account: acct,
          email: u['email']?.toString() ?? '', bio: u['bio']?.toString() ?? '',
          gender: u['gender']?.toString() ?? '', phone: u['phone']?.toString() ?? '',
          address: u['address']?.toString() ?? '', bgImagePath: u['bg_path']?.toString() ?? '',
          avatarPath: av,
          isAdmin: u['is_admin'] == true || u['is_admin'] == 1, createdAt: DateTime.tryParse(u['created_at']?.toString() ?? '') ?? DateTime.now());
        if (existing != -1) { _users[existing] = chatUser; } else { _users.add(chatUser); }
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> sendFriendRequest(String targetId) async {
    if (_friends.any((f) => f.toUserId == targetId)) return;
    final res = await api.sendFriendRequest(targetId);
    if (res['code'] == 200) {
      _friends.add(FriendRequest(id: res['data']?['id'] ?? 'fr_${DateTime.now().millisecondsSinceEpoch}',
        fromUserId: _userId, fromUsername: _username, toUserId: targetId));
      notifyListeners();
    }
  }

  Future<void> acceptFriendRequest(String reqId) async {
    await api.acceptFriendRequest(reqId);
    final iIdx = _incoming.indexWhere((f) => f.id == reqId);
    if (iIdx != -1) { final req = _incoming[iIdx]; req.accepted = true; _friends.add(req); }
    notifyListeners();
  }

  Future<void> declineFriendRequest(String reqId) async {
    await api.declineFriendRequest(reqId);
    _friends.removeWhere((f) => f.id == reqId); _incoming.removeWhere((f) => f.id == reqId);
    notifyListeners();
  }

  Future<void> loadFriends() async {
    try {
      final res = await api.getFriends();
      if (res['code'] == 200 && res['data'] != null) {
        _friends.clear(); _incoming.clear();
        for (final f in res['data']['friends'] ?? []) {
          _friends.add(FriendRequest(id: f['id']?.toString() ?? '', fromUserId: f['from_user_id']?.toString() ?? '',
            fromUsername: f['from_username']?.toString() ?? '', toUserId: f['to_user_id']?.toString() ?? '', accepted: true));
        }
        for (final f in res['data']['incoming'] ?? []) {
          _incoming.add(FriendRequest(id: f['id']?.toString() ?? '', fromUserId: f['from_user_id']?.toString() ?? '',
            fromUsername: f['from_username']?.toString() ?? '', toUserId: f['to_user_id']?.toString() ?? '', accepted: false));
        }
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> loadChatHistory() async {
    try {
      for (final u in _users.where((u) => u.id != _userId)) {
        final msgs = await api.getChatMessages(u.id);
        if (msgs.isNotEmpty) {
          final ids = [_userId, u.id]..sort(); final key = '${ids[0]}__${ids[1]}';
          _chats[key] = msgs.reversed.map((m) => ChatMsg(id: m['id']?.toString() ?? '',
            fromUserId: m['from_user_id']?.toString() ?? '', fromUsername: m['from_username'] ?? '',
            toId: m['to_user_id']?.toString() ?? '', text: m['text']?.toString() ?? '',
            time: DateTime.tryParse(m['created_at']?.toString() ?? ''))).toList();
        }
      }
      notifyListeners();
    } catch (_) {}
  }

  List<ChatMsg> getMessages(String otherId) {
    final ids = [_userId, otherId]..sort(); return (_chats['${ids[0]}__${ids[1]}'] ?? []).reversed.toList();
  }

  void sendMessage(String toId, String text) {
    if (text.trim().isEmpty) return;
    final ids = [_userId, toId]..sort(); final key = '${ids[0]}__${ids[1]}';
    _chats.putIfAbsent(key, () => []);
    final msg = ChatMsg(id: 'm_${DateTime.now().millisecondsSinceEpoch}', fromUserId: _userId, fromUsername: _username, toId: toId, text: text.trim());
    _chats[key]!.add(msg); notifyListeners();
    try { http.post(Uri.parse('${api.baseUrl}/api/chat/send'), headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer ${api.token}'}, body: jsonEncode({'to_user_id': toId, 'text': text.trim()})); } catch (_) {}
  }

  void toggleFollow(String uid) { if (_following.contains(uid)) { _following.remove(uid); } else { _following.add(uid); } notifyListeners(); }
  bool isFollowing(String uid) => _following.contains(uid);

  void _onWsMessage(WSMessage msg) {
    switch (msg.type) {
      case 'metrics': if (msg.payload != null && msg.deviceId != null) { _latestMetrics[msg.deviceId!] = Metric.fromJson(msg.payload); _onlineStatus[msg.deviceId!] = true; } break;
      case 'device_online': if (msg.payload != null && msg.payload['device_id'] != null) { _onlineStatus[msg.payload['device_id']] = true; } break;
      case 'device_offline': if (msg.payload != null && msg.payload['device_id'] != null) { _onlineStatus[msg.payload['device_id']] = false; } break;
      case 'user_info_update': fetchMyProfile(); break;
      case 'profile_updated': case 'user_list_changed': fetchUsers(); break;
      case 'devices_changed': loadDevices(); break;
      case 'chat_new':
        final from = msg.payload?['from'] ?? ''; final to = msg.payload?['to'] ?? '';
        final text = msg.payload?['text'] ?? ''; final uname = msg.payload?['from_username'] ?? '';
        if (to == _userId && from != _userId) {
          // Only add incoming messages via WebSocket (sender already has local copy)
          final ids = [from, to]..sort(); final key = '${ids[0]}__${ids[1]}';
          _chats.putIfAbsent(key, () => []);
          final msgs = _chats[key]!;
          if (msgs.isEmpty || msgs.last.text != text || msgs.last.fromUserId != from) {
            msgs.add(ChatMsg(id: 'm_${DateTime.now().millisecondsSinceEpoch}', fromUserId: from, fromUsername: uname, toId: to, text: text));
          }
          notifyListeners();
          SystemNotifications.show(title: uname, body: text);
        }
        break;
      case 'team_invite': loadTeams(); fetchUsers(); break;
      case 'team_chat': _onTeamChat(Map<String, dynamic>.from(msg.payload ?? {})); break;
      case 'team_member_joined': loadTeams(); notifyListeners(); break;
      case 'notification': SystemNotifications.show(title: msg.payload?['title']?.toString() ?? '', body: msg.payload?['body']?.toString() ?? ''); break;
    }
    notifyListeners();
  }

  String _nextUserId() { int maxId = 1000; for (final u in _users) { final id = int.tryParse(u.id) ?? 0; if (id > maxId) maxId = id; } return '${maxId + 1}'; }
  void _initUser({String email = ''}) {
    if (!_users.any((u) => u.username == 'admin')) { _users.add(ChatUser(id: '1000', account: 'admin', username: 'admin', email: 'admin@localhost', isAdmin: true)); }
    if (_userId.isEmpty) _userId = _nextUserId();
    final idx = _users.indexWhere((u) => u.id == _userId);
    final prev = idx >= 0 ? _users[idx] : null;
    final chatUser = ChatUser(id: _userId, account: _account, username: _username, email: email,
      avatarPath: prev?.avatarPath ?? _avatarPath, bgImagePath: prev?.bgImagePath, isAdmin: _isAdmin);
    if (idx >= 0) { _users[idx] = chatUser; } else { _users.add(chatUser); }
  }

  // ---- Teams ----
  List<Team> _teams = [];
  List<Team> get teams => _teams;
  List<TeamInvite> _teamInvites = [];
  List<TeamInvite> get teamInvites => _teamInvites;
  Map<String, List<Map<String, dynamic>>> _teamMessages = {};

  Future<void> loadTeams() async { _teams = await api.getTeams(); _teamInvites = await api.getTeamInvites(); notifyListeners(); }
  Future<void> createTeam(String name, List<String> memberIds) async { final res = await api.createTeam(name, memberIds); if (res['code'] == 200) await loadTeams(); }
  Future<void> acceptTeamInvite(String id, String teamId) async {
    await api.acceptTeamInvite(id, teamId);
    await loadTeams();
  }
  Future<void> declineTeamInvite(String id) async {
    await api.declineTeamInvite(id);
    _teamInvites.removeWhere((i) => i.id == id);
    notifyListeners();
  }
  Future<void> sendTeamMsg(String teamId, String text) async {
    // Add locally immediately, but avoid duplicate from WebSocket
    final msg = {'team_id': teamId, 'from': _userId, 'from_username': _username, 'text': text};
    _teamMessages.putIfAbsent(teamId, () => []);
    _teamMessages[teamId]!.add(msg);
    notifyListeners();
    await api.sendTeamMessage(teamId, text);
  }
  Future<void> loadTeamChatHistory(String teamId) async { final msgs = await api.getTeamMessages(teamId); if (msgs.isNotEmpty) { _teamMessages[teamId] = msgs.map((m) { m['from'] = m['from_user_id'] ?? m['from']; m['from_username'] = m['from_username'] ?? ''; return m; }).toList(); notifyListeners(); } }
  List<Map<String, dynamic>> getTeamMessages(String teamId) => (_teamMessages[teamId] ?? []).reversed.toList();
  void _onTeamChat(Map<String, dynamic> msg) {
    final teamId = msg['team_id'] ?? '';
    final fromId = (msg['from'] ?? msg['from_user_id'] ?? '').toString();
    final username = msg['from_username'] ?? '';
    if (teamId.isEmpty) return;
    msg['from'] = fromId;
    final msgs = _teamMessages[teamId] ?? [];
    if (msgs.isNotEmpty && msgs.last['text'] == msg['text'] && msgs.last['from'] == fromId) return;
    _teamMessages.putIfAbsent(teamId, () => []);
    _teamMessages[teamId]!.add(msg); notifyListeners();
    if (fromId != _userId) { SystemNotifications.show(title: 'Team', body: '$username: ${msg['text'] ?? ''}'); }
  }
  Future<String?> generateVCode(String email) async { try { final res = await http.post(Uri.parse('${api.baseUrl}/api/smtp/send-code'), headers: {'Content-Type': 'application/json'}, body: jsonEncode({'email': email})); final body = jsonDecode(res.body); if (body['code'] == 200) return 'sent'; _error = body['message'] ?? 'Failed'; notifyListeners(); return null; } catch (_) { _error = 'Server unreachable'; notifyListeners(); return null; } }
  Future<bool> verifyCode(String email, String code) async { try { final res = await http.post(Uri.parse('${api.baseUrl}/api/smtp/verify'), headers: {'Content-Type': 'application/json'}, body: jsonEncode({'email': email, 'code': code})); return jsonDecode(res.body)['code'] == 200; } catch (_) { return false; } }
  Future<bool> loginWithCode(String email, String code) async { if (!await verifyCode(email, code)) { _error = 'Invalid code'; notifyListeners(); return false; } final user = findUserByEmail(email); if (user == null) { _error = 'No account'; notifyListeners(); return false; } await _saveLogin(api.baseUrl, 'code-auth-token', user.username); return true; }
  Future<bool> loginWithAccount(String account, String password) async => login(account, password);
  Future<String?> requestPasswordReset(String email) async => generateVCode(email);
  Future<bool> resetPassword(String email, String code, String newPass) async { if (!await verifyCode(email, code)) { _error = 'Invalid code'; notifyListeners(); return false; } _error = null; notifyListeners(); return true; }

  void _registerFcm() async {
    try {
      await FcmService.init();
    } catch (_) {}
    FcmService.onToken = (t) { _postFcmToken(t); };
    FcmService.shouldShowForeground = () => !ws.isConnected;
    final token = FcmService.token;
    if (token != null && token.isNotEmpty) _postFcmToken(token);
  }

  Future<void> _postFcmToken(String token) async {
    try {
      await http.post(
        Uri.parse('${api.baseUrl}/api/fcm/register'),
        headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer ${api.token}'},
        body: jsonEncode({'token': token}),
      );
    } catch (_) {}
  }

  List<ChatMsg> searchMessages(String q) { return []; }
  ChatUser? findUserByEmail(String email) => _users.cast<ChatUser?>().firstWhere((u) => u!.email == email, orElse: () => null);
  ChatUser? findUserById(String id) => _users.cast<ChatUser?>().firstWhere((u) => u!.id == id, orElse: () => null);

  // Admin user management
  Future<bool> localRegister(String account, String password, String email) async { final res = await api.register(account, password, email); return res['code'] == 200; }
  Future<String?> changePassword(String oldPw, String newPw) async { final res = await api.changePassword(oldPw, newPw); return res['code'] == 200 ? null : (res['message'] ?? 'Failed'); }
  void changeUsername(String newName) { if (newName.trim().length < 3) return; _username = newName.trim(); SharedPreferences.getInstance().then((p) => p.setString('username', _username)); notifyListeners(); }
  void banUser(String uid, {int? hours}) { if (!_isAdmin) return; final idx = _users.indexWhere((u) => u.id == uid); if (idx == -1) return; final u = _users[idx]; _users[idx] = ChatUser(id: u.id, account: u.account, username: u.username, email: u.email, bio: u.bio, gender: u.gender, phone: u.phone, bgImagePath: u.bgImagePath, avatarPath: u.avatarPath, isAdmin: u.isAdmin, banned: true, bannedUntil: hours != null ? DateTime.now().add(Duration(hours: hours)) : null, createdAt: u.createdAt); notifyListeners(); }
  void unbanUser(String uid) { if (!_isAdmin) return; final idx = _users.indexWhere((u) => u.id == uid); if (idx == -1) return; final u = _users[idx]; _users[idx] = ChatUser(id: u.id, account: u.account, username: u.username, email: u.email, bio: u.bio, gender: u.gender, phone: u.phone, bgImagePath: u.bgImagePath, avatarPath: u.avatarPath, isAdmin: u.isAdmin, banned: false, bannedUntil: null, createdAt: u.createdAt); notifyListeners(); }
  Future<void> deleteUserByAdmin(String uid) async { if (!_isAdmin) return; try { await http.delete(Uri.parse('${api.baseUrl}/api/users/$uid'), headers: {'Authorization': 'Bearer ${api.token}'}); _users.removeWhere((u) => u.id == uid); notifyListeners(); } catch (_) {} }
  void updateUserByAdmin(String uid, {String? username, String? email, String? phone}) { if (!_isAdmin) return; final idx = _users.indexWhere((u) => u.id == uid); if (idx == -1) return; final u = _users[idx]; _users[idx] = ChatUser(id: u.id, account: u.account, username: username ?? u.username, email: email ?? u.email, phone: phone ?? u.phone, bio: u.bio, gender: u.gender, bgImagePath: u.bgImagePath, avatarPath: u.avatarPath, isAdmin: u.isAdmin, banned: u.banned, bannedUntil: u.bannedUntil, createdAt: u.createdAt); notifyListeners(); }
}
