import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class RestaurantDetailScreen extends StatefulWidget {
  final Map<String, dynamic> placeData;
  final int? stayTime;

  const RestaurantDetailScreen({super.key, required this.placeData, this.stayTime});

  @override
  State<RestaurantDetailScreen> createState() => _RestaurantDetailScreenState();
}

class _RestaurantDetailScreenState extends State<RestaurantDetailScreen> {
  bool isLiked = false;
  final String? uid = FirebaseAuth.instance.currentUser?.uid;

  @override
  void initState() {
    super.initState();
    _checkIfLiked();
  }

  // 既にいいねしているかチェック
  Future<void> _checkIfLiked() async {
    if (uid == null) return;
    final doc = await FirebaseFirestore.instance
        .collection('users').doc(uid)
        .collection('favorites').doc(widget.placeData['placeId'])
        .get();

    if (mounted) {
      setState(() {
        isLiked = doc.exists;
      });
    }
  }

  // いいねの切り替え処理
  Future<void> _toggleLike() async {
    if (uid == null) return;
    final docRef = FirebaseFirestore.instance
        .collection('users').doc(uid)
        .collection('favorites').doc(widget.placeData['placeId']);

    if (isLiked) {
      await docRef.delete(); // いいね解除
    } else {
      await docRef.set({
        'placeId': widget.placeData['placeId'],
        'name': widget.placeData['name'],
        'lat': widget.placeData['lat'],
        'lng': widget.placeData['lng'],
        'createdAt': FieldValue.serverTimestamp(), // いいねした順に並べるため
      });
    }

    setState(() {
      isLiked = !isLiked;
    });
  }

  Future<void> _launchHotpepper() async {
    final query = Uri.encodeComponent(widget.placeData['name']);
    final url = Uri.parse('https://www.hotpepper.jp/CSP/psh010/doSearch?KEYWORD=$query');
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    double ratingNum = double.tryParse(widget.placeData['rating'].toString()) ?? 0.0;
    List<Widget> stars = List.generate(5, (index) {
      return Icon(index < ratingNum.round() ? Icons.star : Icons.star_border, color: Colors.amber, size: 28);
    });

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(backgroundColor: Colors.white, elevation: 0, iconTheme: const IconThemeData(color: Colors.black)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(child: Text(widget.placeData['name'], style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold))),
                IconButton(
                  icon: Icon(isLiked ? Icons.favorite : Icons.favorite_border, color: isLiked ? Colors.red : Colors.black, size: 32),
                  onPressed: _toggleLike, // ★いいねボタンの処理
                ),
              ],
            ),
            const SizedBox(height: 24),
            Row(children: [const Text('評価：', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)), ...stars]),
            const SizedBox(height: 8),
            // Align(
            //   alignment: Alignment.centerRight,
            //   child: GestureDetector(
            //     onTap: _launchHotpepper,
            //     child: const Text('>>Hotpepperグルメへ', style: TextStyle(color: Colors.blue, fontWeight: FontWeight.bold)),
            //   ),
            // ),
            // const SizedBox(height: 32),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                const Text('平均滞在時間：', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                Text(widget.stayTime == null || widget.stayTime == 0 ? 'データなし' : '${widget.stayTime}', style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
                if (widget.stayTime != null && widget.stayTime! > 0) const Text(' 分', style: TextStyle(fontSize: 16)),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                const Text('混み具合：', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  decoration: BoxDecoration(color: Colors.yellow, borderRadius: BorderRadius.circular(20)),
                  child: const Text('そこそこ混み', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
            const SizedBox(height: 40),
            const Text('Google Map :', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Container(
              height: 200,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey.shade300)),
              clipBehavior: Clip.antiAlias,
              child: GoogleMap(
                initialCameraPosition: CameraPosition(target: LatLng(widget.placeData['lat'], widget.placeData['lng']), zoom: 16.0),
                markers: {Marker(markerId: MarkerId(widget.placeData['placeId']), position: LatLng(widget.placeData['lat'], widget.placeData['lng']))},
                zoomControlsEnabled: false, mapToolbarEnabled: false,
              ),
            ),
            const SizedBox(height: 40),
            SizedBox(
              width: double.infinity, height: 56,
              child: OutlinedButton(
                onPressed: () {},
                style: OutlinedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)), side: const BorderSide(color: Colors.black)),
                child: const Text('レビューを投稿する', style: TextStyle(color: Colors.black, fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}