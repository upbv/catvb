import '../models/team.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/models.dart';

class ApiService {
  String baseUrl;
  String? _token;

  ApiService({required this.baseUrl});

  void setToken(String? token) => _token = token;
  String? get token => _token;
  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (_token != null) 'Authorization': 'Bearer $_token',
      };

  // ---- Auth ----

  Future<Map<String, dynamic>> register(
      String username, String password, String email) async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(
          {'username': username, 'password': password, 'email': email}),
    );
    return jsonDecode(res.body);
  }

  Future<Map<String, dynamic>> login(String username, String password) async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'username': username, 'password': password}),
    );
    return jsonDecode(res.body);
  }

  Future<Map<String, dynamic>> changePassword(
      String oldPassword, String newPassword) async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/change-password'),
      headers: _headers,
      body: jsonEncode(
          {'old_password': oldPassword, 'new_password': newPassword}),
    );
    return jsonDecode(res.body);
  }

  // ---- Devices ----

  Future<List<Device>> getDevices() async {
    final res = await http.get(
      Uri.parse('$baseUrl/api/devices'),
      headers: _headers,
    );
    final body = jsonDecode(res.body);
    if (body['code'] == 200 && body['data'] != null) {
      return (body['data'] as List).map((e) => Device.fromJson(e)).toList();
    }
    return [];
  }

  Future<Map<String, dynamic>> addDevice(String name, String host) async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/devices'),
      headers: _headers,
      body: jsonEncode({'name': name, 'host': host, 'os_type': 'linux'}),
    );
    return jsonDecode(res.body);
  }

  Future<List<Map<String, dynamic>>> getUsers() async {
    final res = await http.get(Uri.parse('$baseUrl/api/users'), headers: _headers);
    final body = jsonDecode(res.body);
    if (body['code'] == 200 && body['data'] != null) {
      return (body['data'] as List).cast<Map<String, dynamic>>();
    }
    return [];
  }

  Future<Map<String, dynamic>> updateProfile(Map<String, dynamic> data) async {
    final res = await http.put(
      Uri.parse('$baseUrl/api/profile'),
      headers: _headers,
      body: jsonEncode(data),
    );
    return jsonDecode(res.body);
  }

  Future<bool> updateDevice(String id, String name, String host) async {
    final res = await http.put(
      Uri.parse('$baseUrl/api/devices/$id'),
      headers: _headers,
      body: jsonEncode({'name': name, 'host': host}),
    );
    final body = jsonDecode(res.body);
    return body['code'] == 200;
  }

  Future<bool> deleteDevice(String id) async {
    final res = await http.delete(
      Uri.parse('$baseUrl/api/devices/$id'),
      headers: _headers,
    );
    final body = jsonDecode(res.body);
    return body['code'] == 200;
  }

  Future<Metric?> getLatest(String deviceId) async {
    final res = await http.get(
      Uri.parse('$baseUrl/api/devices/$deviceId/latest'),
      headers: _headers,
    );
    final body = jsonDecode(res.body);
    if (body['code'] == 200 && body['data'] != null) {
      return Metric.fromJson(body['data']);
    }
    return null;
  }

  Future<List<Metric>> getMetrics(String deviceId, {int limit = 100}) async {
    final res = await http.get(
      Uri.parse('$baseUrl/api/devices/$deviceId/metrics?limit=$limit'),
      headers: _headers,
    );
    final body = jsonDecode(res.body);
    if (body['code'] == 200 && body['data'] != null) {
      return (body['data'] as List).map((e) => Metric.fromJson(e)).toList();
    }
    return [];
  }

  // ---- Files ----
  Future<Map<String, dynamic>> uploadFile(String filePath, {String type = 'chat'}) async {
    final req = http.MultipartRequest('POST', Uri.parse('$baseUrl/api/files/upload'));
    req.headers['Authorization'] = 'Bearer ${_token ?? ''}';
    req.fields['type'] = type;
    req.files.add(await http.MultipartFile.fromPath('file', filePath));
    final stream = await req.send();
    final res = await http.Response.fromStream(stream);
    return jsonDecode(res.body);
  }

  Future<List<Map<String, dynamic>>> getFiles({int limit = 100}) async {
    final res = await http.get(Uri.parse('$baseUrl/api/files?limit=$limit'), headers: _headers);
    final body = jsonDecode(res.body);
    if (body['code'] == 200 && body['data'] != null) {
      return List<Map<String, dynamic>>.from(body['data']);
    }
    return [];
  }

  Future<List<Incident>> getIncidents({int limit = 50}) async {
    final res = await http.get(Uri.parse('$baseUrl/api/incidents?limit=$limit'), headers: _headers);
    final body = jsonDecode(res.body);
    if (body['code'] == 200 && body['data'] != null) {
      return (body['data'] as List).map((e) => Incident.fromJson(e)).toList();
    }
    return [];
  }

  Future<Map<String, dynamic>> sendFriendRequest(String toUserId) async {
    final res = await http.post(Uri.parse('$baseUrl/api/friends/send'), headers: _headers, body: jsonEncode({'to_user_id': toUserId}));
    return jsonDecode(res.body);
  }

  Future<void> acceptFriendRequest(String id) async {
    await http.post(Uri.parse('$baseUrl/api/friends/accept'), headers: _headers, body: jsonEncode({'id': id}));
  }

  Future<void> declineFriendRequest(String id) async {
    await http.post(Uri.parse('$baseUrl/api/friends/decline'), headers: _headers, body: jsonEncode({'id': id}));
  }

  Future<Map<String, dynamic>> getFriends() async {
    final res = await http.get(Uri.parse('$baseUrl/api/friends'), headers: _headers);
    return jsonDecode(res.body);
  }

  Future<List<Map<String, dynamic>>> getChatMessages(String otherUserId) async {
    final res = await http.get(Uri.parse('$baseUrl/api/chat/messages?with=$otherUserId'), headers: _headers);
    final body = jsonDecode(res.body);
    if (body['code'] == 200 && body['data'] != null) {
      return List<Map<String, dynamic>>.from(body['data']);
    }
    return [];
  }
  Future<Map<String, dynamic>> createTeam(String name, List<String> memberIds) async {
    final res = await http.post(Uri.parse('$baseUrl/api/teams/create'), headers: _headers, body: jsonEncode({'name': name, 'members': memberIds}));
    return jsonDecode(res.body);
  }

  Future<List<Team>> getTeams() async {
    final res = await http.get(Uri.parse('$baseUrl/api/teams'), headers: _headers);
    final body = jsonDecode(res.body);
    if (body['code'] == 200 && body['data'] != null) {
      return (body['data'] as List).map((e) => Team.fromJson(e)).toList();
    }
    return [];
  }

  Future<Map<String, dynamic>> acceptTeamInvite(String id, String teamId) async {
    final res = await http.post(Uri.parse('$baseUrl/api/teams/accept'), headers: _headers, body: jsonEncode({'id': id, 'team_id': teamId}));
    return jsonDecode(res.body);
  }

  Future<void> declineTeamInvite(String id) async {
    await http.post(Uri.parse('$baseUrl/api/teams/decline'), headers: _headers, body: jsonEncode({'id': id}));
  }

  Future<List<TeamInvite>> getTeamInvites() async {
    final res = await http.get(Uri.parse('$baseUrl/api/teams/invites'), headers: _headers);
    final body = jsonDecode(res.body);
    if (body['code'] == 200 && body['data'] != null) {
      return (body['data'] as List).map((e) => TeamInvite.fromJson(e)).toList();
    }
    return [];
  }

  Future<Map<String, dynamic>> sendTeamMessage(String teamId, String text) async {
    final res = await http.post(Uri.parse('$baseUrl/api/teams/message'), headers: _headers, body: jsonEncode({'team_id': teamId, 'text': text}));
    return jsonDecode(res.body);
  }

  Future<List<Map<String, dynamic>>> getTeamMessages(String teamId) async {
    final res = await http.get(Uri.parse('$baseUrl/api/teams/messages?team_id=$teamId'), headers: _headers);
    final body = jsonDecode(res.body);
    if (body['code'] == 200 && body['data'] != null) {
      return List<Map<String, dynamic>>.from(body['data']);
    }
    return [];
  }
}
