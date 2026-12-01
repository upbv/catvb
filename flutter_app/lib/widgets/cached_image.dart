import 'dart:io';
import 'package:flutter/material.dart';

class AppImage extends StatelessWidget {
  final String? path;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Widget? placeholder;
  /// 本地缓存文件路径，优先使用本地文件秒显示
  final String? localCache;

  const AppImage({super.key, this.path, this.width, this.height, this.fit = BoxFit.cover, this.placeholder, this.localCache});

  @override
  Widget build(BuildContext context) {
    // 1. 优先用本地缓存文件，秒显
    if (localCache != null && localCache!.isNotEmpty) {
      final cacheFile = File(localCache!);
      if (cacheFile.existsSync()) {
        return Image.file(cacheFile, width: width, height: height, fit: fit,
          errorBuilder: (_, __, ___) => _networkOrPlaceholder(),
        );
      }
    }
    return _networkOrPlaceholder();
  }

  Widget _networkOrPlaceholder() {
    if (path == null || path!.isEmpty) {
      return placeholder ?? const SizedBox.shrink();
    }
    if (path!.startsWith('http')) {
      return Image.network(
        path!,
        width: width, height: height, fit: fit,
        loadingBuilder: (_, child, progress) {
          if (progress == null) return child!;
          return placeholder ?? const SizedBox.shrink();
        },
        errorBuilder: (_, e, __) {
          return placeholder ?? const SizedBox.shrink();
        },
      );
    }
    final file = File(path!);
    if (file.existsSync()) {
      return Image.file(file, width: width, height: height, fit: fit,
        errorBuilder: (_, __, ___) => placeholder ?? const SizedBox.shrink(),
      );
    }
    return placeholder ?? const SizedBox.shrink();
  }
}
