import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/campus.dart';
import '../services/auth_service.dart';
import '../utils/helpers.dart';
import '../widgets/campus_selector.dart';
import '../widgets/labeled_dropdown.dart';

/// 初回ログイン時のプロフィール入力画面。
class ProfileInputScreen extends StatefulWidget {
  const ProfileInputScreen({super.key});

  @override
  State<ProfileInputScreen> createState() => _ProfileInputScreenState();
}

class _ProfileInputScreenState extends State<ProfileInputScreen> {
  static const _grades = ['1', '2', '3', '4', 'M1', 'M2'];

  final _nameController = TextEditingController();
  Campus? _campus;
  String? _grade;
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final campus = _campus;
    if (uid == null) return;
    if (campus == null) {
      showSnack(context, '大学とキャンパスを選択してください。');
      return;
    }

    setState(() => _saving = true);
    try {
      final name = _nameController.text.trim();
      // 保存に成功すると AuthGate がホーム画面に切り替える
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'username': name,
        'displayName': name,
        'universityId': campus.univName,
        'campus': campus.campusName,
        'grade': _grade ?? '',
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('プロフィール保存エラー: $e');
      if (mounted) showSnack(context, '保存に失敗しました。通信環境を確認してもう一度お試しください。');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('プロフィール', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              const SizedBox(height: 24),
              TextField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'ユーザーネーム',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              CampusSelector(onChanged: (campus) => setState(() => _campus = campus)),
              const SizedBox(height: 16),
              LabeledDropdown(
                label: '学年',
                value: _grade,
                items: _grades,
                onChanged: (value) => setState(() => _grade = value),
              ),
              const SizedBox(height: 32),
              SizedBox(
                height: 50,
                child: ElevatedButton(
                  onPressed: (_saving || _campus == null) ? null : _saveProfile,
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('次へ'),
                ),
              ),
              TextButton(
                onPressed: _saving ? null : () => AuthService().signOut(),
                child: const Text('別のアカウントでログインする'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
