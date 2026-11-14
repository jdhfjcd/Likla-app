import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/place.dart';
import '../services/auth_service.dart';
import '../services/lunch_reminder_service.dart';
import '../utils/helpers.dart';
import '../utils/routes.dart';
import '../widgets/likla_app_bar.dart';
import 'edit_profile_screen.dart';
import 'restaurant_detail_screen.dart';

class MyPageScreen extends StatefulWidget {
  const MyPageScreen({super.key});

  @override
  State<MyPageScreen> createState() => _MyPageScreenState();
}

class _MyPageScreenState extends State<MyPageScreen> {
  final String? _uid = FirebaseAuth.instance.currentUser?.uid;
  Stream<DocumentSnapshot<Map<String, dynamic>>>? _userStream;
  Stream<QuerySnapshot<Map<String, dynamic>>>? _favoritesStream;

  @override
  void initState() {
    super.initState();
    final uid = _uid;
    if (uid != null) {
      final userDoc = FirebaseFirestore.instance.collection('users').doc(uid);
      _userStream = userDoc.snapshots();
      _favoritesStream =
          userDoc.collection('favorites').orderBy('createdAt', descending: true).snapshots();
    }
  }

  Future<void> _logout() async {
    try {
      await AuthService().signOut();
      // ログアウトすると AuthGate がログイン画面に切り替える
    } catch (e) {
      debugPrint('ログアウトエラー: $e');
      if (mounted) showSnack(context, 'ログアウトに失敗しました。');
    }
  }

  String _displayName(Map<String, dynamic>? data) {
    for (final key in ['username', 'displayName']) {
      final value = data?[key]?.toString().trim() ?? '';
      if (value.isNotEmpty) return value;
    }
    return 'ゲスト';
  }

  @override
  Widget build(BuildContext context) {
    final userStream = _userStream;
    final favoritesStream = _favoritesStream;

    return Scaffold(
      appBar: const LiklaAppBar(),
      body: (userStream == null || favoritesStream == null)
          ? const Center(child: Text('ログイン情報を確認できませんでした。'))
          : StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: userStream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(child: Text('ユーザー情報を読み込めませんでした。'));
                }
                if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                final data = snapshot.data!.data();
                return _buildContent(data, favoritesStream);
              },
            ),
    );
  }

  Widget _buildContent(
    Map<String, dynamic>? data,
    Stream<QuerySnapshot<Map<String, dynamic>>> favoritesStream,
  ) {
    final univ = data?['universityId']?.toString() ?? '';
    final campus = campusLabel(data?['campus']?.toString());

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CircleAvatar(
                radius: 40,
                backgroundColor: Colors.black,
                child: Icon(Icons.person, size: 50, color: Colors.white),
              ),
              const SizedBox(width: 24),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_displayName(data),
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text(
                      univ.isEmpty ? '未設定' : '$univ $campus',
                      style: const TextStyle(color: Colors.grey, fontSize: 14),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => EditProfileScreen(
                    currentName: _displayName(data) == 'ゲスト' ? '' : _displayName(data),
                    currentUniv: univ,
                    currentCampus: data?['campus']?.toString() ?? '',
                  ),
                ),
              ),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('ユーザー情報の修正', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
          const SizedBox(height: 16),
          const _LunchReminderTile(),
          const SizedBox(height: 32),
          const Text('いいね済みのレストラン', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: favoritesStream,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Text('読み込めませんでした。', style: TextStyle(color: Colors.grey));
              }
              if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
              final docs = snapshot.data!.docs;
              if (docs.isEmpty) {
                return const Text('いいねしたレストランはまだありません。', style: TextStyle(color: Colors.grey));
              }

              return ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: docs.length,
                separatorBuilder: (_, _) => const Divider(),
                itemBuilder: (context, index) {
                  final place = Place.fromFavorite(docs[index].data());
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.favorite, color: Colors.red),
                    title: Text(place.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      slideRoute(RestaurantDetailScreen(place: place)),
                    ),
                  );
                },
              );
            },
          ),
          const SizedBox(height: 60),
          Center(
            child: TextButton(
              onPressed: _logout,
              child: const Text('ログアウト', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }
}

/// 「お昼の混み具合リマインダー」のオン／オフ。
class _LunchReminderTile extends StatefulWidget {
  const _LunchReminderTile();

  @override
  State<_LunchReminderTile> createState() => _LunchReminderTileState();
}

class _LunchReminderTileState extends State<_LunchReminderTile> {
  bool? _enabled;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    LunchReminderService.instance.isEnabled().then((v) {
      if (mounted) setState(() => _enabled = v);
    });
  }

  Future<void> _toggle(bool value) async {
    setState(() => _busy = true);
    try {
      if (value) {
        final ok = await LunchReminderService.instance.enable();
        if (!ok && mounted) showSnack(context, '通知が許可されていません。設定アプリから許可してください。');
        if (mounted) setState(() => _enabled = ok);
      } else {
        await LunchReminderService.instance.disable();
        if (mounted) setState(() => _enabled = false);
      }
    } catch (e) {
      debugPrint('リマインダーの設定に失敗しました: $e');
      if (mounted) showSnack(context, '設定を変更できませんでした。');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: const Text('お昼の混み具合リマインダー', style: TextStyle(fontWeight: FontWeight.bold)),
      subtitle: const Text('平日 12:45 に「今の学食、混んでた？」と通知します'),
      value: _enabled ?? false,
      onChanged: (_enabled == null || _busy) ? null : _toggle,
    );
  }
}
