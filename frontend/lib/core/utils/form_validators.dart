/// Reusable client-side form validators aligned with backend Express rules.
class FormValidators {
  const FormValidators._();

  static final RegExp _emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static final RegExp _indianPhoneRegex = RegExp(r'^[6-9]\d{9}$');
  static final RegExp _strongPasswordRegex = RegExp(
    r'^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)(?=.*[^A-Za-z\d]).+$',
  );

  static String? requiredField(String? value, String label) {
    if (value == null || value.trim().isEmpty) {
      return '$label is required';
    }
    return null;
  }

  static String? fullName(String? value, {String label = 'Full name'}) {
    final String? requiredError = requiredField(value, label);
    if (requiredError != null) return requiredError;

    final int length = value!.trim().length;
    if (length < 2 || length > 100) {
      return '$label must be between 2 and 100 characters';
    }
    return null;
  }

  static String? email(String? value) {
    final String? requiredError = requiredField(value, 'Email');
    if (requiredError != null) return requiredError;

    if (!_emailRegex.hasMatch(value!.trim())) {
      return 'Please enter a valid email address';
    }
    return null;
  }

  static String? indianPhone(String? value) {
    final String? requiredError = requiredField(value, 'Phone number');
    if (requiredError != null) return requiredError;

    if (!_indianPhoneRegex.hasMatch(value!.trim())) {
      return 'Enter a valid 10-digit Indian mobile number';
    }
    return null;
  }

  static String? strongPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password is required';
    }
    if (value.length < 8) {
      return 'Password must be at least 8 characters long';
    }
    if (!_strongPasswordRegex.hasMatch(value)) {
      return 'Include uppercase, lowercase, number, and special character';
    }
    return null;
  }

  static String? loginPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password is required';
    }
    return null;
  }

  static String? experienceYears(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Years of experience is required';
    }
    final double? parsed = double.tryParse(value.trim());
    if (parsed == null || parsed < 0 || parsed > 70) {
      return 'Enter valid experience between 0 and 70 years';
    }
    return null;
  }
}

