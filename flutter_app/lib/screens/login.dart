import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import '../theme.dart';
import '../providers/app_state.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _register = false;
  bool _forgot = false;
  bool _codeMode = false;
  bool _codeSent = false;
  bool _showPass = false;
  int _countdown = 0;
  final _account = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _code = TextEditingController();

  @override
  void dispose() {
    _account.dispose(); _email.dispose(); _pass.dispose(); _code.dispose();
    super.dispose();
  }

  void _startCountdown() {
    setState(() { _countdown = 60; _codeSent = true; });
    Future.doWhile(() async {
      await Future.delayed(const Duration(seconds: 1));
      if (!mounted) return false;
      setState(() {
        if (_countdown > 1) {
          _countdown--;
        } else {
          _countdown = 0;
          _codeSent = false;
        }
      });
      return _countdown > 0;
    });
  }

  Future<void> _submit() async {
    final app = context.read<AppState>();
    final e = _email.text.trim(); final p = _pass.text;

    if (_forgot) {
      if (_code.text.isNotEmpty) { await app.resetPassword(e, _code.text.trim(), p); _err(app.error); return; }
      _sendCode();
      return;
    }
    if (_codeMode) {
      if (_code.text.isEmpty) { _sendCode(); return; }
      await app.loginWithCode(e, _code.text.trim()); _err(app.error); return;
    }
    if (_register) {
      if (_code.text.isEmpty) { _msg('Verify email first'); return; }
      if (!await app.verifyCode(e, _code.text.trim())) { _msg('Invalid code'); return; }
      final ok = await app.localRegister(_account.text.trim(), _pass.text, e);
      if (ok) {
        _msg('Account created! Please sign in.');
        setState(() { _register = false; _codeSent = false; _code.clear(); _pass.clear(); _countdown = 0; });
      } else {
        _err(app.error);
      }
      return;
    }
    await app.loginWithAccount(_account.text.trim(), p);
    _err(app.error);
  }

  bool _validEmail(String e) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(e);

  Future<void> _sendCode() async {
    final app = context.read<AppState>();
    final e = _email.text.trim();
    if (e.isEmpty) { _msg('Enter email first'); return; }
    if (!_validEmail(e)) { _msg('Invalid email format'); return; }
    if (_register) {
      if (_account.text.trim().isEmpty) { _msg('Enter account first'); return; }
      if (_pass.text.isEmpty) { _msg('Enter password first'); return; }
    }
    // Check if email is registered (for code login / forgot password)
    if (!_register) {
      try {
        final res = await http.get(Uri.parse('${app.api.baseUrl}/api/check-email?email=$e'));
        final body = jsonDecode(res.body);
        if (body['data']?['exists'] != true) {
          _msg('Email not registered');
          return;
        }
      } catch (_) {
        _msg('Network error');
        return;
      }
    }
    // Start countdown and disable button immediately
    _startCountdown();
    app.requestPasswordReset(e).then((r) {
      if (r == null) _msg(app.error ?? 'Failed');
    });
  }

  void _msg(String s) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s), backgroundColor: AppTheme.black, behavior: SnackBarBehavior.floating, margin: EdgeInsets.only(bottom: MediaQuery.of(context).size.height - 120, left: 40, right: 40)));
  void _err(String? s) { if (s != null && s.isNotEmpty) _msg(s); }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final mode = _codeMode ? 'code' : _forgot ? 'forgot' : _register ? 'register' : 'login';

    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
            child: SizedBox(width: 300, child: Column(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset(AppTheme.logoAsset, width: 56, height: 56, fit: BoxFit.contain),
              ),
              SizedBox(height: 14),
              Text(
                _forgot ? 'Reset password' : _codeMode ? 'Email login' : _register ? 'Create account' : 'Sign in',
                style: TextStyle(color: AppTheme.black, fontSize: 17, fontWeight: FontWeight.w700),
              ),
              SizedBox(height: 28),

              // --- Fields ---
              if (mode == 'register') ...[_fld('Account', _account), SizedBox(height: 12), _passFld('Password', _pass), SizedBox(height: 12), _emailRow()],
              if (mode == 'login') ...[_fld('Account', _account), SizedBox(height: 12), _passFld('Password', _pass)],
              if (mode == 'code') ...[_fld('Email', _email), SizedBox(height: 12), _codeRow()],
              if (mode == 'forgot') ...[_fld('Email', _email), if (_code.text.isNotEmpty) ...[SizedBox(height: 12), _codeRow(), SizedBox(height: 12), _passFld('New password', _pass)]],

              if (app.error != null && app.error!.isNotEmpty) ...[
                SizedBox(height: 14),
                Text(app.error!, style: TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
              ],

              SizedBox(height: 22),
              SizedBox(width: double.infinity, height: 42, child: ElevatedButton(
                onPressed: app.loading ? null : _submit,
                style: ElevatedButton.styleFrom(backgroundColor: AppTheme.black, foregroundColor: AppTheme.white, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6))),
                child: app.loading ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.white)) : Text(_forgot ? (_code.text.isEmpty ? 'Send code' : 'Reset') : _codeMode ? 'Login' : _register ? 'Create' : 'Sign in', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              )),

              SizedBox(height: 18),
              if (mode == 'login' || mode == 'register')
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(mode == 'register' ? 'Have an account? ' : 'No account? ', style: TextStyle(color: AppTheme.textTertiary, fontSize: 11)),
                  GestureDetector(onTap: () => setState(() { _register = !_register; _codeSent = false; _pass.clear(); _code.clear(); _email.clear(); _countdown = 0; }), child: Text(mode == 'register' ? 'Sign in' : 'Sign up', style: TextStyle(color: AppTheme.black, fontSize: 11, fontWeight: FontWeight.w600))),
                ]),
              if (mode == 'login')
                Padding(padding: const EdgeInsets.only(top: 6), child: GestureDetector(onTap: () => setState(() { _forgot = true; _email.clear(); _code.clear(); _countdown = 0; }), child: Text('Forgot password?', style: TextStyle(color: AppTheme.textTertiary, fontSize: 11)))),
              if (mode == 'login')
                Padding(padding: const EdgeInsets.only(top: 4), child: GestureDetector(onTap: () => setState(() { _codeMode = true; _email.clear(); _code.clear(); _countdown = 0; }), child: Text('Login via code', style: TextStyle(color: AppTheme.textTertiary, fontSize: 11)))),
              if (mode == 'code' || mode == 'forgot')
                Padding(padding: const EdgeInsets.only(top: 8), child: TextButton(onPressed: () => setState(() { _forgot = false; _codeMode = false; _register = false; _email.clear(); _code.clear(); _countdown = 0; }), child: Text('Back', style: TextStyle(color: AppTheme.textSecondary, fontSize: 11)))),

              SizedBox(height: 36),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                GestureDetector(onTap: () {}, child: FaIcon(FontAwesomeIcons.google, color: AppTheme.black, size: 22)),
                SizedBox(width: 28),
                GestureDetector(onTap: () {}, child: FaIcon(FontAwesomeIcons.github, color: AppTheme.black, size: 22)),
              ]),
              SizedBox(height: 20),
            ])),
          ),
        ),
      ),
    );
  }

  Widget _codeRow() {
    final sent = _codeSent || _countdown > 0;
    return Row(children: [
      Expanded(child: TextField(
        controller: _code, keyboardType: TextInputType.number, maxLength: 6,
        style: TextStyle(color: AppTheme.black, fontSize: 13, letterSpacing: 4),
        decoration: InputDecoration(
          counterText: '', hintText: '000000', hintStyle: TextStyle(color: AppTheme.border, fontSize: 13, letterSpacing: 4),
          suffixIcon: _countdown > 0 ? Padding(padding: const EdgeInsets.only(top: 12, right: 8), child: Text('${_countdown}s', style: TextStyle(color: AppTheme.black, fontSize: 12, fontWeight: FontWeight.w600))) : null,
          enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.border), borderRadius: BorderRadius.all(Radius.circular(6))),
          focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.black), borderRadius: BorderRadius.all(Radius.circular(6))),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10), filled: true, fillColor: AppTheme.white,
        ),
        cursorColor: AppTheme.black,
      )),
      SizedBox(width: 8),
      GestureDetector(
        onTap: sent ? null : _sendCode,
        child: Container(width: 40, height: 40, decoration: BoxDecoration(color: sent ? AppTheme.border : AppTheme.black, borderRadius: BorderRadius.circular(6)), child: Icon(Icons.send, color: sent ? AppTheme.textTertiary : AppTheme.white, size: 18)),
      ),
    ]);
  }

  Widget _emailRow() {
    if (_codeSent || _countdown > 0) return _codeRow();
    return Row(children: [
      Expanded(child: _fld('Email', _email)),
      SizedBox(width: 8),
      GestureDetector(onTap: _countdown > 0 ? null : _sendCode, child: Container(width: 40, height: 40, decoration: BoxDecoration(color: _countdown > 0 ? AppTheme.border : AppTheme.black, borderRadius: BorderRadius.circular(6)), child: Icon(Icons.send, color: _countdown > 0 ? AppTheme.textTertiary : AppTheme.white, size: 18))),
    ]);
  }

  Widget _passFld(String l, TextEditingController c) {
    return TextField(
      controller: c,
      obscureText: !_showPass,
      style: TextStyle(color: AppTheme.black, fontSize: 13),
      decoration: InputDecoration(
        labelText: l,
        labelStyle: TextStyle(color: AppTheme.textTertiary, fontSize: 11),
        suffixIcon: c.text.isNotEmpty
            ? GestureDetector(
                onTap: () => setState(() => _showPass = !_showPass),
                child: Icon(_showPass ? Icons.visibility_off : Icons.visibility, color: AppTheme.textTertiary, size: 20),
              )
            : null,
        enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.border), borderRadius: BorderRadius.all(Radius.circular(6))),
        focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.black), borderRadius: BorderRadius.all(Radius.circular(6))),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        filled: true, fillColor: AppTheme.white,
      ),
      cursorColor: AppTheme.black,
      onChanged: (_) => setState(() {}),
    );
  }

  Widget _fld(String l, TextEditingController c) {
    return TextField(
      controller: c,
      style: TextStyle(color: AppTheme.black, fontSize: 13),
      decoration: InputDecoration(
        labelText: l, labelStyle: TextStyle(color: AppTheme.textTertiary, fontSize: 11),
        enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.border), borderRadius: BorderRadius.all(Radius.circular(6))),
        focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: AppTheme.black), borderRadius: BorderRadius.all(Radius.circular(6))),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11), filled: true, fillColor: AppTheme.white,
      ),
      cursorColor: AppTheme.black,
    );
  }
}
