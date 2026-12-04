import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/router/app_router.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/app_animations.dart';
import '../../../core/widgets/error_banner.dart';
import '../../auth/models/user_model.dart';
import '../../auth/providers/auth_provider.dart';
import '../../bookings/providers/booking_provider.dart';
import '../../chat/providers/chat_provider.dart';
import '../../notifications/providers/notification_provider.dart';
import '../providers/owner_pg_provider.dart';

class OwnerProfileScreen extends StatelessWidget {
  const OwnerProfileScreen({super.key});

  Future<void> _handleRefresh(BuildContext context) async {
    final AuthProvider authProvider = context.read<AuthProvider>();
    final bool ok = await authProvider.refreshProfile();
    if (!context.mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Owner profile synced with server')),
      );
    }
  }

  Future<void> _openEditProfile(BuildContext context, UserModel owner) async {
    final bool? updated = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _EditOwnerProfileSheet(owner: owner),
    );

    if (updated == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Owner profile updated successfully')),
      );
    }
  }

  Future<void> _handleLogout(BuildContext context) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Logout'),
          content: const Text(
            'Are you sure you want to log out of your owner account?',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.errorColor,
                minimumSize: const Size(88, 40),
              ),
              child: const Text('Logout'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;

    final AuthProvider authProvider = context.read<AuthProvider>();
    final OwnerPgProvider ownerProvider = context.read<OwnerPgProvider>();
    final NotificationProvider notificationProvider =
        context.read<NotificationProvider>();
    final ScaffoldMessengerState? messenger =
        ScaffoldMessenger.maybeOf(context);

    await notificationProvider.removeDeviceOnLogout();
    ownerProvider.reset();
    notificationProvider.reset();
    try {
      if (context.mounted) {
        context.read<BookingProvider>().reset();
        context.read<ChatProvider>().reset();
      }
    } catch (_) {}
    await authProvider.logout();

    if (messenger != null && messenger.mounted) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Logged out successfully')),
      );
    }
    if (context.mounted) {
      AppRouter.navigateIfNeeded(context, AppRoutes.login);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AuthProvider authProvider = context.watch<AuthProvider>();
    final UserModel? owner = authProvider.user;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Owner Profile'),
        actions: <Widget>[
          if (owner != null)
            IconButton(
              tooltip: 'Edit Profile',
              onPressed: () => _openEditProfile(context, owner),
              icon: const Icon(Icons.edit_outlined),
            ),
          IconButton(
            tooltip: 'Sync Profile',
            onPressed: authProvider.isRefreshingProfile
                ? null
                : () => _handleRefresh(context),
            icon: authProvider.isRefreshingProfile
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2.2),
                  )
                : const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double horizontalPad =
                Responsive.horizontalPadding(constraints.maxWidth);
            final bool isCompact = Responsive.isCompact(constraints.maxWidth);

            return SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPad,
                vertical: 16,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 540),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      if (authProvider.errorMessage != null) ...<Widget>[
                        ErrorBanner(message: authProvider.errorMessage!),
                        const SizedBox(height: 16),
                      ],
                      FadeSlideEntrance(
                        child: Card(
                          child: Padding(
                            padding: EdgeInsets.all(isCompact ? 16 : 24),
                            child: Column(
                              children: <Widget>[
                                CircleAvatar(
                                  radius: 36,
                                  backgroundColor:
                                      AppTheme.deepBlue.withValues(alpha: 0.12),
                                  child: owner?.profilePicture != null &&
                                          owner!.profilePicture!.isNotEmpty
                                      ? ClipOval(
                                          child: Image.network(
                                            owner.profilePicture!,
                                            width: 72,
                                            height: 72,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) =>
                                                const Icon(
                                              Icons.real_estate_agent_rounded,
                                              size: 36,
                                              color: AppTheme.deepBlue,
                                            ),
                                          ),
                                        )
                                      : const Icon(
                                          Icons.real_estate_agent_rounded,
                                          size: 36,
                                          color: AppTheme.deepBlue,
                                        ),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  owner?.name ?? '',
                                  style: Theme.of(context).textTheme.titleLarge,
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  owner?.email ?? '',
                                  style: Theme.of(context).textTheme.bodyMedium,
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 10),
                                Chip(
                                  label: Text(
                                    owner?.role.displayName ?? 'PG Owner',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.deepBlue,
                                    ),
                                  ),
                                  backgroundColor: AppTheme.softTeal,
                                  side: BorderSide.none,
                                ),
                                const Divider(height: 28),
                                if (owner != null) ...<Widget>[
                                  _RowItem(
                                    icon: Icons.phone_outlined,
                                    label: 'Phone',
                                    value: owner.phone.isNotEmpty
                                        ? owner.phone
                                        : 'Not added yet',
                                  ),
                                  if (owner.address != null &&
                                      owner.address!.isNotEmpty)
                                    _RowItem(
                                      icon: Icons.location_on_outlined,
                                      label: 'Address',
                                      value: owner.address!,
                                    ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (owner != null) ...<Widget>[
                        const SizedBox(height: 16),
                        Card(
                          child: Column(
                            children: <Widget>[
                              ListTile(
                                leading: const Icon(
                                  Icons.inbox_outlined,
                                  color: AppTheme.deepBlue,
                                ),
                                title: const Text('Booking Requests'),
                                subtitle: const Text(
                                  'View and manage seeker enquiries',
                                ),
                                trailing: const Icon(
                                  Icons.arrow_forward_ios_rounded,
                                  size: 16,
                                ),
                                onTap: () =>
                                    context.push(AppRoutes.ownerBookings),
                              ),
                              const Divider(height: 1),
                              ListTile(
                                leading: const Icon(
                                  Icons.chat_bubble_outline_rounded,
                                  color: AppTheme.deepBlue,
                                ),
                                title: const Text('Messages'),
                                subtitle: const Text(
                                  'Chat with PG seekers in real time',
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Builder(
                                      builder: (BuildContext ctx) {
                                        int unread = 0;
                                        try {
                                          unread = ctx
                                              .watch<ChatProvider>()
                                              .totalUnreadCount;
                                        } catch (_) {}
                                        if (unread <= 0) {
                                          return const SizedBox.shrink();
                                        }
                                        return Container(
                                          margin:
                                              const EdgeInsets.only(right: 8),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppTheme.teal,
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          child: Text(
                                            '$unread',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                    const Icon(
                                      Icons.arrow_forward_ios_rounded,
                                      size: 16,
                                    ),
                                  ],
                                ),
                                onTap: () =>
                                    context.push(AppRoutes.conversations),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          onPressed: () => _openEditProfile(context, owner),
                          icon: const Icon(Icons.edit_outlined),
                          label: const Text('Edit Profile'),
                        ),
                      ],
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () => _handleLogout(context),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.errorColor,
                          side: const BorderSide(color: AppTheme.errorColor),
                        ),
                        icon: const Icon(Icons.logout_rounded),
                        label: const Text('Logout'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _EditOwnerProfileSheet extends StatefulWidget {
  const _EditOwnerProfileSheet({required this.owner});

  final UserModel owner;

  @override
  State<_EditOwnerProfileSheet> createState() => _EditOwnerProfileSheetState();
}

class _EditOwnerProfileSheetState extends State<_EditOwnerProfileSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _addressController;
  String? _localError;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.owner.name);
    _phoneController = TextEditingController(text: widget.owner.phone);
    _addressController =
        TextEditingController(text: widget.owner.address ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() => _localError = null);

    final AuthProvider authProvider = context.read<AuthProvider>();
    final bool ok = await authProvider.updateProfile(<String, dynamic>{
      'name': _nameController.text.trim(),
      'phone': _phoneController.text.trim(),
      'address': _addressController.text.trim(),
    });
    if (!mounted) return;

    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _localError =
            authProvider.errorMessage ?? 'Failed to update owner profile.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AuthProvider authProvider = context.watch<AuthProvider>();
    final EdgeInsets insets = MediaQuery.of(context).viewInsets;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + insets.bottom),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.borderColor,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Edit Owner Profile',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                'Email (${widget.owner.email}) cannot be changed.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              if (_localError != null) ...<Widget>[
                const SizedBox(height: 12),
                ErrorBanner(message: _localError!),
              ],
              const SizedBox(height: 14),
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(labelText: 'Full Name'),
                validator: (String? value) {
                  if (value == null || value.trim().length < 2) {
                    return 'Name must be at least 2 characters';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone Number'),
                validator: (String? value) {
                  final String v = value?.trim() ?? '';
                  if (!RegExp(r'^[6-9]\d{9}$').hasMatch(v)) {
                    return 'Enter a valid 10-digit Indian phone number';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _addressController,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Address'),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: authProvider.isUpdatingProfile ? null : _save,
                child: authProvider.isUpdatingProfile
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Save Changes'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RowItem extends StatelessWidget {
  const _RowItem({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          if (box.maxWidth < 280) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Icon(icon, size: 17, color: AppTheme.textSecondary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        label,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 25, top: 2),
                  child: Text(
                    value,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppTheme.textPrimary,
                        ),
                  ),
                ),
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(icon, size: 18, color: AppTheme.textSecondary),
              const SizedBox(width: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 78, maxWidth: 100),
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  value,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppTheme.textPrimary,
                      ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

