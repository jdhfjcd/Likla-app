import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'top_screen.dart';

class UniversityListScreen extends StatelessWidget {
  const UniversityListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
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
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1.0),
          child: Container(color: Colors.black, height: 1.0, margin: const EdgeInsets.symmetric(horizontal: 16)),
        ),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('University').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snapshot.data?.docs ?? [];

          // univname でグループ化
          final Map<String, List<Map<String, dynamic>>> groupedUnivs = {};
          for (var doc in docs) {
            final data = doc.data() as Map<String, dynamic>;
            final univName = data['univname']?.toString() ?? '不明';
            if (!groupedUnivs.containsKey(univName)) {
              groupedUnivs[univName] = [];
            }
            groupedUnivs[univName]!.add(data);
          }

          final univNames = groupedUnivs.keys.toList();

          return ListView.builder(
            padding: const EdgeInsets.all(24.0),
            itemCount: univNames.length,
            itemBuilder: (context, index) {
              final univName = univNames[index];
              final campuses = groupedUnivs[univName]!;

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
                        itemBuilder: (context, cIndex) {
                          final campusData = campuses[cIndex];
                          final univId = campusData['univId'].toString();
                          final campasName = campusData['campas'].toString();
                          final photoUrl = campusData['photo_reference_campas'];

                          return GestureDetector(
                            onTap: () {
                              // ★ ここを修正しました！
                              // 画面の重なり（無限スタック）を防ぎ、サクッとTopScreenへ切り替えます
                              Navigator.pushAndRemoveUntil(
                                context,
                                PageRouteBuilder(
                                  pageBuilder: (context, animation, secondaryAnimation) => TopScreen(
                                    targetUnivId: univId,
                                    targetUnivName: univName,
                                    targetCampas: campasName,
                                  ),
                                  transitionDuration: const Duration(milliseconds: 150),
                                  transitionsBuilder: (context, animation, secondaryAnimation, child) {
                                    // 右からシャープにスライドイン
                                    const begin = Offset(1.0, 0.0);
                                    const end = Offset.zero;
                                    final tween = Tween(begin: begin, end: end).chain(CurveTween(curve: Curves.easeOutQuart));
                                    return SlideTransition(position: animation.drive(tween), child: child);
                                  },
                                ),
                                    (route) => false, // これまでの画面スタックをすべて破棄
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsets.only(right: 24.0),
                              child: Column(
                                children: [
                                  Container(
                                    width: 100,
                                    height: 100,
                                    decoration: BoxDecoration(
                                      color: Colors.grey[200],
                                      shape: BoxShape.circle,
                                      image: (photoUrl != null && photoUrl.toString().startsWith('http'))
                                          ? DecorationImage(image: NetworkImage(photoUrl), fit: BoxFit.cover)
                                          : null,
                                    ),
                                    child: (photoUrl == null || !photoUrl.toString().startsWith('http'))
                                        ? const Icon(Icons.school, color: Colors.grey, size: 40) : null,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(campasName, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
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