import 'dart:convert';

import 'package:crypto/crypto.dart';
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
            const String.fromEnvironment(
              'REVIEW_API_BASE_URL',
              defaultValue: 'https://webapi.hexgen.in',
            ),
        coachId = coachId ??
            const String.fromEnvironment('REVIEW_COACH_UUID', defaultValue: ''),
        _demoKey = demoKey ??
            const String.fromEnvironment(
              'REVIEW_DEMO_KEY',
              defaultValue: 'local-test-key',
            );

  http.Client? _client;
  final String _baseUrl;
  final String coachId;
  final String _demoKey;
  String? accessToken;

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
        if (accessToken != null && accessToken!.trim().isNotEmpty)
          'Authorization': 'Bearer ${accessToken!.trim()}',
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
      String? message;
      if (detail is String && detail.trim().isNotEmpty) {
        message = detail.trim();
      } else if (detail is List && detail.isNotEmpty) {
        final parts = detail
            .map((item) {
              if (item is Map) {
                final msg = (item['msg'] ?? '').toString().trim();
                final loc = item['loc'] is List
                    ? (item['loc'] as List)
                        .where((e) => e.toString() != 'body')
                        .map((e) => e.toString())
                        .join('.')
                    : '';
                if (loc.isNotEmpty && msg.isNotEmpty) return '$loc: $msg';
                if (msg.isNotEmpty) return msg;
              }
              return item.toString();
            })
            .where((s) => s.trim().isNotEmpty)
            .toList();
        if (parts.isNotEmpty) {
          message = parts.join('; ');
        }
      }
      throw ReviewApiException(
        message ?? 'Review request failed (HTTP ${response.statusCode}).',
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

  /// Fetch a single active approved coach's public detail
  /// (`GET /api/v1/player/coaches/{coach_id}`).
  Future<ApprovedCoachSummary> fetchAvailableCoach(String targetCoachId) async {
    try {
      final uri = Uri.parse(host).resolve(
        '/api/v1/player/coaches/${Uri.encodeComponent(targetCoachId.trim())}',
      );
      final response = await _httpClient
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 12));
      final body = _decode(response);
      if (body is! Map<String, dynamic>) {
        throw const ReviewApiException('The server returned an invalid coach profile.');
      }
      final map = body['coach'] is Map<String, dynamic>
          ? body['coach'] as Map<String, dynamic>
          : body;
      return ApprovedCoachSummary.fromJson(map);
    } on ReviewApiException {
      rethrow;
    } catch (_) {
      throw const ReviewApiException(
        'Unable to load coach profile from server.',
      );
    }
  }

  static const Map<String, String> _jsonHeaders = {
    'Accept': 'application/json',
    'Content-Type': 'application/json',
  };

  Map<String, String> _bearerHeaders(String accessToken) => {
        ..._jsonHeaders,
        'Authorization': 'Bearer ${accessToken.trim()}',
      };

  Future<CoachNotificationPage> fetchCoachNotifications(String token) async {
    final response = await _httpClient.get(
      Uri.parse(host).resolve('/api/v1/coach/notifications'),
      headers: _bearerHeaders(token),
    ).timeout(const Duration(seconds: 12));
    final body = _decode(response);
    if (body is! Map || body['items'] is! List) {
      throw const ReviewApiException('Invalid notification list.');
    }
    final items = (body['items'] as List)
        .cast<Map<String, dynamic>>()
        .map(CoachNotification.fromJson)
        .toList();
    return CoachNotificationPage(items, body['unread_count'] as int);
  }

  Future<void> markCoachNotificationRead(String token, String id) async {
    final path = '/api/v1/coach/notifications/${Uri.encodeComponent(id)}/read';
    final response = await _httpClient.put(
      Uri.parse(host).resolve(path),
      headers: _bearerHeaders(token),
    ).timeout(const Duration(seconds: 12));
    _decode(response);
  }

  /// Submit a Coach Sign-Up application to Admin Panel
  /// (`POST /api/v1/coach-applications`).
  ///
  /// Strictly sends `full_name`, `email`, `mobile_number`, and `pin`
  /// matching `CoachApplicationCreate` (`additionalProperties: false`).
  Future<CoachAuthResult> coachSignup(CoachSignupPayload payload) async {
    try {
      final uri = Uri.parse(host).resolve('/api/v1/coach-applications');
      final response = await _httpClient
          .post(uri, headers: _jsonHeaders, body: jsonEncode(payload.toJson()))
          .timeout(const Duration(seconds: 15));

      final body = _decode(response);
      if (body is! Map<String, dynamic>) {
        return CoachAuthResult(
          status: 'pending',
          rawStatus: 'pending',
          message: 'Your application is being processed.',
          identifier: payload.mobileNumber,
        );
      }
      return CoachAuthResult.fromJson(
        body,
        fallbackIdentifier: payload.mobileNumber.isNotEmpty
            ? payload.mobileNumber
            : payload.email,
      );
    } on ReviewApiException {
      rethrow;
    } catch (_) {
      throw const ReviewApiException(
        'Unable to submit coach application. Check the server connection and try again.',
      );
    }
  }

  /// Poll Admin approval status for a submitted coach application
  /// (`GET /api/v1/coach-applications/{application_id}/status`).
  Future<CoachAuthResult> checkCoachApprovalStatus(String applicationId) async {
    final trimmed = applicationId.trim();
    if (trimmed.isEmpty) {
      throw const ReviewApiException('Missing application ID to check status.');
    }
    try {
      final uri = Uri.parse(host).resolve(
        '/api/v1/coach-applications/${Uri.encodeComponent(trimmed)}/status',
      );
      final response = await _httpClient
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 12));

      final body = _decode(response);
      if (body is! Map<String, dynamic>) {
        throw const ReviewApiException(
          'The server returned an invalid approval status response.',
        );
      }
      return CoachAuthResult.fromJson(body);
    } on ReviewApiException {
      rethrow;
    } catch (_) {
      throw const ReviewApiException(
        'Unable to check approval status. Check the server connection and try again.',
      );
    }
  }

  /// Coach Sign-In using registered mobile number + 4-digit PIN
  /// (`POST /api/v1/coach/login`).
  Future<CoachAuthResult> coachLogin({
    required String phone,
    required String pin,
  }) async {
    final trimmedPhone = phone.trim();
    final trimmedPin = pin.trim();
    try {
      final uri = Uri.parse(host).resolve('/api/v1/coach/login');
      final response = await _httpClient
          .post(
            uri,
            headers: _jsonHeaders,
            body: jsonEncode({
              'phone': trimmedPhone,
              'mobile_number': trimmedPhone,
              'pin': trimmedPin,
              'password': trimmedPin,
            }),
          )
          .timeout(const Duration(seconds: 12));

      if (response.statusCode >= 400 && response.statusCode < 500) {
        try {
          final decoded = jsonDecode(response.body);
          if (decoded is Map<String, dynamic>) {
            final detail = decoded['detail'];
            final payload = {
              ...decoded,
              if (detail is Map<String, dynamic>) ...detail,
            };
            final rawStatus = payload['application_status'] ??
                payload['account_status'] ??
                payload['status'] ??
                payload['approval_status'] ??
                payload['approvalStatus'];
            if (rawStatus is String) {
              final status = CoachAuthResult.normalizeAccountStatus(rawStatus);
              final isExplicitPending = const {
                'pending',
                'pending_verification',
                'pending_approval',
              }.contains(rawStatus.trim().toLowerCase().replaceAll(
                RegExp(r'[ -]'), '_',
              ));
              if (isExplicitPending ||
                  const {'rejected', 'disabled', 'on_hold'}.contains(status)) {
                return CoachAuthResult.fromJson(
                  {...payload, 'application_status': rawStatus},
                  fallbackIdentifier: trimmedPhone,
                );
              }
            }
          }
        } on FormatException {
          // Let the standard decoder handle an unstructured error response.
        }
      }

      final body = _decode(response);
      if (body is! Map<String, dynamic>) {
        throw const ReviewApiException(
          'The server returned an invalid coach login response.',
        );
      }
      return CoachAuthResult.fromJson(
        body,
        fallbackIdentifier: trimmedPhone,
      );
    } on ReviewApiException {
      rethrow;
    } catch (_) {
      throw const ReviewApiException(
        'Unable to sign in. Check the server connection and try again.',
      );
    }
  }

  /// Fetch the authenticated coach's profile (`GET /api/v1/coach/profile`).
  Future<ApprovedCoachSummary> fetchMyCoachProfile({
    required String accessToken,
  }) async {
    try {
      final uri = Uri.parse(host).resolve('/api/v1/coach/profile');
      final response = await _httpClient
          .get(uri, headers: _bearerHeaders(accessToken))
          .timeout(const Duration(seconds: 12));
      final body = _decode(response);
      if (body is! Map<String, dynamic>) {
        throw const ReviewApiException(
          'The server returned an invalid coach profile response.',
        );
      }
      final map = body['coach'] is Map<String, dynamic>
          ? body['coach'] as Map<String, dynamic>
          : body;
      return ApprovedCoachSummary.fromJson(map);
    } on ReviewApiException {
      rethrow;
    } catch (_) {
      throw const ReviewApiException(
        'Unable to load authenticated coach profile.',
      );
    }
  }

  static List<String> _sanitizeTagList(List<String> items) {
    final cleaned = <String>[];
    for (final item in items) {
      final t = item.trim();
      if (t.isEmpty) continue;
      cleaned.add(t.length > 250 ? t.substring(0, 250) : t);
      if (cleaned.length >= 25) break;
    }
    return cleaned;
  }

  static String? _sanitizeText(String? value, {required int maxLength}) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed.length > maxLength
        ? trimmed.substring(0, maxLength)
        : trimmed;
  }

  /// Update the authenticated coach's public profile (`PUT /api/v1/coach/profile`).
  ///
  /// Strictly sends `CoachPublicProfileUpdate` (`additionalProperties: false`).
  /// Only non-null arguments are serialized so omitted fields stay untouched
  /// on the backend (`exclude_unset=True`). Pass empty strings / empty lists to clear.
  Future<ApprovedCoachSummary?> updateMyCoachProfile({
    required String accessToken,
    String? displayName,
    String? bio,
    String? specialization,
    int? experienceYears,
    String? coachingPhilosophy,
    String? academyName,
    List<String>? specializations,
    List<String>? certifications,
    String? availability,
    String? targetAthletes,
    String? sessionFormats,
    String? coachingLocations,
    List<CoachFeePackage>? feePackages,
    List<String>? awards,
    String? address,
    List<dynamic>? documents,
  }) async {
    final payload = <String, dynamic>{
      if (displayName != null)
        'display_name': _sanitizeText(displayName, maxLength: 150),
      if (bio != null) 'bio': _sanitizeText(bio, maxLength: 5000),
      if (specialization != null)
        'specialization': _sanitizeText(specialization, maxLength: 255),
      if (experienceYears != null)
        'experience_years': experienceYears.clamp(0, 100),
      if (coachingPhilosophy != null)
        'coaching_philosophy':
            _sanitizeText(coachingPhilosophy, maxLength: 5000),
      if (academyName != null)
        'academy_name': _sanitizeText(academyName, maxLength: 200),
      if (specializations != null)
        'specializations': _sanitizeTagList(specializations),
      if (certifications != null)
        'certifications': _sanitizeTagList(certifications),
      if (availability != null)
        'availability': _sanitizeText(availability, maxLength: 500),
      if (targetAthletes != null)
        'target_athletes': _sanitizeText(targetAthletes, maxLength: 500),
      if (sessionFormats != null)
        'session_formats': _sanitizeText(sessionFormats, maxLength: 500),
      if (coachingLocations != null)
        'coaching_locations': _sanitizeText(coachingLocations, maxLength: 500),
      if (feePackages != null)
        'fee_packages': feePackages
            .where((p) => p.title.trim().isNotEmpty && p.price.trim().isNotEmpty)
            .take(15)
            .map((e) => e.toBackendJson())
            .toList(),
      if (awards != null) 'awards': _sanitizeTagList(awards),
      if (address != null) 'address': _sanitizeText(address, maxLength: 500),
      if (documents != null) 'documents': documents,
    };

    try {
      final uri = Uri.parse(host).resolve('/api/v1/coach/profile');
      final response = await _httpClient
          .put(
            uri,
            headers: _bearerHeaders(accessToken),
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 12));
      final body = _decode(response);
      if (body is Map<String, dynamic>) {
        final map = body['coach'] is Map<String, dynamic>
            ? body['coach'] as Map<String, dynamic>
            : body;
        if (map.containsKey('id') ||
            map.containsKey('coach_id') ||
            map.containsKey('display_name') ||
            map.containsKey('name')) {
          return ApprovedCoachSummary.fromJson(map);
        }
      }
      return null;
    } on ReviewApiException {
      rethrow;
    } catch (_) {
      throw const ReviewApiException(
        'Unable to update coach profile on the server.',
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

  /// Request a presigned R2 upload URL and upload the raw media bytes
  /// (`POST /api/v1/coach/review-requests/{request_id}/media/upload-request?coach_id=<uuid>`).
  ///
  /// `mediaType` must be `'audio'`, `'snap_frame'`, or `'reference_image'`.
  /// Returns the verified R2 `object_key` to pass to [reply].
  Future<String> uploadReviewMedia(
    String requestId, {
    required String mediaType,
    required String contentType,
    required Uint8List bytes,
  }) async {
    _validateConfiguration();
    if (bytes.isEmpty) {
      throw ReviewApiException('Cannot upload empty $mediaType attachment.');
    }
    if (bytes.lengthInBytes > 15728640) {
      throw ReviewApiException(
        'Selected $mediaType attachment exceeds the 15 MB upload limit.',
      );
    }

    final sha256Hex = sha256.convert(bytes).toString();
    try {
      final path =
          '/api/v1/coach/review-requests/${Uri.encodeComponent(requestId)}/media/upload-request';
      final response = await _httpClient
          .post(
            _uri(path),
            headers: _headers,
            body: jsonEncode({
              'media_type': mediaType,
              'content_type': contentType,
              'file_size_bytes': bytes.lengthInBytes,
              'sha256': sha256Hex,
            }),
          )
          .timeout(const Duration(seconds: 15));

      final body = _decode(response);
      if (body is! Map<String, dynamic>) {
        throw ReviewApiException(
          'Invalid upload-request response for $mediaType.',
        );
      }

      final uploadUrl = (body['upload_url'] ?? '').toString().trim();
      final objectKey = (body['object_key'] ?? '').toString().trim();
      if (uploadUrl.isEmpty || objectKey.isEmpty) {
        throw ReviewApiException(
          'Upload URL missing in server response for $mediaType.',
        );
      }

      final putHeaders = <String, String>{};
      final extraHeaders = body['required_headers'];
      if (extraHeaders is Map && extraHeaders.isNotEmpty) {
        extraHeaders.forEach((k, v) {
          if (v != null && v.toString().trim().isNotEmpty) {
            putHeaders[k.toString()] = v.toString().trim();
          }
        });
      } else {
        putHeaders['Content-Type'] = contentType;
        putHeaders['x-amz-meta-sha256'] = sha256Hex;
      }

      final putRes = await _httpClient
          .put(
            Uri.parse(uploadUrl),
            headers: putHeaders,
            body: bytes,
          )
          .timeout(const Duration(seconds: 45));

      if (putRes.statusCode < 200 || putRes.statusCode >= 300) {
        throw ReviewApiException(
          'Failed to upload $mediaType attachment (HTTP ${putRes.statusCode}).',
          statusCode: putRes.statusCode,
        );
      }

      return objectKey;
    } on ReviewApiException {
      rethrow;
    } catch (_) {
      throw ReviewApiException(
        'Unable to upload $mediaType attachment. Check your connection and try again.',
      );
    }
  }

  /// Upload a new profile image or cover photo
  /// (`POST /api/v1/coach/profile/image/upload-request` & `/complete`).
  Future<String> uploadProfileImage({
    required Uint8List bytes,
    required String contentType,
    String? accessToken,
  }) async {
    if (bytes.isEmpty) {
      throw const ReviewApiException('Cannot upload an empty image.');
    }
    if (bytes.lengthInBytes > 10485760) {
      throw const ReviewApiException('Image exceeds maximum 10 MB limit.');
    }

    final sha256Hex = sha256.convert(bytes).toString();
    try {
      final reqUri =
          Uri.parse(host).resolve('/api/v1/coach/profile/image/upload-request');
      final reqHeaders = accessToken != null && accessToken.trim().isNotEmpty
          ? _bearerHeaders(accessToken)
          : _headers;

      final reqResponse = await _httpClient
          .post(
            reqUri,
            headers: reqHeaders,
            body: jsonEncode({
              'content_type': contentType,
              'file_size_bytes': bytes.lengthInBytes,
              'sha256': sha256Hex,
            }),
          )
          .timeout(const Duration(seconds: 15));

      final reqBody = _decode(reqResponse);
      if (reqBody is! Map<String, dynamic>) {
        throw const ReviewApiException('Invalid profile image upload response.');
      }

      final uploadUrl =
          (reqBody['upload_url'] ?? reqBody['uploadUrl'] ?? '').toString().trim();
      final objectKey =
          (reqBody['object_key'] ?? reqBody['objectKey'] ?? '').toString().trim();
      final publicUrl =
          (reqBody['public_url'] ?? reqBody['publicUrl'] ?? '').toString().trim();

      if (uploadUrl.isNotEmpty && objectKey.isNotEmpty) {
        final putHeaders = <String, String>{};
        final extraHeaders = reqBody['required_headers'];
        if (extraHeaders is Map && extraHeaders.isNotEmpty) {
          extraHeaders.forEach((k, v) {
            if (v != null && v.toString().trim().isNotEmpty) {
              putHeaders[k.toString()] = v.toString().trim();
            }
          });
        } else {
          putHeaders['Content-Type'] = contentType;
          putHeaders['x-amz-meta-sha256'] = sha256Hex;
        }

        final putRes = await _httpClient
            .put(
              Uri.parse(uploadUrl),
              headers: putHeaders,
              body: bytes,
            )
            .timeout(const Duration(seconds: 45));

        if (putRes.statusCode < 200 || putRes.statusCode >= 300) {
          throw ReviewApiException(
            'Failed to upload profile image to storage (HTTP ${putRes.statusCode}).',
            statusCode: putRes.statusCode,
          );
        }

        try {
          final compUri =
              Uri.parse(host).resolve('/api/v1/coach/profile/image/complete');
          await _httpClient.post(
            compUri,
            headers: reqHeaders,
            body: jsonEncode({
              'object_key': objectKey,
              'file_size_bytes': bytes.lengthInBytes,
              'sha256': sha256Hex,
            }),
          );
        } catch (_) {}
      }

      return publicUrl.isNotEmpty ? publicUrl : objectKey;
    } on ReviewApiException {
      rethrow;
    } catch (_) {
      throw const ReviewApiException(
          'Unable to upload profile image. Check server connection.');
    }
  }

  /// Request a presigned R2 upload URL and upload raw document bytes during Coach Sign-Up
  /// (`POST /api/v1/coach-applications/documents/upload-request`).
  Future<Map<String, dynamic>> uploadSignupDocument({
    required String fileName,
    required String contentType,
    required Uint8List bytes,
  }) async {
    if (bytes.isEmpty) {
      throw const ReviewApiException('Cannot upload an empty document file.');
    }
    if (bytes.lengthInBytes > 15728640) {
      throw const ReviewApiException(
        'Selected document file exceeds the 15 MB upload limit.',
      );
    }

    final sha256Hex = sha256.convert(bytes).toString();
    try {
      final uri = Uri.parse(host).resolve('/api/v1/coach-applications/documents/upload-request');
      final response = await _httpClient
          .post(
            uri,
            headers: _jsonHeaders,
            body: jsonEncode({
              'file_name': fileName,
              'content_type': contentType,
              'file_size_bytes': bytes.lengthInBytes,
              'sha256': sha256Hex,
            }),
          )
          .timeout(const Duration(seconds: 15));

      final body = _decode(response);
      if (body is! Map<String, dynamic>) {
        throw const ReviewApiException('Invalid document upload-request response.');
      }

      final uploadUrl = (body['upload_url'] ?? '').toString().trim();
      final objectKey = (body['object_key'] ?? '').toString().trim();
      if (uploadUrl.isEmpty || objectKey.isEmpty) {
        throw const ReviewApiException('Upload URL missing in server document response.');
      }

      final putHeaders = <String, String>{};
      final extraHeaders = body['required_headers'];
      if (extraHeaders is Map && extraHeaders.isNotEmpty) {
        extraHeaders.forEach((k, v) {
          if (v != null && v.toString().trim().isNotEmpty) {
            putHeaders[k.toString()] = v.toString().trim();
          }
        });
      } else {
        putHeaders['Content-Type'] = contentType;
        putHeaders['x-amz-meta-sha256'] = sha256Hex;
      }

      final putRes = await _httpClient
          .put(
            Uri.parse(uploadUrl),
            headers: putHeaders,
            body: bytes,
          )
          .timeout(const Duration(seconds: 45));

      if (putRes.statusCode < 200 || putRes.statusCode >= 300) {
        throw ReviewApiException(
          'Failed to upload document to storage (HTTP ${putRes.statusCode}).',
          statusCode: putRes.statusCode,
        );
      }

      return {
        'key': objectKey,
        'fileName': fileName,
        'contentType': contentType,
        'sizeBytes': bytes.lengthInBytes,
      };
    } on ReviewApiException {
      rethrow;
    } catch (_) {
      throw const ReviewApiException('Unable to upload document. Please check server connection.');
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
    String? audioPath,
    int? audioDurationSeconds,
    String? snapFramePath,
    String? referenceImagePath,
    Map<String, dynamic>? poseData,
    List<dynamic>? frameAnnotations,
    List<dynamic>? recommendedDrills,
  }) async {
    _validateConfiguration();
    if (focus.trim().isEmpty) {
      throw const ReviewApiException('Focus cannot be blank.');
    }
    final cleanAudio = audioPath?.trim();
    final cleanSnap = snapFramePath?.trim();
    final cleanRef = referenceImagePath?.trim();
    final payload = <String, dynamic>{
      'strength': strength,
      'focus': focus,
      'notes': notes,
      'drill': drill,
      if (cleanAudio != null && cleanAudio.isNotEmpty) ...{
        'audio_path': cleanAudio,
        if (audioDurationSeconds != null && audioDurationSeconds > 0)
          'audio_duration_seconds': audioDurationSeconds.clamp(1, 180),
      },
      if (cleanSnap != null && cleanSnap.isNotEmpty)
        'snap_frame_path': cleanSnap,
      if (cleanRef != null && cleanRef.isNotEmpty)
        'reference_image_path': cleanRef,
      if (poseData != null) 'pose_data': poseData,
      if (frameAnnotations != null) 'frame_annotations': frameAnnotations,
      if (recommendedDrills != null) 'recommended_drills': recommendedDrills,
    };
    try {
      final path =
          '/api/v1/coach/review-requests/${Uri.encodeComponent(requestId)}/reply';
      final response = await _httpClient
          .post(
            _uri(path),
            headers: _headers,
            body: jsonEncode(payload),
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

class CoachFeePackage {
  const CoachFeePackage({
    required this.title,
    required this.tag,
    required this.price,
    required this.features,
    this.isHighlighted = false,
  });

  factory CoachFeePackage.fromJson(Map<String, dynamic> json) {
    final rawFeatures = json['features'];
    return CoachFeePackage(
      title: (json['title'] ?? '').toString().trim(),
      tag: (json['tag'] ?? '').toString().trim(),
      price: (json['price'] ?? '').toString().trim(),
      features: rawFeatures is List
          ? rawFeatures
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList()
          : const [],
      isHighlighted:
          (json['is_highlighted'] ?? json['isHighlighted']) == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'title': title,
        'tag': tag,
        'price': price,
        'features': features,
        'isHighlighted': isHighlighted,
      };

  /// Strict `CoachFeePackage` payload (`additionalProperties: false`).
  Map<String, dynamic> toBackendJson() {
    final cleanTitle = title.trim();
    final cleanTag = tag.trim();
    final cleanPrice = price.trim();
    return {
      'title': cleanTitle.length > 150
          ? cleanTitle.substring(0, 150)
          : cleanTitle,
      'tag': cleanTag.isEmpty
          ? null
          : (cleanTag.length > 40 ? cleanTag.substring(0, 40) : cleanTag),
      'price': cleanPrice.length > 80
          ? cleanPrice.substring(0, 80)
          : cleanPrice,
      'features': features
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .take(20)
          .toList(),
      'is_highlighted': isHighlighted,
    };
  }

  final String title;
  final String tag;
  final String price;
  final List<String> features;
  final bool isHighlighted;
}

class AssignedFranchiseInfo {
  const AssignedFranchiseInfo({
    required this.id,
    required this.name,
    this.city = '',
    this.address = '',
  });

  factory AssignedFranchiseInfo.fromJson(Map<String, dynamic> json) {
    return AssignedFranchiseInfo(
      id: (json['id'] ?? json['franchise_id'] ?? json['franchiseId'] ?? '')
          .toString()
          .trim(),
      name: (json['name'] ??
              json['franchise_name'] ??
              json['franchiseName'] ??
              json['title'] ??
              '')
          .toString()
          .trim(),
      city: (json['city'] ?? '').toString().trim(),
      address: (json['address'] ?? json['streetAddress'] ?? '')
          .toString()
          .trim(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        if (city.isNotEmpty) 'city': city,
        if (address.isNotEmpty) 'address': address,
      };

  final String id;
  final String name;
  final String city;
  final String address;

  String get displayLabel {
    if (name.isNotEmpty && city.isNotEmpty) return '$name • $city';
    if (name.isNotEmpty) return name;
    return id;
  }
}

int? _parseNullableInt(dynamic raw) {
  if (raw is int) return raw;
  if (raw is num) return raw.toInt();
  if (raw is String) return int.tryParse(raw.trim());
  return null;
}

String? _parseNullableTrimmedString(dynamic raw) {
  if (raw == null) return null;
  final s = raw.toString().trim();
  return s.isEmpty ? null : s;
}

List<AssignedFranchiseInfo> _parseAssignedFranchises(dynamic raw) {
  if (raw is! List) return const [];
  final parsed = <AssignedFranchiseInfo>[];
  for (final item in raw) {
    if (item is Map<String, dynamic>) {
      final info = AssignedFranchiseInfo.fromJson(item);
      if (info.id.isNotEmpty || info.name.isNotEmpty) {
        parsed.add(info);
      }
    } else if (item is Map) {
      final info = AssignedFranchiseInfo.fromJson(
        Map<String, dynamic>.from(item),
      );
      if (info.id.isNotEmpty || info.name.isNotEmpty) {
        parsed.add(info);
      }
    }
  }
  return parsed;
}

class ApprovedCoachSummary {
  ApprovedCoachSummary({
    required this.id,
    required this.name,
    this.displayName,
    this.coachCode,
    this.phone,
    this.email,
    this.specialization,
    this.experienceYears,
    this.bio,
    this.coachingPhilosophy,
    this.certification,
    this.profileImageUrl,
    this.averageRating,
    this.academyName,
    this.specializations = const [],
    this.certifications = const [],
    this.availability,
    this.targetAthletes,
    this.sessionFormats,
    this.coachingLocations,
    this.feePackages = const [],
    this.awards = const [],
    this.address,
    this.documents = const [],
    this.status,
    this.missingInfoNote,
    this.rejectionReason,
    this.rejectedBy,
    this.assignedFranchiseIds = const [],
    this.assignedFranchises = const [],
    this.subscriptionPlan,
    this.subscriptionStatus,
    this.subscriptionExpiresOn,
    this.sessionsRemaining,
    this.subscriptionPrice,
  });

  static List<String> _stringList(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  factory ApprovedCoachSummary.fromJson(Map<String, dynamic> json) {
    final exp = json['experience_years'];
    final rating = json['average_rating'];
    final rawPkgs = json['fee_packages'];
    final rawFranchises =
        json['assigned_franchises'] ?? json['assignedFranchises'];
    final parsedFranchises = _parseAssignedFranchises(rawFranchises);
    final rawIds = _stringList(
      json['assigned_franchise_ids'] ?? json['assignedFranchiseIds'],
    );
    final mergedIds = rawIds.isNotEmpty
        ? rawIds
        : parsedFranchises
            .map((f) => f.id)
            .where((id) => id.isNotEmpty)
            .toList();

    return ApprovedCoachSummary(
      id: (json['id'] ?? json['coach_id'] ?? '').toString(),
      name: (json['name'] ?? json['full_name'] ?? json['display_name'] ?? 'Coach')
          .toString(),
      displayName: json['display_name'] as String?,
      coachCode: json['coach_code'] as String?,
      phone: (json['phone'] ?? json['mobile_number']) as String?,
      email: json['email'] as String?,
      specialization: json['specialization'] as String?,
      experienceYears: exp is num ? exp.toInt() : null,
      bio: json['bio'] as String?,
      coachingPhilosophy: json['coaching_philosophy'] as String?,
      certification: json['certification'] as String?,
      profileImageUrl: json['profile_image_url'] as String?,
      averageRating: rating is num ? rating.toDouble() : null,
      academyName: json['academy_name'] as String?,
      specializations: _stringList(json['specializations']),
      certifications: _stringList(json['certifications']),
      availability: json['availability'] as String?,
      targetAthletes: json['target_athletes'] as String?,
      sessionFormats: json['session_formats'] as String?,
      coachingLocations: json['coaching_locations'] as String?,
      feePackages: rawPkgs is List
          ? rawPkgs
              .whereType<Map<String, dynamic>>()
              .map(CoachFeePackage.fromJson)
              .toList()
          : const [],
      awards: _stringList(json['awards']),
      address: json['address'] as String?,
      documents: json['documents'] is List ? (json['documents'] as List) : const [],
      status: _parseNullableTrimmedString(
        json['status'] ?? json['approval_status'] ?? json['approvalStatus'],
      ),
      missingInfoNote: _parseNullableTrimmedString(
        json['missing_info_note'] ?? json['missingInfoNote'],
      ),
      rejectionReason: _parseNullableTrimmedString(
        json['rejection_reason'] ?? json['rejectionReason'],
      ),
      rejectedBy: _parseNullableTrimmedString(
        json['rejected_by'] ?? json['rejectedBy'],
      ),
      assignedFranchiseIds: mergedIds,
      assignedFranchises: parsedFranchises,
      subscriptionPlan: _parseNullableTrimmedString(
        json['subscription_plan'] ?? json['subscriptionPlan'],
      ),
      subscriptionStatus: _parseNullableTrimmedString(
        json['subscription_status'] ?? json['subscriptionStatus'],
      ),
      subscriptionExpiresOn: _parseNullableTrimmedString(
        json['subscription_expires_on'] ?? json['subscriptionExpiresOn'],
      ),
      sessionsRemaining: _parseNullableInt(
        json['sessions_remaining'] ?? json['sessionsRemaining'],
      ),
      subscriptionPrice: _parseNullableInt(
        json['subscription_price'] ?? json['subscriptionPrice'],
      ),
    );
  }

  final String id;
  final String name;
  final String? displayName;
  final String? coachCode;
  final String? phone;
  final String? email;
  final String? specialization;
  final int? experienceYears;
  final String? bio;
  final String? coachingPhilosophy;
  final String? certification;
  final String? profileImageUrl;
  final double? averageRating;
  final String? academyName;
  final List<String> specializations;
  final List<String> certifications;
  final String? availability;
  final String? targetAthletes;
  final String? sessionFormats;
  final String? coachingLocations;
  final List<CoachFeePackage> feePackages;
  final List<String> awards;
  final String? address;
  final List<dynamic> documents;
  final String? status;
  final String? missingInfoNote;
  final String? rejectionReason;
  final String? rejectedBy;
  final List<String> assignedFranchiseIds;
  final List<AssignedFranchiseInfo> assignedFranchises;
  final String? subscriptionPlan;
  final String? subscriptionStatus;
  final String? subscriptionExpiresOn;
  final int? sessionsRemaining;
  final int? subscriptionPrice;
}

class CoachNotificationPage {
  const CoachNotificationPage(this.items, this.unreadCount);

  final List<CoachNotification> items;
  final int unreadCount;
}

class CoachNotification {
  const CoachNotification(this.id, this.title, this.message, this.isRead, this.eventType);

  factory CoachNotification.fromJson(Map<String, dynamic> json) =>
      CoachNotification(
        json['id'].toString(),
        json['title'] as String,
        json['message'] as String,
        json['is_read'] == true,
        json['event_type'] as String?,
      );

  final String id;
  final String title;
  final String message;
  final bool isRead;
  final String? eventType;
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
    this.audioUrl,
    this.audioDurationSeconds,
    this.snapFrameUrl,
    this.referenceImageUrl,
    this.mediaExpiresInSeconds,
    this.createdAt,
    this.reviewedAt,
    this.targetArea,
    this.selectedFeePackage,
    this.poseData,
    this.frameAnnotations,
    this.recommendedDrills,
  });

  factory CoachReviewRequest.fromJson(Map<String, dynamic> json) {
    final rawPlayerId = json['player_id'];
    final rawName = json['player_name'] as String?;
    final rawAudioDur = json['audio_duration_seconds'];
    final rawMediaExp = json['media_expires_in_seconds'];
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
      audioUrl: (json['audio_url'] as String?)?.trim(),
      audioDurationSeconds: rawAudioDur is num ? rawAudioDur.toInt() : null,
      snapFrameUrl: (json['snap_frame_url'] as String?)?.trim(),
      referenceImageUrl: (json['reference_image_url'] as String?)?.trim(),
      mediaExpiresInSeconds: rawMediaExp is num ? rawMediaExp.toInt() : null,
      createdAt: DateTime.tryParse((json['created_at'] ?? '').toString()),
      reviewedAt: DateTime.tryParse((json['reviewed_at'] ?? '').toString()),
      targetArea: (json['target_area'] ?? json['topic'])?.toString(),
      selectedFeePackage: json['fee_package'] is Map<String, dynamic>
          ? json['fee_package'] as Map<String, dynamic>
          : null,
      poseData: json['pose_data'] is Map<String, dynamic>
          ? json['pose_data'] as Map<String, dynamic>
          : null,
      frameAnnotations: json['frame_annotations'] is List
          ? json['frame_annotations'] as List
          : null,
      recommendedDrills: json['recommended_drills'] is List
          ? json['recommended_drills'] as List
          : null,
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
  final String? audioUrl;
  final int? audioDurationSeconds;
  final String? snapFrameUrl;
  final String? referenceImageUrl;
  final int? mediaExpiresInSeconds;
  final DateTime? createdAt;
  final DateTime? reviewedAt;
  final String? targetArea;
  final Map<String, dynamic>? selectedFeePackage;
  final Map<String, dynamic>? poseData;
  final List<dynamic>? frameAnnotations;
  final List<dynamic>? recommendedDrills;

  bool get isPending => status.toLowerCase() == 'pending';
  bool get isPublished => status.toLowerCase() == 'published';
  bool get hasVideo => videoPath != null && videoPath!.isNotEmpty;
  bool get hasAudio => audioUrl != null && audioUrl!.isNotEmpty;
  bool get hasSnapFrame => snapFrameUrl != null && snapFrameUrl!.isNotEmpty;
  bool get hasReferenceImage =>
      referenceImageUrl != null && referenceImageUrl!.isNotEmpty;
  bool get hasMediaAttachments => hasAudio || hasSnapFrame || hasReferenceImage;

  String get location => [
        if (sessionId != null && sessionId!.isNotEmpty) 'Session $sessionId',
        if (over != null && over!.isNotEmpty) 'Over $over',
        if (ball != null && ball!.isNotEmpty) 'Ball $ball',
      ].join(' • ');
}

class CoachSignupPayload {
  const CoachSignupPayload({
    required this.fullName,
    required this.email,
    required this.mobileNumber,
    this.pin = '1234',
    this.displayName,
    this.address,
    this.experienceYears,
    this.specialization,
    this.bio,
    this.coachingPhilosophy,
    this.academyName,
    this.specializations = const [],
    this.certifications = const [],
    this.availability,
    this.targetAthletes,
    this.sessionFormats,
    this.coachingLocations,
    this.feePackages = const [],
    this.awards = const [],
    this.documents = const [],
  });

  factory CoachSignupPayload.fromJson(Map<String, dynamic> json) {
    return CoachSignupPayload(
      fullName: (json['full_name'] ?? json['name'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      mobileNumber: (json['mobile_number'] ?? json['phone'] ?? '').toString(),
      pin: (json['pin'] ?? '').toString(),
      displayName: json['display_name'] as String?,
      address: json['address'] as String?,
      experienceYears: json['experience_years'] is num
          ? (json['experience_years'] as num).toInt()
          : null,
      specialization: json['specialization'] as String?,
      bio: json['bio'] as String?,
      coachingPhilosophy: json['coaching_philosophy'] as String?,
      academyName: json['academy_name'] as String?,
      specializations: json['specializations'] is List
          ? (json['specializations'] as List)
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList()
          : const [],
      certifications: json['certifications'] is List
          ? (json['certifications'] as List)
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList()
          : const [],
      availability: json['availability'] as String?,
      targetAthletes: json['target_athletes'] as String?,
      sessionFormats: json['session_formats'] as String?,
      coachingLocations: json['coaching_locations'] as String?,
      feePackages: json['fee_packages'] is List
          ? (json['fee_packages'] as List)
              .whereType<Map<String, dynamic>>()
              .map(CoachFeePackage.fromJson)
              .toList()
          : const [],
      awards: json['awards'] is List
          ? (json['awards'] as List)
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList()
          : const [],
      documents: json['documents'] is List
          ? (json['documents'] as List)
          : const [],
    );
  }

  final String fullName;
  final String email;
  final String mobileNumber;
  final String pin;
  final String? displayName;
  final String? address;
  final int? experienceYears;
  final String? specialization;
  final String? bio;
  final String? coachingPhilosophy;
  final String? academyName;
  final List<String> specializations;
  final List<String> certifications;
  final String? availability;
  final String? targetAthletes;
  final String? sessionFormats;
  final String? coachingLocations;
  final List<CoachFeePackage> feePackages;
  final List<String> awards;
  final List<dynamic> documents;

  /// Full `CoachApplicationCreate` schema including optional profile & document fields.
  Map<String, dynamic> toJson() => {
        'full_name': fullName.trim(),
        'email': email.trim(),
        'mobile_number': mobileNumber.trim(),
        if (pin.trim().isNotEmpty) 'pin': pin.trim(),
        if (displayName?.trim().isNotEmpty ?? false)
          'display_name': displayName!.trim(),
        if (address?.trim().isNotEmpty ?? false) 'address': address!.trim(),
        if (experienceYears != null) 'experience_years': experienceYears,
        if (specialization?.trim().isNotEmpty ?? false)
          'specialization': specialization!.trim(),
        if (bio?.trim().isNotEmpty ?? false) 'bio': bio!.trim(),
        if (coachingPhilosophy?.trim().isNotEmpty ?? false)
          'coaching_philosophy': coachingPhilosophy!.trim(),
        if (academyName?.trim().isNotEmpty ?? false)
          'academy_name': academyName!.trim(),
        if (specializations.isNotEmpty) 'specializations': specializations,
        if (certifications.isNotEmpty) 'certifications': certifications,
        if (availability?.trim().isNotEmpty ?? false)
          'availability': availability!.trim(),
        if (targetAthletes?.trim().isNotEmpty ?? false)
          'target_athletes': targetAthletes!.trim(),
        if (sessionFormats?.trim().isNotEmpty ?? false)
          'session_formats': sessionFormats!.trim(),
        if (coachingLocations?.trim().isNotEmpty ?? false)
          'coaching_locations': coachingLocations!.trim(),
        if (feePackages.isNotEmpty)
          'fee_packages': feePackages.map((e) => e.toBackendJson()).toList(),
        if (awards.isNotEmpty) 'awards': awards,
        if (documents.isNotEmpty) 'documents': documents,
      };
}

class CoachAuthResult {
  const CoachAuthResult({
    required this.status,
    required this.rawStatus,
    this.message = '',
    this.applicationId,
    this.coachId,
    this.accessToken,
    this.expiresIn,
    this.identifier = '',
    this.submittedAt,
    this.updatedAt,
    this.coach,
    this.missingInfoNote,
    this.rejectionReason,
    this.rejectedBy,
    this.assignedFranchiseIds = const [],
    this.assignedFranchises = const [],
    this.subscriptionPlan,
    this.subscriptionStatus,
    this.subscriptionExpiresOn,
    this.sessionsRemaining,
    this.subscriptionPrice,
    this.extraFields = const {},
  });

  static String normalizeAccountStatus(String raw) {
    final s = raw.trim().toLowerCase().replaceAll('-', '_').replaceAll(' ', '_');
    return switch (s) {
      'approved' || 'active' || 'verified' => 'approved',
      'partially_approved' ||
      'partial_approval' ||
      'needs_profile_setup' ||
      'partial' =>
        'partially_approved',
      'on_hold' ||
      'onhold' ||
      'needs_documents' ||
      'missing_info' ||
      'info_requested' =>
        'on_hold',
      'disabled' || 'suspended' || 'deactivated' || 'inactive' => 'disabled',
      'rejected' || 'declined' || 'withdrawn' => 'rejected',
      _ => 'pending',
    };
  }

  factory CoachAuthResult.fromJson(
    Map<String, dynamic> json, {
    String fallbackIdentifier = '',
  }) {
    final rawStatusStr = (json['application_status'] ??
            json['status'] ??
            json['approval_status'] ??
            json['approvalStatus'] ??
            (json['coach_id'] != null ||
                    json['access_token'] != null ||
                    json['coach'] != null
                ? 'approved'
                : 'pending'))
        .toString()
        .trim()
        .toLowerCase();

    final normalizedStatus = normalizeAccountStatus(rawStatusStr);

    final rawCoach = json['coach'];
    ApprovedCoachSummary? coachSummary;
    if (rawCoach is Map<String, dynamic>) {
      coachSummary = ApprovedCoachSummary.fromJson(rawCoach);
    } else if ((json['id'] != null || json['coach_id'] != null) &&
        (json['name'] != null || json['full_name'] != null) &&
        (normalizedStatus == 'approved' || normalizedStatus == 'partially_approved')) {
      coachSummary = ApprovedCoachSummary.fromJson(json);
    }

    final resolvedCoachId = (json['coach_id'] ??
            coachSummary?.id ??
            ((normalizedStatus == 'approved' || normalizedStatus == 'partially_approved') ? json['id'] : null))
        ?.toString()
        .trim();

    final resolvedApplicationId =
        (json['application_id'] ?? json['request_id'])?.toString().trim();

    final rawExpires = json['expires_in'];

    final parsedFranchises = _parseAssignedFranchises(
      json['assigned_franchises'] ?? json['assignedFranchises'],
    );
    final rawFranchiseIds = ApprovedCoachSummary._stringList(
      json['assigned_franchise_ids'] ?? json['assignedFranchiseIds'],
    );
    final mergedFranchiseIds = rawFranchiseIds.isNotEmpty
        ? rawFranchiseIds
        : (coachSummary?.assignedFranchiseIds.isNotEmpty == true
            ? coachSummary!.assignedFranchiseIds
            : parsedFranchises
                .map((f) => f.id)
                .where((id) => id.isNotEmpty)
                .toList());

    return CoachAuthResult(
      status: normalizedStatus,
      rawStatus: rawStatusStr,
      message: (json['message'] ?? json['detail'] ?? '').toString(),
      applicationId: (resolvedApplicationId != null &&
              resolvedApplicationId.isNotEmpty)
          ? resolvedApplicationId
          : null,
      coachId: (resolvedCoachId != null && resolvedCoachId.isNotEmpty)
          ? resolvedCoachId
          : null,
      accessToken: (json['access_token'] ?? json['token'])?.toString(),
      expiresIn: rawExpires is num ? rawExpires.toInt() : null,
      identifier: (json['identifier'] ??
              json['mobile_number'] ??
              json['phone'] ??
              json['email'] ??
              fallbackIdentifier)
          .toString(),
      submittedAt: json['submitted_at']?.toString(),
      updatedAt: json['updated_at']?.toString(),
      coach: coachSummary,
      missingInfoNote: _parseNullableTrimmedString(
        json['missing_info_note'] ??
            json['missingInfoNote'] ??
            coachSummary?.missingInfoNote,
      ),
      rejectionReason: _parseNullableTrimmedString(
        json['rejection_reason'] ??
            json['rejectionReason'] ??
            coachSummary?.rejectionReason,
      ),
      rejectedBy: _parseNullableTrimmedString(
        json['rejected_by'] ??
            json['rejectedBy'] ??
            coachSummary?.rejectedBy,
      ),
      assignedFranchiseIds: mergedFranchiseIds,
      assignedFranchises: parsedFranchises.isNotEmpty
          ? parsedFranchises
          : (coachSummary?.assignedFranchises ?? const []),
      subscriptionPlan: _parseNullableTrimmedString(
        json['subscription_plan'] ??
            json['subscriptionPlan'] ??
            coachSummary?.subscriptionPlan,
      ),
      subscriptionStatus: _parseNullableTrimmedString(
        json['subscription_status'] ??
            json['subscriptionStatus'] ??
            coachSummary?.subscriptionStatus,
      ),
      subscriptionExpiresOn: _parseNullableTrimmedString(
        json['subscription_expires_on'] ??
            json['subscriptionExpiresOn'] ??
            coachSummary?.subscriptionExpiresOn,
      ),
      sessionsRemaining: _parseNullableInt(
        json['sessions_remaining'] ??
            json['sessionsRemaining'] ??
            coachSummary?.sessionsRemaining,
      ),
      subscriptionPrice: _parseNullableInt(
        json['subscription_price'] ??
            json['subscriptionPrice'] ??
            coachSummary?.subscriptionPrice,
      ),
      extraFields: rawCoach is Map<String, dynamic> ? rawCoach : json,
    );
  }

  final String status;
  final String rawStatus;
  final String message;
  final String? applicationId;
  final String? coachId;
  final String? accessToken;
  final int? expiresIn;
  final String identifier;
  final String? submittedAt;
  final String? updatedAt;
  final ApprovedCoachSummary? coach;
  final String? missingInfoNote;
  final String? rejectionReason;
  final String? rejectedBy;
  final List<String> assignedFranchiseIds;
  final List<AssignedFranchiseInfo> assignedFranchises;
  final String? subscriptionPlan;
  final String? subscriptionStatus;
  final String? subscriptionExpiresOn;
  final int? sessionsRemaining;
  final int? subscriptionPrice;
  final Map<String, dynamic> extraFields;

  bool get isApproved => status == 'approved';
  bool get isPartiallyApproved => status == 'partially_approved';
  bool get hasAuthenticatedSession =>
      (status == 'approved' || status == 'partially_approved') &&
      coachId != null &&
      coachId!.isNotEmpty;
  bool get isPending => status == 'pending';
  bool get isOnHold => status == 'on_hold';
  bool get isDisabled => status == 'disabled';
  bool get isRejected => status == 'rejected';
}
