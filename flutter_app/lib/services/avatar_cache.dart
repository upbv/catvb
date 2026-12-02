import 'dart:convert';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/painting.dart';
import 'package:http/http.dart' as http;

class AvatarCache {
  static final Map<String, String> _cache = {};

  static String? get(String userId) => _cache[userId];

  static Future<void> preloadAll(String baseUrl, String token) async {
    try {
      final res = await http.get(
        Uri.parse('$baseUrl/api/users'),
        headers: {'Authorization': 'Bearer $token'},
      );
      final body = jsonDecode(res.body);
      if (body['code'] == 200 && body['data'] != null) {
        for (final u in body['data']) {
          final id = u['id']?.toString() ?? '';
          final av = u['avatar_path']?.toString() ?? '';
          if (id.isNotEmpty) set(id, av);
        }
      }
    } catch (_) {}
  }

  /// 缓存头像地址并预热图片缓存，进入列表时可直接显示。
  static void set(String userId, String url) {
    _cache[userId] = url;
    if (url.isNotEmpty && url.startsWith('http')) {
      CachedNetworkImageProvider(url).resolve(ImageConfiguration.empty);
    }
  }

  static void clear() => _cache.clear();
}
