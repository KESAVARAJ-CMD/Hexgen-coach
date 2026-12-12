import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hexgen_booking/core/network/review_api.dart';
import 'package:hexgen_booking/features/coach/coach_dashboard_screen.dart';
import 'package:hexgen_booking/features/coach/coach_login_screen.dart';
import 'package:hexgen_booking/models/coach_profile_data.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _kavinUuid = 'fbc0fe8f-61b2-5978-ac6d-9aebbb695635';
const _kesavUuid = '8f7348ab-1111-4111-8111-111111111111';
const _newCoachUuid = '99999999-2222-4222-8222-222222222222';
const _appUuid = 'aaaa1111-bbbb-4ccc-8ddd-eeeeeeeeeeee';

MockClient _buildCloudMockClient({
  bool approveOnSecondStatusCheck = false,
  void Function(Map<String, dynamic> body)? onLoginBody,
  void Function(Map<String, dynamic> body)? onSignupBody,
  void Function(Map<String, dynamic> body, String? authHeader)? onProfileUpdate,
}) {
  int statusCalls = 0;

  final kavinProfile = <String, dynamic>{
    'id': _kavinUuid,
    'name': 'Kavin',
    'display_name': 'Coach Kavin',
    'coach_code': 'KV-101',
    'phone': '9876543210',
    'email': 'kavin@hexgen.in',
    'specialization': 'Fast Bowling & Pace Analysis',
    'experience_years': 4,
    'bio': '',
    'coaching_philosophy': '',
    'profile_image_url': null,
    'average_rating': 4.8,
  };

  final kesavProfile = <String, dynamic>{
    'id': _kesavUuid,
    'name': 'kesav',
    'display_name': 'Coach Kesav',
    'coach_code': 'KS-202',
    'specialization': 'Batting Biomechanics',
    'experience_years': 6,
    'bio': 'Cloud batting specialist bio',
    'coaching_philosophy': 'Balance and alignment first.',
    'profile_image_url': null,
    'average_rating': 4.6,
  };

  final saranProfile = <String, dynamic>{
    'id': _newCoachUuid,
    'name': 'Saran Raj',
    'display_name': 'Coach Saran',
    'coach_code': 'SR-303',
    'phone': '9123456780',
    'email': 'saran@hexgen.in',
    'specialization': 'Spin & Drift Mechanics',
    'experience_years': 7,
    'bio': 'Off-spin drift & release coach.',
    'profile_image_url': null,
    'average_rating': 0,
  };

  return MockClient((http.Request request) async {
    if (request.method == 'GET' &&
        request.url.path == '/api/v1/player/coaches') {
      return http.Response(
        jsonEncode({
          'items': [kavinProfile, kesavProfile],
        }),
        200,
      );
    }

    if (request.method == 'GET' &&
        request.url.path == '/api/v1/player/coaches/$_kavinUuid') {
      return http.Response(jsonEncode(kavinProfile), 200);
    }

    if (request.method == 'GET' &&
        request.url.path == '/api/v1/player/coaches/$_kesavUuid') {
      return http.Response(jsonEncode(kesavProfile), 200);
    }

    if (request.method == 'POST' && request.url.path == '/api/v1/coach/login') {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      onLoginBody?.call(body);
      final phone = (body['phone'] ?? '').toString();
      if (phone == '9123456780') {
        return http.Response(
          jsonEncode({
            'access_token': 'saran-jwt-token',
            'token_type': 'bearer',
            'expires_in': 3600,
            'coach_id': _newCoachUuid,
          }),
          200,
        );
      }
      return http.Response(
        jsonEncode({
          'access_token': 'kavin-jwt-token',
          'token_type': 'bearer',
          'expires_in': 3600,
          'coach_id': _kavinUuid,
        }),
        200,
      );
    }

    if (request.method == 'GET' &&
        request.url.path == '/api/v1/coach/profile') {
      final auth = request.headers['Authorization'] ?? '';
      if (auth.contains('saran-jwt-token')) {
        return http.Response(jsonEncode(saranProfile), 200);
      }
      if (auth.contains('kavin-jwt-token')) {
        return http.Response(jsonEncode(kavinProfile), 200);
      }
      return http.Response(jsonEncode({'detail': 'Unauthorized'}), 401);
    }

    if (request.method == 'PUT' &&
        request.url.path == '/api/v1/coach/profile') {
      final auth = request.headers['Authorization'] ?? '';
      final target = auth.contains('saran-jwt-token') ? saranProfile : kavinProfile;
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      onProfileUpdate?.call(body, auth);
      for (final key in const [
        'display_name',
        'bio',
        'specialization',
        'experience_years',
        'coaching_philosophy',
        'academy_name',
        'specializations',
        'certifications',
        'availability',
        'target_athletes',
        'session_formats',
        'coaching_locations',
        'fee_packages',
        'awards',
      ]) {
        if (body.containsKey(key)) {
          target[key] = body[key];
        }
      }
      return http.Response(jsonEncode(target), 200);
    }

    if (request.method == 'POST' &&
        request.url.path == '/api/v1/coach-applications') {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      onSignupBody?.call(body);
      return http.Response(
        jsonEncode({
          'application_id': _appUuid,
          'application_status': 'pending',
          'submitted_at': '2026-12-09T11:20:00Z',
          'message': 'Your application is being processed.',
        }),
        201,
      );
    }

    if (request.method == 'GET' &&
        request.url.path == '/api/v1/coach-applications/$_appUuid/status') {
      statusCalls++;
      if (!approveOnSecondStatusCheck || statusCalls == 1) {
        return http.Response(
          jsonEncode({
            'application_id': _appUuid,
            'application_status': 'pending',
            'submitted_at': '2026-12-09T11:20:00Z',
            'updated_at': '2026-12-09T11:21:00Z',
          }),
          200,
        );
      }
      return http.Response(
        jsonEncode({
          'application_id': _appUuid,
          'application_status': 'approved',
          'submitted_at': '2026-12-09T11:20:00Z',
          'updated_at': '2026-12-09T11:25:00Z',
        }),
        200,
      );
    }

    if (request.method == 'GET' &&
        request.url.path == '/api/v1/coach/review-requests') {
      return http.Response(
        jsonEncode({
          'items': [
            {
              'id': 'req-1',
              'player_id': 1,
              'player_name': 'Seenu',
              'coach_id': _kavinUuid,
              'coach_name': 'Kavin',
              'topic': 'Footwork',
              'question': 'Check front foot stride',
              'status': 'pending',
              'created_at': '2026-12-09T10:00:00Z',
            },
            {
              'id': 'req-2',
              'player_id': 2,
              'player_name': 'Arjun',
              'coach_id': _kavinUuid,
              'coach_name': 'Kavin',
              'topic': 'Cover Drive',
              'question': 'High elbow check',
              'status': 'published',
              'strength': 'Solid base',
              'focus': 'Keep head still',
              'notes': 'Good improvement',
              'drill': 'Cone drive drill',
              'created_at': '2026-12-08T10:00:00Z',
              'reviewed_at': '2026-12-08T11:00:00Z',
            },
          ],
        }),
        200,
      );
    }

    return http.Response(jsonEncode({'detail': 'Not found'}), 404);
  });
}

