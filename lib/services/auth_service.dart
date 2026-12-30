import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// 認証まわりの処理。失敗時は例外を投げるので、呼び出し側で [messageFor] を使って表示する。
class AuthService {
  AuthService({FirebaseAuth? auth, GoogleSignIn? googleSignIn})
      : _auth = auth ?? FirebaseAuth.instance,
        _googleSignIn = googleSignIn ?? GoogleSignIn();

  final FirebaseAuth _auth;
  final GoogleSignIn _googleSignIn;

  /// Google ログイン。ユーザーが選択をキャンセルした場合は null。
  Future<User?> signInWithGoogle() async {
    final googleUser = await _googleSignIn.signIn();
    if (googleUser == null) return null;

    final googleAuth = await googleUser.authentication;
    final credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );
    final userCredential = await _auth.signInWithCredential(credential);
    final user = userCredential.user;
    if (user != null) await _saveUserToFirestore(user);
    return user;
  }

  /// メールアドレスとパスワードでログイン。
  Future<User?> signInWithEmail(String email, String password) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    return credential.user;
  }

  /// メールアドレスとパスワードで新規登録。
  Future<User?> signUpWithEmail(String email, String password) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = credential.user;
    if (user != null) await _saveUserToFirestore(user);
    return user;
  }

  /// パスワード再設定メールを送る。
  Future<void> sendPasswordReset(String email) {
    return _auth.sendPasswordResetEmail(email: email.trim());
  }

  /// Firestore へ初期データを保存する共通処理（まだ無い場合のみ）。
  Future<void> _saveUserToFirestore(User user) async {
    final userRef = FirebaseFirestore.instance.collection('users').doc(user.uid);
    final doc = await userRef.get();
    if (!doc.exists) {
      await userRef.set({
        'uid': user.uid,
        'email': user.email,
        'createdAt': FieldValue.serverTimestamp(),
        'universityId': '', // 空文字の間はプロフィール入力画面が表示される（main.dart の AuthGate）
        'username': '',
        'displayName': '',
        'campus': '',
        'grade': '',
      });
    }
  }

  /// ログアウト（Google のセッションも破棄する）。
  Future<void> signOut() async {
    try {
      await _googleSignIn.signOut();
    } catch (e) {
      // Google 側の失敗で Firebase のログアウトまで止めない
      debugPrint('Google のログアウトに失敗しました: $e');
    }
    await _auth.signOut();
  }

  /// 例外をユーザー向けの日本語メッセージに変換する。
  static String messageFor(Object error) {
    if (error is FirebaseAuthException) {
      return switch (error.code) {
        'invalid-email' => 'メールアドレスの形式が正しくありません。',
        'user-disabled' => 'このアカウントは無効になっています。',
        'user-not-found' ||
        'wrong-password' ||
        'invalid-credential' =>
          'メールアドレスまたはパスワードが正しくありません。',
        'email-already-in-use' => 'このメールアドレスは既に登録されています。',
        'weak-password' => 'パスワードは6文字以上にしてください。',
        'network-request-failed' => 'ネットワークに接続できません。通信環境を確認してください。',
        'too-many-requests' => '試行回数が多すぎます。しばらくしてからお試しください。',
        'operation-not-allowed' => 'このログイン方法は現在ご利用いただけません。別の方法でログインしてください。',
        'missing-email' => 'メールアドレスを入力してください。',
        'requires-recent-login' => '安全のため、もう一度ログインしてからお試しください。',
        'account-exists-with-different-credential' =>
          'このメールアドレスは別のログイン方法で登録されています。登録したときの方法でログインしてください。',
        'internal-error' => 'サーバーでエラーが発生しました。時間をおいて再度お試しください。',
        _ => 'ログインできませんでした。時間をおいて再度お試しください。（${error.code}）',
      };
    }
    // Google ログイン（google_sign_in）の失敗は PlatformException で届く
    if (error is PlatformException) {
      return switch (error.code) {
        'network_error' => 'ネットワークに接続できません。通信環境を確認してください。',
        'sign_in_canceled' => 'ログインがキャンセルされました。',
        'sign_in_failed' => 'Googleアカウントでログインできませんでした。時間をおいて再度お試しください。',
        _ => 'Googleアカウントでログインできませんでした。（${error.code}）',
      };
    }
    return 'エラーが発生しました。時間をおいて再度お試しください。';
  }
}
