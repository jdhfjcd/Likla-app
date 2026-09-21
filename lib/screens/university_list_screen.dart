import 'package:flutter/material.dart';

import '../models/campus.dart';
import '../services/university_repository.dart';
import '../widgets/likla_app_bar.dart';
import '../widgets/network_photo.dart';

/// 大学・キャンパスの一覧。タップしたキャンパスを [Navigator.pop] で呼び出し元に返す。
class UniversityListScreen extends StatefulWidget {
  const UniversityListScreen({super.key});

  @override
  State<UniversityListScreen> createState() => _UniversityListScreenState();
}

class _UniversityListScreenState extends State<UniversityListScreen> {
  late Future<List<Campus>> _future;

  @override
  void initState() {
    super.initState();
    _future = UniversityRepository.instance.fetchAll();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const LiklaAppBar(automaticallyImplyLeading: true),
      body: FutureBuilder<List<Campus>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('大学の一覧を読み込めませんでした。'),
                  TextButton(
                    onPressed: () => setState(
                      () => _future = UniversityRepository.instance.fetchAll(refresh: true),
                    ),
                    child: const Text('再読み込み'),
                  ),
                ],
              ),
            );
          }
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

          // 大学名ごとにキャンパスをまとめる
          final grouped = <String, List<Campus>>{};
          for (final campus in snapshot.data!) {
            grouped.putIfAbsent(campus.univName, () => []).add(campus);
          }
          final univNames = grouped.keys.toList();

          return ListView.builder(
            padding: const EdgeInsets.all(24.0),
            itemCount: univNames.length,
            itemBuilder: (context, index) {
              final univName = univNames[index];
              final campuses = grouped[univName]!;

              return Padding(
                padding: const EdgeInsets.only(bottom: 40.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(univName, style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 24),
                    SizedBox(
                      height: 140, // 画像(100) + テキスト(余白含め40)
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: campuses.length,
                        itemBuilder: (context, i) {
                          final campus = campuses[i];
                          return GestureDetector(
                            onTap: () => Navigator.pop(context, campus),
                            child: Padding(
                              padding: const EdgeInsets.only(right: 24.0),
                              child: Column(
                                children: [
                                  NetworkPhoto(
                                    url: campus.photoUrl,
                                    width: 100,
                                    height: 100,
                                    circle: true,
                                    placeholderIcon: Icons.school,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(campus.campusName,
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
