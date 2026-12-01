import 'dart:convert';
import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:open_file/open_file.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import '../theme.dart';
import '../providers/app_state.dart';
import '../models/chat.dart';
import '../widgets/dialogs.dart';
import '../widgets/cached_image.dart';
import '../widgets/user_avatar.dart';
import 'profile.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  String? _activeChatUserId, _lastChatId;
  String? _activeTeamId, _lastTeamId;
  final _msgCtrl = TextEditingController();
  final List<String> _pendingImages = [];
  bool _uploading = false;

  @override
  void initState() { super.initState(); _tabCtrl = TabController(length: 2, vsync: this); }
  @override
  void didChangeDependencies() { super.didChangeDependencies(); final a = context.read<AppState>(); a.fetchUsers(); a.loadTeams(); }
  @override
  void dispose() { _tabCtrl.dispose(); _msgCtrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext ctx) {
    final a = ctx.watch<AppState>();
    return Scaffold(backgroundColor: AppTheme.bg, body: _activeTeamId != null ? _teamView(a) : _activeChatUserId != null ? _chatView(a) : _list(a));
  }

  // ---- List view ----
  Widget _list(AppState a) => Column(children: [
    Container(color: AppTheme.white, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), child: Row(children: [
      const Spacer(),
      GestureDetector(onTap: () => _search(context, a), child: Icon(Icons.search, color: AppTheme.black, size: 20)),
      SizedBox(width: 16),
      GestureDetector(onTap: () => _add(context, a), child: Icon(Icons.person_add_outlined, color: AppTheme.black, size: 20)),
    ])),
    Container(color: AppTheme.white, child: TabBar(controller: _tabCtrl, labelColor: AppTheme.black, unselectedLabelColor: AppTheme.textTertiary, indicatorColor: AppTheme.black, indicatorWeight: 1.5, labelStyle: TextStyle(fontSize: 12, fontWeight: FontWeight.w600), tabs: const [Tab(text: 'Chats'), Tab(text: 'Teams')])),
    Expanded(child: TabBarView(controller: _tabCtrl, children: [_chats(a), _teams(a)])),
  ]);

  Widget _chats(AppState a) {
    final b = a.friendUsers;
    if (b.isEmpty) return Center(child: Text('No conversations', style: TextStyle(color: AppTheme.textSecondary, fontSize: 13)));
    return ListView.builder(padding: const EdgeInsets.all(16), itemCount: b.length, itemBuilder: (_, i) {
      final u = b[i]; final msgs = a.getMessages(u.id);
      return ListTile(
        leading: UserAvatar(userId: u.id, username: u.username, size: 32),
        title: Text(u.username, style: TextStyle(color: AppTheme.black, fontSize: 13, fontWeight: FontWeight.w500)),
        subtitle: Text(msgs.isNotEmpty ? (msgs.first.text.length > 40 ? '${msgs.first.text.substring(0, 40)}...' : msgs.first.text) : 'Tap to chat', style: TextStyle(color: AppTheme.textSecondary, fontSize: 11), maxLines: 1),
        onTap: () { _activeChatUserId = u.id; setState(() {}); },
      );
    });
  }

  Widget _teams(AppState a) => Column(children: [
    Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), child: Row(children: [
      Text('Teams', style: TextStyle(color: AppTheme.textSecondary, fontSize: 12, fontWeight: FontWeight.w500)),
      const Spacer(),
      GestureDetector(onTap: () => _createTeam(context, a), child: Icon(Icons.group_add_outlined, color: AppTheme.black, size: 20)),
    ])),
    Expanded(child: a.teams.isEmpty
      ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.group_outlined, color: AppTheme.textTertiary, size: 40), SizedBox(height: 8), Text('No teams yet', style: TextStyle(color: AppTheme.textSecondary, fontSize: 13))]))
      : ListView.builder(padding: const EdgeInsets.symmetric(horizontal: 16), itemCount: a.teams.length, itemBuilder: (_, i) {
          final t = a.teams[i];
          return ListTile(
            leading: CircleAvatar(radius: 16, backgroundColor: AppTheme.black, child: Text(t.name[0].toUpperCase(), style: TextStyle(color: AppTheme.white, fontSize: 13))),
            title: Text(t.name, style: TextStyle(color: AppTheme.black, fontSize: 13, fontWeight: FontWeight.w500)),
            subtitle: Text('${t.memberCount} members', style: TextStyle(color: AppTheme.textTertiary, fontSize: 11)),
            onTap: () { _activeTeamId = t.id; setState(() {}); },
          );
        })),
  ]);

  void _createTeam(BuildContext ctx, AppState a) {
    final nc = TextEditingController();
    final sel = <String>{};
    final friends = a.friendUsers;
    showModalBottomSheet(context: ctx, isScrollControlled: true, backgroundColor: Colors.transparent, builder: (c2) => StatefulBuilder(builder: (c3, setSt) => appBottomSheet(c2, child: Column(mainAxisSize: MainAxisSize.min, children: [
      sheetDragHandle(), SizedBox(height: 12), sheetTitle('Create Team'), SizedBox(height: 16),
      TextField(controller: nc, style: TextStyle(color: AppTheme.black, fontSize: 14), decoration: InputDecoration(hintText: 'Team name', enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.border), borderRadius: BorderRadius.all(Radius.circular(8))), focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.black), borderRadius: BorderRadius.all(Radius.circular(8))), filled: true, fillColor: AppTheme.bg), cursorColor: AppTheme.black),
      SizedBox(height: 12),
      if (friends.isEmpty) Text('Add friends first', style: TextStyle(color: AppTheme.textTertiary, fontSize: 12)),
      SizedBox(height: 200, child: ListView(children: friends.map((u) => CheckboxListTile(title: Text(u.username, style: TextStyle(color: AppTheme.black, fontSize: 13)), value: sel.contains(u.id), onChanged: (v) => setSt(() => v == true ? sel.add(u.id) : sel.remove(u.id)), controlAffinity: ListTileControlAffinity.leading)).toList())),
      SizedBox(height: 16),
      SizedBox(width: double.infinity, child: ElevatedButton(onPressed: sel.isEmpty ? null : () async { await a.createTeam(nc.text.trim(), sel.toList()); if (c3.mounted) Navigator.pop(c3); }, style: ElevatedButton.styleFrom(backgroundColor: AppTheme.black, foregroundColor: AppTheme.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))), child: Text('Create', style: TextStyle(fontWeight: FontWeight.w600)))),
      SizedBox(height: 16),
    ]))));
  }

  // ---- Private chat ----
  Widget _chatView(AppState a) {
    final msgs = a.getMessages(_activeChatUserId!);
    final u = a.allUsers.where((x) => x.id == _activeChatUserId).firstOrNull;
    return Column(children: [
      Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6), decoration: BoxDecoration(color: AppTheme.white, border: Border(bottom: BorderSide(color: AppTheme.border))), child: Row(children: [
        GestureDetector(onTap: () => setState(() => _activeChatUserId = null), child: Icon(Icons.arrow_back_ios_new, color: AppTheme.black, size: 18)),
        SizedBox(width: 10), UserAvatar(userId: u?.id ?? '', username: u?.username ?? '?', size: 28), SizedBox(width: 10),
        Text(u?.username ?? 'Chat', style: TextStyle(color: AppTheme.black, fontSize: 14, fontWeight: FontWeight.w600)),
      ])),
      Expanded(child: msgs.isEmpty ? Center(child: Text('No messages', style: TextStyle(color: AppTheme.textSecondary, fontSize: 12))) : ListView.builder(reverse: true, padding: const EdgeInsets.all(16), itemCount: msgs.length, itemBuilder: (_, i) => _msgBubble(a, msgs[i]))),
      Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: AppTheme.white, border: Border(top: BorderSide(color: AppTheme.border))), child: Row(children: [
        Stack(clipBehavior: Clip.none, children: [
          GestureDetector(onTap: () => _pickImg(a), child: Container(width: 36, height: 36, decoration: BoxDecoration(color: AppTheme.bg, borderRadius: BorderRadius.circular(8)), child: Icon(Icons.image_outlined, color: AppTheme.textSecondary, size: 20))),
          if (_pendingImages.isNotEmpty) Positioned(right: -4, top: -4, child: Container(width: 18, height: 18, decoration: BoxDecoration(color: AppTheme.accentRed, shape: BoxShape.circle), child: Center(child: Text('${_pendingImages.length}', style: TextStyle(color: AppTheme.white, fontSize: 10, fontWeight: FontWeight.w600))))),
        ]),
        SizedBox(width: 4),
        GestureDetector(onTap: () => _pickFile(a), child: Container(width: 36, height: 36, decoration: BoxDecoration(color: AppTheme.bg, borderRadius: BorderRadius.circular(8)), child: Icon(Icons.attach_file, color: AppTheme.textSecondary, size: 20))),
        SizedBox(width: 8),
        Expanded(child: TextField(controller: _msgCtrl, style: TextStyle(color: AppTheme.black, fontSize: 13), decoration: InputDecoration(hintText: 'Message...', hintStyle: TextStyle(color: AppTheme.textTertiary, fontSize: 13), border: InputBorder.none, filled: true, fillColor: AppTheme.bg), cursorColor: AppTheme.black, onSubmitted: (_) => _send(a))),
        SizedBox(width: 8),
        GestureDetector(onTap: _uploading ? null : () => _send(a), child: Container(width: 36, height: 36, color: _uploading ? AppTheme.textTertiary : AppTheme.black, child: _uploading ? SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.white)) : Icon(Icons.send, color: AppTheme.white, size: 16))),
      ])),
    ]);
  }

  Future<void> _send(AppState a) async {
    if (_activeChatUserId == null) return;
    final text = _msgCtrl.text.trim();
    if (text.isEmpty && _pendingImages.isEmpty) return;
    final urls = <String>[];
    if (_pendingImages.isNotEmpty) {
      setState(() => _uploading = true);
      for (final p in _pendingImages) {
        try {
          final isFile = p.startsWith('[File] ');
          final filePath = isFile ? p.substring(7) : p;
          final prefix = isFile ? '[File] ' : '[Image] ';
          final req = http.MultipartRequest('POST', Uri.parse('${a.api.baseUrl}/api/files/upload'));
          req.headers['Authorization'] = 'Bearer ${a.token}';
          req.files.add(await http.MultipartFile.fromPath('file', filePath));
          final body = jsonDecode((await http.Response.fromStream(await req.send())).body);
          if (body['code'] == 200) {
            final fid = body['data']['id'];
            final fname = body['data']['filename'] ?? '$fid';
            urls.add('$prefix$fname\n${a.api.baseUrl}/api/files/$fid');
          }
        } catch (_) {}
      }
      _pendingImages.clear();
      setState(() => _uploading = false);
    }
    final msg = text.isNotEmpty ? (urls.isNotEmpty ? '$text\n${urls.join('\n')}' : text) : urls.join('\n');
    if (msg.isNotEmpty) a.sendMessage(_activeChatUserId!, msg);
    _msgCtrl.clear();
  }

  Future<void> _pickImg(AppState a) async {
    try {
      final imgs = await ImagePicker().pickMultiImage(maxWidth: 1024, limit: 9);
      if (imgs.isNotEmpty) { setState(() => _pendingImages.addAll(imgs.map((i) => i.path))); return; }
    } catch (_) {}
    final img = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1024);
    if (img != null) setState(() => _pendingImages.add(img.path));
  }

  Future<void> _pickFile(AppState a) async {
    final result = await FilePicker.pickFiles(allowMultiple: true);
    if (result == null || result.files.isEmpty) return;
    final exts = {'.jpg', '.jpeg', '.png', '.gif', '.webp', '.bmp', '.svg'};
    for (final f in result.files) {
      final path = f.path;
      if (path == null) continue;
      final ext = path.toLowerCase();
      final isImage = exts.any((e) => ext.endsWith(e));
      setState(() => _pendingImages.add(isImage ? '[Image] $path' : '[File] $path'));
    }
  }

  void _previewImage(String url) {
    showDialog(context: context, builder: (_) => GestureDetector(
      onTap: () => Navigator.pop(context),
      child: Container(color: AppTheme.black.withAlpha(200), alignment: Alignment.center, child: Image.network(url, fit: BoxFit.contain))),
    );
  }

  Future<void> _downloadFile(String url, String filename) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/$filename');
      final res = await http.get(Uri.parse(url));
      await file.writeAsBytes(res.bodyBytes);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Downloaded: $filename'), backgroundColor: AppTheme.black, duration: const Duration(seconds: 2)));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Download failed'), backgroundColor: AppTheme.accentRed, duration: const Duration(seconds: 2)));
    }
  }

  Widget _attachmentBubble(bool mine, String text) {
    final isImage = text.startsWith('[Image] ');
    final prefix = isImage ? '[Image] ' : '[File] ';
    final content = text.substring(prefix.length);
    final lines = content.split('\n');
    final filename = lines[0];
    final url = lines.length > 1 ? lines[1] : lines[0];
    if (isImage) {
      return Align(alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.only(top: 2),
          constraints: const BoxConstraints(maxWidth: 200, maxHeight: 280),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(10)),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Stack(children: [
              GestureDetector(
                onTap: () => _previewImage(url),
                child: CachedNetworkImage(imageUrl: url, fit: BoxFit.contain,
                  errorWidget: (_, __, ___) => Container(padding: const EdgeInsets.all(8), color: AppTheme.bg, child: Text(filename, style: TextStyle(color: AppTheme.textSecondary, fontSize: 11)))),
              ),
              Positioned(right: 4, bottom: 4,
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => _downloadFile(url, filename),
                    child: Container(width: 28, height: 28,
                      decoration: BoxDecoration(color: AppTheme.black.withAlpha(150), shape: BoxShape.circle),
                      child: Icon(Icons.download, color: AppTheme.white, size: 16)),
                  ),
                ),
              ),
            ]),
          ),
        ),
      );
    }
    return Align(alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onTap: () => _downloadFile(url, filename),
        child: Container(margin: const EdgeInsets.only(top: 2), padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: mine ? AppTheme.black : AppTheme.white, borderRadius: BorderRadius.circular(10), border: mine ? null : Border.all(color: AppTheme.border)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.insert_drive_file, color: mine ? AppTheme.white : AppTheme.black, size: 20),
            SizedBox(width: 8),
            Flexible(child: Text(filename, style: TextStyle(color: mine ? AppTheme.white : AppTheme.black, fontSize: 12), overflow: TextOverflow.ellipsis)),
            SizedBox(width: 4),
            Icon(Icons.download, color: mine ? AppTheme.white.withAlpha(150) : AppTheme.textTertiary, size: 16),
          ])),
      ),
    );
  }

  Widget _msgBubble(AppState a, ChatMsg m) {
    final mine = m.fromUserId == a.userId;
    final isImage = m.text.startsWith('[Image] ');
    final isFile = m.text.startsWith('[File] ');
    final timeStr = '${m.time.hour.toString().padLeft(2, '0')}:${m.time.minute.toString().padLeft(2, '0')}';
    if (isImage || isFile) {
      return Padding(padding: const EdgeInsets.only(bottom: 14), child: _attachmentBubble(mine, m.text));
    }
    return Padding(padding: const EdgeInsets.only(bottom: 14), child: Column(crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
      Align(alignment: mine ? Alignment.centerRight : Alignment.centerLeft, child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), decoration: BoxDecoration(color: mine ? AppTheme.black : AppTheme.white, borderRadius: BorderRadius.circular(10), border: mine ? null : Border.all(color: AppTheme.border)), constraints: const BoxConstraints(maxWidth: 280), child: Text(m.text, style: TextStyle(color: mine ? AppTheme.white : AppTheme.black, fontSize: 13)))),
      SizedBox(height: 2), Text(timeStr, style: TextStyle(color: AppTheme.textTertiary, fontSize: 10)),
    ]));
  }

  // ---- Team chat ----
  Widget _teamView(AppState a) {
    final t = a.teams.where((x) => x.id == _activeTeamId).firstOrNull;
    if (t == null) return const SizedBox.shrink();
    final msgs = a.getTeamMessages(_activeTeamId!);
    if (msgs.isEmpty) a.loadTeamChatHistory(_activeTeamId!);
    return Column(children: [
      Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6), decoration: BoxDecoration(color: AppTheme.white, border: Border(bottom: BorderSide(color: AppTheme.border))), child: Row(children: [
        GestureDetector(onTap: () => setState(() => _activeTeamId = null), child: Icon(Icons.arrow_back_ios_new, color: AppTheme.black, size: 18)),
        SizedBox(width: 10), CircleAvatar(radius: 14, backgroundColor: AppTheme.black, child: Text(t.name[0].toUpperCase(), style: TextStyle(color: AppTheme.white, fontSize: 12))), SizedBox(width: 10),
        Expanded(child: Text(t.name, style: TextStyle(color: AppTheme.black, fontSize: 14, fontWeight: FontWeight.w600))),
        Text('${t.memberCount}', style: TextStyle(color: AppTheme.textTertiary, fontSize: 11)),
      ])),
      Expanded(child: ListView.builder(reverse: true, padding: const EdgeInsets.all(16), itemCount: msgs.length, itemBuilder: (_, i) {
        final m = msgs[i]; final mine = (m['from'] ?? '').toString() == a.userId;
        final text = m['text'] ?? ''; final uname = m['from_username'] ?? ''; final uid = (m['from'] ?? '').toString();
        final isAttach = text.startsWith('[Image] ') || text.startsWith('[File] ');
        return Padding(padding: const EdgeInsets.only(bottom: 14), child: Row(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start, children: [
          if (!mine) ...[UserAvatar(userId: uid, username: uname, size: 28), SizedBox(width: 8)],
          Flexible(child: Column(crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
            Text(uname, style: TextStyle(color: AppTheme.textTertiary, fontSize: 10)),
            isAttach ? _attachmentBubble(mine, text) :
            Container(margin: const EdgeInsets.only(top: 2), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), decoration: BoxDecoration(color: mine ? AppTheme.black : AppTheme.white, borderRadius: BorderRadius.circular(10)), child: Text(text, style: TextStyle(color: mine ? AppTheme.white : AppTheme.black, fontSize: 13))),
          ])),
          if (mine) ...[SizedBox(width: 8), UserAvatar(userId: uid, username: uname, size: 28)],
        ]));
      })),
      Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: AppTheme.white, border: Border(top: BorderSide(color: AppTheme.border))), child: Row(children: [
        Stack(clipBehavior: Clip.none, children: [
          GestureDetector(onTap: () => _pickImg(a), child: Container(width: 36, height: 36, decoration: BoxDecoration(color: AppTheme.bg, borderRadius: BorderRadius.circular(8)), child: Icon(Icons.image_outlined, color: AppTheme.textSecondary, size: 20))),
          if (_pendingImages.isNotEmpty) Positioned(right: -4, top: -4, child: Container(width: 18, height: 18, decoration: BoxDecoration(color: AppTheme.accentRed, shape: BoxShape.circle), child: Center(child: Text('${_pendingImages.length}', style: TextStyle(color: AppTheme.white, fontSize: 10, fontWeight: FontWeight.w600))))),
        ]),
        SizedBox(width: 4),
        GestureDetector(onTap: () => _pickFile(a), child: Container(width: 36, height: 36, decoration: BoxDecoration(color: AppTheme.bg, borderRadius: BorderRadius.circular(8)), child: Icon(Icons.attach_file, color: AppTheme.textSecondary, size: 20))),
        SizedBox(width: 4),
        Expanded(child: TextField(controller: _msgCtrl, style: TextStyle(color: AppTheme.black, fontSize: 13), decoration: InputDecoration(hintText: 'Message...', hintStyle: TextStyle(color: AppTheme.textTertiary, fontSize: 13), border: InputBorder.none, filled: true, fillColor: AppTheme.bg), cursorColor: AppTheme.black, onSubmitted: (_) => _sendTeam(a))),
        SizedBox(width: 8),
        GestureDetector(onTap: () => _sendTeam(a), child: Container(width: 36, height: 36, color: AppTheme.black, child: Icon(Icons.send, color: AppTheme.white, size: 16))),
      ])),
    ]);
  }

  Future<void> _sendTeam(AppState a) async {
    if (_activeTeamId == null) return;
    final text = _msgCtrl.text.trim();
    if (text.isEmpty && _pendingImages.isEmpty) return;
    final urls = <String>[];
    if (_pendingImages.isNotEmpty) {
      setState(() => _uploading = true);
      for (final p in _pendingImages) {
        try {
          final isFile = p.startsWith('[File] ');
          final filePath = isFile ? p.substring(7) : p;
          final prefix = isFile ? '[File] ' : '[Image] ';
          final req = http.MultipartRequest('POST', Uri.parse('${a.api.baseUrl}/api/files/upload'));
          req.headers['Authorization'] = 'Bearer ${a.token}';
          req.files.add(await http.MultipartFile.fromPath('file', filePath));
          final body = jsonDecode((await http.Response.fromStream(await req.send())).body);
          if (body['code'] == 200) {
            final fid = body['data']['id'];
            final fname = body['data']['filename'] ?? '$fid';
            urls.add('$prefix$fname\n${a.api.baseUrl}/api/files/$fid');
          }
        } catch (_) {}
      }
      _pendingImages.clear();
      setState(() => _uploading = false);
    }
    final msg = text.isNotEmpty ? (urls.isNotEmpty ? '$text\n${urls.join('\n')}' : text) : urls.join('\n');
    if (msg.isNotEmpty) a.sendTeamMsg(_activeTeamId!, msg);
    _msgCtrl.clear();
  }

  // ---- Search / Add ----
  void _search(BuildContext ctx, AppState a) {
    final c = TextEditingController(); var r = <ChatMsg>[];
    showModalBottomSheet(context: ctx, isScrollControlled: true, backgroundColor: Colors.transparent, builder: (c2) => StatefulBuilder(builder: (c3, setSt) => appBottomSheet(c2, child: Column(mainAxisSize: MainAxisSize.min, children: [
      sheetDragHandle(), SizedBox(height: 16), sheetTitle('Search Messages'), SizedBox(height: 20),
      TextField(controller: c, autofocus: true, style: TextStyle(color: AppTheme.black, fontSize: 14), decoration: InputDecoration(hintText: 'Search...', prefixIcon: Icon(Icons.search, color: AppTheme.textTertiary, size: 18), enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.border), borderRadius: BorderRadius.all(Radius.circular(8))), focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.black), borderRadius: BorderRadius.all(Radius.circular(8))), filled: true, fillColor: AppTheme.bg), cursorColor: AppTheme.black, onChanged: (q) => setSt(() => r = a.searchMessages(q))),
      if (r.isNotEmpty) ...[SizedBox(height: 12), SizedBox(height: 200, child: ListView.builder(itemCount: r.length, itemBuilder: (_, i) { final m = r[i]; return ListTile(dense: true, title: Text(m.text, style: TextStyle(color: AppTheme.black, fontSize: 12), maxLines: 2), subtitle: Text(m.fromUsername, style: TextStyle(color: AppTheme.textTertiary, fontSize: 10)), onTap: () { Navigator.pop(c3); setState(() { _activeChatUserId = m.fromUserId == a.userId ? m.toId : m.fromUserId; }); }); }))],
      SizedBox(height: 20),
    ]))));
  }

  void _add(BuildContext ctx, AppState a) {
    final c = TextEditingController(); var r = <ChatUser>[];
    showModalBottomSheet(context: ctx, isScrollControlled: true, backgroundColor: Colors.transparent, builder: (c2) => StatefulBuilder(builder: (c3, setSt) => appBottomSheet(c2, child: Column(mainAxisSize: MainAxisSize.min, children: [
      sheetDragHandle(), SizedBox(height: 16), sheetTitle('Add User'), SizedBox(height: 20),
      TextField(controller: c, autofocus: true, style: TextStyle(color: AppTheme.black, fontSize: 14), decoration: InputDecoration(hintText: 'Search by ID, username or email...', prefixIcon: Icon(Icons.person_search, color: AppTheme.textTertiary, size: 18), enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.border), borderRadius: BorderRadius.all(Radius.circular(8))), focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.black), borderRadius: BorderRadius.all(Radius.circular(8))), filled: true, fillColor: AppTheme.bg), cursorColor: AppTheme.black, onChanged: (q) => setSt(() {
        r.clear(); if (q.isEmpty) return;
        r.addAll(a.allUsers.where((u) => u.id != a.userId && (u.id == q || u.username.toLowerCase().contains(q.toLowerCase()) || u.email.toLowerCase().contains(q.toLowerCase()))).toList()..sort((x, y) => x.username.compareTo(y.username)));
      })),
      if (r.isNotEmpty) ...[SizedBox(height: 12), SizedBox(height: 220, child: ListView.builder(itemCount: r.length, itemBuilder: (_, i) { final u = r[i]; return ListTile(leading: UserAvatar(userId: u.id, username: u.username, size: 36), title: Text(u.username, style: TextStyle(color: AppTheme.black, fontSize: 13, fontWeight: FontWeight.w500)), subtitle: Text('ID: ${u.id}', style: TextStyle(color: AppTheme.textTertiary, fontSize: 11)), onTap: () { Navigator.pop(c3); Navigator.push(ctx, MaterialPageRoute(builder: (_) => ProfileScreen(userId: u.id))); }); }))] else if (c.text.isNotEmpty) Padding(padding: EdgeInsets.only(top: 12), child: Text('No users found', style: TextStyle(color: AppTheme.textTertiary, fontSize: 12))),
      SizedBox(height: 20),
    ]))));
  }
}
