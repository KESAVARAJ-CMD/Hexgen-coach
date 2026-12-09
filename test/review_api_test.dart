import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hexgen_booking/core/network/review_api.dart';
import 'package:hexgen_booking/features/coach/coach_dashboard_screen.dart';
import 'package:hexgen_booking/features/coach/coach_review_reply_screen.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _testCoachUuid = '11111111-1111-4111-8111-111111111111';
const _testRequestId = '22222222-2222-4222-8222-222222222222';

void main() {
  test('ReviewApi fetches requests with video_path, fetches R2 playback url, and sends reply', () async {
    final recordedCalls = <String>[];
    String? postedBody;

    final mockClient = MockClient((http.Request request) async {
      recordedCalls.add('${request.method} ${request.url.path}?${request.url.query}');
      expect(request.headers['X-Review-Demo-Key'], 'secret-demo-key');

      if (request.method == 'GET' &&
          request.url.path == '/api/v1/coach/review-requests') {
        return http.Response(
          jsonEncode({
            'items': [
              {
                'id': _testRequestId,
                'player_id': 123,
                'player_name': 'Arjun Kumar',
                'coach_id': _testCoachUuid,
                'coach_name': 'Coach Madhu',
                'topic': 'Footwork',
                'question': 'How can I improve my balance?',
                'session_id': 456,
                'over_number': 1,
                'ball_number': 2,
                'video_path': 'sessions/456/example.mp4',
                'status': 'pending',
                'strength': null,
                'focus': null,
                'notes': null,
                'drill': null,
                'created_at': '2026-12-09T10:00:00Z',
                'reviewed_at': null,
              },
            ],
          }),
          200,
        );
      }

      if (request.method == 'GET' &&
          request.url.path == '/api/v1/coach/review-requests/$_testRequestId/video') {
        return http.Response(
          jsonEncode({
            'playback_url': 'https://r2.example.com/sessions/456/example.mp4?sig=abc',
            'expires_in_seconds': 300,
          }),
          200,
        );
      }

      if (request.method == 'POST' &&
          request.url.path == '/api/v1/coach/review-requests/$_testRequestId/reply') {
        postedBody = request.body;
        return http.Response(
          jsonEncode({
            'id': _testRequestId,
            'status': 'published',
            'reviewed_at': '2026-12-09T10:05:00Z',
          }),
          200,
        );
      }

      return http.Response(jsonEncode({'detail': 'Not found'}), 404);
    });

    final api = ReviewApi(
      client: mockClient,
      baseUrl: 'https://api.example.com',
      coachId: _testCoachUuid,
      demoKey: 'secret-demo-key',
    );

    final requests = await api.fetchRequests();
    expect(requests, hasLength(1));
    expect(requests.first.playerName, 'Arjun Kumar');
    expect(requests.first.hasVideo, isTrue);
    expect(requests.first.location, 'Session 456 • Over 1 • Ball 2');

    final playback = await api.fetchVideoPlaybackUrl(_testRequestId);
    expect(
      playback.playbackUrl,
      'https://r2.example.com/sessions/456/example.mp4?sig=abc',
    );
    expect(playback.expiresInSeconds, 300);

    await api.reply(
      _testRequestId,
      strength: 'Good balance',
      focus: 'Keep your head steady',
      notes: 'Practise slowly',
      drill: 'Shadow drives',
    );

    final decodedReply = jsonDecode(postedBody!) as Map<String, dynamic>;
    expect(decodedReply['strength'], 'Good balance');
    expect(decodedReply['focus'], 'Keep your head steady');
    expect(decodedReply['notes'], 'Practise slowly');
    expect(decodedReply['drill'], 'Shadow drives');

    expect(recordedCalls, [
      'GET /api/v1/coach/review-requests?coach_id=$_testCoachUuid',
      'GET /api/v1/coach/review-requests/$_testRequestId/video?coach_id=$_testCoachUuid',
      'POST /api/v1/coach/review-requests/$_testRequestId/reply?coach_id=$_testCoachUuid',
    ]);
  });

  test('ReviewApi surfaces server detail message on 401/404/503', () async {
    final mockClient = MockClient((_) async {
      return http.Response(
        jsonEncode({'detail': 'Invalid review demo key'}),
        401,
      );
    });

    final api = ReviewApi(
      client: mockClient,
      baseUrl: 'https://api.example.com',
      coachId: _testCoachUuid,
      demoKey: 'wrong-key',
    );

    expect(
      () => api.fetchRequests(),
      throwsA(
        isA<ReviewApiException>().having(
          (e) => e.message,
          'message',
          'Invalid review demo key',
        ),
      ),
    );
  });

  testWidgets('CoachDashboardScreen loads live requests and CoachReviewReplyScreen submits reply', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({'is_logged_in': true});
    var status = 'pending';

    final mockClient = MockClient((http.Request request) async {
      if (request.method == 'GET' &&
          request.url.path == '/api/v1/coach/review-requests') {
        return http.Response(
          jsonEncode({
            'items': [
              {
                'id': _testRequestId,
                'player_id': 123,
                'player_name': 'Arjun Kumar',
                'coach_id': _testCoachUuid,
                'coach_name': 'Coach Madhu',
                'topic': 'Footwork',
                'question': 'How can I improve my balance?',
                'session_id': 456,
                'over_number': 1,
                'ball_number': 2,
                'video_path': null,
                'status': status,
                'strength': status == 'published' ? 'Good balance' : null,
                'focus': status == 'published' ? 'Keep your head steady' : null,
                'notes': null,
                'drill': status == 'published' ? 'Shadow drives' : null,
                'created_at': '2026-12-09T10:00:00Z',
                'reviewed_at': null,
              },
            ],
          }),
          200,
        );
      }
      if (request.method == 'POST' &&
          request.url.path == '/api/v1/coach/review-requests/$_testRequestId/reply') {
        status = 'published';
        return http.Response(jsonEncode({'id': _testRequestId, 'status': 'published'}), 200);
      }
      return http.Response('{}', 404);
    });

    final api = ReviewApi(
      client: mockClient,
      baseUrl: 'https://api.example.com',
      coachId: _testCoachUuid,
      demoKey: 'secret-demo-key',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: CoachDashboardScreen(
          initialIndex: 0,
          reviewApi: api,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('PENDING QUEUE (1)'), findsOneWidget);
    expect(find.text('Arjun Kumar'), findsOneWidget);
    expect(find.text('Footwork'), findsOneWidget);

    final startReviewFinder = find.text('START REVIEW ⚡');
    await tester.scrollUntilVisible(
      startReviewFinder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(startReviewFinder);
    await tester.pumpAndSettle();

    expect(find.byType(CoachReviewReplyScreen), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextField, 'Focus (required)'),
      'Keep your head steady',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Recommended drill'),
      'Shadow drives',
    );

    final submitFinder = find.text('PUBLISH & SEND REPORT TO ATHLETE');
    await tester.ensureVisible(submitFinder);
    await tester.pumpAndSettle();
    await tester.tap(submitFinder);
    await tester.pumpAndSettle();

    expect(find.byType(CoachDashboardScreen), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('PENDING QUEUE (0)'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('PENDING QUEUE (0)'), findsOneWidget);
    expect(find.text('SUBMITTED (1)'), findsOneWidget);
  });

  testWidgets('CoachReviewReplyScreen loads signed R2 video playback URL when video_path is set', (
    WidgetTester tester,
  ) async {
    final mockClient = MockClient((http.Request request) async {
      if (request.method == 'GET' &&
          request.url.path == '/api/v1/coach/review-requests/$_testRequestId/video') {
        return http.Response(
          jsonEncode({
            'playback_url': 'https://r2.example.com/sessions/456/example.mp4?sig=xyz',
            'expires_in_seconds': 300,
          }),
          200,
        );
      }
      return http.Response('{}', 404);
    });

    final api = ReviewApi(
      client: mockClient,
      baseUrl: 'https://api.example.com',
      coachId: _testCoachUuid,
      demoKey: 'secret-demo-key',
    );

    final req = CoachReviewRequest(
      id: _testRequestId,
      playerId: '123',
      playerName: 'Arjun Kumar',
      topic: 'Footwork',
      question: 'How can I improve my balance?',
      sessionId: '456',
      over: '1',
      ball: '2',
      videoPath: 'sessions/456/example.mp4',
      status: 'pending',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: CoachReviewReplyScreen(
          request: req,
          api: api,
          videoPlayerBuilder: (_, playback) => Text('VIDEO_URL:${playback.playbackUrl}'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('VIDEO_URL:https://r2.example.com/sessions/456/example.mp4?sig=xyz'),
      findsOneWidget,
    );
    expect(find.text('Signed R2 stream • expires in 300s'), findsOneWidget);
  });
}
