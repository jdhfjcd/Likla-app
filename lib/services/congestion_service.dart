import 'package:cloud_firestore/cloud_firestore.dart';

class CongestionService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<int> getEstimatedWaitTime(String gakusyokuId) async {
    final now = DateTime.now();
    final currentWeekday = now.weekday;
    final currentMinutes = now.hour * 60 + now.minute;

    final threeWeeksAgo = now.subtract(const Duration(days: 21));
    final lastYearNow = DateTime(now.year - 1, now.month, now.day, now.hour, now.minute);
    final lastYearStart = lastYearNow.subtract(const Duration(days: 21));
    final lastYearEnd = lastYearNow.add(const Duration(days: 21));

    try {
      final recentSnapshot = await _firestore
          .collection('Congestion')
          .where('gakusyokuId', isEqualTo: gakusyokuId)
          .where('created_at', isGreaterThanOrEqualTo: threeWeeksAgo)
          .get();

      final lastYearSnapshot = await _firestore
          .collection('Congestion')
          .where('gakusyokuId', isEqualTo: gakusyokuId)
          .where('created_at', isGreaterThanOrEqualTo: lastYearStart)
          .where('created_at', isLessThanOrEqualTo: lastYearEnd)
          .get();

      final allDocs = [...recentSnapshot.docs, ...lastYearSnapshot.docs];
      if (allDocs.isEmpty) return 0;

      List<int> validWaitTimes = [];
      for (var doc in allDocs) {
        final data = doc.data();
        DateTime? recordDate;
        if (data['created_at'] is Timestamp) {
          recordDate = (data['created_at'] as Timestamp).toDate();
        } else if (data['created_at'] is String) {
          recordDate = DateTime.tryParse(data['created_at'].replaceAll('/', '-'));
        }

        final waitTime = int.tryParse(data['waitTime'].toString());
        if (recordDate == null || waitTime == null || recordDate.weekday != currentWeekday) continue;

        final recordMinutes = recordDate.hour * 60 + recordDate.minute;
        if ((recordMinutes - currentMinutes).abs() <= 15) {
          validWaitTimes.add(waitTime);
        }
      }

      return validWaitTimes.isEmpty ? 0 : (validWaitTimes.reduce((a, b) => a + b) / validWaitTimes.length).round();
    } catch (e) {
      return 0;
    }
  }
}