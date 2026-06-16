import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();

  // Googleログイン処理
  Future<User?> signInWithGoogle() async {
    try {
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return null;

      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final AuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final UserCredential userCredential = await _auth.signInWithCredential(credential);

      if (userCredential.user != null) {
        await _saveUserToFirestore(userCredential.user!);
      }
      return userCredential.user;
    } catch (e) {
      print("Googleログインエラー: $e");
      return null;
    }
  }

  // メール/パスワード新規登録処理
  Future<User?> signUpWithEmail(String email, String password) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      if (credential.user != null) {
        await _saveUserToFirestore(credential.user!);
      }
      return credential.user;
    } catch (e) {
      print("新規登録エラー: $e");
      return null;
    }
  }

  // Firestoreへ初期データを保存する共通処理
  Future<void> _saveUserToFirestore(User user) async {
    final userRef = FirebaseFirestore.instance.collection('users').doc(user.uid);
    final doc = await userRef.get();

    // まだデータがない場合のみ初期化する
    if (!doc.exists) {
      await userRef.set({
        'uid': user.uid,
        'email': user.email,
        'createdAt': FieldValue.serverTimestamp(),
        'universityId': '', // ここが空文字であることが main.dart のトリガーになる
        'displayName': '',
        'campus': '',
        'grade': '',
      });
    }
  }

  // ログアウト処理
  Future<void> signOut() async {
    await _googleSignIn.signOut();
    await _auth.signOut();
  }
}