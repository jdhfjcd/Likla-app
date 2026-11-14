import 'package:flutter/material.dart';

import 'map_screen.dart';
import 'my_page_screen.dart';
import 'top_screen.dart';

/// 下部ナビゲーション（マップ / ホーム / マイページ）を持つ土台の画面。
///
/// 各タブは初めて開いたときに作られ、その後は状態を保持する
/// （マップの現在地取得や Places API の呼び出しを、タブを切り替えるたびにやり直さない）。
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  static const _homeIndex = 1;

  int _index = _homeIndex;
  final Set<int> _visited = {_homeIndex};

  Widget _pageAt(int index) {
    if (!_visited.contains(index)) return const SizedBox.shrink();
    return switch (index) {
      0 => const MapScreen(),
      1 => const TopScreen(),
      _ => const MyPageScreen(),
    };
  }

  BottomNavigationBarItem _item(IconData outlined, IconData filled, String label) {
    return BottomNavigationBarItem(
      icon: Icon(outlined, color: Colors.black54),
      activeIcon: Icon(filled, color: const Color(0xFFFF4D4F)),
      label: label,
      tooltip: label,
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // ホーム以外のタブでは、戻るボタンでホームに戻る
      canPop: _index == _homeIndex,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) setState(() => _index = _homeIndex);
      },
      child: Scaffold(
        body: IndexedStack(
          index: _index,
          children: [for (var i = 0; i < 3; i++) _pageAt(i)],
        ),
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: _index,
          onTap: (i) => setState(() {
            _index = i;
            _visited.add(i);
          }),
          type: BottomNavigationBarType.fixed,
          selectedItemColor: const Color(0xFFFF4D4F),
          unselectedItemColor: Colors.black54,
          items: [
            _item(Icons.location_on_outlined, Icons.location_on, 'マップ'),
            _item(Icons.home_outlined, Icons.home, 'ホーム'),
            _item(Icons.person_outline, Icons.person, 'マイページ'),
          ],
        ),
      ),
    );
  }
}
