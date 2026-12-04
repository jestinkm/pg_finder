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
import '../../pg_map/providers/pg_map_provider.dart';
import '../providers/favourite_provider.dart';
import '../providers/pg_provider.dart';

class UserProfileScreen extends StatelessWidget {
  const UserProfileScreen({super.key});

  Future<void> _handleRefresh(BuildContext context) async {
    final AuthProvider authProvider = context.read<AuthProvider>();
    final bool ok = await authProvider.refreshProfile();
    if (!context.mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile synced with server')),
      );
    }
  }

  Future<void> _openEditProfile(BuildContext context, UserModel user) async {
    final AuthProvider authProvider = context.read<AuthProvider>();
    final bool? updated = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _EditUserProfileSheet(user: user),
    );

    if (updated == true && context.mounted) {
      await context.read<PgProvider>().initForUser(
            userId: authProvider.user?.id ?? user.id,
            userGender: authProvider.user?.gender,
          );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated successfully')),
      );
    }
  }

  String _formatDate(DateTime date) {
    final String y = date.year.toString().padLeft(4, '0');
    final String m = date.month.toString().padLeft(2, '0');
    final String d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  String _formatOccupation(String value) {
    if (value == 'studying') return 'Studying';
    if (value == 'employee') return 'Employee';
    return value;
  }

  Future<void> _handleLogout(BuildContext context) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Logout'),
          content: const Text(
            'Are you sure you want to log out of PG Finder?',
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
    final PgProvider pgProvider = context.read<PgProvider>();
    final FavouriteProvider favProvider = context.read<FavouriteProvider>();
    final PgMapProvider mapProvider = context.read<PgMapProvider>();
    final NotificationProvider notificationProvider =
        context.read<NotificationProvider>();
    final ScaffoldMessengerState? messenger =
        ScaffoldMessenger.maybeOf(context);

    await notificationProvider.removeDeviceOnLogout();
    pgProvider.reset();
    favProvider.reset();
    mapProvider.reset();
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
    final NotificationProvider notificationProvider =
        context.watch<NotificationProvider>();
    final UserModel? user = authProvider.user;

    return SafeArea(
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
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            'Profile',
                            style: Theme.of(context)
                                .textTheme
                                .headlineMedium
                                ?.copyWith(fontSize: isCompact ? 22 : 24),
                          ),
                        ),
                        if (user != null)
                          IconButton(
                            tooltip: 'Edit Profile',
                            onPressed: () => _openEditProfile(context, user),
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
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                  ),
                                )
                              : const Icon(Icons.refresh_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (authProvider.errorMessage != null) ...<Widget>[
                      ErrorBanner(message: authProvider.errorMessage!),
                      const SizedBox(height: 16),
                    ],
                    FadeSlideEntrance(
                      child: Card(
                        child: Padding(
                          padding: EdgeInsets.all(isCompact ? 16 : 22),
                          child: Column(
                            children: <Widget>[
                              CircleAvatar(
                                radius: 36,
                                backgroundColor: AppTheme.softTeal,
                                child: user?.profilePicture != null &&
                                        user!.profilePicture!.isNotEmpty
                                    ? ClipOval(
                                        child: Image.network(
                                          user.profilePicture!,
                                          width: 72,
                                          height: 72,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) =>
                                              const Icon(
                                            Icons.person_rounded,
                                            size: 38,
                                            color: AppTheme.teal,
                                          ),
                                        ),
                                      )
                                    : const Icon(
                                        Icons.person_rounded,
                                        size: 38,
                                        color: AppTheme.teal,
                                      ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                user?.name ?? '',
                                style: Theme.of(context).textTheme.titleLarge,
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                user?.email ?? '',
                                style: Theme.of(context).textTheme.bodyMedium,
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 10),
                              Chip(
                                label: Text(
                                  user?.role.displayName ?? 'User',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.deepBlue,
                                  ),
                                ),
                                backgroundColor: AppTheme.softTeal,
                                side: BorderSide.none,
                              ),
                              const Divider(height: 28),
                              if (user != null) ...<Widget>[
                                _InfoRow(
                                  icon: Icons.phone_outlined,
                                  label: 'Phone',
                                  value: user.phone.isNotEmpty
                                      ? user.phone
                                      : 'Not added yet',
                                ),
                                if (user.address != null &&
                                    user.address!.isNotEmpty)
                                  _InfoRow(
                                    icon: Icons.location_on_outlined,
                                    label: 'Address',
                                    value: user.address!,
                                  ),
                                if (user.gender != null)
                                  _InfoRow(
                                    icon: Icons.wc_outlined,
                                    label: 'Gender',
                                    value: user.gender!,
                                  ),
                                if (user.dateOfBirth != null)
                                  _InfoRow(
                                    icon: Icons.cake_outlined,
                                    label: 'Date of Birth',
                                    value: _formatDate(user.dateOfBirth!),
                                  ),
                                if (user.occupation != null)
                                  _InfoRow(
                                    icon: Icons.work_outline_rounded,
                                    label: 'Occupation',
                                    value: _formatOccupation(user.occupation!),
                                  ),
                                if (user.educationDetails?.institutionName !=
                                        null &&
                                    user.educationDetails!.institutionName!
                                        .isNotEmpty)
                                  _InfoRow(
                                    icon: Icons.school_outlined,
                                    label: 'Institution',
                                    value:
                                        user.educationDetails!.institutionName!,
                                  ),
                                if (user.educationDetails?.course != null &&
                                    user.educationDetails!.course!.isNotEmpty)
                                  _InfoRow(
                                    icon: Icons.menu_book_outlined,
                                    label: 'Course',
                                    value: user.educationDetails!.course!,
                                  ),
                                if (user.educationDetails?.yearOfStudy !=
                                        null &&
                                    user.educationDetails!.yearOfStudy!
                                        .isNotEmpty)
                                  _InfoRow(
                                    icon: Icons.calendar_today_outlined,
                                    label: 'Year',
                                    value: user.educationDetails!.yearOfStudy!,
                                  ),
                                if (user.employmentDetails?.companyName !=
                                        null &&
                                    user.employmentDetails!.companyName!
                                        .isNotEmpty)
                                  _InfoRow(
                                    icon: Icons.business_outlined,
                                    label: 'Company',
                                    value: user.employmentDetails!.companyName!,
                                  ),
                                if (user.employmentDetails?.experience != null)
                                  _InfoRow(
                                    icon: Icons.timeline_rounded,
                                    label: 'Experience',
                                    value:
                                        '${user.employmentDetails!.experience!.toStringAsFixed(user.employmentDetails!.experience! % 1 == 0 ? 0 : 1)} yrs',
                                  ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (user != null) ...<Widget>[
                      const SizedBox(height: 16),
                      FadeSlideEntrance(
                        delay: const Duration(milliseconds: 60),
                        child: Card(
                          child: Column(
                            children: <Widget>[
                              SwitchListTile(
                                secondary: Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: AppTheme.softTeal,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(
                                    Icons.auto_awesome_rounded,
                                    color: AppTheme.teal,
                                  ),
                                ),
                                title: const Text(
                                  'Daily Motivational Quotes',
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                                subtitle: const Text(
                                  'Receive a daily quote at 8:00 AM IST',
                                ),
                                value: notificationProvider.dailyQuoteEnabled,
                                onChanged:
                                    notificationProvider.isUpdatingPreference
                                        ? null
                                        : (bool enabled) async {
                                            final ScaffoldMessengerState
                                                messenger =
                                                ScaffoldMessenger.of(context);
                                            final bool ok =
                                                await notificationProvider
                                                    .toggleDailyQuote(enabled);
                                            if (!context.mounted) return;
                                            messenger.showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  ok
                                                      ? (enabled
                                                          ? 'Daily motivational quotes enabled'
                                                          : 'Daily motivational quotes disabled')
                                                      : (notificationProvider
                                                              .errorMessage ??
                                                          'Unable to update quote preference'),
                                                ),
                                              ),
                                            );
                                          },
                              ),
                              const Divider(height: 1),
                              ListTile(
                                leading: const Icon(
                                  Icons.chat_bubble_outline_rounded,
                                  color: AppTheme.deepBlue,
                                ),
                                title: const Text('Messages'),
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
                              const Divider(height: 1),
                              ListTile(
                                leading: const Icon(
                                  Icons.event_note_outlined,
                                  color: AppTheme.deepBlue,
                                ),
                                title: const Text('My Booking Enquiries'),
                                trailing: const Icon(
                                  Icons.arrow_forward_ios_rounded,
                                  size: 16,
                                ),
                                onTap: () =>
                                    context.push(AppRoutes.myBookings),
                              ),
                              const Divider(height: 1),
                              ListTile(
                                leading: const Icon(
                                  Icons.notifications_outlined,
                                  color: AppTheme.deepBlue,
                                ),
                                title: const Text('Notification History'),
                                trailing: const Icon(
                                  Icons.arrow_forward_ios_rounded,
                                  size: 16,
                                ),
                                onTap: () =>
                                    context.push(AppRoutes.notifications),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: () => _openEditProfile(context, user),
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
    );
  }
}

class _EditUserProfileSheet extends StatefulWidget {
  const _EditUserProfileSheet({required this.user});

  final UserModel user;

  @override
  State<_EditUserProfileSheet> createState() => _EditUserProfileSheetState();
}

class _EditUserProfileSheetState extends State<_EditUserProfileSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _addressController;
  late final TextEditingController _institutionController;
  late final TextEditingController _courseController;
  late final TextEditingController _yearController;
  late final TextEditingController _companyController;
  late final TextEditingController _experienceController;

  String? _gender;
  String? _occupation;
  DateTime? _dateOfBirth;
  String? _localError;

  @override
  void initState() {
    super.initState();
    final UserModel u = widget.user;
    _nameController = TextEditingController(text: u.name);
    _phoneController = TextEditingController(text: u.phone);
    _addressController = TextEditingController(text: u.address ?? '');
    _institutionController = TextEditingController(
      text: u.educationDetails?.institutionName ?? '',
    );
    _courseController = TextEditingController(
      text: u.educationDetails?.course ?? '',
    );
    _yearController = TextEditingController(
      text: u.educationDetails?.yearOfStudy ?? '',
    );
    _companyController = TextEditingController(
      text: u.employmentDetails?.companyName ?? '',
    );
    _experienceController = TextEditingController(
      text: u.employmentDetails?.experience != null
          ? u.employmentDetails!.experience.toString()
          : '',
    );
    _gender = u.gender;
    _occupation = u.occupation;
    _dateOfBirth = u.dateOfBirth;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _institutionController.dispose();
    _courseController.dispose();
    _yearController.dispose();
    _companyController.dispose();
    _experienceController.dispose();
    super.dispose();
  }

  Future<void> _pickDob() async {
    final DateTime now = DateTime.now();
    final DateTime initial =
        _dateOfBirth ?? DateTime(now.year - 21, now.month, now.day);
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initial.isAfter(now) ? now : initial,
      firstDate: DateTime(1950),
      lastDate: now,
    );
    if (picked != null) {
      setState(() => _dateOfBirth = picked);
    }
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() => _localError = null);

    final Map<String, dynamic> payload = <String, dynamic>{
      'name': _nameController.text.trim(),
      'phone': _phoneController.text.trim(),
      'address': _addressController.text.trim(),
      if (_gender != null && _gender!.isNotEmpty) 'gender': _gender,
      if (_dateOfBirth != null)
        'dateOfBirth': _dateOfBirth!.toIso8601String(),
      if (_occupation != null && _occupation!.isNotEmpty)
        'occupation': _occupation,
    };

    if (_occupation == 'studying') {
      payload['educationDetails'] = <String, dynamic>{
        'institutionName': _institutionController.text.trim(),
        'course': _courseController.text.trim(),
        'yearOfStudy': _yearController.text.trim(),
      };
    } else if (_occupation == 'employee') {
      final String expText = _experienceController.text.trim();
      final double? exp = expText.isEmpty ? null : double.tryParse(expText);
      payload['employmentDetails'] = <String, dynamic>{
        'companyName': _companyController.text.trim(),
        if (exp != null) 'experience': exp,
      };
    }

    final AuthProvider authProvider = context.read<AuthProvider>();
    final bool ok = await authProvider.updateProfile(payload);
    if (!mounted) return;

    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _localError = authProvider.errorMessage ?? 'Failed to update profile.';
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
                'Edit Profile',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 6),
              Text(
                'Email (${widget.user.email}) cannot be changed.',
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
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _gender,
                decoration: const InputDecoration(labelText: 'Gender'),
                items: const <DropdownMenuItem<String>>[
                  DropdownMenuItem<String>(value: 'male', child: Text('Male')),
                  DropdownMenuItem<String>(value: 'female', child: Text('Female')),
                  DropdownMenuItem<String>(value: 'other', child: Text('Other')),
                ],
                onChanged: (String? val) => setState(() => _gender = val),
              ),
              const SizedBox(height: 12),
              InkWell(
                onTap: _pickDob,
                borderRadius: BorderRadius.circular(14),
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Date of Birth',
                    suffixIcon: Icon(Icons.calendar_today_outlined, size: 18),
                  ),
                  child: Text(
                    _dateOfBirth != null
                        ? '${_dateOfBirth!.year}-${_dateOfBirth!.month.toString().padLeft(2, '0')}-${_dateOfBirth!.day.toString().padLeft(2, '0')}'
                        : 'Select date of birth',
                    style: TextStyle(
                      color: _dateOfBirth != null
                          ? AppTheme.textPrimary
                          : AppTheme.textSecondary,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _occupation,
                decoration: const InputDecoration(labelText: 'Occupation'),
                items: const <DropdownMenuItem<String>>[
                  DropdownMenuItem<String>(
                    value: 'studying',
                    child: Text('Studying'),
                  ),
                  DropdownMenuItem<String>(
                    value: 'employee',
                    child: Text('Employee'),
                  ),
                ],
                onChanged: (String? val) => setState(() => _occupation = val),
              ),
              if (_occupation == 'studying') ...<Widget>[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _institutionController,
                  decoration: const InputDecoration(
                    labelText: 'College / School Name',
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _courseController,
                  decoration: const InputDecoration(
                    labelText: 'Course / Degree',
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _yearController,
                  decoration: const InputDecoration(labelText: 'Year of Study'),
                ),
              ],
              if (_occupation == 'employee') ...<Widget>[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _companyController,
                  decoration: const InputDecoration(labelText: 'Company Name'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _experienceController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Years of Experience',
                  ),
                  validator: (String? value) {
                    if (value == null || value.trim().isEmpty) return null;
                    final double? parsed = double.tryParse(value.trim());
                    if (parsed == null || parsed < 0 || parsed > 70) {
                      return 'Enter experience between 0 and 70';
                    }
                    return null;
                  },
                ),
              ],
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

class _InfoRow extends StatelessWidget {
  const _InfoRow({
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
      padding: const EdgeInsets.only(bottom: 12),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          if (box.maxWidth < 290) {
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
                constraints: const BoxConstraints(minWidth: 84, maxWidth: 110),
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

