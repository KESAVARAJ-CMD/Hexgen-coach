import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hexgen_booking/core/network/review_api.dart';
import 'package:hexgen_booking/features/coach/coach_dashboard_screen.dart';
import 'package:hexgen_booking/features/coach/coach_feedback_studio_screen.dart';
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
                'player_name': 'Seenu',
                'coach_id': _testCoachUuid,
                'coach_name': 'Kavin',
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
    expect(requests.first.playerName, 'Seenu');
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

  testWidgets('CoachDashboardScreen opens full CoachFeedbackStudioScreen with real data and submits reply', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({'is_logged_in': true});
    var status = 'pending';
    Map<String, dynamic>? postedPayload;

    final mockClient = MockClient((http.Request request) async {
      if (request.method == 'GET' &&
          request.url.path == '/api/v1/coach/review-requests') {
        return http.Response(
          jsonEncode({
            'items': [
              {
                'id': _testRequestId,
                'player_id': 1,
                'player_name': 'Seenu',
                'coach_id': _testCoachUuid,
                'coach_name': 'Kavin',
                'topic': 'Footwork',
                'question': 'How can I improve my balance?',
                'session_id': 456,
                'over_number': 1,
                'ball_number': 2,
                'video_path': null,
                'status': status,
                'strength': status == 'published' ? (postedPayload?['strength']) : null,
                'focus': status == 'published' ? (postedPayload?['focus']) : null,
                'notes': status == 'published' ? (postedPayload?['notes']) : null,
                'drill': status == 'published' ? (postedPayload?['drill']) : null,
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
        postedPayload = jsonDecode(request.body) as Map<String, dynamic>;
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
    expect(find.text('Seenu'), findsOneWidget);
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

    expect(find.byType(CoachFeedbackStudioScreen), findsOneWidget);
    expect(find.text('Target: Seenu • PLAYER #1'), findsOneWidget);
    expect(find.text('NO SESSION VIDEO ATTACHED'), findsOneWidget);
    expect(find.text('BIOMECHANICAL FORM CHECKLIST'), findsOneWidget);
    expect(find.text('0/6 ALIGNED • 0%'), findsOneWidget);

    // Ensure no hardcoded mock demo data leaked into the live studio view.
    expect(find.text('112 km/h'), findsNothing);
    expect(find.text('AI POSE TELEMETRY SUGGESTIONS'), findsNothing);
    expect(find.textContaining('Arjun Kumar'), findsNothing);

    final focusFieldFinder = find.widgetWithText(
      TextField,
      'Primary focus & correction (required)...',
    );
    await tester.scrollUntilVisible(
      focusFieldFinder,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Key strength observed in player technique...'),
      'Quick front-foot trigger',
    );
    await tester.enterText(
      focusFieldFinder,
      'Keep your head still over the ball',
    );

    final drillFieldFinder = find.widgetWithText(
      TextField,
      'Enter custom drill or reps (e.g., 3x20 shadow footwork steps)...',
    );
    await tester.scrollUntilVisible(
      drillFieldFinder,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.enterText(drillFieldFinder, 'Shadow footwork ladder');

    final submitFinder = find.text('PUBLISH & SEND REPORT TO ATHLETE');
    await tester.ensureVisible(submitFinder);
    await tester.pumpAndSettle();
    await tester.tap(submitFinder);
    await tester.pumpAndSettle();

    expect(postedPayload, isNotNull);
    expect(postedPayload!['strength'], 'Quick front-foot trigger');
    expect(postedPayload!['focus'], 'Keep your head still over the ball');
    expect(postedPayload!['drill'], 'Shadow footwork ladder');
    expect(postedPayload!['notes'], contains('Coach Rating: 4.8/5.0'));

    expect(find.byType(CoachDashboardScreen), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('PENDING QUEUE (0)'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('PENDING QUEUE (0)'), findsOneWidget);
    expect(find.text('SUBMITTED (1)'), findsOneWidget);
  });

  testWidgets('CoachFeedbackStudioScreen loads signed R2 video playback URL when video_path is set', (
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
      playerId: '1',
      playerName: 'Seenu',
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
        home: CoachFeedbackStudioScreen(
          requestId: req.id,
          athleteId: 'PLAYER #${req.playerId}',
          athleteName: req.playerName,
          sessionTitle: req.location,
          ballTitle: req.topic,
          metrics: const {},
          aiAlert: '',
          aiSuggestions: const [],
          liveRequest: req,
          reviewApi: api,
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

    await tester.scrollUntilVisible(
      find.text('VIDEO SNAPPED FRAME'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('VIDEO SNAPPED FRAME'), findsOneWidget);
  });

  testWidgets('CoachFeedbackStudioScreen renders read-only summary for published requests', (
    WidgetTester tester,
  ) async {
    final api = ReviewApi(
      client: MockClient((_) async => http.Response('{}', 404)),
      baseUrl: 'https://api.example.com',
      coachId: _testCoachUuid,
      demoKey: 'secret-demo-key',
    );

    final req = CoachReviewRequest(
      id: _testRequestId,
      playerId: '1',
      playerName: 'Seenu',
      topic: 'Footwork',
      question: 'How can I improve my balance?',
      status: 'published',
      strength: 'Great trigger',
      focus: 'Stay balanced',
      notes: 'Keep head steady',
      drill: 'Shadow drives',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: CoachFeedbackStudioScreen(
          requestId: req.id,
          athleteId: 'PLAYER #1',
          athleteName: req.playerName,
          sessionTitle: 'Review Request',
          ballTitle: req.topic,
          metrics: const {},
          aiAlert: '',
          aiSuggestions: const [],
          liveRequest: req,
          reviewApi: api,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('PUBLISHED'), findsOneWidget);
    expect(find.text('PUBLISHED FEEDBACK REPORT'), findsOneWidget);
    expect(find.text('Stay balanced'), findsOneWidget);
    expect(find.text('PUBLISH & SEND REPORT TO ATHLETE'), findsNothing);
  });

  test('ReviewApi uploads review media to R2, sends media paths on reply, and parses media URLs', () async {
    final fakeAudioBytes = Uint8List.fromList([1, 2, 3, 4, 5]);
    final fakePngBytes = Uint8List.fromList([137, 80, 78, 71]);
    Map<String, dynamic>? uploadReqBody;
    Map<String, dynamic>? replyBody;
    String? putContentType;
    String? putSha256;

    final mockClient = MockClient((http.Request request) async {
      if (request.method == 'POST' &&
          request.url.path == '/api/v1/coach/review-requests/$_testRequestId/media/upload-request') {
        uploadReqBody = jsonDecode(request.body) as Map<String, dynamic>;
        final mediaType = uploadReqBody!['media_type'];
        return http.Response(
          jsonEncode({
            'upload_url': 'https://r2.example.com/upload/$mediaType?sig=123',
            'object_key': 'reviews/$_testRequestId/$mediaType.bin',
            'expires_in_seconds': 900,
          }),
          200,
        );
      }
      if (request.method == 'PUT' &&
          request.url.host == 'r2.example.com') {
        putContentType = request.headers['Content-Type'];
        putSha256 = request.headers['x-amz-meta-sha256'];
        return http.Response('', 200);
      }
      if (request.method == 'POST' &&
          request.url.path == '/api/v1/coach/review-requests/$_testRequestId/reply') {
        replyBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(jsonEncode({'status': 'published'}), 200);
      }
      if (request.method == 'GET' &&
          request.url.path == '/api/v1/coach/review-requests') {
        return http.Response(
          jsonEncode({
            'items': [
              {
                'id': _testRequestId,
                'player_id': 1,
                'player_name': 'Seenu',
                'topic': 'Bowling Line & Length',
                'question': 'Seam wobble',
                'status': 'published',
                'strength': 'Good rhythm',
                'focus': 'Keep wrist behind ball',
                'audio_url': 'https://r2.example.com/audio.m4a',
                'audio_duration_seconds': 24,
                'snap_frame_url': 'https://r2.example.com/snap.png',
                'reference_image_url': 'https://r2.example.com/ref.jpg',
                'media_expires_in_seconds': 3600,
              },
            ],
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

    final audioKey = await api.uploadReviewMedia(
      _testRequestId,
      mediaType: 'audio',
      contentType: 'audio/mp4',
      bytes: fakeAudioBytes,
    );
    expect(audioKey, 'reviews/$_testRequestId/audio.bin');
    expect(uploadReqBody!['file_size_bytes'], fakeAudioBytes.length);
    expect(putContentType, 'audio/mp4');
    expect(putSha256, hasLength(64));

    final snapKey = await api.uploadReviewMedia(
      _testRequestId,
      mediaType: 'snap_frame',
      contentType: 'image/png',
      bytes: fakePngBytes,
    );
    expect(snapKey, 'reviews/$_testRequestId/snap_frame.bin');

    await api.reply(
      _testRequestId,
      strength: 'Good rhythm',
      focus: 'Keep wrist behind ball',
      notes: 'Notes',
      drill: 'Wrist snap drill',
      audioPath: audioKey,
      audioDurationSeconds: 24,
      snapFramePath: snapKey,
    );

    expect(replyBody!['audio_path'], audioKey);
    expect(replyBody!['audio_duration_seconds'], 24);
    expect(replyBody!['snap_frame_path'], snapKey);
    expect(replyBody!.containsKey('reference_image_path'), isFalse);

    final items = await api.fetchRequests();
    expect(items.single.hasAudio, isTrue);
    expect(items.single.audioDurationSeconds, 24);
    expect(items.single.hasSnapFrame, isTrue);
    expect(items.single.hasReferenceImage, isTrue);
    expect(items.single.mediaExpiresInSeconds, 3600);
  });

  testWidgets('CoachDashboardScreen wires Bearer token to ReviewApi for review requests', (
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'is_logged_in': true,
      'coach_access_token': 'stored-coach-jwt',
    });

    final authHeaders = <String>[];
    final mockClient = MockClient((http.Request request) async {
      if (request.url.path == '/api/v1/coach/profile') {
        return http.Response(
          jsonEncode({
            'id': _testCoachUuid,
            'name': 'Kavin',
          }),
          200,
        );
      }
      if (request.url.path == '/api/v1/coach/review-requests') {
        authHeaders.add(request.headers['Authorization'] ?? '');
        return http.Response(jsonEncode({'items': []}), 200);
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
          coachId: _testCoachUuid,
          reviewApi: api,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(api.accessToken, 'stored-coach-jwt');
    expect(authHeaders, contains('Bearer stored-coach-jwt'));
  });
}
