import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Integration client for the Player <-> Coach review endpoints described in
/// `API_TEAM_REFERENCE.md`.
///
/// Build-time configuration:
/// - `--dart-define=REVIEW_API_BASE_URL=<backend-origin>`
/// - `--dart-define=REVIEW_COACH_UUID=<approved-coach-uuid>`
/// - `--dart-define=REVIEW_DEMO_KEY=<configured-demo-key>`
class ReviewApi {
  ReviewApi({
    http.Client? client,
    String? baseUrl,
    String? coachId,
    String? demoKey,
  })  : _client = client,
        _baseUrl = baseUrl ??
            const String.fromEnvironment('REVIEW_API_BASE_URL', defaultValue: ''),
        coachId = coachId ??
            const String.fromEnvironment('REVIEW_COACH_UUID', defaultValue: ''),
        _demoKey = demoKey ??
            const String.fromEnvironment('REVIEW_DEMO_KEY', defaultValue: '');

  http.Client? _client;
  final String _baseUrl;
  final String coachId;
  final String _demoKey;

  http.Client get _httpClient => _client ??= http.Client();

  static final RegExp _uuidRegex = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  String get host => _baseUrl.trim().isNotEmpty
      ? _baseUrl.trim()
      : (!kIsWeb && defaultTargetPlatform == TargetPlatform.android
          ? 'http://10.0.2.2:8002'
          : 'http://127.0.0.1:8002');

  bool get hasValidCoachUuid => _uuidRegex.hasMatch(coachId.trim());
  bool get hasDemoKey => _demoKey.trim().isNotEmpty;
  bool get isConfigured => hasValidCoachUuid && hasDemoKey;

  void _validateConfiguration() {
    if (!hasValidCoachUuid) {
      throw const ReviewApiException(
        'Configure an approved coach UUID using --dart-define=REVIEW_COACH_UUID=<uuid>.',
      );
    }
    if (!hasDemoKey) {
      throw const ReviewApiException(
        'Configure the shared demo key using --dart-define=REVIEW_DEMO_KEY=<key>.',
      );
    }
  }

  Uri _uri(String path, [Map<String, String>? extraQuery]) {
    final base = Uri.parse(host);
    final mergedQuery = <String, String>{
      'coach_id': coachId.trim(),
      ...?extraQuery,
    };
    return base.resolve(path).replace(queryParameters: mergedQuery);
  }

  Map<String, String> get _headers => {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'X-Review-Demo-Key': _demoKey.trim(),
      };

