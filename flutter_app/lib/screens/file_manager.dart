import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme.dart';
import '../services/ssh.dart';

class FileManagerScreen extends StatefulWidget {
  final String host;
  final SshService ssh;
  const FileManagerScreen({super.key, required this.host, required this.ssh});

  @override
  State<FileManagerScreen> createState() => _FileManagerScreenState();
}

class _FileManagerScreenState extends State<FileManagerScreen> {
  String _cwd = '/';
  List<SshFileEntry> _entries = [];
  bool _loading = true;
  String? _selectedContent;
  String? _selectedPath;

  @override
  void initState() {
    super.initState();
    _loadDir(_cwd);
  }

  Future<void> _loadDir(String dir) async {
    setState(() => _loading = true);
    final entries = await widget.ssh.listDir(dir);
    setState(() {
      _entries = entries;
      _cwd = dir;
      _loading = false;
    });
  }

  Future<void> _viewFile(String path) async {
    final content = await widget.ssh.readFile(path);
    setState(() {
      _selectedContent = content;
      _selectedPath = path;
    });
  }

  Future<void> _delete(String path, bool isDir) async {
    final ok = await widget.ssh.deletePath(path, isDir);
    if (ok) _loadDir(_cwd);
  }

  String _fmtSize(int b) {
    if (b >= 1073741824) return '${(b / 1073741824).toStringAsFixed(1)}G';
    if (b >= 1048576) return '${(b / 1048576).toStringAsFixed(1)}M';
    if (b >= 1024) return '${(b / 1024).toStringAsFixed(0)}K';
    return '$b B';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(48),
        child: SafeArea(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            height: 48,
            decoration: BoxDecoration(
              color: AppTheme.white,
              border: Border(bottom: BorderSide(color: AppTheme.border)),
            ),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Icon(
                    Icons.arrow_back_ios_new,
                    color: AppTheme.textSecondary,
                    size: 18,
                  ),
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _cwd,
                    style: TextStyle(
                      color: AppTheme.black,
                      fontSize: 12,
                      fontFamily: 'monospace',
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                GestureDetector(
                  onTap: () => _showMkdir(),
                  child: Icon(
                    Icons.create_new_folder_outlined,
                    color: AppTheme.black,
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: _selectedContent != null ? _buildViewer() : _buildList(),
    );
  }

  Widget _buildList() {
    if (_loading)
      return Center(
        child: CircularProgressIndicator(color: AppTheme.black),
      );
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: (_cwd != '/' ? 1 : 0) + _entries.length,
      itemBuilder: (_, i) {
        if (i == 0 && _cwd != '/') {
          return ListTile(
            leading: Icon(
              Icons.arrow_upward,
              color: AppTheme.textSecondary,
              size: 18,
            ),
            title: Text(
              '..',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
            onTap: () => _loadDir(
              _cwd.substring(
                0,
                _cwd.lastIndexOf('/') == 0 ? 1 : _cwd.lastIndexOf('/'),
              ),
            ),
          );
        }
        final e = _entries[_cwd != '/' ? i - 1 : i];
        return ListTile(
          leading: Icon(
            e.isDir ? Icons.folder_outlined : Icons.insert_drive_file_outlined,
            color: e.isDir ? AppTheme.black : AppTheme.textSecondary,
            size: 20,
          ),
          title: Text(
            e.name,
            style: TextStyle(color: AppTheme.black, fontSize: 13),
          ),
          subtitle: Text(
            '${e.modTime}  ${e.isDir ? '' : _fmtSize(e.size)}',
            style: TextStyle(color: AppTheme.textTertiary, fontSize: 10),
          ),
          trailing: PopupMenuButton<String>(
            icon: Icon(
              Icons.more_horiz,
              color: AppTheme.textTertiary,
              size: 16,
            ),
            onSelected: (v) {
              if (v == 'delete') _delete(e.path, e.isDir);
              if (v == 'rename') _showRename(e.path, e.name);
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'rename',
                child: Text(
                  'Rename',
                  style: TextStyle(color: AppTheme.black, fontSize: 12),
                ),
              ),
              PopupMenuItem(
                value: 'delete',
                child: Text(
                  'Delete',
                  style: TextStyle(color: AppTheme.black, fontSize: 12),
                ),
              ),
            ],
          ),
          onTap: e.isDir ? () => _loadDir(e.path) : () => _viewFile(e.path),
        );
      },
    );
  }

  Widget _buildViewer() {
    final content = _selectedContent ?? '';
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          color: AppTheme.bgInput,
          child: Row(
            children: [
              GestureDetector(
                onTap: () => setState(() {
                  _selectedContent = null;
                  _selectedPath = null;
                }),
                child: Text(
                  'Close',
                  style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
                ),
              ),
              const Spacer(),
              Text(
                _selectedPath ?? '',
                style: TextStyle(
                  color: AppTheme.black,
                  fontSize: 11,
                  fontFamily: 'monospace',
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Text(
              content,
              style: TextStyle(
                color: AppTheme.black,
                fontSize: 12,
                fontFamily: 'monospace',
                height: 1.5,
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _showMkdir() {
    final c = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text(
          'New Folder',
          style: TextStyle(
            color: AppTheme.black,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        content: TextField(
          controller: c,
          style: TextStyle(color: AppTheme.black, fontSize: 14),
          decoration: InputDecoration(
            hintText: 'folder name',
            enabledBorder: OutlineInputBorder(
              borderSide: BorderSide(color: AppTheme.border),
              borderRadius: BorderRadius.all(Radius.circular(8)),
            ),
            focusedBorder: OutlineInputBorder(
              borderSide: BorderSide(color: AppTheme.black),
              borderRadius: BorderRadius.all(Radius.circular(8)),
            ),
          ),
          cursorColor: AppTheme.black,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Cancel',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ),
          FilledButton(
            onPressed: () async {
              await widget.ssh.mkdir('$_cwd/${c.text}');
              if (!ctx.mounted) return;
              Navigator.pop(ctx);
              _loadDir(_cwd);
            },
            style: FilledButton.styleFrom(backgroundColor: AppTheme.black),
            child: Text('Create'),
          ),
        ],
      ),
    );
  }

  void _showRename(String oldPath, String name) {
    final c = TextEditingController(text: name);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text(
          'Rename',
          style: TextStyle(
            color: AppTheme.black,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        content: TextField(
          controller: c,
          style: TextStyle(color: AppTheme.black, fontSize: 14),
          decoration: InputDecoration(
            enabledBorder: OutlineInputBorder(
              borderSide: BorderSide(color: AppTheme.border),
              borderRadius: BorderRadius.all(Radius.circular(8)),
            ),
            focusedBorder: OutlineInputBorder(
              borderSide: BorderSide(color: AppTheme.black),
              borderRadius: BorderRadius.all(Radius.circular(8)),
            ),
          ),
          cursorColor: AppTheme.black,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Cancel',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ),
          FilledButton(
            onPressed: () async {
              await widget.ssh.rename(oldPath, '$_cwd/${c.text}');
              if (!ctx.mounted) return;
              Navigator.pop(ctx);
              _loadDir(_cwd);
            },
            style: FilledButton.styleFrom(backgroundColor: AppTheme.black),
            child: Text('Rename'),
          ),
        ],
      ),
    );
  }
}
