import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../auth/models/user_model.dart';
import '../../auth/providers/auth_provider.dart';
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
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.apartment_outlined),
            selectedIcon: Icon(Icons.apartment_rounded),
            label: 'All PG',
          ),
          NavigationDestination(
            icon: Icon(Icons.favorite_border_rounded),
            selectedIcon: Icon(Icons.favorite_rounded),
            label: 'Favourites',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

