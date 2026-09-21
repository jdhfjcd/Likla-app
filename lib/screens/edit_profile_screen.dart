import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/campus.dart';
import '../utils/helpers.dart';
import '../widgets/campus_selector.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({
    super.key,
    required this.currentName,
    required this.currentUniv,
    required this.currentCampus,
  });

  final String currentName;
  final String currentUniv;
  final String currentCampus;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late final TextEditingController _nameController;
  Campus? _campus;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.currentName);
  }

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

    setState(() => _isSaving = true);
    try {
      final name = _nameController.text.trim();
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'username': name,
        'displayName': name,
        'universityId': campus.univName,
        'campus': campus.campusName,
      }, SetOptions(merge: true));
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      debugPrint('プロフィール更新エラー: $e');
      if (mounted) {
        setState(() => _isSaving = false);
        showSnack(context, '保存に失敗しました。通信環境を確認してもう一度お試しください。');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('ユーザー情報の修正', style: TextStyle(color: Colors.black)),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'ユーザーネーム',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            CampusSelector(
              initialUniv: widget.currentUniv,
              initialCampus: widget.currentCampus,
              onChanged: (campus) => setState(() => _campus = campus),
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: (_isSaving || _campus == null) ? null : _saveProfile,
                style: ElevatedButton.styleFrom(backgroundColor: Colors.black),
                child: _isSaving
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('保存する',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
