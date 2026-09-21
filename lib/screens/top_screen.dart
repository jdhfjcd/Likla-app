import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/campus.dart';
import '../models/gakusyoku.dart';
import '../services/congestion_service.dart';
import '../services/university_repository.dart';
import '../utils/helpers.dart';
import '../utils/routes.dart';
import '../widgets/likla_app_bar.dart';
import '../widgets/network_photo.dart';
import 'university_list_screen.dart';

/// ホーム画面。選択中のキャンパスの学食を、待ち時間の短い順に表示する。
class TopScreen extends StatefulWidget {
  const TopScreen({super.key});

  @override
  State<TopScreen> createState() => _TopScreenState();
}

class _TopScreenState extends State<TopScreen> {
  final GlobalKey<_GakusyokuListState> _listKey = GlobalKey<_GakusyokuListState>();
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _userSub;

  Campus? _home; // ユーザーが登録しているキャンパス
  Campus? _selected; // 「他の大学を見る」で選んだキャンパス（登録情報が変わるとリセット）
  String? _userUniv;
  String? _userCampus;
  String? _lastUserKey;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _listenUser();
  }

  @override
  void dispose() {
    _userSub?.cancel();
    super.dispose();
  }

  /// ユーザー情報を購読する。マイページで大学を変更すると、こちらにも自動で反映される。
  void _listenUser() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      _loading = false;
      return;
    }
    _userSub = FirebaseFirestore.instance.collection('users').doc(uid).snapshots().listen(
      _onUser,
      onError: (Object e) {
        debugPrint('ユーザー情報の取得に失敗しました: $e');
        if (mounted) {
          setState(() {
            _loading = false;
            _error = 'ユーザー情報を読み込めませんでした。';
          });
        }
      },
    );
  }

  Future<void> _onUser(DocumentSnapshot<Map<String, dynamic>> doc) async {
    final data = doc.data();
    final univ = data?['universityId']?.toString();
    final campus = data?['campus']?.toString();

    Campus? resolved;
    try {
      final all = await UniversityRepository.instance.fetchAll();
      resolved = UniversityRepository.find(all, univ, campus);
    } catch (e) {
      debugPrint('大学情報の取得に失敗しました: $e');
    }
    if (!mounted) return;

    final key = '$univ|$campus';
    setState(() {
      if (key != _lastUserKey) _selected = null;
      _lastUserKey = key;
      _userUniv = univ;
      _userCampus = campus;
      _home = resolved;
      _error = null;
      _loading = false;
    });
  }

  Future<void> _openUniversityList() async {
    final result = await Navigator.push<Campus>(context, slideRoute(const UniversityListScreen()));
    if (result != null && mounted) setState(() => _selected = result);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final active = _selected ?? _home;
    final univName = active?.univName ?? ((_userUniv ?? '').isEmpty ? '未設定' : _userUniv!);
    final campusName = active?.campusName ??
        (campusLabel(_userCampus).isEmpty ? 'キャンパス未設定' : campusLabel(_userCampus));

    return Scaffold(
      appBar: const LiklaAppBar(),
      body: RefreshIndicator(
        onRefresh: () async {
          await _listKey.currentState?.refresh();
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(univName,
                  style: const TextStyle(fontSize: 36, fontWeight: FontWeight.bold, height: 1.2)),
              Text(campusName, style: const TextStyle(fontSize: 16, color: Colors.black87)),
              const SizedBox(height: 32),
              if (_error != null)
                Text(_error!)
              else if (active == null)
                const Text('このキャンパスの大学情報がDBに登録されていません。')
              else
                _GakusyokuList(key: _listKey, univId: active.univId),
              const SizedBox(height: 24),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _openUniversityList,
                  child: const Text('他の大学を見る ＞', style: TextStyle(color: Colors.blue, fontSize: 16)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 学食の一覧。待ち時間を一括で取得し、短い順に並べて先頭に「オススメ」を付ける。
class _GakusyokuList extends StatefulWidget {
  const _GakusyokuList({super.key, required this.univId});

  final String univId;

  @override
  State<_GakusyokuList> createState() => _GakusyokuListState();
}

class _GakusyokuListState extends State<_GakusyokuList> {
  late Stream<QuerySnapshot<Map<String, dynamic>>> _stream;
  Future<Map<String, int?>>? _waits;
  String _idsKey = '';
  List<Gakusyoku> _items = const [];

  @override
  void initState() {
    super.initState();
    _stream = _createStream();
  }

  @override
  void didUpdateWidget(covariant _GakusyokuList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.univId != widget.univId) {
      _stream = _createStream();
      _idsKey = '';
      _waits = null;
      _items = const [];
    }
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> _createStream() {
    return FirebaseFirestore.instance
        .collection('Gakusyoku')
        .where('univId', isEqualTo: widget.univId)
        .snapshots();
  }

  /// 待ち時間を取り直す（引っ張って更新）。
  Future<void> refresh() async {
    if (_items.isEmpty) return;
    final future = CongestionService.instance.getEstimatedWaitTimes(
      _items.map((g) => g.id),
      forceRefresh: true,
    );
    setState(() => _waits = future);
    await future;
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) return const Text('学食情報を読み込めませんでした。');
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final items = snapshot.data!.docs
            .map((doc) => Gakusyoku.fromMap(doc.data(), fallbackId: doc.id))
            .toList();
        if (items.isEmpty) return const Text('このキャンパスの学食情報がありません。');

        // 学食の顔ぶれが変わったときだけ待ち時間を取り直す
        _items = items;
        final key = items.map((g) => g.id).join(',');
        if (key != _idsKey) {
          _idsKey = key;
          _waits = CongestionService.instance.getEstimatedWaitTimes(items.map((g) => g.id));
        }

        return FutureBuilder<Map<String, int?>>(
          future: _waits,
          builder: (context, waitSnapshot) {
            final waits = waitSnapshot.data;
            // 更新中は前回の値を表示したままにし、初回だけ「...」を出す
            final loading = waits == null && waitSnapshot.connectionState != ConnectionState.done;

            final ordered = _sortByWait(items, waits);
            String? recommendedId;
            if (waits != null) {
              for (final g in ordered) {
                if (waits[g.id] != null) {
                  recommendedId = g.id;
                  break;
                }
              }
            }

            return Column(
              children: [
                for (final g in ordered)
                  _GakusyokuCard(
                    gakusyoku: g,
                    waitMinutes: waits?[g.id],
                    loading: loading,
                    isRecommended: g.id == recommendedId,
                  ),
              ],
            );
          },
        );
      },
    );
  }

  /// 待ち時間の短い順（データなしは最後、同じ場合は元の順序）に並べる。
  List<Gakusyoku> _sortByWait(List<Gakusyoku> items, Map<String, int?>? waits) {
    if (waits == null) return items;
    final indexed = items.asMap().entries.toList();
    indexed.sort((a, b) {
      final wa = waits[a.value.id];
      final wb = waits[b.value.id];
      if (wa == null && wb == null) return a.key.compareTo(b.key);
      if (wa == null) return 1;
      if (wb == null) return -1;
      final c = wa.compareTo(wb);
      return c != 0 ? c : a.key.compareTo(b.key);
    });
    return indexed.map((e) => e.value).toList();
  }
}

class _GakusyokuCard extends StatelessWidget {
  const _GakusyokuCard({
    required this.gakusyoku,
    required this.waitMinutes,
    required this.loading,
    required this.isRecommended,
  });

  final Gakusyoku gakusyoku;
  final int? waitMinutes;
  final bool loading;
  final bool isRecommended;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 32.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(gakusyoku.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isRecommended)
                      const Text('💡オススメ！',
                          style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 16)),
                    const Text('待ち時間', style: TextStyle(fontSize: 14)),
                    if (loading)
                      const Text('...', style: TextStyle(fontSize: 32))
                    else
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(waitMinutes?.toString() ?? '--',
                              style: const TextStyle(fontSize: 56, fontWeight: FontWeight.bold)),
                          const Text(' 分', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    Container(
                      height: 1,
                      color: Colors.black,
                      width: double.infinity,
                      margin: const EdgeInsets.only(right: 16),
                    ),
                  ],
                ),
              ),
              NetworkPhoto(url: gakusyoku.photoUrl, width: 150, height: 100),
            ],
          ),
        ],
      ),
    );
  }
}
