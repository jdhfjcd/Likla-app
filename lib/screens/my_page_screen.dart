import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'edit_profile_screen.dart';
import 'map_screen.dart'; // マップへのリンク

class MyPageScreen extends StatefulWidget {
  const MyPageScreen({super.key});

  @override
  State<MyPageScreen> createState() => _MyPageScreenState();
}

class _MyPageScreenState extends State<MyPageScreen> {
  final String? uid = FirebaseAuth.instance.currentUser?.uid;
  Map<String, dynamic>? userData;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    if (uid != null) {
      final doc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
      setState(() {
        userData = doc.data();
        isLoading = false;
      });
    }
  }

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: const Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: 'L',
                style: TextStyle(
                  fontFamily: 'Sarina',
                  fontSize: 32,
                  color: Color(0xFFFF4D4F), // ★最初のLだけ赤色にする
                  fontWeight: FontWeight.bold,
                ),
              ),
              TextSpan(
                text: 'ikla',
                style: TextStyle(
                  fontFamily: 'Sarina',
                  fontSize: 32,
                  color: Colors.black, // 残りの文字は黒
                ),
              ),
            ],
          ),
        ),
        bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1.0),
            child: Container(color: Colors.black, height: 1.0, margin: const EdgeInsets.symmetric(horizontal: 16))
        ),
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const CircleAvatar(radius: 40, backgroundColor: Colors.black, child: Icon(Icons.person, size: 50, color: Colors.white)),
                const SizedBox(width: 24),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(userData?['username'] ?? 'ゲスト', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text('${userData?['universityId'] ?? '未設定'} ${userData?['campus'] ?? ''}キャンパス', style: const TextStyle(color: Colors.grey, fontSize: 14)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: GestureDetector(
                onTap: () async {
                  final didUpdate = await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => EditProfileScreen(
                      currentName: userData?['username'] ?? '',
                      currentUniv: userData?['universityId'] ?? '',
                      currentCampus: userData?['campus'] ?? '',
                    )),
                  );
                  if (didUpdate == true) _loadUserData();
                },
                child: const Text('>>ユーザー情報の修正', style: TextStyle(color: Colors.blue, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 32),

            const Text('いいね済みのレストラン', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),

            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance.collection('users').doc(uid).collection('favorites').orderBy('createdAt', descending: true).snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
                final docs = snapshot.data?.docs ?? [];

                if (docs.isEmpty) return const Text('いいねしたレストランはまだありません。', style: TextStyle(color: Colors.grey));

                return ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: docs.length,
                  separatorBuilder: (_, __) => const Divider(),
                  itemBuilder: (context, index) {
                    final favData = docs[index].data() as Map<String, dynamic>;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.favorite, color: Colors.red),
                      title: Text(favData['name'], style: const TextStyle(fontWeight: FontWeight.bold)),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        // TODO: ここから再度詳細画面に飛ぶ処理
                      },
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
      ),

      // ★アニメーションなしで遷移するメニューバー
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: 2, // マイページ画面
        onTap: (index) {
          if (index == 0) {
            // マップへ（アニメーションなし）
            Navigator.push(
              context,
              PageRouteBuilder(
                pageBuilder: (_, __, ___) => const MapScreen(),
                transitionDuration: Duration.zero,
                reverseTransitionDuration: Duration.zero,
              ),
            );
          } else if (index == 1) {
            // ホームに戻る
            Navigator.of(context).popUntil((route) => route.isFirst);
          }
        },
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.location_on, size: 32, color: Colors.black), label: ''),
          BottomNavigationBarItem(icon: Icon(Icons.home, size: 32, color: Colors.black), label: ''),
          BottomNavigationBarItem(icon: Icon(Icons.person, size: 40, color: Color(0xFFFF4D4F)), label: ''),
        ],
        showSelectedLabels: false,
        showUnselectedLabels: false,
      ),
    );
  }
}