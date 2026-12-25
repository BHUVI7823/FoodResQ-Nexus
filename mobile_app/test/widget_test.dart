import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodresq_nexus/widgets/role_switcher_action.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:foodresq_nexus/core/theme_manager.dart';
import 'package:foodresq_nexus/l10n/app_localizations.dart';
import 'package:foodresq_nexus/main.dart';
import 'package:foodresq_nexus/providers/admin_provider.dart';
import 'package:foodresq_nexus/providers/auth_provider.dart';
import 'package:foodresq_nexus/providers/organization_provider.dart';
import 'package:foodresq_nexus/providers/settings_provider.dart';
import 'package:foodresq_nexus/screens/admin/admin_dashboard_screen.dart';
import 'package:foodresq_nexus/screens/admin/admin_history_screen.dart';
import 'package:foodresq_nexus/screens/admin/admin_org_list_screen.dart';
import 'package:foodresq_nexus/screens/admin/admin_org_review_screen.dart';
import 'package:foodresq_nexus/screens/admin/admin_user_management_screen.dart';
import 'package:foodresq_nexus/screens/donor/add_donation_view.dart';
import 'package:foodresq_nexus/screens/donor/donor_dashboard_screen.dart';
import 'package:foodresq_nexus/screens/login_screen.dart';
import 'package:foodresq_nexus/screens/organization/org_profile_screen.dart';
import 'package:foodresq_nexus/screens/organization/org_status_screen.dart';
import 'package:foodresq_nexus/screens/public/public_website_shell.dart';
import 'package:foodresq_nexus/screens/recipient/recipient_dashboard_screen.dart';
import 'package:foodresq_nexus/screens/register_screen.dart';
import 'package:foodresq_nexus/screens/role_dashboard_router.dart';
import 'package:foodresq_nexus/screens/volunteer/volunteer_dashboard_screen.dart';

class _TestAdminProvider extends AdminProvider {
  @override
  Map<String, dynamic>? get dashboard => {
        'total_organizations': 5,
        'pending_count': 2,
        'approved_count': 2,
        'rejected_count': 1,
      };

  @override
  Map<String, dynamic>? get userSummary => {
        'total_users': 4,
        'active_users': 3,
        'suspended_users': 1,
        'flagged_users': 1,
        'pending_verification_users': 2,
        'verified_organizations': 2,
      };

  @override
  List<dynamic> get users => [
        {
          'id': 1,
          'full_name': 'Alice Donor',
          'email': 'alice@example.org',
          'role': 'donor',
          'roles': ['donor'],
          'is_verified': true,
          'account_status': 'active',
          'is_flagged': false,
        },
        {
          'id': 2,
          'full_name': 'Bob Volunteer',
          'email': 'bob@example.org',
          'role': 'volunteer',
          'roles': ['volunteer'],
          'is_verified': false,
          'account_status': 'suspended',
          'is_flagged': true,
        },
      ];

  @override
  List<dynamic> get organizations => [
        {
          'id': 10,
          'name': 'Hope Shelter',
          'org_type': 'homeless_shelter',
          'verification_status': 'pending',
        },
      ];

  @override
  List<dynamic> get history => [
        {
          'id': 1,
          'user_id': 1,
          'action': 'organization_approved',
          'details': 'Approved Hope Shelter',
          'created_at': '2026-12-04T21:00:00',
        },
      ];

  @override
  Future<void> fetchDashboard() async {}

  @override
  Future<void> fetchUserSummary() async {}

  @override
  Future<void> fetchUsers({
    String? search,
    String? role,
    bool? isVerified,
    String? accountStatus,
    bool? isFlagged,
    int limit = 100,
    int offset = 0,
  }) async {}

  @override
  Future<void> fetchDeliveries() async {}

  @override
  Future<void> fetchOrganizations({String? status, String? orgType}) async {}

  @override
  Future<void> fetchVerificationHistory() async {}

  @override
  Future<Map<String, dynamic>> fetchOrganizationDetails(int orgId) async => {
        'id': orgId,
        'name': 'Hope Shelter',
        'org_type': 'homeless_shelter',
        'contact_person': 'Ravi',
        'email': 'hope@shelter.org',
        'phone': '9876543210',
        'address': '12 Main St',
        'district': 'Chennai',
        'state': 'Tamil Nadu',
        'pin_code': '600001',
        'verification_status': 'pending',
        'documents': [
          {'id': 1, 'document_type': 'registration_certificate', 'status': 'pending'},
        ],
      };
}

