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
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      onProfileUpdate?.call(body, request.headers['Authorization']);
      if (body['display_name'] != null) {
        kavinProfile['display_name'] = body['display_name'];
      }
      if (body['bio'] != null) {
        kavinProfile['bio'] = body['bio'];
      }
      if (body['specialization'] != null) {
        kavinProfile['specialization'] = body['specialization'];
      }
      if (body['experience_years'] != null) {
        kavinProfile['experience_years'] = body['experience_years'];
      }
      if (body['coaching_philosophy'] != null) {
        kavinProfile['coaching_philosophy'] = body['coaching_philosophy'];
      }
      return http.Response(jsonEncode(kavinProfile), 200);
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
    'CoachLoginScreen quick UUID access loads cloud coaches without hardcoded Coach Ken mock data',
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

      // Open collapsible Approved Coach UUID panel
      final uuidToggle = find.text('USE APPROVED COACH UUID (QUICK ACCESS)');
      await tester.ensureVisible(uuidToggle);
      await tester.pumpAndSettle();
      await tester.tap(uuidToggle);
      await tester.pumpAndSettle();

      expect(find.text('CLOUD COACH ACCOUNT (ADMIN PANEL)'), findsOneWidget);
      expect(find.textContaining('Coach Kavin'), findsWidgets);

      // Switch to Coach Kesav in dropdown, then sign in
      final dropdownFinder = find.byType(DropdownButton<ApprovedCoachSummary>);
      await tester.ensureVisible(dropdownFinder);
      await tester.pumpAndSettle();
      await tester.tap(dropdownFinder);
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Coach Kesav').last);
      await tester.pumpAndSettle();

      final continueBtn = find.text('CONTINUE WITH COACH UUID');
      await tester.ensureVisible(continueBtn);
      await tester.pumpAndSettle();
      await tester.tap(continueBtn);
      await tester.pumpAndSettle();

      expect(find.byType(CoachDashboardScreen), findsOneWidget);

      // Navigate to Profile tab
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();

      expect(find.text('Coach Kesav'), findsOneWidget);
      expect(find.text('CLOUD SYNCED'), findsOneWidget);
      expect(find.text('6 Yrs'), findsOneWidget);
      expect(find.text('4.6★'), findsOneWidget);
      expect(find.text('Cloud batting specialist bio'), findsOneWidget);
      expect(find.text('Balance and alignment first.'), findsOneWidget);
      expect(find.text('Batting Biomechanics'), findsWidgets);

      // Ensure zero hardcoded Coach Ken / fake stats mock values appear
      expect(find.text('Coach Ken'), findsNothing);
      expect(find.text('184'), findsNothing);
      expect(find.text('520+'), findsNothing);
      expect(find.textContaining('TNCA Senior League'), findsNothing);
      expect(find.textContaining('Ranji Trophy'), findsNothing);
      expect(find.textContaining('₹3,499'), findsNothing);

      // Unfilled coach sections prompt coach to Fill / Add
      final scrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('FILL'),
        250,
        scrollable: scrollable,
      );
      expect(find.text('FILL'), findsWidgets);
      await tester.scrollUntilVisible(
        find.text('ADD'),
        250,
        scrollable: scrollable,
      );
      expect(find.text('ADD'), findsOneWidget);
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

      expect(capturedLogin, {'phone': '9876543210', 'pin': '1234'});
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
      }

      await enter('e.g. Kavin Kumar', 'Saran Raj');
      await enter('e.g. coach@hexgen.in', 'saran@hexgen.in');
      await enter('e.g. 9876543210', '9123456780');
      await enter('4 digits', '4321');
      await enter('Re-enter', '4321');

      final submitBtn = find.text('SUBMIT APPLICATION TO ADMIN');
      await tester.ensureVisible(submitBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      // Verify strict CoachApplicationCreate payload (exact 4 fields, no extras)
      expect(capturedSignup, {
        'full_name': 'Saran Raj',
        'email': 'saran@hexgen.in',
        'mobile_number': '9123456780',
        'pin': '4321',
      });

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
    'Coach profile edits sync public fields via PUT /api/v1/coach/profile and persist extended sections locally',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({
        'is_logged_in': true,
        'coach_access_token': 'kavin-jwt-token',
      });
      Map<String, dynamic>? capturedPutBody;
      String? capturedAuthHeader;

      final api = ReviewApi(
        client: _buildCloudMockClient(
          onProfileUpdate: (body, auth) {
            capturedPutBody = body;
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
            initialIndex: 3,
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
      expect(capturedPutBody, {
        'display_name': 'Coach Kavin',
        'bio': 'Focused on bowling wrist alignment and front-foot brace.',
        'specialization': 'Fast Bowling & Biomechanics',
        'experience_years': 6,
        'coaching_philosophy': 'Precision movement before pace.',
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
      await tester.enterText(
        find.widgetWithText(TextField, 'e.g., Mon - Sat • 6:00 AM - 8:00 PM'),
        'Tue - Sun • 5:30 AM - 9:00 AM',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'e.g., U-15, U-19, Senior Club Batters'),
        'U-17 & State Pace Bowlers',
      );
      final saveSessionsBtn = find.text('SAVE SESSION DETAILS');
      await tester.ensureVisible(saveSessionsBtn);
      await tester.pumpAndSettle();
      await tester.tap(saveSessionsBtn);
      await tester.pumpAndSettle();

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
}
