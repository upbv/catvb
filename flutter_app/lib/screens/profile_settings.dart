import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import '../theme.dart';
import '../providers/app_state.dart';
import '../models/chat.dart';

class ProfileSettingsScreen extends StatefulWidget {
  const ProfileSettingsScreen({super.key});
  @override
  State<ProfileSettingsScreen> createState() => _ProfileSettingsScreenState();
}

class _ProfileSettingsScreenState extends State<ProfileSettingsScreen> {
  final _nameCtrl = TextEditingController();
  final _genderCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addrCtrl = TextEditingController();
  final _bioCtrl = TextEditingController();
  String? _avatarFile;
  String? _bgFile;
  bool _init = false;
  bool _saving = false;
  String? _msg;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final app = context.read<AppState>();
      final me = app.allUsers.where((u) => u.id == app.userId).firstOrNull;
      if (me != null) {
        _nameCtrl.text = app.username;
        _emailCtrl.text = me.email;
        _phoneCtrl.text = me.phone;
        _addrCtrl.text = me.address;
        _bioCtrl.text = me.bio;
      }
      setState(() => _init = true);
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose(); _emailCtrl.dispose();
    _phoneCtrl.dispose(); _addrCtrl.dispose(); _bioCtrl.dispose();
    super.dispose();
  }

  Future<String?> _uploadImage(AppState app, String filePath, String type) async {
    try {
      final req = http.MultipartRequest('POST', Uri.parse('${app.api.baseUrl}/api/files/upload'));
      req.headers['Authorization'] = 'Bearer ${app.token}';
      req.fields['type'] = type;
      req.files.add(await http.MultipartFile.fromPath('file', filePath));
      final stream = await req.send().timeout(const Duration(seconds: 30));
      final res = await http.Response.fromStream(stream).timeout(const Duration(seconds: 10));
      final body = jsonDecode(res.body);
      if (body['code'] == 200 && body['data'] != null) {
        return '${app.api.baseUrl}/api/files/${body['data']['id']}';
      }
      if (body['message'] != null) {
        setState(() => _msg = body['message'].toString());
      }
    } catch (e) {
      if (e is Exception) {
        setState(() => _msg = 'Upload timeout or network error');
      }
    }
    return null;
  }

  Future<void> _save(AppState app) async {
    setState(() { _saving = true; _msg = null; });
    final name = _nameCtrl.text.trim();
    if (name.length >= 3) app.changeUsername(name);

    final me = app.allUsers.where((u) => u.id == app.userId).firstOrNull;
    final profileData = <String, dynamic>{
      'username': name,
      'gender': _genderCtrl.text.trim(),
      'phone': _phoneCtrl.text.trim(),
      'address': _addrCtrl.text.trim(),
      'email': _emailCtrl.text.trim(),
      'bio': _bioCtrl.text.trim(),
    };

    // Upload avatar and bg in parallel
    final uploads = <Future<void>>[];
    if (_avatarFile != null) {
      uploads.add(_uploadImage(app, _avatarFile!, 'head').then((url) {
        if (url != null) { profileData['avatar_path'] = url; app.setAvatar(url); app.setCachedAvatar(_avatarFile!); }
      }));
    }
    if (_bgFile != null) {
      uploads.add(_uploadImage(app, _bgFile!, 'background').then((url) {
        if (url != null) { profileData['bg_path'] = url; app.setCachedBg(_bgFile!); }
      }));
    }
    if (uploads.isNotEmpty) {
      await Future.wait(uploads);
    }
    // Persist local cache even if upload failed
    if (_avatarFile != null) app.setCachedAvatar(_avatarFile!);
    if (_bgFile != null) app.setCachedBg(_bgFile!);
    // Preserve existing bg if no new one uploaded
    if (!profileData.containsKey('bg_path') && me?.bgImagePath != null && me!.bgImagePath!.isNotEmpty) {
      profileData['bg_path'] = me.bgImagePath;
    }

    // One atomic save — all fields + image URLs together
    final ok = await app.syncProfile(profileData);
    setState(() { _saving = false; _msg = ok ? 'Saved' : (_msg ?? 'Save failed'); });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final me = app.allUsers.where((u) => u.id == app.userId).firstOrNull;
    if (me == null || !_init) return const SizedBox.shrink();

    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(48),
        child: SafeArea(child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16), height: 48,
          decoration: BoxDecoration(color: AppTheme.card, border: Border(bottom: BorderSide(color: AppTheme.border))),
          child: Row(children: [
            GestureDetector(onTap: () => Navigator.pop(context), child: Icon(Icons.arrow_back_ios_new, color: AppTheme.textSecondary, size: 18)),
            SizedBox(width: 12),
            Text('Edit Profile', style: TextStyle(color: AppTheme.textPrimary, fontSize: 15, fontWeight: FontWeight.w600)),
          ]),
        )),
      ),
      body: ListView(padding: EdgeInsets.zero, children: [
        SizedBox(height: 240, child: Stack(clipBehavior: Clip.none, children: [
          GestureDetector(
            onTap: () => _pickBg(context, app),
            child: Container(
              width: double.infinity, height: 150,
              child: _bgPreview(app, me.bgImagePath),
            ),
          ),
          Positioned(left: 24, bottom: 0, child: GestureDetector(
            onTap: () => _pickAvatar(context, app),
            child: Container(
              width: 80, height: 80,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16), border: Border.all(color: AppTheme.white, width: 3),
                boxShadow: [BoxShadow(color: AppTheme.black.withAlpha(20), blurRadius: 10)],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: _avatarPreview(app),
              ),
            ),
          )),
        ])),
        SizedBox(height: 24),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(children: [
            _fld('Username', _nameCtrl),
            SizedBox(height: 14),
            _fld('Email', _emailCtrl),
            SizedBox(height: 14),
            _fld('Phone', _phoneCtrl),
            SizedBox(height: 14),
            _fld('Address', _addrCtrl),
            SizedBox(height: 14),
            _fld('Bio', _bioCtrl),
            SizedBox(height: 28),
            if (_msg != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(_msg!, style: TextStyle(color: _msg == 'Saved' ? AppTheme.accentGreen : AppTheme.accentRed, fontSize: 13))),
            SizedBox(width: double.infinity, height: 46, child: ElevatedButton(
              onPressed: _saving ? null : () => _save(app),
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.black, foregroundColor: AppTheme.white, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
              child: _saving ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.white)) : Text('Save', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
            )),
          ]),
        ),
        SizedBox(height: 40),
      ]),
    );
  }

  Widget _avatarPreview(AppState app) {
    if (_avatarFile != null) return Image.file(File(_avatarFile!), fit: BoxFit.cover);
    if (app.avatarPath != null && app.avatarPath!.isNotEmpty) {
      return app.avatarPath!.startsWith('http')
          ? Image.network(app.avatarPath!, fit: BoxFit.cover)
          : Image.file(File(app.avatarPath!), fit: BoxFit.cover);
    }
    return Container(color: AppTheme.black, child: Center(child: Text(app.username[0].toUpperCase(), style: TextStyle(color: AppTheme.white, fontSize: 30, fontWeight: FontWeight.w700))));
  }

  Widget _bgPreview(AppState app, String? savedPath) {
    final localPath = _bgFile ?? app.cachedBgFile;
    if (localPath != null && localPath.isNotEmpty && File(localPath).existsSync()) {
      return Image.file(File(localPath), fit: BoxFit.cover);
    }
    final path = savedPath;
    if (path != null && path.isNotEmpty) {
      return Image(
        image: path.startsWith('http') ? NetworkImage(path) as ImageProvider : FileImage(File(path)),
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _bgPlaceholder(),
      );
    }
    return _bgPlaceholder();
  }

  Widget _bgPlaceholder() => Container(
    color: AppTheme.bg,
    child: Center(child: Icon(Icons.add_a_photo, color: AppTheme.textTertiary, size: 40)),
  );

  Widget _fld(String label, TextEditingController c) => TextField(
    controller: c,
    style: TextStyle(color: AppTheme.textPrimary, fontSize: 14),
    decoration: InputDecoration(
      labelText: label, labelStyle: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
      enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.border), borderRadius: BorderRadius.all(Radius.circular(8))),
      focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.black), borderRadius: BorderRadius.all(Radius.circular(8))),
      filled: true, fillColor: AppTheme.bgInput, contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    ),
    cursorColor: AppTheme.black,
  );

  Future<void> _pickAvatar(BuildContext ctx, AppState app) async {
    final img = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 512);
    if (img == null) return;
    setState(() => _avatarFile = img.path);
  }

  Future<void> _pickBg(BuildContext ctx, AppState app) async {
    final img = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1024);
    if (img == null) return;
    setState(() => _bgFile = img.path);
  }
}
