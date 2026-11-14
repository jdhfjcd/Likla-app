import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../utils/helpers.dart';
import 'signup_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _auth = AuthService();
  bool _busy = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  /// 処理中の二重実行を防ぎ、失敗したときはメッセージを表示する。
  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (e) {
      debugPrint('認証エラー: $e');
      if (mounted) showSnack(context, AuthService.messageFor(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signInWithEmail() async {
    if (_email.text.trim().isEmpty || _password.text.isEmpty) {
      showSnack(context, 'メールアドレスとパスワードを入力してください。');
      return;
    }
    await _run(() => _auth.signInWithEmail(_email.text, _password.text));
  }

  Future<void> _resetPassword() async {
    if (_email.text.trim().isEmpty) {
      showSnack(context, 'パスワード再設定メールを送るメールアドレスを入力してください。');
      return;
    }
    await _run(() async {
      await _auth.sendPasswordReset(_email.text);
      if (mounted) showSnack(context, 'パスワード再設定メールを送信しました。');
    });
  }

  InputDecoration _fieldDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: Colors.grey[100],
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide.none,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 32.0),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                child: Column(
                  children: [
                    const Spacer(flex: 2),
                    const Text('Likla',
                        style: TextStyle(fontFamily: 'Sarina', fontSize: 48, color: Colors.black)),
                    const Text('ー お昼どこにする？を快適にするアプリ ー',
                        style: TextStyle(fontSize: 12, color: Colors.grey)),
                    const Spacer(),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : () => _run(() => _auth.signInWithGoogle()),
                      icon: const Icon(Icons.g_mobiledata, color: Colors.black),
                      label: const Text('Googleアカウントでログイン',
                          style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 50),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text('または', style: TextStyle(color: Colors.grey)),
                    const SizedBox(height: 24),
                    TextField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.email],
                      decoration: _fieldDecoration('メールアドレス'),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _password,
                      obscureText: _obscurePassword,
                      autofillHints: const [AutofillHints.password],
                      decoration: _fieldDecoration('パスワード').copyWith(
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword ? Icons.visibility_off : Icons.visibility,
                            color: Colors.black54,
                          ),
                          onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                        ),
                      ),
                      onSubmitted: (_) => _signInWithEmail(),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _busy ? null : _resetPassword,
                        child: const Text('パスワードを忘れた場合', style: TextStyle(fontSize: 12)),
                      ),
                    ),
                    ElevatedButton(
                      onPressed: _busy ? null : _signInWithEmail,
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 50),
                      ),
                      child: _busy
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Text('ログイン',
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    ),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => const SignupScreen()),
                              ),
                      child: const Text('新規登録する'),
                    ),
                    const Spacer(flex: 2),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
