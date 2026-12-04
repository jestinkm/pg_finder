import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/utils/form_validators.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/primary_button.dart';
import '../models/auth_request_models.dart';
import '../providers/auth_provider.dart';
import '../widgets/auth_header.dart';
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
    context.go(AppRoutes.homeRouteForRole(authProvider.user!.role));
  }

  Future<void> _handleGoogleLogin() async {
    final AuthProvider authProvider = context.read<AuthProvider>();
    if (authProvider.isLoading) return;
    authProvider.clearErrors();

    final bool success = await authProvider.signInWithGoogle();
    if (!mounted || !success) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Signed in with Google')),
    );
    context.go(AppRoutes.homeRouteForRole(authProvider.user!.role));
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
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const AuthHeader(
                      badgeText: 'Welcome Back',
                      title: 'Login to PG Finder',
                      subtitle:
                          'Sign in with your registered email and password.',
                    ),
                    const SizedBox(height: 28),
                    if (authProvider.errorMessage != null) ...<Widget>[
                      ErrorBanner(message: authProvider.errorMessage!),
                      const SizedBox(height: 18),
                    ],
                    AppTextField(
                      controller: _emailController,
                      label: 'Email',
                      hintText: 'you@example.com',
                      prefixIcon: Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      validator: FormValidators.email,
                      serverErrorText: authProvider.fieldError('email'),
                      onChanged: (_) => authProvider.clearErrors(),
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      controller: _passwordController,
                      label: 'Password',
                      hintText: 'Enter your password',
                      prefixIcon: Icons.lock_outline_rounded,
                      isPassword: true,
                      textInputAction: TextInputAction.done,
                      validator: FormValidators.loginPassword,
                      serverErrorText: authProvider.fieldError('password'),
                      onChanged: (_) => authProvider.clearErrors(),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _handleForgotPassword,
                        child: const Text('Forgot Password?'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    PrimaryButton(
                      label: 'Login',
                      isLoading: authProvider.isLoading &&
                          !authProvider.isGoogleLoading,
                      onPressed: authProvider.isGoogleLoading
                          ? null
                          : _handleLogin,
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: <Widget>[
                        const Expanded(child: Divider()),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            'OR',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                        const Expanded(child: Divider()),
                      ],
                    ),
                    const SizedBox(height: 18),
                    GoogleSignInButton(
                      label: 'Continue with Google',
                      isLoading: authProvider.isGoogleLoading,
                      isDisabled: authProvider.isLoading &&
                          !authProvider.isGoogleLoading,
                      onPressed: _handleGoogleLogin,
                    ),
                    const SizedBox(height: 24),
                    Wrap(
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
                              : () => context.push(AppRoutes.roleSelection),
                          child: const Text(
                            'Create Account',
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
      ),
    );
  }
}

