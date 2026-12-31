import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../utils/helpers.dart';
import '../widgets/auth_field_decoration.dart';
import '../widgets/likla_app_bar.dart';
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 40, 24, 24),
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // --- 1. ロゴとキャッチコピー（他の画面と同じ、左寄せの太字見出し＋黒い下線） ---
                const Align(alignment: Alignment.centerLeft, child: LiklaLogo(fontSize: 56)),
                const SizedBox(height: 8),
                const Text('お昼どこにする？を、\nもっと快適に。',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, height: 1.4)),
                Container(
                  height: 1,
                  color: Colors.black,
                  margin: const EdgeInsets.only(top: 16, bottom: 24),
                ),

                // --- 2. アプリでできること ---
                const _FeatureRow(
                  emoji: '🍽️',
                  title: '学食の混み具合がすぐわかる',
                  subtitle: 'みんなの報告から、今の待ち時間を表示',
                ),
                const _FeatureRow(
                  emoji: '🗺️',
                  title: '近くのお店をマップで探せる',
                  subtitle: '評価やクチコミもまとめてチェック',
                ),
                const _FeatureRow(
                  emoji: '❤️',
                  title: '気になるお店をいいねで保存',
                  subtitle: 'マイページからいつでも見返せる',
                ),
                const SizedBox(height: 24),

                // --- 3. ログイン ---
                OutlinedButton.icon(
                  onPressed: _busy ? null : () => _run(() => _auth.signInWithGoogle()),
                  icon: const Icon(Icons.g_mobiledata, color: Colors.black, size: 32),
                  label: const Text('Googleアカウントでログイン',
                      style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
                  style: OutlinedButton.styleFrom(minimumSize: const Size(double.infinity, 52)),
                ),
                const SizedBox(height: 20),
                const _OrDivider(),
                const SizedBox(height: 20),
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
                  autofillHints: const [AutofillHints.password],
                  decoration: authFieldDecoration('パスワード', Icons.lock_outline).copyWith(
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
                  style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 52)),
                  child: _busy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('ログイン',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text('はじめての方は', style: TextStyle(color: Colors.black54)),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => const SignupScreen()),
                              ),
                      child: const Text('新規登録する', style: TextStyle(fontWeight: FontWeight.bold)),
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

/// ログイン画面で、アプリでできることを紹介する1行。
class _FeatureRow extends StatelessWidget {
  const _FeatureRow({required this.emoji, required this.title, required this.subtitle});

  final String emoji;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.grey[100],
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(emoji, style: const TextStyle(fontSize: 24)),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 2),
                Text(subtitle, style: const TextStyle(fontSize: 13, color: Colors.black54)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 「──── または ────」の区切り。
class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        Expanded(child: Divider(color: Colors.black26)),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Text('または', style: TextStyle(color: Colors.grey)),
        ),
        Expanded(child: Divider(color: Colors.black26)),
      ],
    );
  }
}
