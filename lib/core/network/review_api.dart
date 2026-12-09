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
