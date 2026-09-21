import 'package:flutter/material.dart';

/// URL の画像を表示する。URL が無い・読み込みに失敗した場合はアイコンのプレースホルダーを出す。
class NetworkPhoto extends StatelessWidget {
  const NetworkPhoto({
    super.key,
    required this.url,
    required this.width,
    required this.height,
    this.circle = false,
    this.radius = 16,
    this.placeholderIcon = Icons.restaurant,
  });

  final String? url;
  final double width;
  final double height;
  final bool circle;
  final double radius;
  final IconData placeholderIcon;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: width,
      height: height,
      color: Colors.grey[200],
      child: Icon(placeholderIcon, color: Colors.grey, size: 40),
    );
    final Widget child = url == null
        ? placeholder
        : Image.network(
            url!,
            width: width,
            height: height,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => placeholder,
          );
    return circle
        ? ClipOval(child: child)
        : ClipRRect(borderRadius: BorderRadius.circular(radius), child: child);
  }
}