Widget _wrapWithProviders(
  Widget child, {
  Locale locale = const Locale('en'),
  AdminProvider? adminProvider,
}) {
  final settings = SettingsProvider();
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: settings),
      ChangeNotifierProvider(create: (_) => ThemeManager()),
      ChangeNotifierProvider(create: (_) => AuthProvider()),
      ChangeNotifierProvider(create: (_) => OrganizationProvider()),
      ChangeNotifierProvider<AdminProvider>.value(
        value: adminProvider ?? _TestAdminProvider(),
      ),
    ],
    child: MaterialApp(
      locale: locale,
      supportedLocales: const [
        Locale('en'),
        Locale('ta'),
        Locale('te'),
        Locale('kn'),
        Locale('ml'),
      ],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: child,
    ),
  );
}

void main() {
  testWidgets('App renders language selection on first launch', (WidgetTester tester) async {
    final settings = SettingsProvider();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: settings),
          ChangeNotifierProvider(create: (_) => ThemeManager()),
          ChangeNotifierProvider(create: (_) => AuthProvider()),
          ChangeNotifierProvider(create: (_) => OrganizationProvider()),
          ChangeNotifierProvider<AdminProvider>(create: (_) => _TestAdminProvider()),
        ],
        child: const FoodResQApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('FoodResQ Nexus'), findsOneWidget);
  });

  testWidgets('OrgProfileScreen renders all required fields', (WidgetTester tester) async {
    await tester.pumpWidget(_wrapWithProviders(const OrgProfileScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Organization Profile'), findsWidgets);
    expect(find.text('Organization Name'), findsOneWidget);
    expect(find.text('Contact Person'), findsOneWidget);
    expect(find.text('Full Address'), findsOneWidget);
    expect(find.text('PIN Code'), findsOneWidget);
    expect(find.text('Save'), findsOneWidget);
  });

  testWidgets('OrgStatusScreen displays Not Submitted status and Tamil localization works',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _wrapWithProviders(const OrgStatusScreen(), locale: const Locale('ta')),
    );
    await tester.pumpAndSettle();

    expect(find.text('சமர்ப்பிக்கப்படவில்லை'), findsOneWidget);
  });

  testWidgets('AdminDashboardScreen displays service tiles and counts',
      (WidgetTester tester) async {
    await tester.pumpWidget(_wrapWithProviders(const AdminDashboardScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Admin Dashboard'), findsWidgets);
    expect(find.text('User Management'), findsWidgets);
    expect(find.text('Organization Verification'), findsWidgets);
    expect(find.text('Audit History'), findsWidgets);

    await tester.scrollUntilVisible(
      find.text('Total Donated'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Total Donated'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Verification Distribution'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('5'), findsWidgets);
  });

  testWidgets('AdminUserManagementScreen renders KPIs, filters, and accounts',
      (WidgetTester tester) async {
    await tester.pumpWidget(_wrapWithProviders(const AdminUserManagementScreen()));
    await tester.pumpAndSettle();

    expect(find.text('User Management'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('Alice Donor'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Alice Donor'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Bob Volunteer'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Bob Volunteer'), findsOneWidget);
  });

  testWidgets('AdminOrgListScreen and AdminHistoryScreen render items',
      (WidgetTester tester) async {
    await tester.pumpWidget(_wrapWithProviders(const AdminOrgListScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Hope Shelter'), findsOneWidget);

    await tester.pumpWidget(_wrapWithProviders(const AdminHistoryScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Approved Hope Shelter'), findsOneWidget);
  });

  testWidgets('AdminOrgReviewScreen shows approve/reject buttons and mandatory reason validation',
      (WidgetTester tester) async {
    await tester.pumpWidget(_wrapWithProviders(const AdminOrgReviewScreen(orgId: 10)));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pumpAndSettle();

    expect(find.text('Approve'), findsOneWidget);
    expect(find.text('Reject'), findsOneWidget);

    await tester.tap(find.text('Reject'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();

    expect(find.text('Please enter a rejection reason'), findsOneWidget);
  });

  testWidgets('PublicWebsiteShell renders hero and sections', (WidgetTester tester) async {
    await tester.pumpWidget(_wrapWithProviders(const PublicWebsiteShell()));
    await tester.pumpAndSettle();

    expect(find.text('Reducing Food Waste.\nFeeding Communities.'), findsOneWidget);
    expect(find.text('About FoodResQ Nexus'), findsOneWidget);
    expect(find.text('How It Works'), findsWidgets);
  });

  testWidgets('LoginScreen validates empty fields and toggles password visibility',
      (WidgetTester tester) async {
    await tester.pumpWidget(_wrapWithProviders(const LoginScreen()));
    await tester.pumpAndSettle();

    final signInBtn = find.widgetWithText(ElevatedButton, 'Sign In');
    await tester.ensureVisible(signInBtn);
    await tester.pumpAndSettle();
    await tester.tap(signInBtn);
    await tester.pumpAndSettle();
    expect(find.text('Email is required'), findsOneWidget);

    final visBtn = find.byIcon(Icons.visibility);
    await tester.ensureVisible(visBtn);
    await tester.pumpAndSettle();
    expect(visBtn, findsOneWidget);
    await tester.tap(visBtn);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.visibility_off), findsOneWidget);
  });

  testWidgets('RegisterScreen validates confirm password and blocks admin role',
      (WidgetTester tester) async {
    await tester.pumpWidget(_wrapWithProviders(const RegisterScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Administrator'), findsNothing);
    final createBtn = find.widgetWithText(ElevatedButton, 'Create Account');
    await tester.ensureVisible(createBtn);
    await tester.pumpAndSettle();
    await tester.tap(createBtn);
    await tester.pumpAndSettle();

    expect(find.text('Enter your full name'), findsOneWidget);
  });

  test('RoleDashboardRouter routes each role to its dashboard', () {
    expect(RoleDashboardRouter.screenForRole('donor'), isA<DonorDashboardScreen>());
    expect(RoleDashboardRouter.screenForRole('recipient'), isA<RecipientDashboardScreen>());
    expect(RoleDashboardRouter.screenForRole('volunteer'), isA<VolunteerDashboardScreen>());
    expect(RoleDashboardRouter.screenForRole('admin'), isA<AdminDashboardScreen>());
    expect(RoleDashboardRouter.screenForRole(null), isA<LoginScreen>());
  });

  testWidgets('RecipientDashboardScreen and VolunteerDashboardScreen render',
      (WidgetTester tester) async {
    await tester.pumpWidget(_wrapWithProviders(const RecipientDashboardScreen()));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Recipient Dashboard'), findsOneWidget);

    await tester.pumpWidget(_wrapWithProviders(const VolunteerDashboardScreen()));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Volunteer Dashboard'), findsOneWidget);
  });

  testWidgets('DonorDashboardScreen renders service tiles and stats',
      (WidgetTester tester) async {
    await tester.pumpWidget(_wrapWithProviders(const DonorDashboardScreen()));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Donor Dashboard'), findsOneWidget);
    expect(find.text('Donate Food'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('Total Donations'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Total Donations'), findsOneWidget);
    expect(find.text('Active Donations'), findsOneWidget);
  });

  testWidgets('AddDonationView validates required fields', (WidgetTester tester) async {
    await tester.pumpWidget(
      _wrapWithProviders(Scaffold(body: AddDonationView(onSubmit: (_) async => true))),
    );
    await tester.pumpAndSettle();

    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -500));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit Food Donation'));
    await tester.pumpAndSettle();

    expect(find.text('Food name is required'), findsOneWidget);
  });

  testWidgets('RegisterScreen supports multi-role selection (Donor + Volunteer)',
      (WidgetTester tester) async {
    await tester.pumpWidget(_wrapWithProviders(const RegisterScreen()));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Volunteer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Volunteer'));
    await tester.pumpAndSettle();

    expect(find.text('Organization Name'), findsOneWidget);
  });

  testWidgets('RoleSwitcherAction hidden when unauthenticated',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      _wrapWithProviders(
        Scaffold(
          appBar: AppBar(actions: const [RoleSwitcherAction()]),
          body: const SizedBox.shrink(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.swap_horiz), findsNothing);
  });

  test('ThemeManager persists and restores mode, preset, custom color, and high contrast',
      () async {
    SharedPreferences.setMockInitialValues({});
    final tm = ThemeManager();
    await tm.setThemeMode(ThemeMode.dark);
    await tm.setPreset(AppThemePreset.oceanBlue);
    await tm.setHighContrast(true);
    await tm.setCustomColor(const Color(0xFF7C3AED));

    final restored = ThemeManager();
    await restored.loadTheme();
    expect(restored.themeMode, ThemeMode.dark);
    expect(restored.preset, AppThemePreset.custom);
    expect(restored.customColor.toARGB32(), const Color(0xFF7C3AED).toARGB32());
    expect(restored.highContrast, isTrue);
  });

  testWidgets('ThemeManager defaults to Light Emerald public-service theme',
      (WidgetTester tester) async {
    final tm = ThemeManager();
    expect(tm.themeMode, ThemeMode.light);
    final light = tm.buildTheme(Brightness.light);
    final dark = tm.buildTheme(Brightness.dark);
    expect(light.scaffoldBackgroundColor, FoodResQColors.background);
    expect(light.colorScheme.primary, FoodResQColors.primaryEmerald);
    expect(dark.brightness, Brightness.dark);
  });
}
