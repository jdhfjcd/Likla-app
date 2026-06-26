import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/congestion_service.dart';
import 'university_list_screen.dart';
import 'admin_import_screen.dart'; // ←CSVインポート画面へのリンク用
import 'map_screen.dart'; // ← これを追加
import 'my_page_screen.dart';

class TopScreen extends StatefulWidget {
  // 右の画面から特定の大学を指定して開く場合のパラメータ
  final String? targetUnivId;
  final String? targetUnivName;
  final String? targetCampas;

  const TopScreen({super.key, this.targetUnivId, this.targetUnivName, this.targetCampas});

  @override
  State<TopScreen> createState() => _TopScreenState();
}

class _TopScreenState extends State<TopScreen> {
  String? displayUnivName;
  String? displayCampas;
  String? activeUnivId;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadCampusData();
  }

  Future<void> _loadCampusData() async {
    if (widget.targetUnivId != null) {
      // 右の画面から遷移してきた場合
      setState(() {
        activeUnivId = widget.targetUnivId;
        displayUnivName = widget.targetUnivName;
        displayCampas = widget.targetCampas;
        isLoading = false;
      });
    } else {
      // 初期表示（ログインユーザーの情報を取得）
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null) {
        final userDoc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
        if (userDoc.exists) {
          final uName = userDoc.data()?['universityId']; // 例: 法政大学
          final cName = userDoc.data()?['campus'];       // 例: 多摩キャンパス

          // Universityテーブルから、名前に一致する univId を取得する
          final univQuery = await FirebaseFirestore.instance.collection('University')
              .where('univname', isEqualTo: uName)
              .where('campas', isEqualTo: cName)
              .limit(1).get();

          setState(() {
            displayUnivName = uName;
            displayCampas = cName;
            if (univQuery.docs.isNotEmpty) {
              activeUnivId = univQuery.docs.first.data()['univId'].toString();
            }
            isLoading = false;
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) return const Scaffold(backgroundColor: Colors.white, body: Center(child: CircularProgressIndicator()));

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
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
        centerTitle: false,
        iconTheme: const IconThemeData(color: Colors.black),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Container(color: Colors.black, height: 1.0, margin: const EdgeInsets.symmetric(horizontal: 16)),
        ),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(displayUnivName ?? '未設定', style: const TextStyle(fontSize: 36, fontWeight: FontWeight.bold, height: 1.2)),
              Text(displayCampas ?? 'キャンパス未設定', style: const TextStyle(fontSize: 16, color: Colors.black87)),
              const SizedBox(height: 32),

              if (activeUnivId == null)
                const Text('大学情報がDBに登録されていません。')
              else
                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('Gakusyoku')
                      .where('univId', isEqualTo: activeUnivId)
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final docs = snapshot.data?.docs ?? [];
                    if (docs.isEmpty) return const Text('このキャンパスの学食情報がありません。');

                    return ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: docs.length,
                      itemBuilder: (context, index) {
                        final data = docs[index].data() as Map<String, dynamic>;
                        return _buildGakusyokuCard(data, isRecommended: index == 0);
                      },
                    );
                  },
                ),

              const SizedBox(height: 24),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () {
                    // ★エラーが起きていた箇所を正しいアニメーションコードに修正
                    Navigator.push(
                      context,
                      PageRouteBuilder(
                        pageBuilder: (context, animation, secondaryAnimation) => const UniversityListScreen(),
                        transitionDuration: const Duration(milliseconds: 150),
                        transitionsBuilder: (context, animation, secondaryAnimation, child) {
                          const begin = Offset(1.0, 0.0);
                          const end = Offset.zero;
                          final tween = Tween(begin: begin, end: end).chain(CurveTween(curve: Curves.easeOutQuart));
                          return SlideTransition(position: animation.drive(tween), child: child);
                        },
                      ),
                    );
                  },
                  child: const Text('他の大学を見る ＞', style: TextStyle(color: Colors.blue, fontSize: 16)),
                ),
              ),

              // ★CSV入力用の裏画面へのリンク（他の大学を見るの下）
              // const SizedBox(height: 16),
              // Align(
              //   alignment: Alignment.centerRight,
              //   child: TextButton.icon(
              //     onPressed: () {
              //       Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminImportScreen()));
              //     },
              //     icon: const Icon(Icons.upload_file, color: Colors.grey, size: 16),
              //     label: const Text('CSVインポート (開発用)', style: TextStyle(color: Colors.grey, fontSize: 12)),
              //   ),
              // ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: 1, // ホーム画面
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
          } else if (index == 2) {
            // マイページへ（アニメーションなし）
            Navigator.push(
              context,
              PageRouteBuilder(
                pageBuilder: (_, __, ___) => const MyPageScreen(),
                transitionDuration: Duration.zero,
                reverseTransitionDuration: Duration.zero,
              ),
            );
          }
        },
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.location_on, size: 32, color: Colors.black), label: ''),
          BottomNavigationBarItem(icon: Icon(Icons.home, size: 40, color: Color(0xFFFF4D4F)), label: ''),
          BottomNavigationBarItem(icon: Icon(Icons.person, size: 32, color: Colors.black), label: ''),
        ],
        showSelectedLabels: false,
        showUnselectedLabels: false,
      ),
    );
  }

  Widget _buildGakusyokuCard(Map<String, dynamic> data, {required bool isRecommended}) {
    final gakusyokuId = data['gakusyokuId'].toString();
    final photoUrl = data['photo_reference_gakusyoku'];

    return Padding(
      padding: const EdgeInsets.only(bottom: 32.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(data['gakusyokuName'] ?? '食堂名なし', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isRecommended)
                      const Text('💡オススメ！', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 16)),
                    const Text('待ち時間', style: TextStyle(fontSize: 14)),
                    FutureBuilder<int?>(
                      future: CongestionService().getEstimatedWaitTime(gakusyokuId),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const Text('...', style: TextStyle(fontSize: 32));
                        }
                        final waitTime = snapshot.data;
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(waitTime?.toString() ?? '--', style: const TextStyle(fontSize: 56, fontWeight: FontWeight.bold)),
                            const Text(' 分', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                          ],
                        );
                      },
                    ),
                    Container(height: 1, color: Colors.black, width: double.infinity, margin: const EdgeInsets.only(right: 16)),
                  ],
                ),
              ),
              Container(
                width: 150,
                height: 100,
                decoration: BoxDecoration(
                  color: Colors.grey[200], // 画像がない場合の背景色
                  borderRadius: BorderRadius.circular(16),
                  image: (photoUrl != null && photoUrl.toString().startsWith('http'))
                      ? DecorationImage(image: NetworkImage(photoUrl), fit: BoxFit.cover)
                      : null,
                ),
                child: (photoUrl == null || !photoUrl.toString().startsWith('http'))
                    ? const Icon(Icons.restaurant, color: Colors.grey, size: 40) : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}