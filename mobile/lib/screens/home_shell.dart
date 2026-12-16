import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../state/chat_provider.dart';
import 'browse_screen.dart';
import 'chat_screen.dart';
import 'dashboard_screen.dart';
import 'search_screen.dart';
import 'settings_screen.dart';

/// Khung điều hướng chính với 5 tab: Tổng quan, Hỏi đáp, Tra cứu, Tìm kiếm, Cài đặt.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _selectedIndex = 0;
  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    _screens = [
      DashboardScreen(
        onAskQuestion: _handleAskFromDashboard,
        onOpenBrowse: () => _selectTab(2),
        onOpenSettings: () => _selectTab(4),
      ),
      const ChatScreen(),
      const BrowseScreen(),
      const SearchScreen(),
      const SettingsScreen(),
    ];
  }

  void _selectTab(int index) {
    if (!mounted) return;
    setState(() => _selectedIndex = index);
  }

  Future<void> _handleAskFromDashboard(String question) async {
    _selectTab(1);
    final trimmed = question.trim();
    if (trimmed.isEmpty) return;

    final chat = context.read<ChatProvider>();
    if (chat.isSending) return;
    await chat.selectDomain(null);
    await chat.sendQuestion(trimmed);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: _screens,
      ),
      // Thanh điều hướng nổi, bo tròn, màu mực (giao diện Lam ngọc).
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(12, 4, 12, 10),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(34),
          child: NavigationBar(
            selectedIndex: _selectedIndex,
            onDestinationSelected: _selectTab,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.dashboard_outlined),
                selectedIcon: Icon(Icons.dashboard_rounded),
                label: 'Tổng quan',
          ),
          NavigationDestination(
            icon: Icon(Icons.forum_outlined),
            selectedIcon: Icon(Icons.forum_rounded),
            label: 'Hỏi đáp',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book_rounded),
            label: 'Tra cứu',
          ),
          NavigationDestination(
            icon: Icon(Icons.search_outlined),
            selectedIcon: Icon(Icons.search_rounded),
            label: 'Tìm kiếm',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings_rounded),
            label: 'Cài đặt',
          ),
        ],
          ),
        ),
      ),
    );
  }
}
