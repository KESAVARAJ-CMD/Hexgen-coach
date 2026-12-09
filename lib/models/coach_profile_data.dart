import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import '../core/network/review_api.dart';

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
      title: (json['title'] ?? '').toString(),
      tag: (json['tag'] ?? '').toString(),
      price: (json['price'] ?? '').toString(),
      features: rawFeatures is List
          ? rawFeatures.map((e) => e.toString()).where((e) => e.trim().isNotEmpty).toList()
          : const [],
      isHighlighted: json['isHighlighted'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'title': title,
        'tag': tag,
        'price': price,
        'features': features,
        'isHighlighted': isHighlighted,
      };

  final String title;
  final String tag;
  final String price;
  final List<String> features;
  final bool isHighlighted;
}

class CoachProfileData {
  const CoachProfileData({
    required this.coachId,
    required this.name,
    this.displayName = '',
    this.coachCode = '',
    this.phone = '',
    this.email = '',
    this.academyName = '',
    this.tagline = '',
    this.profileImageUrl,
    this.experienceYears,
    this.averageRating,
    this.cloudSpecialization = '',
    this.certifications = const [],
    this.aboutBio = '',
    this.specializations = const [],
    this.availability = '',
    this.targetAthletes = '',
    this.sessionFormats = '',
    this.coachingLocations = '',
    this.feePackages = const [],
    this.awards = const [],
    this.isCloudSynced = false,
  });

