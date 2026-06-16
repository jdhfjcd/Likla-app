import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class ProfileInputScreen extends StatefulWidget {
  const ProfileInputScreen({super.key});

  @override
  State<ProfileInputScreen> createState() => _ProfileInputScreenState();
}

class _ProfileInputScreenState extends State<ProfileInputScreen> {
  final nameController = TextEditingController();
  String? selectedUniv;
  String? selectedCampus;
  String? selectedGrade;

  final Map<String, List<String>> univCampuses = {
    '明治大学': ['和泉', '駿河台', '中野'],
    '青山学院大学': ['青山', '相模原'],
    '立教大学': ['池袋', '新座'],
    '中央大学': ['多摩', '後楽園', '市ヶ谷'],
    '法政大学': ['市ヶ谷', '多摩', '小金井'],
  };

  Future<void> _saveProfile() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    await FirebaseFirestore.instance.collection('users').doc(uid).set({
      'displayName': nameController.text,
      'universityId': selectedUniv,
      'campus': selectedCampus,
      'grade': selectedGrade,
    }, SetOptions(merge: true));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          children: [
            TextField(controller: nameController, decoration: const InputDecoration(hintText: 'ユーザーネーム')),
            DropdownButtonFormField<String>(
              hint: const Text('大学を選択'),
              value: selectedUniv,
              items: univCampuses.keys.map((u) => DropdownMenuItem(value: u, child: Text(u))).toList(),
              onChanged: (val) => setState(() { selectedUniv = val; selectedCampus = null; }),
            ),
            DropdownButtonFormField<String>(
              hint: const Text('キャンパス'),
              value: selectedCampus,
              items: (univCampuses[selectedUniv] ?? []).map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
              onChanged: (val) => setState(() => selectedCampus = val),
            ),
            DropdownButtonFormField<String>(
              hint: const Text('学年'),
              value: selectedGrade,
              items: ['1', '2', '3', '4', 'M1', 'M2'].map((g) => DropdownMenuItem(value: g, child: Text(g))).toList(),
              onChanged: (val) => setState(() => selectedGrade = val),
            ),
            ElevatedButton(onPressed: _saveProfile, child: const Text('次へ')),
          ],
        ),
      ),
    );
  }
}