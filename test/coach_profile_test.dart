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

MockClient _buildCloudMockClient() {
  return MockClient((http.Request request) async {
    if (request.method == 'GET' &&
        request.url.path == '/api/v1/player/coaches') {
      return http.Response(
        jsonEncode({
          'items': [
            {
              'id': _kavinUuid,
              'name': 'Kavin',
              'display_name': 'Coach Kavin',
              'coach_code': 'KV-101',
              'specialization': 'Fast Bowling & Pace Analysis',
              'experience_years': 4,
              'bio': '',
              'profile_image_url': null,
              'average_rating': 4.8,
            },
            {
              'id': _kesavUuid,
              'name': 'kesav',
              'display_name': 'Coach Kesav',
              'coach_code': 'KS-202',
              'specialization': 'Batting Biomechanics',
              'experience_years': 6,
              'bio': 'Cloud batting specialist bio',
              'profile_image_url': null,
              'average_rating': 4.6,
            },
          ],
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
    'CoachLoginScreen loads cloud coaches and signs in without hardcoded Coach Ken mock data',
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

      expect(find.text('CLOUD COACH ACCOUNT (ADMIN PANEL)'), findsOneWidget);
      expect(find.textContaining('Coach Kavin'), findsWidgets);

      // Switch to Coach Kesav in dropdown, then sign in
      await tester.tap(find.byType(DropdownButton<ApprovedCoachSummary>));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Coach Kesav').last);
      await tester.pumpAndSettle();

      final signInFinder = find.text('SIGN IN TO COACH PORTAL');
      await tester.ensureVisible(signInFinder);
      await tester.pumpAndSettle();
      await tester.tap(signInFinder);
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
    'Coach can fill and persist Bio, Sessions, Fee Packages, and Awards per coach ID',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({'is_logged_in': true});
      final api = ReviewApi(
        client: _buildCloudMockClient(),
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

      // 1. Edit Profile & Bio
      final editProfileBtn = find.text('EDIT PROFILE & BIO');
      await tester.ensureVisible(editProfileBtn);
      await tester.pumpAndSettle();
      await tester.tap(editProfileBtn);
      await tester.pumpAndSettle();

      expect(find.text('EDIT COACH PROFILE & BIO'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'e.g., HexGen Cricket Arena'),
        'HexGen Pace Lab',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'e.g., BCCI Level-2, AI Pose Certified'),
        'ICC Level-2 Pace',
      );
      await tester.enterText(
        find.widgetWithText(
            TextField, 'Describe your coaching experience and philosophy...'),
        'Focused on bowling wrist alignment and front-foot brace.',
      );
      final saveProfileBtn = find.text('SAVE PROFILE DETAILS');
      await tester.ensureVisible(saveProfileBtn);
      await tester.pumpAndSettle();
      await tester.tap(saveProfileBtn);
      await tester.pumpAndSettle();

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
      expect(persisted.availability, 'Tue - Sun • 5:30 AM - 9:00 AM');
      expect(persisted.feePackages.length, 1);
      expect(persisted.feePackages.first.title, 'Pace Mechanics Audit');
      expect(persisted.awards, ['NCA Pace Mentor 2025']);
    },
  );
}
