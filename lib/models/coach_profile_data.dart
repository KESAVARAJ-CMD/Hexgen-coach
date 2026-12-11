import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import '../core/network/review_api.dart';

export '../core/network/review_api.dart'
    show AssignedFranchiseInfo, CoachFeePackage;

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
    this.address = '',
    this.documents = const [],
    this.accountStatus = 'APPROVED',
    this.missingInfoNote,
    this.rejectionReason,
    this.rejectedBy,
    this.assignedFranchiseIds = const [],
    this.assignedFranchises = const [],
    this.subscriptionPlan = '',
    this.subscriptionStatus = '',
    this.subscriptionExpiresOn = '',
    this.sessionsRemaining,
    this.subscriptionPrice,
    this.isCloudSynced = false,
  });

  static int? _asNullableInt(dynamic raw) {
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw.trim());
    return null;
  }

  static String? _asTrimmedNullable(dynamic raw) {
    if (raw == null) return null;
    final s = raw.toString().trim();
    return s.isEmpty ? null : s;
  }

  static List<AssignedFranchiseInfo> _franchiseList(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => AssignedFranchiseInfo.fromJson(Map<String, dynamic>.from(e)))
        .where((f) => f.id.isNotEmpty || f.name.isNotEmpty)
        .toList();
  }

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
      address: (json['address'] ?? '').toString(),
      documents: json['documents'] is List ? (json['documents'] as List) : const [],
      accountStatus: _asTrimmedNullable(
            json['accountStatus'] ??
                json['status'] ??
                json['approvalStatus'] ??
                json['approval_status'],
          ) ??
          'APPROVED',
      missingInfoNote: _asTrimmedNullable(
        json['missingInfoNote'] ?? json['missing_info_note'],
      ),
      rejectionReason: _asTrimmedNullable(
        json['rejectionReason'] ?? json['rejection_reason'],
      ),
      rejectedBy: _asTrimmedNullable(json['rejectedBy'] ?? json['rejected_by']),
      assignedFranchiseIds: _stringList(
        json['assignedFranchiseIds'] ?? json['assigned_franchise_ids'],
      ),
      assignedFranchises: _franchiseList(
        json['assignedFranchises'] ?? json['assigned_franchises'],
      ),
      subscriptionPlan: (json['subscriptionPlan'] ??
              json['subscription_plan'] ??
              '')
          .toString()
          .trim(),
      subscriptionStatus: (json['subscriptionStatus'] ??
              json['subscription_status'] ??
              '')
          .toString()
          .trim(),
      subscriptionExpiresOn: (json['subscriptionExpiresOn'] ??
              json['subscription_expires_on'] ??
              '')
          .toString()
          .trim(),
      sessionsRemaining: _asNullableInt(
        json['sessionsRemaining'] ?? json['sessions_remaining'],
      ),
      subscriptionPrice: _asNullableInt(
        json['subscriptionPrice'] ?? json['subscription_price'],
      ),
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
  final String address;
  final List<dynamic> documents;
  final String accountStatus;
  final String? missingInfoNote;
  final String? rejectionReason;
  final String? rejectedBy;
  final List<String> assignedFranchiseIds;
  final List<AssignedFranchiseInfo> assignedFranchises;
  final String subscriptionPlan;
  final String subscriptionStatus;
  final String subscriptionExpiresOn;
  final int? sessionsRemaining;
  final int? subscriptionPrice;
  final bool isCloudSynced;

  bool get isPartiallyApproved =>
      accountStatus.toUpperCase().contains('PARTIAL') ||
      accountStatus.toUpperCase().contains('SETUP');

  bool get hasSubscriptionInfo =>
      subscriptionPlan.trim().isNotEmpty ||
      subscriptionStatus.trim().isNotEmpty ||
      subscriptionExpiresOn.trim().isNotEmpty ||
      sessionsRemaining != null ||
      subscriptionPrice != null;

  bool get hasAssignedArenas =>
      assignedFranchises.isNotEmpty || assignedFranchiseIds.isNotEmpty;

  List<String> get effectiveAssignedArenaLabels {
    if (assignedFranchises.isNotEmpty) {
      return assignedFranchises.map((f) => f.displayLabel).toList();
    }
    return assignedFranchiseIds;
  }

  bool get hasAdminNotice {
    final normalized = accountStatus.trim().toUpperCase();
    return (missingInfoNote?.trim().isNotEmpty ?? false) ||
        (rejectionReason?.trim().isNotEmpty ?? false) ||
        (normalized.isNotEmpty && normalized != 'APPROVED' && normalized != 'VERIFIED');
  }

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
    String? address,
    List<dynamic>? documents,
    String? accountStatus,
    String? missingInfoNote,
    String? rejectionReason,
    String? rejectedBy,
    List<String>? assignedFranchiseIds,
    List<AssignedFranchiseInfo>? assignedFranchises,
    String? subscriptionPlan,
    String? subscriptionStatus,
    String? subscriptionExpiresOn,
    int? sessionsRemaining,
    int? subscriptionPrice,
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
      certifications: certifications ?? List<String>.from(this.certifications),
      aboutBio: aboutBio ?? this.aboutBio,
      specializations: specializations ?? List<String>.from(this.specializations),
      availability: availability ?? this.availability,
      targetAthletes: targetAthletes ?? this.targetAthletes,
      sessionFormats: sessionFormats ?? this.sessionFormats,
      coachingLocations: coachingLocations ?? this.coachingLocations,
      feePackages: feePackages ?? List<CoachFeePackage>.from(this.feePackages),
      awards: awards ?? List<String>.from(this.awards),
      address: address ?? this.address,
      documents: documents ?? List<dynamic>.from(this.documents),
      accountStatus: accountStatus ?? this.accountStatus,
      missingInfoNote: missingInfoNote ?? this.missingInfoNote,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      rejectedBy: rejectedBy ?? this.rejectedBy,
      assignedFranchiseIds:
          assignedFranchiseIds ?? List<String>.from(this.assignedFranchiseIds),
      assignedFranchises:
          assignedFranchises ?? List<AssignedFranchiseInfo>.from(this.assignedFranchises),
      subscriptionPlan: subscriptionPlan ?? this.subscriptionPlan,
      subscriptionStatus: subscriptionStatus ?? this.subscriptionStatus,
      subscriptionExpiresOn:
          subscriptionExpiresOn ?? this.subscriptionExpiresOn,
      sessionsRemaining: sessionsRemaining ?? this.sessionsRemaining,
      subscriptionPrice: subscriptionPrice ?? this.subscriptionPrice,
      isCloudSynced: isCloudSynced ?? this.isCloudSynced,
    );
  }

  CoachProfileData mergeCloudSummary(
    ApprovedCoachSummary summary, {
    bool preferCloud = false,
    bool allowLegacyCertificationFallback = true,
  }) {
    final cloudBio = (summary.bio ?? '').trim();
    final cloudSpec = (summary.specialization ?? '').trim();
    final cloudDisplay = (summary.displayName ?? '').trim();
    final cloudCode = (summary.coachCode ?? '').trim();
    final cloudImage = (summary.profileImageUrl ?? '').trim();
    final cloudPhone = (summary.phone ?? '').trim();
    final cloudEmail = (summary.email ?? '').trim();
    final cloudPhilosophy = (summary.coachingPhilosophy ?? '').trim();
    final cloudAcademy = (summary.academyName ?? '').trim();
    final cloudAvailability = (summary.availability ?? '').trim();
    final cloudTargets = (summary.targetAthletes ?? '').trim();
    final cloudFormats = (summary.sessionFormats ?? '').trim();
    final cloudLocations = (summary.coachingLocations ?? '').trim();
    final legacyCerts = (summary.certification ?? '')
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final cloudCerts = summary.certifications.isNotEmpty
        ? summary.certifications
        : (allowLegacyCertificationFallback ? legacyCerts : const <String>[]);

    String pickStr(String local, String cloud) {
      if (preferCloud) return cloud.isNotEmpty ? cloud : local;
      return local.trim().isNotEmpty ? local : cloud;
    }

    List<T> pickList<T>(List<T> local, List<T> cloud) {
      if (preferCloud) return cloud.isNotEmpty ? cloud : local;
      return local.isNotEmpty ? local : cloud;
    }

    final cloudStatus = (summary.status ?? '').trim().toUpperCase();
    final cloudSubPlan = (summary.subscriptionPlan ?? '').trim();
    final cloudSubStatus = (summary.subscriptionStatus ?? '').trim();
    final cloudSubExp = (summary.subscriptionExpiresOn ?? '').trim();

    return copyWith(
      coachId: summary.id.trim().isNotEmpty ? summary.id.trim() : coachId,
      name: summary.name.trim().isNotEmpty ? summary.name.trim() : name,
      displayName: pickStr(displayName, cloudDisplay),
      coachCode: coachCode.isNotEmpty ? coachCode : cloudCode,
      phone: phone.isNotEmpty ? phone : cloudPhone,
      email: email.isNotEmpty ? email : cloudEmail,
      academyName: pickStr(academyName, cloudAcademy),
      tagline: pickStr(tagline, cloudPhilosophy),
      profileImageUrl: cloudImage.isNotEmpty ? cloudImage : profileImageUrl,
      experienceYears: preferCloud
          ? (summary.experienceYears ?? experienceYears)
          : (experienceYears ?? summary.experienceYears),
      averageRating: summary.averageRating ?? averageRating,
      cloudSpecialization: pickStr(cloudSpecialization, cloudSpec),
      certifications: pickList(certifications, cloudCerts),
      specializations: pickList(specializations, summary.specializations),
      aboutBio: pickStr(aboutBio, cloudBio),
      availability: pickStr(availability, cloudAvailability),
      targetAthletes: pickStr(targetAthletes, cloudTargets),
      sessionFormats: pickStr(sessionFormats, cloudFormats),
      coachingLocations: pickStr(coachingLocations, cloudLocations),
      feePackages: pickList(feePackages, summary.feePackages),
      awards: pickList(awards, summary.awards),
      address: pickStr(address, summary.address ?? ''),
      documents: summary.documents.isNotEmpty ? summary.documents : documents,
      accountStatus: cloudStatus.isNotEmpty ? cloudStatus : accountStatus,
      missingInfoNote: summary.missingInfoNote ?? missingInfoNote,
      rejectionReason: summary.rejectionReason ?? rejectionReason,
      rejectedBy: summary.rejectedBy ?? rejectedBy,
      assignedFranchiseIds: summary.assignedFranchiseIds.isNotEmpty
          ? summary.assignedFranchiseIds
          : assignedFranchiseIds,
      assignedFranchises: summary.assignedFranchises.isNotEmpty
          ? summary.assignedFranchises
          : assignedFranchises,
      subscriptionPlan:
          cloudSubPlan.isNotEmpty ? cloudSubPlan : subscriptionPlan,
      subscriptionStatus:
          cloudSubStatus.isNotEmpty ? cloudSubStatus : subscriptionStatus,
      subscriptionExpiresOn:
          cloudSubExp.isNotEmpty ? cloudSubExp : subscriptionExpiresOn,
      sessionsRemaining: summary.sessionsRemaining ?? sessionsRemaining,
      subscriptionPrice: summary.subscriptionPrice ?? subscriptionPrice,
      isCloudSynced: true,
    );
  }

  CoachProfileData mergeSignupPayload(CoachSignupPayload payload) {
    return copyWith(
      name: name.trim().isNotEmpty ? name : payload.fullName.trim(),
      displayName: displayName.trim().isNotEmpty
          ? displayName
          : payload.fullName.trim(),
      phone: phone.trim().isNotEmpty ? phone : payload.mobileNumber.trim(),
      email: email.trim().isNotEmpty ? email : payload.email.trim(),
      address: address.trim().isNotEmpty ? address : (payload.address ?? ''),
      documents: documents.isNotEmpty ? documents : payload.documents,
    );
  }

  CoachProfileData mergeAuthExtras(Map<String, dynamic> extra) {
    String str(String key) => (extra[key] ?? '').toString().trim();
    List<String> list(String key) => _stringList(extra[key]);
    final exp = extra['experience_years'];

    return copyWith(
      phone: phone.isNotEmpty
          ? phone
          : (str('phone').isNotEmpty ? str('phone') : str('mobile_number')),
      email: email.isNotEmpty ? email : str('email'),
      academyName: academyName.isNotEmpty ? academyName : str('academy_name'),
      coachingLocations:
          coachingLocations.isNotEmpty ? coachingLocations : str('coaching_locations'),
      cloudSpecialization:
          cloudSpecialization.isNotEmpty ? cloudSpecialization : str('specialization'),
      tagline: tagline.isNotEmpty ? tagline : str('coaching_philosophy'),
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
      address: address.isNotEmpty ? address : str('address'),
    );
  }

  bool get hasDraftProfileContent =>
      academyName.trim().isNotEmpty ||
      tagline.trim().isNotEmpty ||
      experienceYears != null ||
      cloudSpecialization.trim().isNotEmpty ||
      certifications.isNotEmpty ||
      aboutBio.trim().isNotEmpty ||
      specializations.isNotEmpty ||
      availability.trim().isNotEmpty ||
      targetAthletes.trim().isNotEmpty ||
      sessionFormats.trim().isNotEmpty ||
      coachingLocations.trim().isNotEmpty ||
      feePackages.isNotEmpty ||
      awards.isNotEmpty ||
      address.trim().isNotEmpty ||
      documents.isNotEmpty;

  CoachProfileData mergeSignupDraft(CoachProfileData draft) {
    String pick(String draftVal, String existingVal) =>
        draftVal.trim().isNotEmpty ? draftVal.trim() : existingVal;
    List<T> pickList<T>(List<T> draftList, List<T> existingList) =>
        draftList.isNotEmpty ? draftList : existingList;

    return copyWith(
      displayName: pick(draft.displayName, displayName),
      academyName: pick(draft.academyName, academyName),
      tagline: pick(draft.tagline, tagline),
      experienceYears: draft.experienceYears ?? experienceYears,
      cloudSpecialization: pick(draft.cloudSpecialization, cloudSpecialization),
      certifications: pickList(draft.certifications, certifications),
      aboutBio: pick(draft.aboutBio, aboutBio),
      specializations: pickList(draft.specializations, specializations),
      availability: pick(draft.availability, availability),
      targetAthletes: pick(draft.targetAthletes, targetAthletes),
      sessionFormats: pick(draft.sessionFormats, sessionFormats),
      coachingLocations: pick(draft.coachingLocations, coachingLocations),
      feePackages: pickList(draft.feePackages, feePackages),
      awards: pickList(draft.awards, awards),
      address: pick(draft.address, address),
      documents: draft.documents.isNotEmpty ? draft.documents : documents,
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
        'address': address,
        'documents': documents,
        'accountStatus': accountStatus,
        if (missingInfoNote != null) 'missingInfoNote': missingInfoNote,
        if (rejectionReason != null) 'rejectionReason': rejectionReason,
        if (rejectedBy != null) 'rejectedBy': rejectedBy,
        'assignedFranchiseIds': assignedFranchiseIds,
        'assignedFranchises':
            assignedFranchises.map((f) => f.toJson()).toList(),
        'subscriptionPlan': subscriptionPlan,
        'subscriptionStatus': subscriptionStatus,
        'subscriptionExpiresOn': subscriptionExpiresOn,
        if (sessionsRemaining != null) 'sessionsRemaining': sessionsRemaining,
        if (subscriptionPrice != null) 'subscriptionPrice': subscriptionPrice,
        'isCloudSynced': isCloudSynced,
      };
}

