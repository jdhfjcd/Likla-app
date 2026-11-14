import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'firebase_options.dart';
import 'screens/home_shell.dart';
import 'screens/login_screen.dart';
import 'screens/profile_input_screen.dart';
import 'services/auth_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: '.env');
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const LiklaApp());
}

/// Likla のブランドカラー（黒＝主要アクション、赤＝アクセント／リンク）を
/// アプリ全体に行き渡らせるテーマ。これがないと、スタイルを指定し忘れた
/// ボタンや入力欄のフォーカス枠が Material のデフォルト色（紫系）になり、
/// 画面ごとに見た目がバラつく。
ThemeData _buildTheme() {
  const brandRed = Color(0xFFFF4D4F);
  return ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: Colors.white,
    colorScheme: ColorScheme.fromSeed(seedColor: brandRed).copyWith(
      primary: Colors.black,
      onPrimary: Colors.white,
      secondary: brandRed,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: Colors.black,
      elevation: 0,
      centerTitle: false,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        disabledBackgroundColor: Colors.black38,
        minimumSize: const Size.fromHeight(50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.black,
        side: const BorderSide(color: Colors.black26),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: brandRed),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: Colors.black),
    inputDecorationTheme: InputDecorationTheme(
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Colors.black, width: 2),
      ),
    ),
  );
}

class LiklaApp extends StatelessWidget {
  const LiklaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Likla',
      theme: _buildTheme(),
      home: const AuthGate(),
    );
  }
}

/// ログイン状態とプロフィール入力の有無で最初に表示する画面を切り替える。
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, authSnapshot) {
        if (authSnapshot.hasError) {
          return const _MessageScaffold(message: 'ログイン状態を確認できませんでした。');
        }
        if (authSnapshot.connectionState == ConnectionState.waiting) {
          return const _LoadingScaffold();
        }
        final user = authSnapshot.data;
        if (user == null) return const LoginScreen();

        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance.collection('users').doc(user.uid).snapshots(),
          builder: (context, userSnapshot) {
            if (userSnapshot.hasError) {
              return const _MessageScaffold(
                message: 'ユーザー情報を読み込めませんでした。',
                showSignOut: true,
              );
            }
            if (!userSnapshot.hasData) return const _LoadingScaffold();

            final universityId = userSnapshot.data?.data()?['universityId']?.toString() ?? '';
            return universityId.isNotEmpty ? const HomeShell() : const ProfileInputScreen();
          },
        );
      },
    );
  }
}

class _LoadingScaffold extends StatelessWidget {
  const _LoadingScaffold();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}

class _MessageScaffold extends StatelessWidget {
  const _MessageScaffold({required this.message, this.showSignOut = false});

  final String message;
  final bool showSignOut;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(message, textAlign: TextAlign.center),
              if (showSignOut) ...[
                const SizedBox(height: 16),
                TextButton(
                  onPressed: () => AuthService().signOut(),
                  child: const Text('ログアウト'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
