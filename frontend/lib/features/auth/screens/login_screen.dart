import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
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
import '../models/auth_request_models.dart';
import '../models/auth_response_model.dart';
import '../providers/auth_provider.dart';
import '../widgets/auth_header.dart';
import '../widgets/google_account_badge.dart';
import '../widgets/google_sign_in_button.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  UserRole _selectedGoogleRole = UserRole.user;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    final AuthProvider authProvider = context.read<AuthProvider>();
    if (authProvider.isLoading) return;
    authProvider.clearErrors();

    if (!_formKey.currentState!.validate()) {
      return;
    }

    final bool success = await authProvider.login(
      LoginRequest(
        email: _emailController.text,
        password: _passwordController.text,
      ),
    );

    if (!mounted || !success) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Login successful')),
    );
    _navigateAuthenticatedUser(authProvider);
  }

  void _navigateAuthenticatedUser(AuthProvider authProvider) {
    final user = authProvider.user;
    if (user == null || !mounted) return;
    final String target = user.isProfileIncomplete
        ? AppRoutes.completeProfile
        : AppRoutes.homeRouteForRole(user.role);
    AppRouter.navigateIfNeeded(context, target);
  }

  Future<void> _handleGoogleLogin() async {
    final AuthProvider authProvider = context.read<AuthProvider>();
    if (authProvider.isLoading || authProvider.isGoogleLoading) return;
    authProvider.clearErrors();
    authProvider.clearSessionNotice();

    final GoogleLoginResult? result = await authProvider.signInWithGoogleWithFlow(
      requireExisting: true,
    );
    if (!mounted || result == null) return;

    if (result.registrationRequired && result.prefill != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _selectedGoogleRole == UserRole.owner
                ? 'Google account verified. Complete your PG Owner profile to continue.'
                : 'Google account verified. Complete your profile to finish registration.',
          ),
        ),
      );
      final String targetRegister = _selectedGoogleRole == UserRole.owner
          ? AppRoutes.registerOwner
          : AppRoutes.registerUser;
      context.pushReplacement(targetRegister, extra: result.prefill);
      return;
    }

    if (result.auth != null && authProvider.user != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Signed in with Google')),
      );
      _navigateAuthenticatedUser(authProvider);
    }
  }

  void _handleForgotPassword() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Password reset will be available in an upcoming update.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AuthProvider authProvider = context.watch<AuthProvider>();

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
                  constraints: const BoxConstraints(maxWidth: 500),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        const AuthHeader(
                          badgeText: 'Welcome Back',
                          title: 'Login to PG Finder',
                          subtitle:
                              'Sign in to explore nearby PGs or manage your owner listings.',
                        ),
                        SizedBox(height: isCompact ? 18 : 22),
                        if (authProvider.errorMessage != null ||
                            authProvider.sessionNotice != null) ...<Widget>[
                          FadeSlideEntrance(
                            child: ErrorBanner(
                              message: authProvider.errorMessage ??
                                  authProvider.sessionNotice!,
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
                                AppTextField(
                                  controller: _emailController,
                                  label: 'Email',
                                  hintText: 'you@example.com',
                                  prefixIcon: Icons.email_outlined,
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.next,
                                  validator: FormValidators.email,
                                  serverErrorText:
                                      authProvider.fieldError('email'),
                                  onChanged: (_) => authProvider.clearErrors(),
                                ),
                                const SizedBox(height: 14),
                                AppTextField(
                                  controller: _passwordController,
                                  label: 'Password',
                                  hintText: 'Enter your password',
                                  prefixIcon: Icons.lock_outline_rounded,
                                  isPassword: true,
                                  textInputAction: TextInputAction.done,
                                  validator: FormValidators.loginPassword,
                                  serverErrorText:
                                      authProvider.fieldError('password'),
                                  onChanged: (_) => authProvider.clearErrors(),
                                ),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton(
                                    onPressed: _handleForgotPassword,
                                    child: const Text('Forgot Password?'),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                PrimaryButton(
                                  label: 'Login',
                                  isLoading: authProvider.isLoading &&
                                      !authProvider.isGoogleLoading,
                                  onPressed: authProvider.isGoogleLoading
                                      ? null
                                      : _handleLogin,
                                ),
                                const SizedBox(height: 18),
                                const AuthDivider(label: 'OR CONTINUE WITH'),
                                const SizedBox(height: 16),
                                _GoogleRoleSelector(
                                  selectedRole: _selectedGoogleRole,
                                  enabled: !authProvider.isLoading,
                                  onChanged: (UserRole role) {
                                    setState(() => _selectedGoogleRole = role);
                                  },
                                ),
                                const SizedBox(height: 12),
                                GoogleSignInButton(
                                  label: 'Continue with Google',
                                  isLoading: authProvider.isGoogleLoading,
                                  isDisabled: authProvider.isLoading &&
                                      !authProvider.isGoogleLoading,
                                  onPressed: _handleGoogleLogin,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        FadeSlideEntrance(
                          delay: const Duration(milliseconds: 110),
                          child: Wrap(
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: <Widget>[
                              Text(
                                "Don't have an account?",
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              TextButton(
                                onPressed: authProvider.isLoading
                                    ? null
                                    : () {
                                        authProvider.clearErrors();
                                        authProvider.clearSessionNotice();
                                        context.push(AppRoutes.roleSelection);
                                      },
                                child: const Text(
                                  'Create Account',
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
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

class _GoogleRoleSelector extends StatelessWidget {
  const _GoogleRoleSelector({
    required this.selectedRole,
    required this.enabled,
    required this.onChanged,
  });

  final UserRole selectedRole;
  final bool enabled;
  final ValueChanged<UserRole> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          'Account role (for new Google accounts)',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: AppTheme.textSecondary,
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: AppTheme.background,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.borderColor),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: _RoleToggleOption(
                  label: 'PG Seeker',
                  icon: Icons.person_search_rounded,
                  selected: selectedRole == UserRole.user,
                  enabled: enabled,
                  onTap: () => onChanged(UserRole.user),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: _RoleToggleOption(
                  label: 'PG Owner',
                  icon: Icons.real_estate_agent_rounded,
                  selected: selectedRole == UserRole.owner,
                  enabled: enabled,
                  onTap: () => onChanged(UserRole.owner),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RoleToggleOption extends StatelessWidget {
  const _RoleToggleOption({
    required this.label,
    required this.icon,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppTheme.surface : Colors.transparent,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: enabled ? onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: selected
                  ? AppTheme.teal.withValues(alpha: 0.45)
                  : Colors.transparent,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(
                icon,
                size: 16,
                color: selected ? AppTheme.deepBlue : AppTheme.textSecondary,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color:
                        selected ? AppTheme.deepBlue : AppTheme.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

