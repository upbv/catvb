import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:http/http.dart' as http;
import '../theme.dart';
import '../providers/app_state.dart';

class FilesScreen extends StatefulWidget {
  const FilesScreen({super.key});
  @override
  State<FilesScreen> createState() => _FilesScreenState();
}

class _FilesScreenState extends State<FilesScreen> {
  List<Map<String, dynamic>> _files = [];
  bool _loading = true;
  bool _uploading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final app = context.read<AppState>();
    setState(() => _loading = true);
    try {
      final res = await http.get(
        Uri.parse('${app.api.baseUrl}/api/files?limit=100'),
        headers: {'Authorization': 'Bearer ${app.token}'},
      );
      final body = jsonDecode(res.body);
      if (body['code'] == 200 && body['data'] != null) {
        setState(() { _files = List<Map<String, dynamic>>.from(body['data']); _loading = false; });
        return;
      }
    } catch (_) {}
    setState(() => _loading = false);
  }

  Future<void> _pickAndUpload() async {
    final app = context.read<AppState>();
    final img = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 2048);
    if (img == null) return;

    setState(() => _uploading = true);
    try {
      final req = http.MultipartRequest('POST', Uri.parse('${app.api.baseUrl}/api/files/upload'));
      req.headers['Authorization'] = 'Bearer ${app.token}';
      req.files.add(await http.MultipartFile.fromPath('file', img.path));
      final stream = await req.send();
      final res = await http.Response.fromStream(stream);
      final body = jsonDecode(res.body);
      if (body['code'] == 200) _load();
    } catch (_) {}
    setState(() => _uploading = false);
  }

  Future<void> _download(Map<String, dynamic> file) async {
    final app = context.read<AppState>();
    try {
      final res = await http.get(Uri.parse('${app.api.baseUrl}/api/files/${file['id']}'));
      if (res.statusCode == 200) {
        final dir = Directory('/tmp/catvb_downloads');
        if (!dir.existsSync()) dir.createSync(recursive: true);
        final path = '${dir.path}/${file['filename']}';
        await File(path).writeAsBytes(res.bodyBytes);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Saved to $path'), backgroundColor: AppTheme.black));
        }
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: Column(children: [
        Container(
          color: AppTheme.card,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(children: [
            Text('Files', style: TextStyle(color: AppTheme.textPrimary, fontSize: 14, fontWeight: FontWeight.w600)),
            Spacer(),
            GestureDetector(
              onTap: _uploading ? null : _pickAndUpload,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(color: AppTheme.black, borderRadius: BorderRadius.circular(6)),
                child: _uploading
                    ? SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.white))
                    : Text('Upload', style: TextStyle(color: AppTheme.white, fontSize: 11, fontWeight: FontWeight.w600)),
              ),
            ),
          ]),
        ),
        Expanded(
          child: _loading
              ? Center(child: CircularProgressIndicator(color: AppTheme.accent))
              : _files.isEmpty
                  ? Center(child: Text('No files', style: TextStyle(color: AppTheme.textSecondary, fontSize: 13)))
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: _files.length,
                      itemBuilder: (_, i) {
                        final f = _files[i];
                        final isImage = (f['mime_type'] ?? '').toString().startsWith('image/');
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(12),
                          decoration: AppTheme.cardDecoration(),
                          child: Row(children: [
                            Icon(isImage ? Icons.image_outlined : Icons.insert_drive_file_outlined, color: AppTheme.textSecondary, size: 24),
                            SizedBox(width: 12),
                            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(f['filename'] ?? '', style: TextStyle(color: AppTheme.textPrimary, fontSize: 13, fontWeight: FontWeight.w500), maxLines: 1, overflow: TextOverflow.ellipsis),
                              SizedBox(height: 2),
                              Text('${f['username'] ?? ''}  ${_fmt(f['size_bytes'])}', style: TextStyle(color: AppTheme.textTertiary, fontSize: 11)),
                            ])),
                            GestureDetector(
                              onTap: () => _download(f),
                              child: Icon(Icons.download, color: AppTheme.black, size: 20),
                            ),
                          ]),
                        );
                      },
                    ),
        ),
      ]),
    );
  }

  String _fmt(dynamic bytes) {
    final b = (bytes is int) ? bytes : int.tryParse(bytes.toString()) ?? 0;
    if (b < 1024) return '$b B';
    if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(1)} KB';
    return '${(b / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

