import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/router/app_routes.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/form_validators.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/primary_button.dart';
import '../models/auth_request_models.dart';
import '../providers/auth_provider.dart';
import '../widgets/auth_header.dart';

class OwnerRegistrationScreen extends StatefulWidget {
  const OwnerRegistrationScreen({super.key});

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

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _handleRegister() async {
    final AuthProvider authProvider = context.read<AuthProvider>();
    if (authProvider.isLoading) return;
    authProvider.clearErrors();

    if (!_formKey.currentState!.validate()) {
      return;
    }

    final bool success = await authProvider.registerOwner(
      OwnerRegisterRequest(
        name: _nameController.text,
        email: _emailController.text,
        password: _passwordController.text,
        phone: _phoneController.text,
        address: _addressController.text,
      ),
    );

    if (!mounted || !success) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Owner account created successfully')),
    );
    context.go(AppRoutes.homeRouteForRole(authProvider.user!.role));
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
              constraints: const BoxConstraints(maxWidth: 520),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    const AuthHeader(
                      badgeText: 'PG Owner Account',
                      title: 'Register as PG Owner',
                      subtitle:
                          'Create your owner profile to list and manage PG accommodations.',
                    ),
                    const SizedBox(height: 24),
                    if (authProvider.errorMessage != null) ...<Widget>[
                      ErrorBanner(message: authProvider.errorMessage!),
                      const SizedBox(height: 18),
                    ],
                    AppTextField(
                      controller: _nameController,
                      label: 'Owner Name',
                      hintText: 'e.g. Suresh Nair',
                      prefixIcon: Icons.person_outline_rounded,
                      textInputAction: TextInputAction.next,
                      validator: (String? value) =>
                          FormValidators.fullName(value, label: 'Owner name'),
                      serverErrorText: authProvider.fieldError('name'),
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      controller: _emailController,
                      label: 'Email',
                      hintText: 'owner@example.com',
                      prefixIcon: Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      validator: FormValidators.email,
                      serverErrorText: authProvider.fieldError('email'),
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      controller: _passwordController,
                      label: 'Password',
                      hintText: 'Min 8 chars, upper, lower, number, special',
                      prefixIcon: Icons.lock_outline_rounded,
                      isPassword: true,
                      textInputAction: TextInputAction.next,
                      validator: FormValidators.strongPassword,
                      serverErrorText: authProvider.fieldError('password'),
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      controller: _phoneController,
                      label: 'Phone',
                      hintText: '10-digit Indian mobile number',
                      prefixIcon: Icons.phone_outlined,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.next,
                      validator: FormValidators.indianPhone,
                      serverErrorText: authProvider.fieldError('phone'),
                    ),
                    const SizedBox(height: 16),
                    AppTextField(
                      controller: _addressController,
                      label: 'Address',
                      hintText: 'Property or office address',
                      prefixIcon: Icons.location_on_outlined,
                      textInputAction: TextInputAction.done,
                      maxLines: 2,
                      validator: (String? value) =>
                          FormValidators.requiredField(value, 'Address'),
                      serverErrorText: authProvider.fieldError('address'),
                    ),
                    const SizedBox(height: 28),
                    PrimaryButton(
                      label: 'Create Owner Account',
                      backgroundColor: AppTheme.teal,
                      isLoading: authProvider.isLoading,
                      onPressed: _handleRegister,
                    ),
                    const SizedBox(height: 16),
                    Wrap(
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
                              : () => context.go(AppRoutes.login),
                          child: const Text(
                            'Login',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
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