  dynamic _decode(http.Response response) {
    dynamic body;
    try {
      body = response.body.isNotEmpty ? jsonDecode(response.body) : null;
    } catch (_) {
      throw ReviewApiException(
        'The review server returned an invalid response (HTTP ${response.statusCode}).',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final detail = body is Map ? body['detail'] : null;
      throw ReviewApiException(
        detail is String && detail.trim().isNotEmpty
            ? detail
            : 'Review request failed (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }
    return body;
  }

  /// Fetch approved, active coaches (`GET /api/v1/player/coaches`).
  Future<List<ApprovedCoachSummary>> fetchApprovedCoaches({
    String? search,
    int limit = 50,
    int offset = 0,
  }) async {
    try {
      final query = <String, String>{
        'limit': '$limit',
        'offset': '$offset',
        if (search != null && search.trim().isNotEmpty) 'search': search.trim(),
      };
      final uri = Uri.parse(host)
          .resolve('/api/v1/player/coaches')
          .replace(queryParameters: query);
      final response = await _httpClient
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 12));
      final body = _decode(response);
      if (body is! Map || body['items'] is! List) {
        throw const ReviewApiException('The server returned an invalid coaches list.');
      }
      return (body['items'] as List)
          .whereType<Map<String, dynamic>>()
          .map(ApprovedCoachSummary.fromJson)
          .toList();
    } on ReviewApiException {
      rethrow;
    } catch (_) {
      throw const ReviewApiException(
        'Unable to load approved coaches. Check the server connection and try again.',
      );
    }
  }

  static const Map<String, String> _jsonHeaders = {
    'Accept': 'application/json',
    'Content-Type': 'application/json',
  };

  dynamic _decodeJsonBody(http.Response response) {
    if (response.body.trim().isEmpty) return null;
    try {
      return jsonDecode(response.body);
    } catch (_) {
      return null;
    }
  }

  /// Submit a full Coach Sign-Up application to Admin Panel
  /// (`POST /api/v1/coach/auth/signup`).
  Future<CoachAuthResult> coachSignup(CoachSignupPayload payload) async {
    try {
      final uri = Uri.parse(host).resolve('/api/v1/coach/auth/signup');
      final response = await _httpClient
          .post(uri, headers: _jsonHeaders, body: jsonEncode(payload.toJson()))
          .timeout(const Duration(seconds: 15));

      if (response.statusCode == 404 ||
          response.statusCode == 405 ||
          response.statusCode == 501) {
        throw const ReviewApiException(
          'Coach Sign Up API (/api/v1/coach/auth/signup) is not enabled on the server yet.',
          statusCode: 404,
        );
      }

      final body = _decode(response);
      if (body is! Map<String, dynamic>) {
        return CoachAuthResult(
          status: 'pending',
          message: 'Application submitted to Admin Panel for approval.',
          identifier: payload.phone.isNotEmpty ? payload.phone : payload.email,
        );
      }
      return CoachAuthResult.fromJson(
        body,
        fallbackIdentifier:
            payload.phone.isNotEmpty ? payload.phone : payload.email,
      );
    } on ReviewApiException {
      rethrow;
    } catch (_) {
      throw const ReviewApiException(
        'Unable to submit coach application. Check the server connection and try again.',
      );
    }
  }

  /// Coach Sign-In using mobile number or email + 4-digit PIN
  /// (`POST /api/v1/coach/auth/login`).
  Future<CoachAuthResult> coachLogin({
    required String identifier,
    required String pin,
  }) async {
    final trimmed = identifier.trim();
    final looksLikeEmail = trimmed.contains('@');
    try {
      final uri = Uri.parse(host).resolve('/api/v1/coach/auth/login');
      final response = await _httpClient
          .post(
            uri,
            headers: _jsonHeaders,
            body: jsonEncode({
              'identifier': trimmed,
              if (looksLikeEmail) 'email': trimmed else 'phone': trimmed,
              'pin': pin.trim(),
            }),
          )
          .timeout(const Duration(seconds: 12));

      if (response.statusCode == 404 ||
          response.statusCode == 405 ||
          response.statusCode == 501) {
        throw const ReviewApiException(
          'Coach Sign In API (/api/v1/coach/auth/login) is not enabled on the server yet. Use Approved Coach UUID access below for now.',
          statusCode: 404,
        );
      }

      final parsed = _decodeJsonBody(response);
      if (response.statusCode == 403 && parsed is Map<String, dynamic>) {
        final rawStatus =
            (parsed['status'] ?? parsed['approval_status'] ?? '').toString().toLowerCase();
        if (rawStatus == 'pending' ||
            rawStatus == 'pending_approval' ||
            rawStatus == 'rejected') {
          return CoachAuthResult.fromJson(parsed, fallbackIdentifier: trimmed);
        }
      }

      final body = _decode(response);
      if (body is! Map<String, dynamic>) {
        throw const ReviewApiException(
          'The server returned an invalid coach login response.',
        );
      }
      return CoachAuthResult.fromJson(body, fallbackIdentifier: trimmed);
    } on ReviewApiException {
      rethrow;
    } catch (_) {
      throw const ReviewApiException(
        'Unable to sign in. Check the server connection and try again.',
      );
    }
  }

  /// Poll Admin approval status for a submitted coach application
  /// (`GET /api/v1/coach/auth/status?identifier=<phone_or_email>`).
  Future<CoachAuthResult> checkCoachApprovalStatus({
    required String identifier,
    String? requestId,
  }) async {
    final trimmed = identifier.trim();
    try {
      final query = <String, String>{
        if (trimmed.isNotEmpty) 'identifier': trimmed,
        if (requestId != null && requestId.trim().isNotEmpty)
          'request_id': requestId.trim(),
      };
      final uri = Uri.parse(host)
          .resolve('/api/v1/coach/auth/status')
          .replace(queryParameters: query);
      final response = await _httpClient
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 12));

      if (response.statusCode == 404 ||
          response.statusCode == 405 ||
          response.statusCode == 501) {
        throw const ReviewApiException(
          'Coach approval status API (/api/v1/coach/auth/status) is not enabled on the server yet.',
          statusCode: 404,
        );
      }

      final body = _decode(response);
      if (body is! Map<String, dynamic>) {
        throw const ReviewApiException(
          'The server returned an invalid approval status response.',
        );
      }
      return CoachAuthResult.fromJson(body, fallbackIdentifier: trimmed);
    } on ReviewApiException {
      rethrow;
    } catch (_) {
      throw const ReviewApiException(
        'Unable to check approval status. Check the server connection and try again.',
      );
    }
  }

  /// Fetch incoming review requests for the configured coach UUID
  /// (`GET /api/v1/coach/review-requests?coach_id=<uuid>`).
  Future<List<CoachReviewRequest>> fetchRequests() async {
    _validateConfiguration();
    try {
      final response = await _httpClient
          .get(_uri('/api/v1/coach/review-requests'), headers: _headers)
          .timeout(const Duration(seconds: 12));
      final body = _decode(response);
      if (body is! Map || body['items'] is! List) {
        throw const ReviewApiException(
          'The review server returned an invalid request list.',
        );
      }
      return (body['items'] as List).map((item) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException('Invalid request payload');
        }
        return CoachReviewRequest.fromJson(item);
      }).toList();
    } on ReviewApiException {
      rethrow;
    } catch (_) {
      throw const ReviewApiException(
        'Unable to load review requests. Check the server connection and try again.',
      );
    }
  }

  /// Fetch a short-lived R2 playback URL for an attached session video
  /// (`GET /api/v1/coach/review-requests/{request_id}/video?coach_id=<uuid>`).
  Future<ReviewVideoPlayback> fetchVideoPlaybackUrl(String requestId) async {
    _validateConfiguration();
    try {
      final path =
          '/api/v1/coach/review-requests/${Uri.encodeComponent(requestId)}/video';
      final response = await _httpClient
          .get(_uri(path), headers: _headers)
          .timeout(const Duration(seconds: 12));
      final body = _decode(response);
      if (body is! Map<String, dynamic> ||
          body['playback_url'] is! String ||
          (body['playback_url'] as String).trim().isEmpty) {
        throw const ReviewApiException(
          'The review server did not return a valid video playback URL.',
        );
      }
      return ReviewVideoPlayback.fromJson(body);
    } on ReviewApiException {
      rethrow;
    } catch (_) {
      throw const ReviewApiException(
        'Unable to load video playback URL. Check the server connection and try again.',
      );
    }
  }

  /// Publish feedback for a pending request
  /// (`POST /api/v1/coach/review-requests/{request_id}/reply?coach_id=<uuid>`).
  Future<void> reply(
    String requestId, {
    required String strength,
    required String focus,
    required String notes,
    required String drill,
  }) async {
    _validateConfiguration();
    if (focus.trim().isEmpty) {
      throw const ReviewApiException('Focus cannot be blank.');
    }
    try {
      final path =
          '/api/v1/coach/review-requests/${Uri.encodeComponent(requestId)}/reply';
      final response = await _httpClient
          .post(
            _uri(path),
            headers: _headers,
            body: jsonEncode({
              'strength': strength,
              'focus': focus,
              'notes': notes,
              'drill': drill,
            }),
          )
          .timeout(const Duration(seconds: 12));
      _decode(response);
    } on ReviewApiException {
      rethrow;
    } catch (_) {
      throw const ReviewApiException(
        'Unable to send feedback. Check the server connection and try again.',
      );
    }
  }

  void dispose() {
    _client?.close();
    _client = null;
  }
}

