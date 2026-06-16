import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class EditProfileScreen extends StatefulWidget {
  final String currentName;
  final String currentUniv;
  final String currentCampus;

  const EditProfileScreen({
    super.key,
    required this.currentName,
    required this.currentUniv,
    required this.currentCampus,
  });

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  late TextEditingController _nameController;
  late TextEditingController _univController;
  late TextEditingController _campusController;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.currentName);
    _univController = TextEditingController(text: widget.currentUniv);
    _campusController = TextEditingController(text: widget.currentCampus);
  }

  Future<void> _saveProfile() async {
    setState(() => _isSaving = true);
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      await FirebaseFirestore.instance.collection('users').doc(uid).update({
        'username': _nameController.text.trim(),
        'universityId': _univController.text.trim(),
        'campus': _campusController.text.trim(),
      });
    }
    if (mounted) {
      Navigator.pop(context, true); // trueを返して前画面を更新させる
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
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'ユーザーネーム'),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _univController,
              decoration: const InputDecoration(labelText: '大学名'),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _campusController,
              decoration: const InputDecoration(labelText: 'キャンパス名'),
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _saveProfile,
                style: ElevatedButton.styleFrom(backgroundColor: Colors.black),
                child: _isSaving
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('保存する', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}