class PendingCoachApplication {
  const PendingCoachApplication({
    required this.fullName,
    required this.email,
    required this.mobileNumber,
    required this.applicationId,
    required this.status,
    this.message = '',
    this.submittedAtIso = '',
    this.updatedAtIso = '',
    this.missingInfoNote,
    this.rejectionReason,
    this.rejectedBy,
    this.assignedFranchiseIds = const [],
    this.assignedFranchises = const [],
  });

  factory PendingCoachApplication.fromJson(Map<String, dynamic> json) {
    final rawPayload = json['payload'];
    final source = rawPayload is Map<String, dynamic> ? rawPayload : json;
    return PendingCoachApplication(
      fullName: (json['fullName'] ??
              source['full_name'] ??
              source['name'] ??
              '')
          .toString(),
      email: (json['email'] ?? source['email'] ?? '').toString(),
      mobileNumber: (json['mobileNumber'] ??
              source['mobile_number'] ??
              source['phone'] ??
              '')
          .toString(),
      applicationId:
          (json['applicationId'] ?? json['requestId'] ?? '').toString(),
      status: (json['status'] ?? 'pending').toString(),
      message: (json['message'] ?? '').toString(),
      submittedAtIso: (json['submittedAtIso'] ?? '').toString(),
      updatedAtIso: (json['updatedAtIso'] ?? '').toString(),
      missingInfoNote: CoachProfileData._asTrimmedNullable(
        json['missingInfoNote'] ??
            json['missing_info_note'] ??
            source['missing_info_note'],
      ),
      rejectionReason: CoachProfileData._asTrimmedNullable(
        json['rejectionReason'] ??
            json['rejection_reason'] ??
            source['rejection_reason'],
      ),
      rejectedBy: CoachProfileData._asTrimmedNullable(
        json['rejectedBy'] ?? json['rejected_by'] ?? source['rejected_by'],
      ),
      assignedFranchiseIds: CoachProfileData._stringList(
        json['assignedFranchiseIds'] ??
            json['assigned_franchise_ids'] ??
            source['assigned_franchise_ids'],
      ),
      assignedFranchises: CoachProfileData._franchiseList(
        json['assignedFranchises'] ??
            json['assigned_franchises'] ??
            source['assigned_franchises'],
      ),
    );
  }