class ReviewApiException implements Exception {
  const ReviewApiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class ReviewVideoPlayback {
  ReviewVideoPlayback({
    required this.playbackUrl,
    this.expiresInSeconds,
  });

  factory ReviewVideoPlayback.fromJson(Map<String, dynamic> json) {
    final rawExpires = json['expires_in_seconds'];
    return ReviewVideoPlayback(
      playbackUrl: (json['playback_url'] as String).trim(),
      expiresInSeconds: rawExpires is num ? rawExpires.toInt() : null,
    );
  }

  final String playbackUrl;
  final int? expiresInSeconds;
}

class ApprovedCoachSummary {
  ApprovedCoachSummary({
    required this.id,
    required this.name,
    this.displayName,
    this.coachCode,
    this.specialization,
    this.experienceYears,
    this.bio,
    this.profileImageUrl,
    this.averageRating,
  });

  factory ApprovedCoachSummary.fromJson(Map<String, dynamic> json) {
    final exp = json['experience_years'];
    final rating = json['average_rating'];
    return ApprovedCoachSummary(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? json['display_name'] ?? 'Coach').toString(),
      displayName: json['display_name'] as String?,
      coachCode: json['coach_code'] as String?,
      specialization: json['specialization'] as String?,
      experienceYears: exp is num ? exp.toInt() : null,
      bio: json['bio'] as String?,
      profileImageUrl: json['profile_image_url'] as String?,
      averageRating: rating is num ? rating.toDouble() : null,
    );
  }

