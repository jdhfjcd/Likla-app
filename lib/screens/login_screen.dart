import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import 'signup_screen.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32.0),
          child: Column(
            children: [
              const Spacer(flex: 2),
              const Text('Likla', style: TextStyle(fontFamily: 'Sarina', fontSize: 48, color: Colors.black)),
              const Text('ー お昼どこにする？を快適にするアプリ ー', style: TextStyle(fontSize: 12, color: Colors.grey)),
              const Spacer(),
              OutlinedButton.icon(
                onPressed: () => AuthService().signInWithGoogle(),
                icon: const Icon(Icons.g_mobiledata, color: Colors.black),
                label: const Text('Googleアカウントでログイン', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
                style: OutlinedButton.styleFrom(minimumSize: const Size(double.infinity, 50), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
              ),
              const SizedBox(height: 24),
              const Text("または", style: TextStyle(color: Colors.grey)),
              const SizedBox(height: 24),
              TextField(decoration: InputDecoration(hintText: 'メールアドレス', filled: true, fillColor: Colors.grey[100], border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none))),
              const SizedBox(height: 16),
              TextField(obscureText: true, decoration: InputDecoration(hintText: 'パスワード', filled: true, fillColor: Colors.grey[100], border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none))),
              Align(alignment: Alignment.centerRight, child: TextButton(onPressed: () {}, child: const Text('パスワードを忘れた場合', style: TextStyle(fontSize: 12)))),
              ElevatedButton(
                onPressed: () {},
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF9E9E), minimumSize: const Size(double.infinity, 50)),
                child: const Text('ログイン', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
              TextButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SignupScreen())), child: const Text('新規登録する')),
              const Spacer(flex: 2),
            ],
          ),
        ),
      ),
    );
  }
}