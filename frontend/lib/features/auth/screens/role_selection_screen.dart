import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../widgets/auth_header.dart';
import '../widgets/role_card.dart';

class RoleSelectionScreen extends StatelessWidget {
  const RoleSelectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const AuthHeader(
                    badgeText: 'Get Started',
                    title: 'Choose Your Role',
                    subtitle:
                        'Select how you would like to use PG Finder to personalize your experience.',
                  ),
                  const SizedBox(height: 32),
                  RoleCard(
                    title: 'Looking for a PG',
                    subtitle:
                        'Browse verified hostels & PGs, compare amenities, and connect with owners.',
                    icon: Icons.person_search_rounded,
                    accentColor: AppTheme.teal,
                    onTap: () => context.push(AppRoutes.registerUser),
                  ),
                  const SizedBox(height: 16),
                  RoleCard(
                    title: 'Listing a PG',
                    subtitle:
                        'Create your PG owner account to list properties, rooms, and facilities.',
                    icon: Icons.real_estate_agent_rounded,
                    accentColor: AppTheme.deepBlue,
                    onTap: () => context.push(AppRoutes.registerOwner),
                  ),
                  const SizedBox(height: 32),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text(
                        'Already have an account?',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      TextButton(
                        onPressed: () => context.push(AppRoutes.login),
                        child: const Text(
                          'Login',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