void main() {
  testWidgets(
    'CoachLoginScreen defaults PIN to 1234 and supports mobile sign in',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final api = ReviewApi(
        client: _buildCloudMockClient(),
        baseUrl: 'https://webapi.hexgen.in',
        coachId: _kavinUuid,
        demoKey: 'local-test-key',
      );
      addTearDown(api.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: CoachLoginScreen(reviewApi: api),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Coach Sign In'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, '1234'), findsOneWidget);
    },
  );

  testWidgets(
    'Coach Sign In with mobile number and PIN hits /api/v1/coach/login and loads /api/v1/coach/profile',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      Map<String, dynamic>? capturedLogin;

      final api = ReviewApi(
        client: _buildCloudMockClient(
          onLoginBody: (body) => capturedLogin = body,
        ),
        baseUrl: 'https://webapi.hexgen.in',
        coachId: _kavinUuid,
        demoKey: 'local-test-key',
      );
      addTearDown(api.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: CoachLoginScreen(reviewApi: api),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g. 9876543210'),
        '9876543210',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter 4-digit PIN'),
        '1234',
      );

      final signInFinder = find.text('SIGN IN TO COACH PORTAL');
      await tester.ensureVisible(signInFinder);
      await tester.pumpAndSettle();
      await tester.tap(signInFinder);
      await tester.pumpAndSettle();

      expect(capturedLogin!['phone'], '9876543210');
      expect(capturedLogin!['pin'], '1234');
      expect(find.byType(CoachDashboardScreen), findsOneWidget);

      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();

      expect(find.text('Coach Kavin'), findsOneWidget);
      expect(find.text('9876543210 • kavin@hexgen.in'), findsOneWidget);
    },
  );

  testWidgets(
    'New Coach Sign Up posts strict CoachApplicationCreate to /api/v1/coach-applications, polls status, and auto-signs in once approved',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      Map<String, dynamic>? capturedSignup;

      final api = ReviewApi(
        client: _buildCloudMockClient(
          approveOnSecondStatusCheck: true,
          onSignupBody: (body) => capturedSignup = body,
        ),
        baseUrl: 'https://webapi.hexgen.in',
        coachId: _newCoachUuid,
        demoKey: 'local-test-key',
      );
      addTearDown(api.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: CoachLoginScreen(reviewApi: api),
        ),
      );
      await tester.pumpAndSettle();

      // Switch to New Coach Sign Up tab
      await tester.tap(find.text('NEW COACH SIGN UP'));
      await tester.pumpAndSettle();

      expect(find.text('New Coach Application'), findsOneWidget);

      Future<void> enter(String hint, String value) async {
        final field = find.widgetWithText(TextFormField, hint);
        await tester.ensureVisible(field);
        await tester.pumpAndSettle();
        await tester.enterText(field, value);
        await tester.pumpAndSettle();
      }

      await enter('e.g. Kavin Kumar', 'Saran Raj');
      await enter('e.g. coach@hexgen.in', 'saran@hexgen.in');
      await enter('e.g. 9876543210', '9123456780');

      final submitBtn = find.text('SUBMIT APPLICATION TO ADMIN');
      await tester.ensureVisible(submitBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      // Verify CoachApplicationCreate payload with default 1234 PIN
      expect(capturedSignup!['full_name'], 'Saran Raj');
      expect(capturedSignup!['email'], 'saran@hexgen.in');
      expect(capturedSignup!['mobile_number'], '9123456780');
      expect(capturedSignup!['pin'], '1234');

      // Should now display Pending Admin Approval card with application_id
      expect(find.text('PENDING ADMIN APPROVAL'), findsOneWidget);
      expect(find.text('Saran Raj'), findsOneWidget);
      expect(find.text(_appUuid), findsOneWidget);

      // First status check -> still pending
      await tester.tap(find.text('CHECK APPROVAL STATUS'));
      await tester.pumpAndSettle();
      expect(find.text('PENDING ADMIN APPROVAL'), findsOneWidget);

      // Second status check -> Admin approved! Auto logs in and opens Dashboard
      await tester.tap(find.text('CHECK APPROVAL STATUS'));
      await tester.pumpAndSettle();

      expect(find.byType(CoachDashboardScreen), findsOneWidget);
      ScaffoldMessenger.of(
        tester.element(find.byType(CoachDashboardScreen)),
      ).clearSnackBars();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();

      expect(find.text('Coach Saran'), findsOneWidget);
      expect(find.text('7 Yrs'), findsOneWidget);
      expect(find.text('9123456780 • saran@hexgen.in'), findsOneWidget);
    },
  );

  testWidgets(
    'Coach profile edits sync extended fields via PUT /api/v1/coach/profile and persist locally',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        'is_logged_in': true,
        'coach_access_token': 'kavin-jwt-token',
      });
      final capturedPutBodies = <Map<String, dynamic>>[];
      String? capturedAuthHeader;

      final api = ReviewApi(
        client: _buildCloudMockClient(
          onProfileUpdate: (body, auth) {
            capturedPutBodies.add(body);
            capturedAuthHeader = auth;
          },
        ),
        baseUrl: 'https://webapi.hexgen.in',
        coachId: _kavinUuid,
        demoKey: 'local-test-key',
      );
      addTearDown(api.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: CoachDashboardScreen(
            initialIndex: 2,
            coachId: _kavinUuid,
            coachName: 'Kavin',
            accessToken: 'kavin-jwt-token',
            reviewApi: api,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify live review counts and cloud stats for Kavin
      expect(find.text('Coach Kavin'), findsOneWidget);
      expect(find.text('4 Yrs'), findsOneWidget);
      expect(find.text('4.8★'), findsOneWidget);
      expect(find.text('1'), findsWidgets); // 1 Pending & 1 Published Review

      // 1. Edit Profile & Bio (syncs to PUT /api/v1/coach/profile)
      final editProfileBtn = find.text('EDIT PROFILE & BIO');
      await tester.ensureVisible(editProfileBtn);
      await tester.pumpAndSettle();
      await tester.tap(editProfileBtn);
      await tester.pumpAndSettle();

      expect(find.text('EDIT COACH PROFILE & BIO'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'e.g., Fast Bowling & Pace Analysis'),
        'Fast Bowling & Biomechanics',
      );
      await tester.enterText(
        find.widgetWithText(
            TextField, 'e.g., Blending biomechanical precision with match awareness'),
        'Precision movement before pace.',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'e.g., 5'),
        '6',
      );
      await tester.enterText(
        find.widgetWithText(
            TextField, 'Describe your coaching experience and philosophy...'),
        'Focused on bowling wrist alignment and front-foot brace.',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'e.g., HexGen Cricket Arena'),
        'HexGen Pace Lab',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'e.g., BCCI Level-2, AI Pose Certified'),
        'ICC Level-2 Pace',
      );

      final saveProfileBtn = find.text('SAVE PROFILE DETAILS');
      await tester.ensureVisible(saveProfileBtn);
      await tester.pumpAndSettle();
      await tester.tap(saveProfileBtn);
      await tester.pumpAndSettle();

      // Verify exact strict CoachPublicProfileUpdate JSON sent to cloud
      expect(capturedAuthHeader, 'Bearer kavin-jwt-token');
      expect(capturedPutBodies.last, {
        'display_name': 'Coach Kavin',
        'bio': 'Focused on bowling wrist alignment and front-foot brace.',
        'specialization': 'Fast Bowling & Biomechanics',
        'experience_years': 6,
        'coaching_philosophy': 'Precision movement before pace.',
        'academy_name': 'HexGen Pace Lab',
        'specializations': <String>[],
        'certifications': ['ICC Level-2 Pace'],
      });

      expect(find.textContaining('HexGen Pace Lab'), findsOneWidget);
      expect(find.text('ICC LEVEL-2 PACE'), findsOneWidget);
      expect(
        find.text('Focused on bowling wrist alignment and front-foot brace.'),
        findsOneWidget,
      );

      // 2. Fill About the Sessions
      final scrollable = find.byType(Scrollable).first;
      final sessionFillFinder = find.text('FILL').first;
      await tester.scrollUntilVisible(
        sessionFillFinder,
        250,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      await tester.tap(sessionFillFinder);
      await tester.pumpAndSettle();

      expect(find.text('ABOUT THE SESSIONS'), findsOneWidget);
      final availField = find.widgetWithText(TextField, 'e.g., Mon - Sat • 6:00 AM - 8:00 PM');
      await tester.ensureVisible(availField);
      await tester.pumpAndSettle();
      await tester.enterText(availField, 'Tue - Sun • 5:30 AM - 9:00 AM');

      final targetField = find.widgetWithText(TextField, 'e.g., U-15, U-19, Senior Club Batters');
      await tester.ensureVisible(targetField);
      await tester.pumpAndSettle();
      await tester.enterText(targetField, 'U-17 & State Pace Bowlers');

      final saveSessionsBtn = find.text('SAVE SESSION DETAILS');
      await tester.dragFrom(const Offset(400, 500), const Offset(0, -400));
      await tester.pumpAndSettle();
      await tester.dragFrom(const Offset(400, 500), const Offset(0, -400));
      await tester.pumpAndSettle();
      await tester.tap(saveSessionsBtn);
      await tester.pumpAndSettle();

      final sessionPut = capturedPutBodies.firstWhere((p) => p.containsKey('availability'));
      expect(sessionPut, {
        'availability': 'Tue - Sun • 5:30 AM - 9:00 AM',
        'target_athletes': 'U-17 & State Pace Bowlers',
        'session_formats': null,
        'coaching_locations': null,
      });

      expect(find.text('Tue - Sun • 5:30 AM - 9:00 AM'), findsOneWidget);
      expect(find.text('U-17 & State Pace Bowlers'), findsOneWidget);

      // 3. Add Fee Package
      final addFeeFinder = find.text('ADD');
      await tester.scrollUntilVisible(
        addFeeFinder,
        250,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      await tester.tap(addFeeFinder);
      await tester.pumpAndSettle();

      expect(find.text('ADD FEE PACKAGE'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'e.g., Video Delivery Review'),
        'Pace Mechanics Audit',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'e.g., ₹799 / Review'),
        '₹999 / Session',
      );
      await tester.enterText(
        find.widgetWithText(
            TextField, 'Frame-by-frame pose breakdown\nCustom drill routine'),
        'Release speed check\nRun-up rhythm plan',
      );
      final addPkgBtn = find.text('ADD PACKAGE').last;
      await tester.ensureVisible(addPkgBtn);
      await tester.pumpAndSettle();
      await tester.tap(addPkgBtn);
      await tester.pumpAndSettle();

      expect(capturedPutBodies.last, {
        'fee_packages': [
          {
            'title': 'Pace Mechanics Audit',
            'tag': 'PACKAGE',
            'price': '₹999 / Session',
            'features': ['Release speed check', 'Run-up rhythm plan'],
            'is_highlighted': true,
          },
        ],
      });

      expect(find.text('Pace Mechanics Audit'), findsOneWidget);
      expect(find.text('₹999 / Session'), findsOneWidget);

      // 4. Fill Awards
      final awardsFillFinder = find.text('FILL').last;
      await tester.scrollUntilVisible(
        awardsFillFinder,
        250,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      await tester.tap(awardsFillFinder);
      await tester.pumpAndSettle();

      expect(find.text('AWARDS & RECOGNITIONS'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(
            TextField, 'BCCI Level-2 Certified Coach\nState League Coach (2024)'),
        'NCA Pace Mentor 2025',
      );
      final saveAwardsBtn = find.text('SAVE AWARDS');
      await tester.ensureVisible(saveAwardsBtn);
      await tester.pumpAndSettle();
      await tester.tap(saveAwardsBtn);
      await tester.pumpAndSettle();

      expect(capturedPutBodies.last, {
        'awards': ['NCA Pace Mentor 2025'],
      });

      expect(find.text('NCA Pace Mentor 2025'), findsOneWidget);

      // Verify persistence in SharedPreferences for Kavin's coach UUID
      final persisted = await CoachProfileStorage.loadForCoach(
        coachId: _kavinUuid,
        fallbackName: 'Kavin',
        fallbackAcademy: '',
      );
      expect(persisted.academyName, 'HexGen Pace Lab');
      expect(persisted.certifications, ['ICC Level-2 Pace']);
      expect(persisted.cloudSpecialization, 'Fast Bowling & Biomechanics');
      expect(persisted.tagline, 'Precision movement before pace.');
      expect(persisted.experienceYears, 6);
      expect(persisted.availability, 'Tue - Sun • 5:30 AM - 9:00 AM');
      expect(persisted.feePackages.length, 1);
      expect(persisted.feePackages.first.title, 'Pace Mechanics Audit');
      expect(persisted.awards, ['NCA Pace Mentor 2025']);
    },
  );

  testWidgets(
    'New Coach Sign Up collects extended profile draft, posts strict 4-field application, and auto-syncs draft after approval',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      Map<String, dynamic>? capturedSignup;
      String? capturedAuthHeader;

      final api = ReviewApi(
        client: _buildCloudMockClient(
          approveOnSecondStatusCheck: true,
          onSignupBody: (body) => capturedSignup = body,
          onProfileUpdate: (body, auth) {
            capturedAuthHeader = auth;
          },
        ),
        baseUrl: 'https://webapi.hexgen.in',
        coachId: _newCoachUuid,
        demoKey: 'local-test-key',
      );
      addTearDown(api.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: CoachLoginScreen(reviewApi: api),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('NEW COACH SIGN UP'));
      await tester.pumpAndSettle();

      Future<void> enter(String hint, String value) async {
        final field = find.widgetWithText(TextFormField, hint);
        await tester.ensureVisible(field);
        await tester.pumpAndSettle();
        await tester.enterText(field, value);
      }

      // Required credentials & Phase 1 initial profile fields
      await enter('e.g. Kavin Kumar', 'Saran Raj');
      await enter('e.g. coach@hexgen.in', 'saran@hexgen.in');
      await enter('e.g. 9876543210', '9123456780');
      await enter('e.g. Plot 18, 5th Avenue, Anna Nagar, Chennai', 'Plot 18, Anna Nagar, Chennai');
      await enter('e.g. Fast Bowling & Pace Analysis', 'Wrist Spin & Drift');
      await enter('e.g. 5', '8');
      await enter('e.g. HexGen Cricket Arena', 'HexGen Spin Academy');
      await enter('e.g. BCCI Level-2, AI Pose Certified', 'BCCI Level-2 Spin');

      final submitBtn = find.text('SUBMIT APPLICATION TO ADMIN');
      await tester.ensureVisible(submitBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      // Application payload sent to /api/v1/coach-applications includes credentials & Phase 1 fields
      expect(capturedSignup!['full_name'], 'Saran Raj');
      expect(capturedSignup!['email'], 'saran@hexgen.in');
      expect(capturedSignup!['mobile_number'], '9123456780');
      expect(capturedSignup!['pin'], '1234');
      expect(capturedSignup!['specialization'], 'Wrist Spin & Drift');
      expect(capturedSignup!['academy_name'], 'HexGen Spin Academy');

      // Poll once -> still pending
      await tester.tap(find.text('CHECK APPROVAL STATUS'));
      await tester.pumpAndSettle();
      expect(find.text('PENDING ADMIN APPROVAL'), findsOneWidget);

      // Poll twice -> approved -> auto-login and opens Dashboard
      await tester.tap(find.text('CHECK APPROVAL STATUS'));
      await tester.pumpAndSettle();

      expect(capturedAuthHeader, 'Bearer saran-jwt-token');
      expect(find.byType(CoachDashboardScreen), findsOneWidget);
    },
  );

  test(
    'ApprovedCoachSummary & CoachProfileData parse subscription, assigned arenas, admin notes, and detailed statuses',
    () {
      final summary = ApprovedCoachSummary.fromJson({
        'id': _kavinUuid,
        'name': 'Coach Kavin',
        'status': 'ON_HOLD',
        'missing_info_note': 'Upload BCCI Level 2 Certificate scan',
        'rejection_reason': null,
        'rejected_by': null,
        'assigned_franchise_ids': ['f1', 'f2'],
        'assigned_franchises': [
          {
            'id': 'f1',
            'name': 'HexGen Chennai Turf Arena',
            'city': 'Chennai',
          },
          {
            'id': 'f2',
            'name': 'HexGen Velachery Nets',
            'city': 'Chennai',
          },
        ],
        'subscription_plan': 'Academy Head Coach Tier',
        'subscription_status': 'ACTIVE',
        'subscription_expires_on': '31 Dec 2026',
        'sessions_remaining': 38,
        'subscription_price': 7500,
      });

      final profile = const CoachProfileData(
        coachId: _kavinUuid,
        name: 'Kavin',
      ).mergeCloudSummary(summary, preferCloud: true);

      expect(profile.accountStatus, 'ON_HOLD');
      expect(profile.missingInfoNote, 'Upload BCCI Level 2 Certificate scan');
      expect(profile.assignedFranchiseIds, ['f1', 'f2']);
      expect(profile.assignedFranchises, hasLength(2));
      expect(profile.assignedFranchises.first.name, 'HexGen Chennai Turf Arena');
      expect(profile.subscriptionPlan, 'Academy Head Coach Tier');
      expect(profile.subscriptionStatus, 'ACTIVE');
      expect(profile.subscriptionExpiresOn, '31 Dec 2026');
      expect(profile.sessionsRemaining, 38);
      expect(profile.subscriptionPrice, 7500);
      expect(profile.hasSubscriptionInfo, isTrue);
      expect(profile.hasAssignedArenas, isTrue);
      expect(profile.hasAdminNotice, isTrue);

      final roundTrip = CoachProfileData.fromJson(profile.toJson());
      expect(roundTrip.subscriptionPlan, 'Academy Head Coach Tier');
      expect(roundTrip.sessionsRemaining, 38);
      expect(roundTrip.assignedFranchises.last.name, 'HexGen Velachery Nets');
      expect(roundTrip.missingInfoNote, 'Upload BCCI Level 2 Certificate scan');
    },
  );

  testWidgets(
    'CoachLoginScreen displays ON_HOLD request note and DISABLED status on sign-in',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      final mockClient = MockClient((http.Request request) async {
        if (request.method == 'GET' &&
            request.url.path == '/api/v1/player/coaches') {
          return http.Response(jsonEncode({'items': []}), 200);
        }
        if (request.method == 'POST' &&
            request.url.path == '/api/v1/coach/login') {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          final phone = (body['phone'] ?? '').toString();
          if (phone == '9000000001') {
            return http.Response(
              jsonEncode({
                'detail': 'Account is currently on hold.',
                'status': 'ON_HOLD',
                'message': 'Admin requested verification details before approval.',
                'missing_info_note': 'Upload BCCI Level 2 Certificate scan',
              }),
              403,
            );
          }
          return http.Response(
            jsonEncode({
              'detail': {
                'account_status': 'DISABLED',
                'message': 'Your coach account has been disabled by Admin.',
              },
            }),
            403,
          );
        }
        return http.Response(jsonEncode({'detail': 'Not found'}), 404);
      });

      final api = ReviewApi(
        client: mockClient,
        baseUrl: 'https://webapi.hexgen.in',
        demoKey: 'local-test-key',
      );
      addTearDown(api.dispose);

      await tester.pumpWidget(
        MaterialApp(home: CoachLoginScreen(reviewApi: api)),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g. 9876543210'),
        '9000000001',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Enter 4-digit PIN'),
        '1234',
      );
      await tester.ensureVisible(find.text('SIGN IN TO COACH PORTAL'));
      await tester.tap(find.text('SIGN IN TO COACH PORTAL'));
      await tester.pumpAndSettle();

      expect(find.text('ON HOLD — INFO REQUESTED'), findsOneWidget);
      expect(
        find.text('Upload BCCI Level 2 Certificate scan'),
        findsOneWidget,
      );

      await tester.enterText(
        find.widgetWithText(TextFormField, 'e.g. 9876543210'),
        '9000000002',
      );
      await tester.ensureVisible(find.text('SIGN IN TO COACH PORTAL'));
      await tester.tap(find.text('SIGN IN TO COACH PORTAL'));
      await tester.pumpAndSettle();

      expect(find.text('ACCOUNT DISABLED'), findsOneWidget);
      expect(
        find.text('Your coach account has been disabled by Admin.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'CoachDashboardScreen Profile tab displays Retainer Pass, Assigned Arenas, and Admin Notice',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        'coach_access_token': 'kavin-jwt-token',
      });
      final mockClient = MockClient((http.Request request) async {
        if (request.method == 'GET' &&
            request.url.path == '/api/v1/coach/profile') {
          return http.Response(
            jsonEncode({
              'id': _kavinUuid,
              'name': 'Coach Kavin',
              'display_name': 'Coach Kavin',
              'status': 'ON_HOLD',
              'missing_info_note': 'Upload BCCI Level 2 Certificate scan',
              'assigned_franchise_ids': ['f1', 'f2'],
              'assigned_franchises': [
                {
                  'id': 'f1',
                  'name': 'HexGen Chennai Turf Arena',
                  'city': 'Chennai',
                  'address': 'Plot 42, Anna Nagar, Chennai',
                },
                {
                  'id': 'f2',
                  'name': 'HexGen Velachery Nets',
                  'city': 'Chennai',
                },
              ],
              'subscription_plan': 'Academy Head Coach Tier',
              'subscription_status': 'ACTIVE',
              'subscription_expires_on': '31 Dec 2026',
              'sessions_remaining': 38,
              'subscription_price': 7500,
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'items': []}), 200);
      });

      final api = ReviewApi(
        client: mockClient,
        baseUrl: 'https://webapi.hexgen.in',
        coachId: _kavinUuid,
        demoKey: 'local-test-key',
      );
      addTearDown(api.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: CoachDashboardScreen(
            coachName: 'Coach Kavin',
            coachId: _kavinUuid,
            accessToken: 'kavin-jwt-token',
            initialIndex: 2,
            reviewApi: api,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('ON HOLD — ACTION REQUIRED'), findsOneWidget);
      expect(
        find.textContaining('Upload BCCI Level 2 Certificate scan'),
        findsOneWidget,
      );

      final dashScroll = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('Retainer Pass & Quota'),
        200,
        scrollable: dashScroll,
      );
      expect(find.text('Academy Head Coach Tier'), findsOneWidget);
      expect(find.text('38 Reviews Left'), findsOneWidget);
      expect(find.text('Valid till 31 Dec 2026'), findsOneWidget);
      expect(find.text('₹7500 / Plan'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Assigned Franchise Arenas'),
        200,
        scrollable: dashScroll,
      );
      expect(find.text('HexGen Chennai Turf Arena'), findsOneWidget);
      expect(find.text('HexGen Velachery Nets'), findsOneWidget);
    },
  );

  testWidgets(
    'CoachDashboardScreen displays PARTIALLY_APPROVED banner and locks navigation tabs in Restricted Mode',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        'coach_access_token': 'saran-jwt-token',
      });
      final mockClient = MockClient((http.Request request) async {
        if (request.method == 'GET' &&
            request.url.path == '/api/v1/coach/profile') {
          return http.Response(
            jsonEncode({
              'id': _newCoachUuid,
              'name': 'Coach Saran',
              'display_name': 'Coach Saran',
              'status': 'PARTIALLY_APPROVED',
            }),
            200,
          );
        }
        return http.Response(jsonEncode({'items': []}), 200);
      });

      final api = ReviewApi(
        client: mockClient,
        baseUrl: 'https://webapi.hexgen.in',
        coachId: _newCoachUuid,
        demoKey: 'local-test-key',
      );
      addTearDown(api.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: CoachDashboardScreen(
            coachName: 'Coach Saran',
            coachId: _newCoachUuid,
            accessToken: 'saran-jwt-token',
            initialIndex: 0,
            reviewApi: api,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // In restricted mode, forced to Profile tab (Index 3) and shows banner
      expect(find.text('ACCOUNT PARTIALLY APPROVED'), findsOneWidget);
      expect(
        find.textContaining('Your account is partially approved by Admin'),
        findsOneWidget,
      );

      // Tapping restricted tab shows SnackBar warning
      final reviewsTab = find.text('Reviews').last;
      await tester.tap(reviewsTab);
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Account Partially Approved'),
        findsOneWidget,
      );
    },
  );
}
