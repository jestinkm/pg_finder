import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/app_animations.dart';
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

    final Duration tabFadeDuration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 200);

    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: <Widget>[
          for (int i = 0; i < pages.length; i++)
            AnimatedOpacity(
              opacity: _selectedIndex == i ? 1.0 : 0.0,
              duration: tabFadeDuration,
              curve: Curves.easeOutCubic,
              child: pages[i],
            ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _switchTab,
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: AnimatedNavIcon(icon: Icons.dashboard_outlined, selected: false),
            selectedIcon: AnimatedNavIcon(icon: Icons.dashboard_rounded, selected: true),
            label: 'Home',
            tooltip: '',
          ),
          NavigationDestination(
            icon: AnimatedNavIcon(icon: Icons.apartment_outlined, selected: false),
            selectedIcon: AnimatedNavIcon(icon: Icons.apartment_rounded, selected: true),
            label: 'My PGs',
            tooltip: '',
          ),
          NavigationDestination(
            icon: AnimatedNavIcon(icon: Icons.favorite_border_rounded, selected: false),
            selectedIcon: AnimatedNavIcon(icon: Icons.favorite_rounded, selected: true),
            label: 'Favourites',
            tooltip: '',
          ),
          NavigationDestination(
            icon: AnimatedNavIcon(icon: Icons.person_outline_rounded, selected: false),
            selectedIcon: AnimatedNavIcon(icon: Icons.person_rounded, selected: true),
            label: 'Profile',
            tooltip: '',
          ),
        ],
      ),
    );
  }
}
