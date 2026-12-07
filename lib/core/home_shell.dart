import 'package:flutter/material.dart';

import '../features/chat/chat_list_page.dart';
import '../features/chat/chat_service.dart';
import '../features/home/home_page.dart';
import '../features/offer_ride/activity_page.dart';
import '../features/offer_ride/my_rides_page.dart';
import '../features/offer_ride/offer_ride_page.dart';
import '../features/profile/profil_page.dart';
import '../features/search_ride/search_ride_page.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final ChatService _chatService = ChatService();

  int _selectedIndex = 0;

  final List<String> _titles = [
    'Beranda',
    'Cari Tumpangan',
    'Tawarkan Tumpangan',
    'Perjalanan Saya',
    'Profil',
  ];

  late final List<Widget> _pages = [
    HomePage(onSearchTap: _openSearch, onOfferTap: _openOffer),
    const SearchRidePage(),
    const OfferRidePage(),
    MyRidesPage(),
    const ProfilPage(),
  ];

  void _openSearch(String origin, String destination) {
    setState(() {
      _pages[1] = SearchRidePage(
        initialOrigin: origin,
        initialDestination: destination,
      );
      _selectedIndex = 1;
    });
  }

  void _openOffer() {
    setState(() {
      _selectedIndex = 2;
    });
  }

  void _selectTab(int index) {
    if (index < 0 || index >= _pages.length) return;
    setState(() {
      _selectedIndex = index;
    });
  }

  Future<void> _openActivityPage() async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const ActivityPage()));
  }

  Future<void> _openChatListPage() async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const ChatListPage()));
  }

  Widget _buildChatAction() {
    return StreamBuilder<int>(
      stream: _chatService.watchTotalUnreadCount(),
      builder: (context, snapshot) {
        final unreadCount = snapshot.data ?? 0;

        return IconButton(
          tooltip: 'Pesan',
          onPressed: _openChatListPage,
          icon: Stack(
            clipBehavior: Clip.none,
            children: [
              const Icon(Icons.chat_bubble_outline),
              if (unreadCount > 0)
                Positioned(
                  right: -6,
                  top: -4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.red,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: Colors.white, width: 1.2),
                    ),
                    constraints: const BoxConstraints(minWidth: 18),
                    child: Text(
                      unreadCount > 99 ? '99+' : '$unreadCount',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _titles[_selectedIndex],
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: false,
        actions: [
          _buildChatAction(),
          IconButton(
            tooltip: 'Aktivitas booking',
            onPressed: _openActivityPage,
            icon: const Icon(Icons.notifications_outlined),
          ),
        ],
      ),
      body: IndexedStack(index: _selectedIndex, children: _pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _selectTab,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.search),
            selectedIcon: Icon(Icons.search_rounded),
            label: 'Cari',
          ),
          NavigationDestination(
            icon: Icon(Icons.add_circle_outline),
            selectedIcon: Icon(Icons.add_circle),
            label: 'Tawarkan',
          ),
          NavigationDestination(
            icon: Icon(Icons.route_outlined),
            selectedIcon: Icon(Icons.route),
            label: 'Perjalanan',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}
