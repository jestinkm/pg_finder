import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../auth/models/user_model.dart';
import '../../auth/providers/auth_provider.dart';
import '../../../core/widgets/app_animations.dart';
import '../providers/favourite_provider.dart';
import '../providers/pg_provider.dart';
import 'all_pgs_screen.dart';
import 'favourites_screen.dart';
import 'user_home_screen.dart';
import 'user_profile_screen.dart';

/// Main shell for authenticated PG seekers with 4-tab bottom navigation:
/// Home, All PG, Favourites, and Profile.
class UserShellScreen extends StatefulWidget {
  const UserShellScreen({super.key});

  @override
  State<UserShellScreen> createState() => _UserShellScreenState();
}

class _UserShellScreenState extends State<UserShellScreen> {
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final UserModel? user = context.read<AuthProvider>().user;
      if (user != null) {
        context.read<PgProvider>().initForUser(
              userId: user.id,
              userGender: user.gender,
            );
        context.read<FavouriteProvider>().initForUser(user.id);
      }
    });
  }

  void _switchTab(int index) {
    setState(() {
      _selectedIndex = index;
    });
    if (index == 2) {
      context.read<FavouriteProvider>().loadFavourites();
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = <Widget>[
      UserHomeScreen(
        onNavigateToAllPgs: () => _switchTab(1),
        onNavigateToProfile: () => _switchTab(3),
      ),
      const AllPgsScreen(),
      FavouritesScreen(onBrowsePgs: () => _switchTab(1)),
      const UserProfileScreen(),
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
        destinations: <NavigationDestination>[
          NavigationDestination(
            icon: const AnimatedNavIcon(
              icon: Icons.home_outlined,
              selected: false,
            ),
            selectedIcon: const AnimatedNavIcon(
              icon: Icons.home_rounded,
              selected: true,
            ),
            label: 'Home',
          ),
          NavigationDestination(
            icon: const AnimatedNavIcon(
              icon: Icons.apartment_outlined,
              selected: false,
            ),
            selectedIcon: const AnimatedNavIcon(
              icon: Icons.apartment_rounded,
              selected: true,
            ),
            label: 'All PG',
          ),
          NavigationDestination(
            icon: const AnimatedNavIcon(
              icon: Icons.favorite_border_rounded,
              selected: false,
            ),
            selectedIcon: const AnimatedNavIcon(
              icon: Icons.favorite_rounded,
              selected: true,
            ),
            label: 'Favourites',
          ),
          NavigationDestination(
            icon: const AnimatedNavIcon(
              icon: Icons.person_outline_rounded,
              selected: false,
            ),
            selectedIcon: const AnimatedNavIcon(
              icon: Icons.person_rounded,
              selected: true,
            ),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

