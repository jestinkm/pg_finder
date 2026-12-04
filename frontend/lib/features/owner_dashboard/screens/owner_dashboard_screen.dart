import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../auth/models/user_model.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/owner_pg_provider.dart';
import 'owner_favourites_screen.dart';
import 'owner_home_screen.dart';
import 'owner_manage_pgs_screen.dart';
import 'owner_profile_screen.dart';

/// Main shell for authenticated PG Owners with separate 4-tab bottom navigation:
/// Home, My PGs, Favourites, and Profile.
class OwnerDashboardScreen extends StatefulWidget {
  const OwnerDashboardScreen({super.key});

  @override
  State<OwnerDashboardScreen> createState() => _OwnerDashboardScreenState();
}

class _OwnerDashboardScreenState extends State<OwnerDashboardScreen> {
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final UserModel? owner = context.read<AuthProvider>().user;
      if (owner != null) {
        context.read<OwnerPgProvider>().initForOwner(owner.id);
      }
    });
  }

  void _switchTab(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = <Widget>[
      OwnerHomeScreen(
        onNavigateToMyPgs: () => _switchTab(1),
        onNavigateToFavourites: () => _switchTab(2),
        onNavigateToProfile: () => _switchTab(3),
      ),
      const OwnerManagePgsScreen(),
      const OwnerFavouritesScreen(),
      const OwnerProfileScreen(),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: pages,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _switchTab,
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard_rounded),
            label: 'Home',
            tooltip: '',
          ),
          NavigationDestination(
            icon: Icon(Icons.apartment_outlined),
            selectedIcon: Icon(Icons.apartment_rounded),
            label: 'My PGs',
            tooltip: '',
          ),
          NavigationDestination(
            icon: Icon(Icons.favorite_border_rounded),
            selectedIcon: Icon(Icons.favorite_rounded),
            label: 'Favourites',
            tooltip: '',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profile',
            tooltip: '',
          ),
        ],
      ),
    );
  }
}
