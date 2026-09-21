import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:cloud_firestore/cloud_firestore.dart';

class AdminImportScreen extends StatefulWidget {
  const AdminImportScreen({super.key});

  @override
  State<AdminImportScreen> createState() => _AdminImportScreenState();
}

class _AdminImportScreenState extends State<AdminImportScreen> {
  String status = "待機中...";

  Future<void> _import(String fileName, String collection) async {
    setState(() => status = "$collection をインポート中...");
    try {
      final rawData = await rootBundle.loadString('assets/$fileName');
      final lines = rawData.split(RegExp(r'\r?\n'));

      for (int i = 1; i < lines.length; i++) {
        if (lines[i].trim().isEmpty) continue; // 空白行をスキップ
        final col = lines[i].split(',');
        if (col.length < 3) continue;

        if (collection == 'University') {
          await FirebaseFirestore.instance.collection('University').doc(col[0].trim()).set({
            'univId': col[0].trim(),
            'univname': col[1].trim(),
            'campas': col[2].trim(),
          });
        } else if (collection == 'Gakusyoku') {
          await FirebaseFirestore.instance.collection('Gakusyoku').doc(col[0].trim()).set({
            'gakusyokuId': col[0].trim(),
            'gakusyokuName': col[1].trim(), // 【修正完了】B列を名前に
            'univId': col[2].trim(),        // 【修正完了】C列をunivIdに
            'photo_reference_gakusyoku': col.length > 3 ? col[3].trim() : '',
          });
        }
      }
      if (mounted) setState(() => status = "$collection のインポート完了！");
    } catch (e) {
      if (mounted) setState(() => status = "エラー発生: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('データインポート（開発用）')),
      body: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(status, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: () => _import('university.csv', 'University'),
              style: ElevatedButton.styleFrom(padding: const EdgeInsets.all(16)),
              child: const Text('1. University.csv を読み込む'),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => _import('gakusyoku.csv', 'Gakusyoku'),
              style: ElevatedButton.styleFrom(padding: const EdgeInsets.all(16)),
              child: const Text('2. Gakusyoku.csv を読み込む'),
            ),
          ],
        ),
      ),
    );
  }
}