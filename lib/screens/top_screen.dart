import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../models/campus.dart';
import '../models/gakusyoku.dart';
import '../services/congestion_service.dart';
import '../services/location_check.dart';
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
    final campusName = campusLabel(active?.campusName ?? _userCampus);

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
              Text(campusName.isEmpty ? 'キャンパス未設定' : campusName,
                  style: const TextStyle(fontSize: 16, color: Colors.black87)),
              const SizedBox(height: 32),
              if (_error != null)
                Text(_error!)
              else if (active == null)
                const Text('このキャンパスの大学情報がDBに登録されていません。')
              else
                _GakusyokuList(key: _listKey, campus: active),
              const SizedBox(height: 24),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _openUniversityList,
                  child: const Text('他の大学を見る ＞', style: TextStyle(fontSize: 16)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 学食の一覧。今の混み具合（みんなのスタンプ）が空いている順に並べ、先頭に「オススメ」を付ける。
class _GakusyokuList extends StatefulWidget {
  const _GakusyokuList({super.key, required this.campus});

  final Campus campus;

  String get univId => campus.univId;

  @override
  State<_GakusyokuList> createState() => _GakusyokuListState();
}

class _GakusyokuListState extends State<_GakusyokuList> {
  late Stream<QuerySnapshot<Map<String, dynamic>>> _stream;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _stream = _createStream();
    // 「◯分前」の表示と、古くなった報告を消すために1分ごとに描き直す
    _ticker = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didUpdateWidget(covariant _GakusyokuList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.univId != widget.univId) _stream = _createStream();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> _createStream() {
    return FirebaseFirestore.instance
        .collection('Gakusyoku')
        .where('univId', isEqualTo: widget.univId)
        .snapshots();
  }

  /// 引っ張って更新。データはリアルタイムで届くので、表示の時刻だけ更新する。
  Future<void> refresh() async {
    setState(() {});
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

        final now = DateTime.now();
        LiveCongestion? freshLive(Gakusyoku g) =>
            (g.live != null && g.live!.isFresh(now)) ? g.live : null;

        final ordered = sortByCongestion(items, now);
        final recommended = ordered.where((g) => freshLive(g) != null).firstOrNull;

        return Column(
          children: [
            for (final g in ordered)
              _GakusyokuCard(
                gakusyoku: g,
                live: freshLive(g),
                trend: g.trend?.levelAt(now),
                campus: widget.campus,
                now: now,
                isRecommended: g.id == recommended?.id,
              ),
          ],
        );
      },
    );
  }
}

/// 空いている順に並べる。今の報告があればそれを、なければ「いつもの混み具合」を使う。
/// どちらもない学食は最後、同じなら元の順序。
List<Gakusyoku> sortByCongestion(List<Gakusyoku> items, DateTime now) {
  int? levelOf(Gakusyoku g) {
    final live = g.live;
    if (live != null && live.isFresh(now)) return live.level.value;
    return g.trend?.levelAt(now)?.level.value;
  }

  final indexed = items.asMap().entries.toList();
  indexed.sort((a, b) {
    final la = levelOf(a.value);
    final lb = levelOf(b.value);
    if (la == null && lb == null) return a.key.compareTo(b.key);
    if (la == null) return 1;
    if (lb == null) return -1;
    final c = la.compareTo(lb);
    return c != 0 ? c : a.key.compareTo(b.key);
  });
  return indexed.map((e) => e.value).toList();
}

class _GakusyokuCard extends StatelessWidget {
  const _GakusyokuCard({
    required this.gakusyoku,
    required this.live,
    required this.trend,
    required this.campus,
    required this.now,
    required this.isRecommended,
  });

  final Gakusyoku gakusyoku;

  /// 最近（20分以内）の報告から集計した混み具合。なければ null
  final LiveCongestion? live;

  /// 今の曜日・時間帯のいつもの混み具合（過去の報告が少なければ null）
  final ({CongestionLevel level, int reports})? trend;
  final Campus campus;
  final DateTime now;
  final bool isRecommended;

