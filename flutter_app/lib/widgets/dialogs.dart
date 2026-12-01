import 'dart:io';
import 'package:flutter/material.dart';
import '../theme.dart';

/// Shared bottom sheet wrapper — adapts width to screen size.
/// Context MUST be from inside the bottom sheet builder (not the outer screen).
Widget appBottomSheet(BuildContext context, {required Widget child}) {
  final sw = MediaQuery.of(context).size.width;
  // Percentage-based width: small screens ~90%, medium ~60%, large ~45%
  final maxW = sw > 1600 ? sw * 0.4 : sw > 1000 ? sw * 0.5 : sw > 600 ? sw * 0.65 : sw * 0.9;
  return Container(
    width: double.infinity,
    constraints: BoxConstraints(maxWidth: maxW),
    margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
    decoration: BoxDecoration(
      color: AppTheme.white,
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    child: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: child,
      ),
    ),
  );
}

Widget sheetDragHandle() => Container(
    width: 36,
    height: 4,
    decoration: BoxDecoration(
        color: AppTheme.border, borderRadius: BorderRadius.circular(2)));

Widget sheetTitle(String title, [String? subtitle]) => Column(children: [
      SizedBox(height: 4),
      Text(title,
          style: TextStyle(
              color: AppTheme.black,
              fontSize: 17,
              fontWeight: FontWeight.w700)),
      if (subtitle != null) ...[
        SizedBox(height: 4),
        Text(subtitle,
            style: TextStyle(
                color: AppTheme.textSecondary, fontSize: 13)),
      ],
    ]);

Widget sheetField(String label, TextEditingController ctrl,
    {String? hint, bool obscure = false, TextInputType? type}) {
  return TextField(
    controller: ctrl,
    obscureText: obscure,
    keyboardType: type,
    style: TextStyle(color: AppTheme.black, fontSize: 14),
    decoration: InputDecoration(
      labelText: label,
      labelStyle:
          TextStyle(color: AppTheme.textSecondary, fontSize: 12),
      hintText: hint,
      hintStyle:
          TextStyle(color: AppTheme.textTertiary, fontSize: 13),
      enabledBorder: OutlineInputBorder(
          borderSide: BorderSide(color: AppTheme.border),
          borderRadius: BorderRadius.all(Radius.circular(8))),
      focusedBorder: OutlineInputBorder(
          borderSide: BorderSide(color: AppTheme.black),
          borderRadius: BorderRadius.all(Radius.circular(8))),
      filled: true,
      fillColor: AppTheme.bg,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    ),
    cursorColor: AppTheme.black,
  );
}

Widget sheetBtn(String label, VoidCallback? cb) => SizedBox(
    width: double.infinity,
    height: 46,
    child: ElevatedButton(
        onPressed: cb,
        style: ElevatedButton.styleFrom(
            backgroundColor: AppTheme.black,
            foregroundColor: AppTheme.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8))),
        child: Text(label,
            style: TextStyle(
                fontWeight: FontWeight.w600, fontSize: 14))));

Widget appAvatar(String? path, double size, {String? fallback}) {
  if (path == null || path.isEmpty) {
    return Container(
      width: size, height: size, color: AppTheme.black,
      child: Center(child: Text(fallback ?? '?', style: TextStyle(color: AppTheme.white, fontSize: size * 0.4, fontWeight: FontWeight.w600))),
    );
  }
  if (path.startsWith('http')) {
    return ClipRRect(
      child: Image.network(path, width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(width: size, height: size, color: AppTheme.black, child: Center(child: Text(fallback ?? '?', style: TextStyle(color: AppTheme.white, fontSize: size * 0.4, fontWeight: FontWeight.w600))))),
    );
  }
  return ClipRRect(
    child: Image.file(File(path), width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(width: size, height: size, color: AppTheme.black, child: Center(child: Text(fallback ?? '?', style: TextStyle(color: AppTheme.white, fontSize: size * 0.4, fontWeight: FontWeight.w600))))),
  );
}
