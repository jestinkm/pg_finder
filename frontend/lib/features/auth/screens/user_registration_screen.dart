import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/router/app_router.dart';
import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/form_validators.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/app_animations.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/primary_button.dart';
import '../models/auth_request_models.dart';
import '../models/auth_response_model.dart';
import '../models/user_model.dart';
import '../providers/auth_provider.dart';
import '../widgets/auth_header.dart';
import '../widgets/google_account_badge.dart';
import '../widgets/google_sign_in_button.dart';

class UserRegistrationScreen extends StatefulWidget {
  const UserRegistrationScreen({
    super.key,
    this.googlePrefill,
  });

  final GoogleSignUpPrefill? googlePrefill;

  @override
  State<UserRegistrationScreen> createState() => _UserRegistrationScreenState();
}

class _UserRegistrationScreenState extends State<UserRegistrationScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _dobController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();

  // Studying fields
  final TextEditingController _institutionController = TextEditingController();
  final TextEditingController _courseController = TextEditingController();
  final TextEditingController _yearOfStudyController = TextEditingController();

  // Employee fields
  final TextEditingController _experienceController = TextEditingController();
  final TextEditingController _companyNameController = TextEditingController();

  DateTime? _selectedDob;
  String? _selectedGender;
  String? _selectedOccupation;
  GoogleSignUpPrefill? _googlePrefill;

  @override
  void initState() {
    super.initState();
    final GoogleSignUpPrefill? prefill = widget.googlePrefill;
    if (prefill != null) {
      _applyGooglePrefill(prefill);
    }
  }

  @override
  void didUpdateWidget(covariant UserRegistrationScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final GoogleSignUpPrefill? incoming = widget.googlePrefill;
    if (incoming != null && incoming != oldWidget.googlePrefill) {
      setState(() {
        _applyGooglePrefill(incoming);
      });
    }
  }

  void _applyGooglePrefill(GoogleSignUpPrefill prefill) {
    _googlePrefill = prefill;
    if ((prefill.name ?? '').trim().isNotEmpty) {
      _nameController.text = prefill.name!.trim();
    }
    if (prefill.email.trim().isNotEmpty) {
      _emailController.text = prefill.email.trim();
    }
    _passwordController.clear();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _dobController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    _institutionController.dispose();
    _courseController.dispose();
    _yearOfStudyController.dispose();
    _experienceController.dispose();
    _companyNameController.dispose();
    super.dispose();
  }

  Future<void> _pickDateOfBirth() async {
    final DateTime now = DateTime.now();
    final DateTime initialDate =
        _selectedDob ?? DateTime(now.year - 20, now.month, now.day);

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(1940),
      lastDate: now,
    );

    if (picked != null) {
      setState(() {
        _selectedDob = picked;
        _dobController.text = picked.toIso8601String().split('T').first;
      });
    }
  }

  Future<void> _handleGoogleRegister() async {
    final AuthProvider authProvider = context.read<AuthProvider>();
    if (authProvider.isLoading || authProvider.isGoogleLoading) return;
    authProvider.clearErrors();

    final GoogleLoginResult? result =
        await authProvider.signInWithGoogleWithFlow(requireExisting: true);
    if (!mounted || result == null) return;

    if (result.auth != null && authProvider.user != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Existing account signed in with Google'),
        ),
      );
      final UserModel user = authProvider.user!;
      final String target = user.isProfileIncomplete
          ? AppRoutes.completeProfile
          : AppRoutes.homeRouteForRole(user.role);
      AppRouter.navigateIfNeeded(context, target);
      return;
    }

    if (result.registrationRequired && result.prefill != null) {
      setState(() {
        _applyGooglePrefill(result.prefill!);
      });
    }
  }

  void _clearGooglePrefill() {
    setState(() {
      _googlePrefill = null;
    });
  }

  Future<void> _handleRegister() async {
    final AuthProvider authProvider = context.read<AuthProvider>();
    if (authProvider.isLoading || authProvider.isGoogleLoading) return;
    authProvider.clearErrors();

    if (!_formKey.currentState!.validate()) {
      return;
    }

    final EducationDetails? educationDetails =
        _selectedOccupation == 'studying'
            ? EducationDetails(
                institutionName: _institutionController.text.trim(),
                course: _courseController.text.trim(),
                yearOfStudy: _yearOfStudyController.text.trim(),
              )
            : null;

    final EmploymentDetails? employmentDetails =
        _selectedOccupation == 'employee'
            ? EmploymentDetails(
                experience: double.tryParse(_experienceController.text.trim()),
                companyName: _companyNameController.text.trim(),
              )
            : null;

    final bool success = await authProvider.registerUser(
      UserRegisterRequest(
        name: _nameController.text,
        dateOfBirth: _selectedDob,
        email: _emailController.text,
        password: _googlePrefill == null ? _passwordController.text : null,
        googleIdToken: _googlePrefill?.idToken,
        address: _addressController.text,
        phone: _phoneController.text,
        gender: _selectedGender,
        occupation: _selectedOccupation,
        educationDetails: educationDetails,
        employmentDetails: employmentDetails,
      ),
    );

    if (!mounted || !success) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Account created successfully')),
    );
    final UserModel? user = authProvider.user;
    if (user != null) {
      final String target = user.isProfileIncomplete
          ? AppRoutes.completeProfile
          : AppRoutes.homeRouteForRole(user.role);
      AppRouter.navigateIfNeeded(context, target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AuthProvider authProvider = context.watch<AuthProvider>();
    final bool isGoogleLinked = _googlePrefill != null;

    return Scaffold(
      appBar: AppBar(),
      body: AnimatedAuthBackground(
        child: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double horizontalPad =
                Responsive.authHorizontalPadding(constraints.maxWidth);
            final bool isCompact = Responsive.isCompact(constraints.maxWidth);

            return SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.symmetric(
                horizontal: horizontalPad,
                vertical: 12,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        const AuthHeader(
                          badgeText: 'PG Seeker Account',
                          title: 'Create User Account',
                          subtitle:
                              'Fill in your profile details to discover personalized PG stays.',
                        ),
                        SizedBox(height: isCompact ? 18 : 22),
                        if (authProvider.errorMessage != null) ...<Widget>[
                          FadeSlideEntrance(
                            child: ErrorBanner(
                              message: authProvider.errorMessage!,
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                        FadeSlideEntrance(
                          delay: const Duration(milliseconds: 50),
                          child: AuthFormCard(
                            padding: EdgeInsets.all(isCompact ? 16 : 20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 220),
                                  child: isGoogleLinked
                                      ? GoogleAccountBadge(
                                          key: const ValueKey<String>(
                                            'google_connected',
                                          ),
                                          name: _googlePrefill?.name,
                                          email: _googlePrefill!.email,
                                          photoUrl: _googlePrefill?.photoUrl,
                                          isDisabled: authProvider.isLoading,
                                          onSwitchAccount:
                                              _handleGoogleRegister,
                                          onDisconnect: _clearGooglePrefill,
                                        )
                                      : Column(
                                          key: const ValueKey<String>(
                                            'google_button',
                                          ),
                                          children: <Widget>[
                                            GoogleSignInButton(
                                              label: 'Continue with Google',
                                              isLoading:
                                                  authProvider.isGoogleLoading,
                                              isDisabled: authProvider.isLoading,
                                              onPressed: _handleGoogleRegister,
                                            ),
                                            const SizedBox(height: 18),
                                            const AuthDivider(
                                              label: 'OR REGISTER WITH EMAIL',
                                            ),
                                          ],
                                        ),
                                ),
                                const SizedBox(height: 18),
                                AppTextField(
                                  controller: _nameController,
                                  label: 'Full Name',
                                  hintText: 'e.g. Rohan Verma',
                                  prefixIcon: Icons.person_outline_rounded,
                                  textInputAction: TextInputAction.next,
                                  validator: FormValidators.fullName,
                                  serverErrorText:
                                      authProvider.fieldError('name'),
                                ),
                                const SizedBox(height: 14),
                                AppTextField(
                                  controller: _dobController,
                                  label: 'Date of Birth',
                                  hintText: 'YYYY-MM-DD',
                                  prefixIcon: Icons.cake_outlined,
                                  readOnly: true,
                                  onTap: _pickDateOfBirth,
                                  validator: (String? value) =>
                                      FormValidators.requiredField(
                                    value,
                                    'Date of birth',
                                  ),
                                  serverErrorText:
                                      authProvider.fieldError('dateOfBirth'),
                                ),
                                const SizedBox(height: 14),
                                AppTextField(
                                  controller: _emailController,
                                  label: 'Email',
                                  hintText: 'you@example.com',
                                  prefixIcon: Icons.email_outlined,
                                  readOnly: isGoogleLinked,
                                  suffixWidget: isGoogleLinked
                                      ? const Icon(
                                          Icons.verified_rounded,
                                          color: AppTheme.teal,
                                          size: 20,
                                        )
                                      : null,
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.next,
                                  validator: FormValidators.email,
                                  serverErrorText:
                                      authProvider.fieldError('email'),
                                ),
                                AnimatedSize(
                                  duration: const Duration(milliseconds: 220),
                                  curve: Curves.easeOutCubic,
                                  child: isGoogleLinked
                                      ? const SizedBox.shrink()
                                      : Padding(
                                          padding:
                                              const EdgeInsets.only(top: 14),
                                          child: AppTextField(
                                            controller: _passwordController,
                                            label: 'Password',
                                            hintText:
                                                'Min 8 chars, upper, lower, number, special',
                                            prefixIcon:
                                                Icons.lock_outline_rounded,
                                            isPassword: true,
                                            textInputAction:
                                                TextInputAction.next,
                                            validator:
                                                FormValidators.strongPassword,
                                            serverErrorText: authProvider
                                                .fieldError('password'),
                                          ),
                                        ),
                                ),
                                const SizedBox(height: 14),
                                AppTextField(
                                  controller: _phoneController,
                                  label: 'Phone Number',
                                  hintText: '10-digit Indian mobile number',
                                  prefixIcon: Icons.phone_outlined,
                                  keyboardType: TextInputType.phone,
                                  textInputAction: TextInputAction.next,
                                  validator: FormValidators.indianPhone,
                                  serverErrorText:
                                      authProvider.fieldError('phone'),
                                ),
                                const SizedBox(height: 14),
                                AppTextField(
                                  controller: _addressController,
                                  label: 'Address',
                                  hintText:
                                      'Current city or residential address',
                                  prefixIcon: Icons.location_on_outlined,
                                  textInputAction: TextInputAction.next,
                                  maxLines: 2,
                                  validator: (String? value) =>
                                      FormValidators.requiredField(
                                    value,
                                    'Address',
                                  ),
                                  serverErrorText:
                                      authProvider.fieldError('address'),
                                ),
                                const SizedBox(height: 14),
                                DropdownButtonFormField<String>(
                                  value: _selectedGender,
                                  isExpanded: true,
                                  decoration: InputDecoration(
                                    labelText: 'Gender',
                                    prefixIcon: const Icon(
                                      Icons.wc_outlined,
                                      size: 20,
                                    ),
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
                                    setState(() {
                                      _selectedGender = value;
                                    });
                                  },
                                  validator: (String? value) =>
                                      FormValidators.requiredField(
                                    value,
                                    'Gender',
                                  ),
                                ),
                                const SizedBox(height: 14),
                                DropdownButtonFormField<String>(
                                  value: _selectedOccupation,
                                  isExpanded: true,
                                  decoration: InputDecoration(
                                    labelText: 'Occupation',
                                    prefixIcon: const Icon(
                                      Icons.work_outline_rounded,
                                      size: 20,
                                    ),
                                    errorText:
                                        authProvider.fieldError('occupation'),
                                  ),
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
                                  onChanged: (String? value) {
                                    setState(() {
                                      _selectedOccupation = value;
                                    });
                                  },
                                  validator: (String? value) =>
                                      FormValidators.requiredField(
                                    value,
                                    'Occupation',
                                  ),
                                ),
                                AnimatedSize(
                                  duration: const Duration(milliseconds: 240),
                                  curve: Curves.easeOutCubic,
                                  child: _selectedOccupation == 'studying'
                                      ? Padding(
                                          padding:
                                              const EdgeInsets.only(top: 18),
                                          child: _SectionCard(
                                            title: 'Education Details',
                                            children: <Widget>[
                                              AppTextField(
                                                controller:
                                                    _institutionController,
                                                label: 'College / School Name',
                                                hintText:
                                                    'e.g. RV College of Engineering',
                                                prefixIcon:
                                                    Icons.school_outlined,
                                                textInputAction:
                                                    TextInputAction.next,
                                                validator: (String? value) =>
                                                    FormValidators
                                                        .requiredField(
                                                  value,
                                                  'College/school name',
                                                ),
                                                serverErrorText: authProvider
                                                    .fieldError(
                                                  'educationDetails.institutionName',
                                                ),
                                              ),
                                              const SizedBox(height: 14),
                                              AppTextField(
                                                controller: _courseController,
                                                label: 'Course / Degree',
                                                hintText:
                                                    'e.g. B.E. Computer Science',
                                                prefixIcon:
                                                    Icons.menu_book_outlined,
                                                textInputAction:
                                                    TextInputAction.next,
                                                validator: (String? value) =>
                                                    FormValidators
                                                        .requiredField(
                                                  value,
                                                  'Course/degree',
                                                ),
                                                serverErrorText:
                                                    authProvider.fieldError(
                                                  'educationDetails.course',
                                                ),
                                              ),
                                              const SizedBox(height: 14),
                                              AppTextField(
                                                controller:
                                                    _yearOfStudyController,
                                                label: 'Year of Study',
                                                hintText: 'e.g. 3rd Year',
                                                prefixIcon: Icons
                                                    .calendar_today_outlined,
                                                textInputAction:
                                                    TextInputAction.done,
                                                validator: (String? value) =>
                                                    FormValidators
                                                        .requiredField(
                                                  value,
                                                  'Year of study',
                                                ),
                                                serverErrorText:
                                                    authProvider.fieldError(
                                                  'educationDetails.yearOfStudy',
                                                ),
                                              ),
                                            ],
                                          ),
                                        )
                                      : _selectedOccupation == 'employee'
                                          ? Padding(
                                              padding: const EdgeInsets.only(
                                                top: 18,
                                              ),
                                              child: _SectionCard(
                                                title: 'Employment Details',
                                                children: <Widget>[
                                                  AppTextField(
                                                    controller:
                                                        _companyNameController,
                                                    label: 'Company Name',
                                                    hintText:
                                                        'e.g. Infosys Ltd',
                                                    prefixIcon: Icons
                                                        .business_outlined,
                                                    textInputAction:
                                                        TextInputAction.next,
                                                    validator:
                                                        (String? value) =>
                                                            FormValidators
                                                                .requiredField(
                                                      value,
                                                      'Company name',
                                                    ),
                                                    serverErrorText:
                                                        authProvider.fieldError(
                                                      'employmentDetails.companyName',
                                                    ),
                                                  ),
                                                  const SizedBox(height: 14),
                                                  AppTextField(
                                                    controller:
                                                        _experienceController,
                                                    label:
                                                        'Years of Experience',
                                                    hintText: 'e.g. 2',
                                                    prefixIcon:
                                                        Icons.timeline_outlined,
                                                    keyboardType:
                                                        const TextInputType
                                                            .numberWithOptions(
                                                      decimal: true,
                                                    ),
                                                    textInputAction:
                                                        TextInputAction.done,
                                                    validator: FormValidators
                                                        .experienceYears,
                                                    serverErrorText:
                                                        authProvider.fieldError(
                                                      'employmentDetails.experience',
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            )
                                          : const SizedBox.shrink(),
                                ),
                                const SizedBox(height: 24),
                                PrimaryButton(
                                  label: 'Create User Account',
                                  isLoading: authProvider.isLoading &&
                                      !authProvider.isGoogleLoading,
                                  onPressed: authProvider.isGoogleLoading
                                      ? null
                                      : _handleRegister,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        FadeSlideEntrance(
                          delay: const Duration(milliseconds: 110),
                          child: Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: <Widget>[
                              Text(
                                'Already have an account?',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              TextButton(
                                onPressed: authProvider.isLoading
                                    ? null
                                    : () {
                                        authProvider.clearErrors();
                                        context.go(AppRoutes.login);
                                      },
                                child: const Text(
                                  'Login',
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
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

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.children,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.softTeal.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppTheme.teal.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: AppTheme.deepBlue,
                ),
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}