  final String id;
  final String name;
  final String? displayName;
  final String? coachCode;
  final String? specialization;
  final int? experienceYears;
  final String? bio;
  final String? profileImageUrl;
  final double? averageRating;
}

class CoachReviewRequest {
  CoachReviewRequest({
    required this.id,
    required this.playerId,
    required this.playerName,
    required this.topic,
    required this.question,
    required this.status,
    this.coachId,
    this.coachName,
    this.sessionId,
    this.over,
    this.ball,
    this.videoPath,
    this.strength,
    this.focus,
    this.notes,
    this.drill,
    this.createdAt,
    this.reviewedAt,
  });

  factory CoachReviewRequest.fromJson(Map<String, dynamic> json) {
    final rawPlayerId = json['player_id'];
    final rawName = json['player_name'] as String?;
    return CoachReviewRequest(
      id: json['id'].toString(),
      playerId: rawPlayerId.toString(),
      playerName: rawName != null && rawName.trim().isNotEmpty
          ? rawName.trim()
          : 'Player $rawPlayerId',
      coachId: json['coach_id']?.toString(),
      coachName: json['coach_name'] as String?,
      topic: (json['topic'] ?? '').toString(),
      question: (json['question'] ?? '').toString(),
      sessionId: json['session_id']?.toString(),
      over: json['over_number']?.toString(),
      ball: json['ball_number']?.toString(),
      videoPath: (json['video_path'] as String?)?.trim(),
      status: (json['status'] ?? 'pending').toString(),
      strength: json['strength'] as String?,
      focus: json['focus'] as String?,
      notes: json['notes'] as String?,
      drill: json['drill'] as String?,
      createdAt: DateTime.tryParse((json['created_at'] ?? '').toString()),
      reviewedAt: DateTime.tryParse((json['reviewed_at'] ?? '').toString()),
    );
  }

  final String id;
  final String playerId;
  final String playerName;
  final String? coachId;
  final String? coachName;
  final String topic;
  final String question;
  final String? sessionId;
  final String? over;
  final String? ball;
  final String? videoPath;
  final String status;
  final String? strength;
  final String? focus;
  final String? notes;
  final String? drill;
  final DateTime? createdAt;
  final DateTime? reviewedAt;

  bool get isPending => status.toLowerCase() == 'pending';
  bool get isPublished => status.toLowerCase() == 'published';
  bool get hasVideo => videoPath != null && videoPath!.isNotEmpty;

  String get location => [
        if (sessionId != null && sessionId!.isNotEmpty) 'Session $sessionId',
        if (over != null && over!.isNotEmpty) 'Over $over',
        if (ball != null && ball!.isNotEmpty) 'Ball $ball',
      ].join(' • ');
}

class CoachSignupPayload {
  const CoachSignupPayload({
    required this.name,
    required this.phone,
    required this.email,
    required this.pin,
    required this.academyName,
    required this.coachingLocations,
    required this.specialization,
    required this.experienceYears,
    required this.bio,
    this.displayName = '',
    this.certifications = const [],
    this.specializations = const [],
    this.availability = '',
    this.targetAthletes = '',
    this.sessionFormats = '',
    this.awards = const [],
  });

