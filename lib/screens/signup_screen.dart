import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../utils/helpers.dart';
import '../widgets/auth_field_decoration.dart';
import '../widgets/likla_app_bar.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signUp() async {
    if (_busy) return;
    if (_email.text.trim().isEmpty || _password.text.isEmpty) {
      showSnack(context, 'メールアドレスとパスワードを入力してください。');
      return;
    }
    setState(() => _busy = true);
    try {
      await AuthService().signUpWithEmail(_email.text, _password.text);
      // 登録に成功すると AuthGate が次の画面に切り替えるので、この画面は閉じる
      if (mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint('新規登録エラー: $e');
      if (mounted) {
        setState(() => _busy = false);
        showSnack(context, AuthService.messageFor(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: const LiklaAppBar(automaticallyImplyLeading: true),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // --- 見出し（他の画面と同じ、左寄せの太字＋黒い下線） ---
                const Text('新規登録',
                    style: TextStyle(fontSize: 36, fontWeight: FontWeight.bold, height: 1.2)),
                const SizedBox(height: 4),
                const Text('メールアドレスで Likla をはじめよう',
                    style: TextStyle(fontSize: 16, color: Colors.black87)),
                Container(
                  height: 1,
                  color: Colors.black,
                  margin: const EdgeInsets.only(top: 16, bottom: 32),
                ),

                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  decoration: authFieldDecoration('メールアドレス', Icons.mail_outline),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _password,
                  obscureText: _obscurePassword,
                  autofillHints: const [AutofillHints.newPassword],
                  decoration: authFieldDecoration('パスワード（6文字以上）', Icons.lock_outline).copyWith(
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword ? Icons.visibility_off : Icons.visibility,
                        color: Colors.black54,
                      ),
                      onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                    ),
                  ),
                  onSubmitted: (_) => _signUp(),
                ),
                const SizedBox(height: 8),
                const Text(
                  '登録後に、大学・キャンパスなどのプロフィールを入力します。',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
                const SizedBox(height: 32),
                ElevatedButton(
                  onPressed: _busy ? null : _signUp,
                  style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 52)),
                  child: _busy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('登録する',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('アカウントをお持ちの方は', style: TextStyle(color: Colors.black54)),
                    TextButton(
                      onPressed: _busy ? null : () => Navigator.pop(context),
                      child: const Text('ログイン', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