  factory CoachProfileData.fromJson(Map<String, dynamic> json) {
    final exp = json['experienceYears'];
    final rating = json['averageRating'];
    return CoachProfileData(
      coachId: (json['coachId'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      displayName: (json['displayName'] ?? '').toString(),
      coachCode: (json['coachCode'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      academyName: (json['academyName'] ?? '').toString(),
      tagline: (json['tagline'] ?? '').toString(),
      profileImageUrl: json['profileImageUrl'] as String?,
      experienceYears: exp is num ? exp.toInt() : null,
      averageRating: rating is num ? rating.toDouble() : null,
      cloudSpecialization: (json['cloudSpecialization'] ?? '').toString(),
      certifications: _stringList(json['certifications']),
      aboutBio: (json['aboutBio'] ?? '').toString(),
      specializations: _stringList(json['specializations']),
      availability: (json['availability'] ?? '').toString(),
      targetAthletes: (json['targetAthletes'] ?? '').toString(),
      sessionFormats: (json['sessionFormats'] ?? '').toString(),
      coachingLocations: (json['coachingLocations'] ?? '').toString(),
      feePackages: (json['feePackages'] is List)
          ? (json['feePackages'] as List)
              .whereType<Map<String, dynamic>>()
              .map(CoachFeePackage.fromJson)
              .toList()
          : const [],
      awards: _stringList(json['awards']),
      isCloudSynced: json['isCloudSynced'] == true,
    );
  }

  static List<String> _stringList(dynamic raw) {
    if (raw is! List) return const [];
    return raw.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
  }

  final String coachId;
  final String name;
  final String displayName;
  final String coachCode;
  final String phone;
  final String email;
  final String academyName;
  final String tagline;
  final String? profileImageUrl;
  final int? experienceYears;
  final double? averageRating;
  final String cloudSpecialization;
  final List<String> certifications;
  final String aboutBio;
  final List<String> specializations;
  final String availability;
  final String targetAthletes;
  final String sessionFormats;
  final String coachingLocations;
  final List<CoachFeePackage> feePackages;
  final List<String> awards;
  final bool isCloudSynced;

  String get effectiveName {
    if (displayName.trim().isNotEmpty) return displayName.trim();
    if (name.trim().isNotEmpty) return name.trim();
    return 'Coach';
  }

  String get shortIdLabel {
    if (coachCode.trim().isNotEmpty) return coachCode.trim();
    if (coachId.length > 12) return '${coachId.substring(0, 8)}...';
    return coachId;
  }

  List<String> get effectiveSpecializations {
    final set = <String>{
      if (cloudSpecialization.trim().isNotEmpty) cloudSpecialization.trim(),
      ...specializations,
    };
    return set.toList();
  }

  CoachProfileData copyWith({
    String? coachId,
    String? name,
    String? displayName,
    String? coachCode,
    String? phone,
    String? email,
    String? academyName,
    String? tagline,
    String? profileImageUrl,
    bool clearProfileImageUrl = false,
    int? experienceYears,
    double? averageRating,
    String? cloudSpecialization,
    List<String>? certifications,
    String? aboutBio,
    List<String>? specializations,
    String? availability,
    String? targetAthletes,
    String? sessionFormats,
    String? coachingLocations,
    List<CoachFeePackage>? feePackages,
    List<String>? awards,
    bool? isCloudSynced,
  }) {
    return CoachProfileData(
      coachId: coachId ?? this.coachId,
      name: name ?? this.name,
      displayName: displayName ?? this.displayName,
      coachCode: coachCode ?? this.coachCode,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      academyName: academyName ?? this.academyName,
      tagline: tagline ?? this.tagline,
      profileImageUrl: clearProfileImageUrl ? null : (profileImageUrl ?? this.profileImageUrl),
      experienceYears: experienceYears ?? this.experienceYears,
      averageRating: averageRating ?? this.averageRating,
      cloudSpecialization: cloudSpecialization ?? this.cloudSpecialization,
      certifications: certifications ?? this.certifications,
      aboutBio: aboutBio ?? this.aboutBio,
      specializations: specializations ?? this.specializations,
      availability: availability ?? this.availability,
      targetAthletes: targetAthletes ?? this.targetAthletes,
      sessionFormats: sessionFormats ?? this.sessionFormats,
      coachingLocations: coachingLocations ?? this.coachingLocations,
      feePackages: feePackages ?? this.feePackages,
      awards: awards ?? this.awards,
      isCloudSynced: isCloudSynced ?? this.isCloudSynced,
    );
  }

  CoachProfileData mergeCloudSummary(ApprovedCoachSummary summary) {
    final cloudBio = (summary.bio ?? '').trim();
    final cloudSpec = (summary.specialization ?? '').trim();
    final cloudDisplay = (summary.displayName ?? '').trim();
    final cloudCode = (summary.coachCode ?? '').trim();
    final cloudImage = (summary.profileImageUrl ?? '').trim();

    return copyWith(
      coachId: summary.id,
      name: summary.name.trim().isNotEmpty ? summary.name.trim() : name,
      displayName: displayName.isNotEmpty ? displayName : cloudDisplay,
      coachCode: coachCode.isNotEmpty ? coachCode : cloudCode,
      profileImageUrl: cloudImage.isNotEmpty ? cloudImage : profileImageUrl,
      experienceYears: summary.experienceYears ?? experienceYears,
      averageRating: summary.averageRating ?? averageRating,
      cloudSpecialization: cloudSpec.isNotEmpty ? cloudSpec : cloudSpecialization,
      aboutBio: aboutBio.isNotEmpty ? aboutBio : cloudBio,
      isCloudSynced: true,
    );
  }

  CoachProfileData mergeSignupPayload(CoachSignupPayload payload) {
    return copyWith(
      name: name.trim().isNotEmpty ? name : payload.name,
      displayName: displayName.trim().isNotEmpty
          ? displayName
          : (payload.displayName.trim().isNotEmpty ? payload.displayName : payload.name),
      phone: phone.trim().isNotEmpty ? phone : payload.phone,
      email: email.trim().isNotEmpty ? email : payload.email,
      academyName: academyName.trim().isNotEmpty ? academyName : payload.academyName,
      coachingLocations: coachingLocations.trim().isNotEmpty
          ? coachingLocations
          : payload.coachingLocations,
      cloudSpecialization: cloudSpecialization.trim().isNotEmpty
          ? cloudSpecialization
          : payload.specialization,
      experienceYears: experienceYears ?? payload.experienceYears,
      aboutBio: aboutBio.trim().isNotEmpty ? aboutBio : payload.bio,
      certifications: certifications.isNotEmpty ? certifications : payload.certifications,
      specializations: specializations.isNotEmpty ? specializations : payload.specializations,
      availability: availability.trim().isNotEmpty ? availability : payload.availability,
      targetAthletes:
          targetAthletes.trim().isNotEmpty ? targetAthletes : payload.targetAthletes,
      sessionFormats:
          sessionFormats.trim().isNotEmpty ? sessionFormats : payload.sessionFormats,
      awards: awards.isNotEmpty ? awards : payload.awards,
    );
  }

  CoachProfileData mergeAuthExtras(Map<String, dynamic> extra) {
    String str(String key) => (extra[key] ?? '').toString().trim();
    List<String> list(String key) => _stringList(extra[key]);
    final exp = extra['experience_years'];

    return copyWith(
      phone: phone.isNotEmpty ? phone : str('phone'),
      email: email.isNotEmpty ? email : str('email'),
      academyName: academyName.isNotEmpty ? academyName : str('academy_name'),
      coachingLocations:
          coachingLocations.isNotEmpty ? coachingLocations : str('coaching_locations'),
      cloudSpecialization:
          cloudSpecialization.isNotEmpty ? cloudSpecialization : str('specialization'),
      experienceYears: experienceYears ?? (exp is num ? exp.toInt() : null),
      aboutBio: aboutBio.isNotEmpty ? aboutBio : str('bio'),
      certifications: certifications.isNotEmpty ? certifications : list('certifications'),
      specializations:
          specializations.isNotEmpty ? specializations : list('specializations'),
      availability: availability.isNotEmpty ? availability : str('availability'),
      targetAthletes:
          targetAthletes.isNotEmpty ? targetAthletes : str('target_athletes'),
      sessionFormats:
          sessionFormats.isNotEmpty ? sessionFormats : str('session_formats'),
      awards: awards.isNotEmpty ? awards : list('awards'),
    );
  }

  Map<String, dynamic> toJson() => {
        'coachId': coachId,
        'name': name,
        'displayName': displayName,
        'coachCode': coachCode,
        'phone': phone,
        'email': email,
        'academyName': academyName,
        'tagline': tagline,
        'profileImageUrl': profileImageUrl,
        'experienceYears': experienceYears,
        'averageRating': averageRating,
        'cloudSpecialization': cloudSpecialization,
        'certifications': certifications,
        'aboutBio': aboutBio,
        'specializations': specializations,
        'availability': availability,
        'targetAthletes': targetAthletes,
        'sessionFormats': sessionFormats,
        'coachingLocations': coachingLocations,
        'feePackages': feePackages.map((e) => e.toJson()).toList(),
        'awards': awards,
        'isCloudSynced': isCloudSynced,
      };
}

class PendingCoachApplication {
  const PendingCoachApplication({
    required this.payload,
    required this.status,
    this.requestId,
    this.message = '',
    this.submittedAtIso = '',
  });

  factory PendingCoachApplication.fromJson(Map<String, dynamic> json) {
    final rawPayload = json['payload'];
    return PendingCoachApplication(
      payload: rawPayload is Map<String, dynamic>
          ? CoachSignupPayload.fromJson(rawPayload)
          : CoachSignupPayload.fromJson(json),
      status: (json['status'] ?? 'pending').toString(),
      requestId: json['requestId']?.toString(),
      message: (json['message'] ?? '').toString(),
      submittedAtIso: (json['submittedAtIso'] ?? '').toString(),
    );
  }

  final CoachSignupPayload payload;
  final String status;
  final String? requestId;
  final String message;
  final String submittedAtIso;

  String get primaryIdentifier =>
      payload.phone.trim().isNotEmpty ? payload.phone.trim() : payload.email.trim();

  Map<String, dynamic> toJson() => {
        'payload': payload.toJson(),
        'status': status,
        'requestId': requestId,
        'message': message,
        'submittedAtIso': submittedAtIso,
      };
}

class CoachProfileStorage {
  static String _keyFor(String coachId) => 'coach_profile_${coachId.trim()}';
  static const _pendingAppKey = 'pending_coach_application';

  static Future<CoachProfileData> loadForCoach({
    required String coachId,
    required String fallbackName,
    required String fallbackAcademy,
    ApprovedCoachSummary? cloudCoach,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyFor(coachId));

    CoachProfileData base;
    if (raw != null && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          base = CoachProfileData.fromJson(decoded);
        } else {
          base = CoachProfileData(
            coachId: coachId,
            name: fallbackName,
            academyName: fallbackAcademy,
          );
        }
      } catch (_) {
        base = CoachProfileData(
          coachId: coachId,
          name: fallbackName,
          academyName: fallbackAcademy,
        );
      }
    } else {
      base = CoachProfileData(
        coachId: coachId,
        name: fallbackName,
        academyName: fallbackAcademy,
      );
    }

    if (cloudCoach != null) {
      base = base.mergeCloudSummary(cloudCoach);
    }
    return base;
  }

  static Future<void> saveForCoach(CoachProfileData profile) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyFor(profile.coachId), jsonEncode(profile.toJson()));
  }

  static Future<void> savePendingApplication(PendingCoachApplication app) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pendingAppKey, jsonEncode(app.toJson()));
  }

  static Future<PendingCoachApplication?> loadPendingApplication() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_pendingAppKey);
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return PendingCoachApplication.fromJson(decoded);
      }
    } catch (_) {}
    return null;
  }

  static Future<void> clearPendingApplication() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_pendingAppKey);
  }
}
