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

class OwnerRegistrationScreen extends StatefulWidget {
  const OwnerRegistrationScreen({
    super.key,
    this.googlePrefill,
  });

  final GoogleSignUpPrefill? googlePrefill;

  @override
  State<OwnerRegistrationScreen> createState() =>
      _OwnerRegistrationScreenState();
}

class _OwnerRegistrationScreenState extends State<OwnerRegistrationScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();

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
  void didUpdateWidget(covariant OwnerRegistrationScreen oldWidget) {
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
    _emailController.dispose();
    _passwordController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _handleGooglePick() async {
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

    final bool success = await authProvider.registerOwner(
      OwnerRegisterRequest(
        name: _nameController.text,
        email: _emailController.text,
        password: _googlePrefill == null ? _passwordController.text : null,
        googleIdToken: _googlePrefill?.idToken,
        phone: _phoneController.text,
        address: _addressController.text,
      ),
    );

    if (!mounted || !success) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Owner account created successfully')),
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
                          badgeText: 'PG Owner Account',
                          title: 'Register as PG Owner',
                          subtitle:
                              'Create your owner profile and add your property address before listing rooms.',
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
                                            'owner_google_connected',
                                          ),
                                          name: _googlePrefill?.name,
                                          email: _googlePrefill!.email,
                                          photoUrl: _googlePrefill?.photoUrl,
                                          isDisabled: authProvider.isLoading,
                                          onSwitchAccount: _handleGooglePick,
                                          onDisconnect: _clearGooglePrefill,
                                        )
                                      : Column(
                                          key: const ValueKey<String>(
                                            'owner_google_button',
                                          ),
                                          children: <Widget>[
                                            GoogleSignInButton(
                                              label: 'Continue with Google',
                                              isLoading:
                                                  authProvider.isGoogleLoading,
                                              isDisabled: authProvider.isLoading,
                                              onPressed: _handleGooglePick,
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
                                  label: 'Owner Name',
                                  hintText: 'e.g. Suresh Nair',
                                  prefixIcon: Icons.person_outline_rounded,
                                  textInputAction: TextInputAction.next,
                                  validator: (String? value) =>
                                      FormValidators.fullName(
                                    value,
                                    label: 'Owner name',
                                  ),
                                  serverErrorText:
                                      authProvider.fieldError('name'),
                                ),
                                const SizedBox(height: 14),
                                AppTextField(
                                  controller: _emailController,
                                  label: 'Email',
                                  hintText: 'owner@example.com',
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
                                  label: 'Phone',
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
                                  label: 'Property or Office Address',
                                  hintText: 'PG property or office address',
                                  prefixIcon: Icons.location_on_outlined,
                                  textInputAction: TextInputAction.done,
                                  maxLines: 2,
                                  validator: (String? value) =>
                                      FormValidators.requiredField(
                                    value,
                                    'Address',
                                  ),
                                  serverErrorText:
                                      authProvider.fieldError('address'),
                                ),
                                const SizedBox(height: 24),
                                PrimaryButton(
                                  label: 'Create Owner Account',
                                  backgroundColor: AppTheme.teal,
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