  final String fullName;
  final String email;
  final String mobileNumber;
  final String applicationId;
  final String status;
  final String message;
  final String submittedAtIso;
  final String updatedAtIso;
  final String? missingInfoNote;
  final String? rejectionReason;
  final String? rejectedBy;
  final List<String> assignedFranchiseIds;
  final List<AssignedFranchiseInfo> assignedFranchises;

  Map<String, dynamic> toJson() => {
        'fullName': fullName,
        'email': email,
        'mobileNumber': mobileNumber,
        'applicationId': applicationId,
        'status': status,
        'message': message,
        'submittedAtIso': submittedAtIso,
        'updatedAtIso': updatedAtIso,
        if (missingInfoNote != null) 'missingInfoNote': missingInfoNote,
        if (rejectionReason != null) 'rejectionReason': rejectionReason,
        if (rejectedBy != null) 'rejectedBy': rejectedBy,
        if (assignedFranchiseIds.isNotEmpty)
          'assignedFranchiseIds': assignedFranchiseIds,
        if (assignedFranchises.isNotEmpty)
          'assignedFranchises':
              assignedFranchises.map((f) => f.toJson()).toList(),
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
    bool preferCloud = false,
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
      base = base.mergeCloudSummary(cloudCoach, preferCloud: preferCloud);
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

  static String _draftKeyForPhone(String phone) {
    final normalized = phone.trim().replaceAll(RegExp(r'\s+'), '');
    return 'coach_signup_draft_$normalized';
  }

  static Future<void> saveSignupDraftForPhone(
    String phone,
    CoachProfileData draft,
  ) async {
    final normalized = phone.trim().replaceAll(RegExp(r'\s+'), '');
    if (normalized.isEmpty || !draft.hasDraftProfileContent) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _draftKeyForPhone(normalized),
      jsonEncode(draft.toJson()),
    );
  }

  static Future<CoachProfileData?> loadSignupDraftForPhone(String phone) async {
    final normalized = phone.trim().replaceAll(RegExp(r'\s+'), '');
    if (normalized.isEmpty) return null;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_draftKeyForPhone(normalized));
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return CoachProfileData.fromJson(decoded);
      }
    } catch (_) {}
    return null;
  }

  static Future<void> clearSignupDraftForPhone(String phone) async {
    final normalized = phone.trim().replaceAll(RegExp(r'\s+'), '');
    if (normalized.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_draftKeyForPhone(normalized));
  }
}