  factory CoachSignupPayload.fromJson(Map<String, dynamic> json) {
    List<String> listOfStrings(dynamic raw) => raw is List
        ? raw.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList()
        : const [];
    final exp = json['experience_years'];
    return CoachSignupPayload(
      name: (json['name'] ?? '').toString(),
      displayName: (json['display_name'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      pin: (json['pin'] ?? '').toString(),
      academyName: (json['academy_name'] ?? '').toString(),
      coachingLocations: (json['coaching_locations'] ?? '').toString(),
      specialization: (json['specialization'] ?? '').toString(),
      experienceYears: exp is num ? exp.toInt() : int.tryParse('$exp') ?? 0,
      bio: (json['bio'] ?? '').toString(),
      certifications: listOfStrings(json['certifications']),
      specializations: listOfStrings(json['specializations']),
      availability: (json['availability'] ?? '').toString(),
      targetAthletes: (json['target_athletes'] ?? '').toString(),
      sessionFormats: (json['session_formats'] ?? '').toString(),
      awards: listOfStrings(json['awards']),
    );
  }

  final String name;
  final String displayName;
  final String phone;
  final String email;
  final String pin;
  final String academyName;
  final String coachingLocations;
  final String specialization;
  final int experienceYears;
  final String bio;
  final List<String> certifications;
  final List<String> specializations;
  final String availability;
  final String targetAthletes;
  final String sessionFormats;
  final List<String> awards;

  Map<String, dynamic> toJson() => {
        'name': name,
        if (displayName.trim().isNotEmpty) 'display_name': displayName.trim(),
        'phone': phone,
        'email': email,
        'pin': pin,
        'academy_name': academyName,
        'coaching_locations': coachingLocations,
        'specialization': specialization,
        'experience_years': experienceYears,
        'bio': bio,
        'certifications': certifications,
        'specializations': specializations,
        'availability': availability,
        'target_athletes': targetAthletes,
        'session_formats': sessionFormats,
        'awards': awards,
      };
}

class CoachAuthResult {
  const CoachAuthResult({
    required this.status,
    this.message = '',
    this.requestId,
    this.coachId,
    this.accessToken,
    this.identifier = '',
    this.coach,
    this.extraFields = const {},
  });

  factory CoachAuthResult.fromJson(
    Map<String, dynamic> json, {
    String fallbackIdentifier = '',
  }) {
    final rawStatus = (json['status'] ??
            json['approval_status'] ??
            (json['coach_id'] != null || json['coach'] != null
                ? 'approved'
                : 'pending'))
        .toString()
        .trim()
        .toLowerCase();

    final normalizedStatus = switch (rawStatus) {
      'approved' || 'active' => 'approved',
      'rejected' || 'declined' => 'rejected',
      _ => 'pending',
    };

    final rawCoach = json['coach'];
    ApprovedCoachSummary? coachSummary;
    if (rawCoach is Map<String, dynamic>) {
      coachSummary = ApprovedCoachSummary.fromJson(rawCoach);
    } else if (json['id'] != null &&
        json['name'] != null &&
        normalizedStatus == 'approved') {
      coachSummary = ApprovedCoachSummary.fromJson(json);
    }

    final resolvedCoachId = (json['coach_id'] ??
            coachSummary?.id ??
            (normalizedStatus == 'approved' ? json['id'] : null))
        ?.toString()
        .trim();

    return CoachAuthResult(
      status: normalizedStatus,
      message: (json['message'] ?? json['detail'] ?? '').toString(),
      requestId: (json['request_id'] ?? json['application_id'] ?? json['id'])
          ?.toString(),
      coachId: (resolvedCoachId != null && resolvedCoachId.isNotEmpty)
          ? resolvedCoachId
          : null,
      accessToken: (json['access_token'] ?? json['token'])?.toString(),
      identifier: (json['identifier'] ??
              json['phone'] ??
              json['email'] ??
              fallbackIdentifier)
          .toString(),
      coach: coachSummary,
      extraFields: rawCoach is Map<String, dynamic> ? rawCoach : json,
    );
  }

  final String status;
  final String message;
  final String? requestId;
  final String? coachId;
  final String? accessToken;
  final String identifier;
  final ApprovedCoachSummary? coach;
  final Map<String, dynamic> extraFields;

  bool get isApproved => status == 'approved' && coachId != null && coachId!.isNotEmpty;
  bool get isPending => status == 'pending';
  bool get isRejected => status == 'rejected';
}
