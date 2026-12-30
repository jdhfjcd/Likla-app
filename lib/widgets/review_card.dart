import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/places_service.dart';

/// Google マップのクチコミ1件を表示するカード。
///
/// 長い本文は [_collapsedLines] 行で折りたたみ、「続きを読む」で全文を表示する。
/// Google の規約に合わせ、投稿者名は必ず表示し、タップで投稿者のページを開けるようにしている。
class ReviewCard extends StatefulWidget {
  const ReviewCard({super.key, required this.review});

  final PlaceReview review;

  @override
  State<ReviewCard> createState() => _ReviewCardState();
}

class _ReviewCardState extends State<ReviewCard> {
  static const _collapsedLines = 4;
  static const _textStyle = TextStyle(fontSize: 14, height: 1.6);

  bool _expanded = false;

  PlaceReview get _review => widget.review;

  Future<void> _openAuthorPage() async {
    final url = Uri.tryParse(_review.authorUrl ?? '');
    if (url == null) return;
    try {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('投稿者のページを開けませんでした: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(),
          const SizedBox(height: 12),
          _buildBody(),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    final photoUrl = _review.profilePhotoUrl;
    final rating = _review.rating;
    return InkWell(
      onTap: _review.authorUrl == null ? null : _openAuthorPage,
      borderRadius: BorderRadius.circular(8),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: Colors.grey[300],
            foregroundImage: photoUrl == null ? null : NetworkImage(photoUrl),
            child: Text(
              _review.authorName.characters.firstOrNull ?? '?',
              style: const TextStyle(color: Colors.black54, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _review.authorName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    if (rating != null)
                      for (var i = 0; i < 5; i++)
                        Icon(i < rating ? Icons.star : Icons.star_border,
                            color: Colors.amber, size: 16),
                    if (_review.relativeTime != null) ...[
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          _review.relativeTime!,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 本文。折りたたみ時に収まりきらない場合だけ「続きを読む」を出す。
  Widget _buildBody() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: _review.text, style: _textStyle),
          maxLines: _collapsedLines,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: constraints.maxWidth);
        final overflows = painter.didExceedMaxLines;
        painter.dispose();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _review.text,
              style: _textStyle,
              maxLines: _expanded ? null : _collapsedLines,
              overflow: _expanded ? null : TextOverflow.ellipsis,
            ),
            if (overflows)
              GestureDetector(
                onTap: () => setState(() => _expanded = !_expanded),
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    _expanded ? '閉じる' : '続きを読む',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.secondary,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
