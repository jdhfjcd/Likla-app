import 'package:flutter/material.dart';

/// 赤い「L」から始まる Likla のロゴ。
class LiklaLogo extends StatelessWidget {
  const LiklaLogo({super.key, this.fontSize = 32});

  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: 'L',
            style: TextStyle(
              fontFamily: 'Sarina',
              fontSize: fontSize,
              color: const Color(0xFFFF4D4F),
              fontWeight: FontWeight.bold,
            ),
          ),
          TextSpan(
            text: 'ikla',
            style: TextStyle(fontFamily: 'Sarina', fontSize: fontSize, color: Colors.black),
          ),
        ],
      ),
    );
  }
}

/// 全画面共通のヘッダー（ロゴ + 下線）。
class LiklaAppBar extends StatelessWidget implements PreferredSizeWidget {
  const LiklaAppBar({super.key, this.automaticallyImplyLeading = false});

  /// true のとき戻るボタンを表示する。
  final bool automaticallyImplyLeading;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 1);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: Colors.white,
      elevation: 0,
      automaticallyImplyLeading: automaticallyImplyLeading,
      iconTheme: const IconThemeData(color: Colors.black),
      title: const LiklaLogo(),
      centerTitle: false,
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1.0),
        child: Container(
          color: Colors.black,
          height: 1.0,
          margin: const EdgeInsets.symmetric(horizontal: 16),
        ),
      ),
    );
  }
}
