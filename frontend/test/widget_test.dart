import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pg_finderr/app.dart';
import 'package:pg_finderr/features/auth/services/token_storage_service.dart';

class _InMemoryTokenStorage extends TokenStorageService {
  String? _token;

  @override
  Future<void> saveToken(String token) async {
    _token = token;
  }

  @override
  Future<String?> getToken() async => _token;

  @override
  Future<void> deleteToken() async {
    _token = null;
  }
}

void main() {
  testWidgets('Splash navigates to Welcome, Role Selection, and Registration',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      PgFinderApp(tokenStorageService: _InMemoryTokenStorage()),
    );

    expect(find.text('PG Finder'), findsOneWidget);

    // Wait for splash delay + navigation to Welcome screen
    await tester.pump(const Duration(milliseconds: 1300));
    await tester.pumpAndSettle();

    expect(find.text('Find Your Perfect PG'), findsOneWidget);
    expect(
      find.text(
        'Discover comfortable and affordable accommodation near you.',
      ),
      findsOneWidget,
    );

    // Navigate to Role Selection
    await tester.ensureVisible(find.text('Create Account'));
    await tester.tap(find.text('Create Account'));
    await tester.pumpAndSettle();

    expect(find.text('Looking for a PG'), findsOneWidget);
    expect(find.text('Listing a PG'), findsOneWidget);

    // Navigate to User Registration and verify conditional occupation fields
    await tester.tap(find.text('Looking for a PG'));
    await tester.pumpAndSettle();

    expect(find.text('PG Seeker Account'), findsOneWidget);
    expect(find.text('Create User Account'), findsNWidgets(2));

    final Finder occupationDropdown = find.byType(DropdownButtonFormField<String>).last;
    await tester.ensureVisible(occupationDropdown);
    await tester.tap(occupationDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Studying').last);
    await tester.pumpAndSettle();

    expect(find.text('College / School Name'), findsOneWidget);
    expect(find.text('Course / Degree'), findsOneWidget);
    expect(find.text('Year of Study'), findsOneWidget);

    await tester.ensureVisible(occupationDropdown);
    await tester.tap(occupationDropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Employee').last);
    await tester.pumpAndSettle();

    expect(find.text('Company Name'), findsOneWidget);
    expect(find.text('Years of Experience'), findsOneWidget);
  });

  testWidgets('Welcome navigates to Login screen with password visibility toggle',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      PgFinderApp(tokenStorageService: _InMemoryTokenStorage()),
    );

    await tester.pump(const Duration(milliseconds: 1300));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Login'));
    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();

    expect(find.text('Login to PG Finder'), findsOneWidget);
    expect(find.text('Forgot Password?'), findsOneWidget);
    expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);

    await tester.tap(find.byIcon(Icons.visibility_outlined));
    await tester.pump();
    expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
  });
}
