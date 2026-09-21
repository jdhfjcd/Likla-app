import 'package:flutter/material.dart';

import '../models/campus.dart';
import '../services/university_repository.dart';
import 'labeled_dropdown.dart';

/// `University` コレクションから作る「大学 → キャンパス」の選択欄。
///
/// 選択肢を Firestore から取得するので、トップ画面での学食検索と必ず一致する。
class CampusSelector extends StatefulWidget {
  const CampusSelector({
    super.key,
    this.initialUniv,
    this.initialCampus,
    required this.onChanged,
  });

  final String? initialUniv;
  final String? initialCampus;

  /// キャンパスが選ばれたとき（大学だけを変えて未選択に戻ったときは null）に呼ばれる。
  final ValueChanged<Campus?> onChanged;

  @override
  State<CampusSelector> createState() => _CampusSelectorState();
}

class _CampusSelectorState extends State<CampusSelector> {
  late Future<List<Campus>> _future;
  String? _univ;
  Campus? _campus;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Campus>> _load({bool refresh = false}) async {
    final all = await UniversityRepository.instance.fetchAll(refresh: refresh);
    final found = UniversityRepository.find(all, widget.initialUniv, widget.initialCampus);
    if (found != null && _campus == null) {
      _univ = found.univName;
      _campus = found;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onChanged(found);
      });
    }
    return all;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Campus>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Row(
            children: [
              const Expanded(child: Text('大学の一覧を読み込めませんでした。')),
              TextButton(
                onPressed: () => setState(() => _future = _load(refresh: true)),
                child: const Text('再読み込み'),
              ),
            ],
          );
        }
        if (!snapshot.hasData) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: LinearProgressIndicator(),
          );
        }

        final all = snapshot.data!;
        final univNames = <String>[];
        for (final c in all) {
          if (!univNames.contains(c.univName)) univNames.add(c.univName);
        }
        final campuses = all.where((c) => c.univName == _univ).toList();

        return Column(
          children: [
            LabeledDropdown(
              label: '大学',
              value: _univ,
              items: univNames,
              onChanged: (value) {
                setState(() {
                  _univ = value;
                  _campus = null;
                });
                widget.onChanged(null);
              },
            ),
            const SizedBox(height: 16),
            LabeledDropdown(
              label: 'キャンパス',
              value: _campus?.campusName,
              items: [for (final c in campuses) c.campusName],
              onChanged: _univ == null
                  ? null
                  : (value) {
                      final selected = campuses.where((c) => c.campusName == value).firstOrNull;
                      setState(() => _campus = selected);
                      widget.onChanged(selected);
                    },
            ),
          ],
        );
      },
    );
  }
}