  @override
  Widget build(BuildContext context) {
    final live = this.live;
    final trend = this.trend;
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
                    if (live == null && trend != null) ...[
                      Text('いつもこの時間は ${trend.level.emoji} ${trend.level.label}',
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                      Text(trend.level.minutesLabel,
                          style: const TextStyle(fontSize: 40, fontWeight: FontWeight.bold, color: Colors.black54)),
                      Text('今の報告なし・過去${trend.reports}件の報告から',
                          style: const TextStyle(fontSize: 12, color: Colors.black54)),
                    ] else if (live == null) ...[
                      const Text('混み具合', style: TextStyle(fontSize: 14)),
                      const Text('--', style: TextStyle(fontSize: 56, fontWeight: FontWeight.bold)),
                      const Text('最近の報告なし', style: TextStyle(fontSize: 12, color: Colors.black54)),
                    ] else ...[
                      Text('${live.level.emoji} ${live.level.label}',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      Text(live.level.minutesLabel,
                          style: const TextStyle(fontSize: 40, fontWeight: FontWeight.bold)),
                      Text(live.describe(now), style: const TextStyle(fontSize: 12, color: Colors.black54)),
                    ],
                    Container(
                      height: 1,
                      color: Colors.black,
                      width: double.infinity,
                      margin: const EdgeInsets.only(top: 4, right: 16),
                    ),
                  ],
                ),
              ),
              NetworkPhoto(url: gakusyoku.photoUrl, width: 150, height: 100),
            ],
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => _showReportSheet(context, gakusyoku, campus),
            icon: const Icon(Icons.campaign_outlined, size: 18),
            label: const Text('今の混み具合を報告'),
          ),
        ],
      ),
    );
  }
}

/// スタンプを選んで報告するボトムシート。
Future<void> _showReportSheet(BuildContext context, Gakusyoku gakusyoku, Campus campus) async {
  final messenger = ScaffoldMessenger.of(context);
  final remaining = CongestionService.instance.cooldownRemaining(gakusyoku.id);
  if (remaining != null) {
    messenger.showSnackBar(SnackBar(
      content: Text('同じ学食への報告は10分に1回までです（あと${remaining.inMinutes + 1}分）'),
    ));
    return;
  }

  final level = await showModalBottomSheet<CongestionLevel>(
    context: context,
    backgroundColor: Colors.white,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(gakusyoku.name, style: const TextStyle(fontSize: 14, color: Colors.black54)),
            const SizedBox(height: 4),
            const Text('今どれくらい混んでる？', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            Row(
              children: [
                for (final l in CongestionLevel.values.reversed)
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => Navigator.pop(context, l),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Column(
                          children: [
                            Text(l.emoji, style: const TextStyle(fontSize: 32)),
                            const SizedBox(height: 4),
                            Text(l.label,
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                            Text(l.minutesLabel,
                                style: const TextStyle(fontSize: 11, color: Colors.black54)),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  if (level == null) return;

  // 食堂にいない人のいたずら報告を防ぐため、キャンパスの近くにいるか確認する
  messenger.showSnackBar(const SnackBar(content: Text('現在地を確認しています…'), duration: Duration(seconds: 10)));
  final location = await checkNearCampus(campus);
  messenger.hideCurrentSnackBar();
  switch (location) {
    case NearCampus() || CampusLocationUnknown():
      break;
    case FarFromCampus(:final distanceMeters):
      final km = (distanceMeters / 1000).toStringAsFixed(1);
      messenger.showSnackBar(SnackBar(
        content: Text('キャンパスの近く（1km以内）にいるときだけ報告できます（今は約${km}km離れています）'),
      ));
      return;
    case LocationUnavailable(:final message, :final canOpenSettings):
      messenger.showSnackBar(SnackBar(
        content: Text(message),
        action: canOpenSettings
            ? const SnackBarAction(label: '設定', onPressed: Geolocator.openAppSettings)
            : null,
      ));
      return;
  }

  try {
    await CongestionService.instance.report(gakusyoku.id, level);
    messenger.showSnackBar(SnackBar(content: Text('${level.emoji} 報告ありがとう！すぐに反映されます')));
  } on ReportCooldownException catch (e) {
    messenger.showSnackBar(SnackBar(
      content: Text('同じ学食への報告は10分に1回までです（あと${e.remaining.inMinutes + 1}分）'),
    ));
  } catch (e) {
    debugPrint('混み具合の報告に失敗しました: $e');
    messenger.showSnackBar(const SnackBar(content: Text('報告できませんでした。通信環境を確認してください。')));
  }
}
