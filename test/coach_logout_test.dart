import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hexgen_booking/features/coach/coach_dashboard_screen.dart';
import 'package:hexgen_booking/features/coach/coach_login_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

final List<int> _transparentPng = <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
];

class _MockHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _MockHttpClient();
}

class _MockHttpClient implements HttpClient {
  @override
  bool autoUncompress = true;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async => openUrl('GET', url);

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    final upper = method.toUpperCase();
    if (upper == 'POST' && url.path == '/api/v1/coach/login') {
      final bytes = utf8.encode(
        jsonEncode({
          'access_token': 'jwt-123',
          'token_type': 'bearer',
          'expires_in': 3600,
          'coach_id': 'fbc0fe8f-61b2-5978-ac6d-9aebbb695635',
        }),
      );
      return _MockHttpClientRequest(bytes);
    }
    if (upper == 'GET' &&
        (url.path == '/api/v1/coach/profile' ||
            url.path ==
                '/api/v1/player/coaches/fbc0fe8f-61b2-5978-ac6d-9aebbb695635')) {
      final bytes = utf8.encode(
        jsonEncode({
          'id': 'fbc0fe8f-61b2-5978-ac6d-9aebbb695635',
          'name': 'Kavin',
          'display_name': 'Coach Kavin',
          'phone': '9876543210',
          'email': 'kavin@hexgen.in',
          'specialization': 'Fast Bowling & Pace Analysis',
          'experience_years': 4,
        }),
      );
      return _MockHttpClientRequest(bytes);
    }
    if (upper == 'GET' && url.path == '/api/v1/player/coaches') {
      final bytes = utf8.encode(jsonEncode({'items': []}));
      return _MockHttpClientRequest(bytes);
    }
    return _MockHttpClientRequest(_transparentPng);
  }

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MockHttpClientRequest implements HttpClientRequest {
  _MockHttpClientRequest(this._responseBytes);

  final List<int> _responseBytes;
  @override
  final HttpHeaders headers = _MockHttpHeaders();

  @override
  int contentLength = -1;

  @override
  bool followRedirects = true;

  @override
  int maxRedirects = 5;

  @override
  bool persistentConnection = true;

  @override
  Encoding encoding = utf8;

  @override
  void add(List<int> data) {}

  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    await stream.drain<void>();
  }

  @override
  Future<HttpClientResponse> close() async =>
      _MockHttpClientResponse(_responseBytes);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MockHttpHeaders implements HttpHeaders {
  @override
  void forEach(void Function(String name, List<String> values) action) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _MockHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  _MockHttpClientResponse(this._bytes);

  final List<int> _bytes;

  @override
  final HttpHeaders headers = _MockHttpHeaders();

  @override
  int get statusCode => 200;

  @override
  String get reasonPhrase => 'OK';

  @override
  bool get isRedirect => false;

  @override
  bool get persistentConnection => true;

  @override
  List<RedirectInfo> get redirects => const [];

  @override
  List<Cookie> get cookies => const [];

  @override
  X509Certificate? get certificate => null;

  @override
  HttpConnectionInfo? get connectionInfo => null;

  @override
  int get contentLength => _bytes.length;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.fromIterable(<List<int>>[_bytes]).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(() {
    HttpOverrides.global = _MockHttpOverrides();
  });

  testWidgets(
      'Coach logout navigates to CoachLoginScreen and sign in returns to dashboard',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({
      'is_logged_in': true,
      'coach_access_token': 'old-token',
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: CoachDashboardScreen(
          initialIndex: 3,
          coachName: 'Coach Kavin',
          academyName: 'HexGen Sports Academy',
          coachId: 'fbc0fe8f-61b2-5978-ac6d-9aebbb695635',
        ),
      ),
    );
    await tester.pumpAndSettle();

    final logoutFinder = find.text('LOG OUT OF COACH PORTAL');
    await tester.scrollUntilVisible(
      logoutFinder,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(logoutFinder);
    await tester.pumpAndSettle();

    expect(find.text('Log Out of Portal'), findsOneWidget);

    await tester.tap(find.text('LOG OUT'));
    await tester.pumpAndSettle();

    expect(find.byType(CoachLoginScreen), findsOneWidget);
    final prefsAfterLogout = await SharedPreferences.getInstance();
    expect(prefsAfterLogout.getBool('is_logged_in'), isFalse);
    expect(prefsAfterLogout.getString('coach_access_token'), isNull);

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

    expect(find.byType(CoachDashboardScreen), findsOneWidget);
    final prefsAfterLogin = await SharedPreferences.getInstance();
    expect(prefsAfterLogin.getBool('is_logged_in'), isTrue);
    expect(prefsAfterLogin.getString('coach_access_token'), 'jwt-123');
  });
}
