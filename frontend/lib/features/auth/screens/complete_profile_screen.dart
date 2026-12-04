import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/user_role.dart';
import '../../../core/router/app_router.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/form_validators.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/app_animations.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/primary_button.dart';
import '../models/user_model.dart';
import '../providers/auth_provider.dart';
import '../widgets/auth_header.dart';

/// Enforces completion of mandatory profile details for authenticated users or
/// owners whose existing account has missing required profile information.
class CompleteProfileScreen extends StatefulWidget {
  const CompleteProfileScreen({super.key});

  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();

  String? _selectedGender;
  String? _selectedOccupation;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    final UserModel? user = context.read<AuthProvider>().user;
    if (user != null) {
      _nameController.text = user.name;
      _phoneController.text = user.phone;
      _addressController.text = user.address ?? '';
      _selectedGender = user.gender;
      _selectedOccupation = user.occupation;
      _initialized = true;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final AuthProvider authProvider = context.read<AuthProvider>();
    final UserModel? current = authProvider.user;
    if (current == null || authProvider.isUpdatingProfile) return;
    authProvider.clearErrors();

    if (!_formKey.currentState!.validate()) return;

    final Map<String, dynamic> payload = <String, dynamic>{
      'name': _nameController.text.trim(),
      'phone': _phoneController.text.trim(),
      'address': _addressController.text.trim(),
      if (current.role == UserRole.user && _selectedGender != null)
        'gender': _selectedGender,
      if (current.role == UserRole.user && _selectedOccupation != null)
        'occupation': _selectedOccupation,
    };

    final bool ok = await authProvider.updateProfile(payload);
    if (!mounted || !ok) return;

    final UserModel? updated = authProvider.user;
    if (updated != null && !updated.isProfileIncomplete) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile completed successfully')),
      );
      AppRouter.navigateIfNeeded(
        context,
        AppRoutes.homeRouteForRole(updated.role),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final AuthProvider authProvider = context.watch<AuthProvider>();
    final UserModel? user = authProvider.user;
    final bool isOwner = user?.role == UserRole.owner;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Complete Your Profile'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Logout',
            onPressed: authProvider.isUpdatingProfile
                ? null
                : () async {
                    await authProvider.logout();
                    if (context.mounted) {
                      AppRouter.navigateIfNeeded(context, AppRoutes.login);
                    }
                  },
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: AnimatedAuthBackground(
        child: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double horizontalPad =
                Responsive.authHorizontalPadding(constraints.maxWidth);

            return SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPad,
                vertical: 16,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        AuthHeader(
                          badgeText:
                              isOwner ? 'PG Owner Profile' : 'PG Seeker Profile',
                          title: 'Finish Setting Up',
                          subtitle:
                              'Please provide your required contact details before continuing to your dashboard.',
                        ),
                        const SizedBox(height: 18),
                        if (authProvider.errorMessage != null) ...<Widget>[
                          ErrorBanner(message: authProvider.errorMessage!),
                          const SizedBox(height: 16),
                        ],
                        FadeSlideEntrance(
                          child: Card(
                            margin: EdgeInsets.zero,
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: <Widget>[
                                  AppTextField(
                                    controller: _nameController,
                                    label: 'Full Name',
                                    hintText: 'Your full name',
                                    prefixIcon: Icons.person_outline_rounded,
                                    validator: FormValidators.fullName,
                                    serverErrorText:
                                        authProvider.fieldError('name'),
                                  ),
                                  const SizedBox(height: 14),
                                  AppTextField(
                                    controller: _phoneController,
                                    label: 'Phone',
                                    hintText: '10-digit Indian mobile number',
                                    prefixIcon: Icons.phone_outlined,
                                    keyboardType: TextInputType.phone,
                                    validator: FormValidators.indianPhone,
                                    serverErrorText:
                                        authProvider.fieldError('phone'),
                                  ),
                                  const SizedBox(height: 14),
                                  AppTextField(
                                    controller: _addressController,
                                    label: isOwner
                                        ? 'Property or Office Address'
                                        : 'Current Address / City',
                                    hintText: isOwner
                                        ? 'PG property or office address'
                                        : 'Enter your current city or area',
                                    prefixIcon: Icons.location_on_outlined,
                                    maxLines: 2,
                                    validator: (String? value) =>
                                        FormValidators.requiredField(
                                      value,
                                      'Address',
                                    ),
                                    serverErrorText:
                                        authProvider.fieldError('address'),
                                  ),
                                  if (!isOwner) ...<Widget>[
                                    const SizedBox(height: 14),
                                    DropdownButtonFormField<String>(
                                      value: _selectedGender,
                                      isExpanded: true,
                                      decoration: InputDecoration(
                                        labelText: 'Gender',
                                        prefixIcon:
                                            const Icon(Icons.wc_rounded),
                                        errorText:
                                            authProvider.fieldError('gender'),
                                      ),
                                      items: const <DropdownMenuItem<String>>[
                                        DropdownMenuItem<String>(
                                          value: 'male',
                                          child: Text('Male'),
                                        ),
                                        DropdownMenuItem<String>(
                                          value: 'female',
                                          child: Text('Female'),
                                        ),
                                        DropdownMenuItem<String>(
                                          value: 'other',
                                          child: Text('Other'),
                                        ),
                                      ],
                                      onChanged: (String? value) {
                                        setState(() => _selectedGender = value);
                                      },
                                    ),
                                  ],
                                  const SizedBox(height: 22),
                                  PrimaryButton(
                                    label: 'Save & Continue',
                                    backgroundColor: isOwner
                                        ? AppTheme.teal
                                        : AppTheme.deepBlue,
                                    isLoading: authProvider.isUpdatingProfile,
                                    onPressed: _submit,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
      ),
    );
  }
}
