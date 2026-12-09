import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/network/review_api.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/cyber_glass_backdrop.dart';
import '../../core/widgets/hexgen_badge.dart';
import '../../core/widgets/hexgen_button.dart';
import '../../core/widgets/hexgen_card.dart';
import '../../models/coach_profile_data.dart';
import 'coach_dashboard_screen.dart';

class CoachLoginScreen extends StatefulWidget {
  final bool showLoggedOutBanner;
  final ReviewApi? reviewApi;

  const CoachLoginScreen({
    super.key,
    this.showLoggedOutBanner = false,
    this.reviewApi,
  });

  @override
  State<CoachLoginScreen> createState() => _CoachLoginScreenState();
}

class _CoachLoginScreenState extends State<CoachLoginScreen> {
  final _signInFormKey = GlobalKey<FormState>();
  final _signUpFormKey = GlobalKey<FormState>();
  final _uuidFormKey = GlobalKey<FormState>();

  // Sign In controllers (Mobile / Email + PIN)
  final _identifierController = TextEditingController();
  final _pinController = TextEditingController();

  // Optional Approved Coach UUID quick access controllers
  final _coachIdController = TextEditingController();
  final _coachNameController = TextEditingController();

  // Sign Up controllers (Full coach onboarding payload -> Admin Panel)
  final _suNameCtrl = TextEditingController();
  final _suDisplayNameCtrl = TextEditingController();
  final _suPhoneCtrl = TextEditingController();
  final _suEmailCtrl = TextEditingController();
  final _suPinCtrl = TextEditingController();
  final _suConfirmPinCtrl = TextEditingController();
  final _suAcademyCtrl = TextEditingController();
  final _suLocationCtrl = TextEditingController();
  final _suSpecializationCtrl = TextEditingController();
  final _suExtraSpecsCtrl = TextEditingController();
  final _suExperienceCtrl = TextEditingController();
  final _suCertificationsCtrl = TextEditingController();
  final _suBioCtrl = TextEditingController();
  final _suTargetAthletesCtrl = TextEditingController();
  final _suSessionFormatsCtrl = TextEditingController();
  final _suAvailabilityCtrl = TextEditingController();
  final _suAwardsCtrl = TextEditingController();

  late final ReviewApi _reviewApi;
  late final bool _ownsReviewApi;

  bool _isSignUp = false;
  bool _showUuidFallback = false;
  bool _obscurePin = true;
  bool _obscureSignUpPin = true;
  bool _isSubmitting = false;
  bool _checkingApproval = false;
  String? _authError;

  PendingCoachApplication? _pendingApplication;

  List<ApprovedCoachSummary> _cloudCoaches = [];
  ApprovedCoachSummary? _selectedCloudCoach;
  bool _loadingCloudCoaches = false;
  String? _cloudError;

  @override
  void initState() {
    super.initState();
    _ownsReviewApi = widget.reviewApi == null;
    _reviewApi = widget.reviewApi ?? ReviewApi();
    _restoreSavedState();
    _fetchCloudCoaches();

    if (widget.showLoggedOutBanner) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Logged out of Coach Session'),
            backgroundColor: AppTheme.electricBlue,
            behavior: SnackBarBehavior.floating,
          ),
        );
      });
    }
  }

  Future<void> _restoreSavedState() async {
    final prefs = await SharedPreferences.getInstance();
    final pending = await CoachProfileStorage.loadPendingApplication();
    if (!mounted) return;

    final savedIdentifier = prefs.getString('coach_identifier');
    final savedId = prefs.getString('coach_id');
    final savedName = prefs.getString('coach_name');

    if (savedIdentifier != null && savedIdentifier.trim().isNotEmpty) {
      _identifierController.text = savedIdentifier.trim();
    }
    if (savedId != null && savedId.trim().isNotEmpty) {
      _coachIdController.text = savedId.trim();
    } else {
      const envUuid =
          String.fromEnvironment('REVIEW_COACH_UUID', defaultValue: '');
      if (envUuid.trim().isNotEmpty) {
        _coachIdController.text = envUuid.trim();
      }
    }
    if (savedName != null && savedName.trim().isNotEmpty) {
      _coachNameController.text = savedName.trim();
    }

    setState(() {
      _pendingApplication = pending;
    });
    _syncSelectedCloudCoach();
  }

  Future<void> _fetchCloudCoaches() async {
    setState(() {
      _loadingCloudCoaches = true;
      _cloudError = null;
    });
    try {
      final coaches = await _reviewApi.fetchApprovedCoaches(limit: 50);
      if (!mounted) return;
      setState(() {
        _cloudCoaches = coaches;
        _loadingCloudCoaches = false;
      });
      _syncSelectedCloudCoach();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingCloudCoaches = false;
        _cloudError = e.toString();
      });
    }
  }

  void _syncSelectedCloudCoach() {
    if (_cloudCoaches.isEmpty) return;
    final currentId = _coachIdController.text.trim();
    ApprovedCoachSummary? match;
    if (currentId.isNotEmpty) {
      for (final coach in _cloudCoaches) {
        if (coach.id == currentId || coach.coachCode == currentId) {
          match = coach;
          break;
        }
      }
      if (match == null) {
        setState(() => _selectedCloudCoach = null);
        return;
      }
    } else {
      match = _cloudCoaches.first;
    }
    _applyCloudCoach(
      match,
      overwriteExistingName: _coachNameController.text.trim().isEmpty ||
          _coachNameController.text.trim() == 'Coach',
    );
  }

  void _applyCloudCoach(
    ApprovedCoachSummary coach, {
    bool overwriteExistingName = true,
  }) {
    setState(() {
      _selectedCloudCoach = coach;
      _coachIdController.text = coach.id;
      if (overwriteExistingName) {
        final display = (coach.displayName ?? '').trim();
        _coachNameController.text = display.isNotEmpty ? display : coach.name;
      }
    });
  }

  @override
  void dispose() {
    if (_ownsReviewApi) {
      _reviewApi.dispose();
    }
    _identifierController.dispose();
    _pinController.dispose();
    _coachIdController.dispose();
    _coachNameController.dispose();
    _suNameCtrl.dispose();
    _suDisplayNameCtrl.dispose();
    _suPhoneCtrl.dispose();
    _suEmailCtrl.dispose();
    _suPinCtrl.dispose();
    _suConfirmPinCtrl.dispose();
    _suAcademyCtrl.dispose();
    _suLocationCtrl.dispose();
    _suSpecializationCtrl.dispose();
    _suExtraSpecsCtrl.dispose();
    _suExperienceCtrl.dispose();
    _suCertificationsCtrl.dispose();
    _suBioCtrl.dispose();
    _suTargetAthletesCtrl.dispose();
    _suSessionFormatsCtrl.dispose();
    _suAvailabilityCtrl.dispose();
    _suAwardsCtrl.dispose();
    super.dispose();
  }

  Future<void> _signInWithCredentials() async {
    if (_isSubmitting) return;
    if (!(_signInFormKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isSubmitting = true;
      _authError = null;
    });

    final identifier = _identifierController.text.trim();
    final pin = _pinController.text.trim();

    try {
      final result = await _reviewApi.coachLogin(
        identifier: identifier,
        pin: pin,
      );
      if (!mounted) return;

      if (result.isApproved) {
        await _completeApprovedAuthResult(result, identifierFallback: identifier);
        return;
      }

      // Pending or rejected -> show dedicated Admin Approval Status card
      final fallbackPayload = CoachSignupPayload(
        name: result.coach?.name ?? identifier,
        phone: identifier.contains('@') ? '' : identifier,
        email: identifier.contains('@') ? identifier : '',
        pin: '',
        academyName: (result.extraFields['academy_name'] ?? '').toString(),
        coachingLocations:
            (result.extraFields['coaching_locations'] ?? '').toString(),
        specialization:
            (result.extraFields['specialization'] ?? result.coach?.specialization ?? '')
                .toString(),
        experienceYears:
            result.coach?.experienceYears ?? 0,
        bio: (result.extraFields['bio'] ?? '').toString(),
      );
      final pending = PendingCoachApplication(
        payload: fallbackPayload,
        status: result.status,
        requestId: result.requestId,
        message: result.message,
        submittedAtIso: DateTime.now().toIso8601String(),
      );
      await CoachProfileStorage.savePendingApplication(pending);
      if (!mounted) return;
      setState(() {
        _pendingApplication = pending;
        _isSubmitting = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _authError = e.toString();
      });
    }
  }

  Future<void> _submitSignUp() async {
    if (_isSubmitting) return;
    if (!(_signUpFormKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isSubmitting = true;
      _authError = null;
    });

    final payload = CoachSignupPayload(
      name: _suNameCtrl.text.trim(),
      displayName: _suDisplayNameCtrl.text.trim(),
      phone: _suPhoneCtrl.text.trim(),
      email: _suEmailCtrl.text.trim(),
      pin: _suPinCtrl.text.trim(),
      academyName: _suAcademyCtrl.text.trim(),
      coachingLocations: _suLocationCtrl.text.trim(),
      specialization: _suSpecializationCtrl.text.trim(),
      specializations: _splitCommaList(_suExtraSpecsCtrl.text),
      experienceYears: int.tryParse(_suExperienceCtrl.text.trim()) ?? 0,
      certifications: _splitCommaList(_suCertificationsCtrl.text),
      bio: _suBioCtrl.text.trim(),
      targetAthletes: _suTargetAthletesCtrl.text.trim(),
      sessionFormats: _suSessionFormatsCtrl.text.trim(),
      availability: _suAvailabilityCtrl.text.trim(),
      awards: _splitLines(_suAwardsCtrl.text),
    );

    try {
      final result = await _reviewApi.coachSignup(payload);
      if (!mounted) return;

      if (result.isApproved) {
        await _completeApprovedAuthResult(
          result,
          signupPayload: payload,
          identifierFallback: payload.phone.isNotEmpty ? payload.phone : payload.email,
        );
        return;
      }

      final pending = PendingCoachApplication(
        payload: CoachSignupPayload(
          name: payload.name,
          displayName: payload.displayName,
          phone: payload.phone,
          email: payload.email,
          pin: '', // Do not store raw PIN locally
          academyName: payload.academyName,
          coachingLocations: payload.coachingLocations,
          specialization: payload.specialization,
          experienceYears: payload.experienceYears,
          bio: payload.bio,
          certifications: payload.certifications,
          specializations: payload.specializations,
          availability: payload.availability,
          targetAthletes: payload.targetAthletes,
          sessionFormats: payload.sessionFormats,
          awards: payload.awards,
        ),
        status: result.status,
        requestId: result.requestId,
        message: result.message.isNotEmpty
            ? result.message
            : 'Application sent to Admin Panel. You can sign in once approved.',
        submittedAtIso: DateTime.now().toIso8601String(),
      );
      await CoachProfileStorage.savePendingApplication(pending);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'coach_identifier',
        payload.phone.isNotEmpty ? payload.phone : payload.email,
      );

      if (!mounted) return;
      setState(() {
        _pendingApplication = pending;
        _isSignUp = false;
        _isSubmitting = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Coach application sent to Admin Panel!'),
          backgroundColor: Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _authError = e.toString();
      });
    }
  }

  Future<void> _checkApprovalStatus() async {
    final pending = _pendingApplication;
    if (pending == null || _checkingApproval) return;

    setState(() {
      _checkingApproval = true;
      _authError = null;
    });

    try {
      final result = await _reviewApi.checkCoachApprovalStatus(
        identifier: pending.primaryIdentifier,
        requestId: pending.requestId,
      );
      if (!mounted) return;

      if (result.isApproved) {
        await _completeApprovedAuthResult(
          result,
          signupPayload: pending.payload,
          identifierFallback: pending.primaryIdentifier,
        );
        return;
      }

      final updated = PendingCoachApplication(
        payload: pending.payload,
        status: result.status,
        requestId: result.requestId ?? pending.requestId,
        message: result.message,
        submittedAtIso: pending.submittedAtIso,
      );
      await CoachProfileStorage.savePendingApplication(updated);
      if (!mounted) return;
      setState(() {
        _pendingApplication = updated;
        _checkingApproval = false;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              result.isRejected
                  ? 'Application was not approved.'
                  : 'Still waiting for Admin Panel approval.',
            ),
            backgroundColor: result.isRejected
                ? const Color(0xFFEF4444)
                : AppTheme.electricBlue,
            behavior: SnackBarBehavior.floating,
          ),
        );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _checkingApproval = false;
        _authError = e.toString();
      });
    }
  }

  Future<void> _completeApprovedAuthResult(
    CoachAuthResult result, {
    CoachSignupPayload? signupPayload,
    String identifierFallback = '',
  }) async {
    final coachId = result.coachId!;
    final summary = result.coach;
    final effectiveName = (summary?.displayName ?? '').trim().isNotEmpty
        ? summary!.displayName!.trim()
        : (summary?.name.trim().isNotEmpty == true
            ? summary!.name.trim()
            : (signupPayload?.displayName.trim().isNotEmpty == true
                ? signupPayload!.displayName.trim()
                : (signupPayload?.name ?? 'Coach')));
    final academy = (result.extraFields['academy_name'] ??
            signupPayload?.academyName ??
            '')
        .toString()
        .trim();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_logged_in', true);
    await prefs.setString('user_role', 'coach');
    await prefs.setString('coach_id', coachId);
    await prefs.setString('coach_name', effectiveName);
    await prefs.setString('coach_academy', academy);
    if (result.identifier.trim().isNotEmpty || identifierFallback.trim().isNotEmpty) {
      await prefs.setString(
        'coach_identifier',
        result.identifier.trim().isNotEmpty
            ? result.identifier.trim()
            : identifierFallback.trim(),
      );
    }
    if (result.accessToken != null && result.accessToken!.isNotEmpty) {
      await prefs.setString('coach_access_token', result.accessToken!);
    }

    var profile = await CoachProfileStorage.loadForCoach(
      coachId: coachId,
      fallbackName: effectiveName,
      fallbackAcademy: academy,
      cloudCoach: summary,
    );
    if (signupPayload != null) {
      profile = profile.mergeSignupPayload(signupPayload);
    }
    if (result.extraFields.isNotEmpty) {
      profile = profile.mergeAuthExtras(result.extraFields);
    }
    await CoachProfileStorage.saveForCoach(profile);
    await CoachProfileStorage.clearPendingApplication();

    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    setState(() {
      _pendingApplication = null;
      _isSubmitting = false;
      _checkingApproval = false;
    });

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => CoachDashboardScreen(
          coachName: profile.effectiveName,
          academyName: profile.academyName,
          coachId: coachId,
          initialCloudCoach: summary,
          reviewApi: widget.reviewApi,
        ),
      ),
      (route) => false,
    );
  }

  Future<void> _signInWithCloudUuid() async {
    if (_isSubmitting) return;
    if (!(_uuidFormKey.currentState?.validate() ?? false)) return;

    setState(() => _isSubmitting = true);

    final coachId = _coachIdController.text.trim();
    final coachName = _coachNameController.text.trim();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_logged_in', true);
    await prefs.setString('user_role', 'coach');
    await prefs.setString('coach_id', coachId);
    await prefs.setString('coach_name', coachName);

    final loadedProfile = await CoachProfileStorage.loadForCoach(
      coachId: coachId,
      fallbackName: coachName,
      fallbackAcademy: prefs.getString('coach_academy') ?? '',
      cloudCoach: _selectedCloudCoach,
    );
    final updatedProfile = loadedProfile.copyWith(
      displayName: coachName,
    );
    await CoachProfileStorage.saveForCoach(updatedProfile);

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => CoachDashboardScreen(
          coachName: updatedProfile.effectiveName,
          academyName: updatedProfile.academyName,
          coachId: coachId,
          initialCloudCoach: _selectedCloudCoach,
          reviewApi: widget.reviewApi,
        ),
      ),
      (route) => false,
    );
  }

  void _prefillSignUpFromRejected(PendingCoachApplication app) {
    final p = app.payload;
    _suNameCtrl.text = p.name;
    _suDisplayNameCtrl.text = p.displayName;
    _suPhoneCtrl.text = p.phone;
    _suEmailCtrl.text = p.email;
    _suAcademyCtrl.text = p.academyName;
    _suLocationCtrl.text = p.coachingLocations;
    _suSpecializationCtrl.text = p.specialization;
    _suExtraSpecsCtrl.text = p.specializations.join(', ');
    _suExperienceCtrl.text = p.experienceYears > 0 ? '${p.experienceYears}' : '';
    _suCertificationsCtrl.text = p.certifications.join(', ');
    _suBioCtrl.text = p.bio;
    _suTargetAthletesCtrl.text = p.targetAthletes;
    _suSessionFormatsCtrl.text = p.sessionFormats;
    _suAvailabilityCtrl.text = p.availability;
    _suAwardsCtrl.text = p.awards.join('\n');
    setState(() {
      _pendingApplication = null;
      _isSignUp = true;
      _authError = null;
    });
  }

  List<String> _splitCommaList(String raw) {
    return raw
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();
  }

  List<String> _splitLines(String raw) {
    return raw
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  String? _validateIdentifier(String? val) {
    final v = (val ?? '').trim();
    if (v.isEmpty) return 'Mobile number or email is required';
    if (v.contains('@')) {
      if (!v.contains('.') || v.startsWith('@') || v.endsWith('@')) {
        return 'Enter a valid email address';
      }
      return null;
    }
    final digits = v.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 7) {
      return 'Enter a valid mobile number or email';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: CyberGlassBackdrop(
        showOrbs: true,
        showPattern: true,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.electricBlue.withValues(alpha: 0.14),
                            blurRadius: 24,
                            spreadRadius: 4,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.all(10),
                      child: Image.asset(
                        'assets/logo.png',
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) => const Icon(
                          Icons.sports_cricket_rounded,
                          size: 44,
                          color: AppTheme.electricBlue,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'HEXGEN COACH PORTAL',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.4,
                        color: AppTheme.navyBlue,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const HexgenBadge(
                      label: 'BIOMECHANICS & TELEMETRY SUITE',
                      variant: HexgenBadgeVariant.primary,
                      fontSize: 9,
                    ),
                    const SizedBox(height: 18),
                    HexgenCard(
                      padding: const EdgeInsets.all(20),
                      child: _pendingApplication != null
                          ? _buildPendingApprovalCard(_pendingApplication!)
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildAuthModeSwitcher(),
                                const SizedBox(height: 16),
                                if (_authError != null) ...[
                                  _buildErrorBanner(_authError!),
                                  const SizedBox(height: 14),
                                ],
                                if (_isSignUp)
                                  _buildSignUpForm()
                                else
                                  _buildSignInForm(),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAuthModeSwitcher() {
    return Container(
      height: 44,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppTheme.iceBlue,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.lightBlue),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() {
                _isSignUp = false;
                _authError = null;
              }),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                decoration: BoxDecoration(
                  gradient: !_isSignUp ? AppTheme.primaryCtaGradient : null,
                  borderRadius: BorderRadius.circular(19),
                ),
                child: Center(
                  child: Text(
                    'SIGN IN',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                      color: !_isSignUp ? Colors.white : AppTheme.navyBlue,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() {
                _isSignUp = true;
                _authError = null;
              }),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                decoration: BoxDecoration(
                  gradient: _isSignUp ? AppTheme.primaryCtaGradient : null,
                  borderRadius: BorderRadius.circular(19),
                ),
                child: Center(
                  child: Text(
                    'NEW COACH SIGN UP',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                      color: _isSignUp ? Colors.white : AppTheme.navyBlue,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBanner(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline_rounded, size: 18, color: Color(0xFFDC2626)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF991B1B),
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPendingApprovalCard(PendingCoachApplication app) {
    final isRejected = app.status.toLowerCase() == 'rejected';
    final payload = app.payload;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: isRejected
                    ? const Color(0xFFFEE2E2)
                    : const Color(0xFFFEF3C7),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isRejected ? Icons.cancel_rounded : Icons.hourglass_top_rounded,
                color: isRejected
                    ? const Color(0xFFDC2626)
                    : const Color(0xFFD97706),
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isRejected)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEE2E2),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFFCA5A5)),
                      ),
                      child: const Text(
                        'APPLICATION REJECTED',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFFDC2626),
                        ),
                      ),
                    )
                  else
                    const HexgenBadge(
                      label: 'PENDING ADMIN APPROVAL',
                      variant: HexgenBadgeVariant.gold,
                      fontSize: 9,
                    ),
                  const SizedBox(height: 4),
                  Text(
                    payload.displayName.trim().isNotEmpty
                        ? payload.displayName.trim()
                        : payload.name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.navyBlue,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_authError != null) ...[
          _buildErrorBanner(_authError!),
          const SizedBox(height: 12),
        ],
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.cardBorderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                app.message.isNotEmpty
                    ? app.message
                    : (isRejected
                        ? 'Your coach request was not approved by the admin team.'
                        : 'Your full coach profile has been submitted to the Admin Panel request queue. Once approved, tap Check Approval Status to enter the app.'),
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.navyBlue,
                  height: 1.4,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 10),
              if (payload.phone.isNotEmpty)
                _pendingMetaRow('Mobile', payload.phone),
              if (payload.email.isNotEmpty)
                _pendingMetaRow('Email', payload.email),
              if (payload.academyName.isNotEmpty)
                _pendingMetaRow('Academy', payload.academyName),
              if (payload.specialization.isNotEmpty)
                _pendingMetaRow('Specialization', payload.specialization),
            ],
          ),
        ),
        const SizedBox(height: 16),
        HexgenButton(
          text: _checkingApproval ? 'CHECKING STATUS...' : 'CHECK APPROVAL STATUS',
          icon: Icons.refresh_rounded,
          onPressed: _checkingApproval ? null : _checkApprovalStatus,
        ),
        if (isRejected) ...[
          const SizedBox(height: 10),
          HexgenButton(
            text: 'EDIT & RE-APPLY',
            icon: Icons.edit_rounded,
            isOutlined: true,
            onPressed: () => _prefillSignUpFromRejected(app),
          ),
        ],
        const SizedBox(height: 10),
        Center(
          child: TextButton(
            onPressed: () async {
              await CoachProfileStorage.clearPendingApplication();
              if (!mounted) return;
              setState(() {
                _pendingApplication = null;
                _authError = null;
                _isSignUp = false;
              });
            },
            child: const Text(
              'USE ANOTHER ACCOUNT / BACK TO SIGN IN',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: AppTheme.slateBlue,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _pendingMetaRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppTheme.slateBlue,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppTheme.navyBlue,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSignInForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Form(
          key: _signInFormKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Coach Sign In',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.navyBlue,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Already approved by Admin? Enter your registered mobile number or email and 4-digit PIN.',
                style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.slateBlue,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 16),
              _buildFieldLabel('MOBILE NUMBER OR EMAIL'),
              const SizedBox(height: 6),
              TextFormField(
                controller: _identifierController,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  hintText: 'e.g. 9876543210 or coach@hexgen.in',
                  prefixIcon: Icon(
                    Icons.alternate_email_rounded,
                    color: AppTheme.electricBlue,
                    size: 20,
                  ),
                ),
                validator: _validateIdentifier,
              ),
              const SizedBox(height: 14),
              _buildFieldLabel('4-DIGIT PORTAL PIN'),
              const SizedBox(height: 6),
              TextFormField(
                controller: _pinController,
                obscureText: _obscurePin,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _signInWithCredentials(),
                decoration: InputDecoration(
                  hintText: 'Enter 4-digit PIN',
                  prefixIcon: const Icon(
                    Icons.lock_outline_rounded,
                    color: AppTheme.electricBlue,
                    size: 20,
                  ),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePin
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      color: AppTheme.slateBlue,
                      size: 20,
                    ),
                    onPressed: () => setState(() => _obscurePin = !_obscurePin),
                  ),
                ),
                validator: (val) {
                  final trimmed = val?.trim() ?? '';
                  if (trimmed.length < 4) {
                    return 'Enter your 4-digit PIN';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),
              HexgenButton(
                text: _isSubmitting ? 'SIGNING IN...' : 'SIGN IN TO COACH PORTAL',
                icon: Icons.login_rounded,
                onPressed: _isSubmitting ? null : _signInWithCredentials,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Center(
          child: TextButton.icon(
            onPressed: () => setState(() => _showUuidFallback = !_showUuidFallback),
            icon: Icon(
              _showUuidFallback
                  ? Icons.expand_less_rounded
                  : Icons.vpn_key_outlined,
              size: 16,
              color: AppTheme.electricBlue,
            ),
            label: Text(
              _showUuidFallback
                  ? 'HIDE APPROVED COACH UUID ACCESS'
                  : 'USE APPROVED COACH UUID (QUICK ACCESS)',
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: AppTheme.electricBlue,
              ),
            ),
          ),
        ),
        if (_showUuidFallback) ...[
          const Divider(height: 20, color: AppTheme.cardBorderColor),
          Form(
            key: _uuidFormKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildCloudCoachSelector(),
                const SizedBox(height: 12),
                _buildFieldLabel('COACH UUID / ID'),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _coachIdController,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    hintText: 'Select cloud coach above or paste UUID',
                    prefixIcon: Icon(
                      Icons.badge_outlined,
                      color: AppTheme.electricBlue,
                      size: 20,
                    ),
                  ),
                  validator: (val) => (val == null || val.trim().isEmpty)
                      ? 'Coach ID is required'
                      : null,
                ),
                const SizedBox(height: 12),
                _buildFieldLabel('COACH NAME'),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _coachNameController,
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(
                    hintText: 'Your display name',
                    prefixIcon: Icon(
                      Icons.person_outline_rounded,
                      color: AppTheme.electricBlue,
                      size: 20,
                    ),
                  ),
                  validator: (val) => (val == null || val.trim().isEmpty)
                      ? 'Coach name is required'
                      : null,
                ),
                const SizedBox(height: 14),
                HexgenButton(
                  text: 'CONTINUE WITH COACH UUID',
                  icon: Icons.arrow_forward_rounded,
                  isOutlined: true,
                  onPressed: _isSubmitting ? null : _signInWithCloudUuid,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSignUpForm() {
    return Form(
      key: _signUpFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'New Coach Application',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppTheme.navyBlue,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Fill all coaching details below. Your application will be sent to the Admin Panel for verification & approval.',
            style: TextStyle(
              fontSize: 12,
              color: AppTheme.slateBlue,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 16),

          _buildSectionTitle('1. ACCOUNT & LOGIN DETAILS'),
          const SizedBox(height: 10),
          _buildTextInput(
            label: 'FULL NAME *',
            controller: _suNameCtrl,
            hint: 'e.g. Kavin Kumar',
            icon: Icons.person_outline_rounded,
            validator: (v) =>
                (v == null || v.trim().length < 2) ? 'Full name is required' : null,
          ),
          _buildTextInput(
            label: 'DISPLAY NAME (OPTIONAL)',
            controller: _suDisplayNameCtrl,
            hint: 'e.g. Coach Kavin',
            icon: Icons.badge_outlined,
          ),
          _buildTextInput(
            label: 'MOBILE NUMBER *',
            controller: _suPhoneCtrl,
            hint: 'e.g. 9876543210',
            icon: Icons.phone_android_rounded,
            keyboardType: TextInputType.phone,
            validator: (v) {
              final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
              if (digits.length < 10) return 'Enter a valid mobile number';
              return null;
            },
          ),
          _buildTextInput(
            label: 'EMAIL ADDRESS *',
            controller: _suEmailCtrl,
            hint: 'e.g. coach@hexgen.in',
            icon: Icons.email_outlined,
            keyboardType: TextInputType.emailAddress,
            validator: (v) {
              final s = (v ?? '').trim();
              if (!s.contains('@') || !s.contains('.')) {
                return 'Enter a valid email address';
              }
              return null;
            },
          ),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildFieldLabel('CREATE 4-DIGIT PIN *'),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _suPinCtrl,
                      obscureText: _obscureSignUpPin,
                      keyboardType: TextInputType.number,
                      maxLength: 4,
                      decoration: InputDecoration(
                        counterText: '',
                        hintText: '4 digits',
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscureSignUpPin
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            size: 18,
                            color: AppTheme.slateBlue,
                          ),
                          onPressed: () => setState(
                            () => _obscureSignUpPin = !_obscureSignUpPin,
                          ),
                        ),
                      ),
                      validator: (v) {
                        final s = (v ?? '').trim();
                        if (!RegExp(r'^\d{4}$').hasMatch(s)) {
                          return '4 digits';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildFieldLabel('CONFIRM PIN *'),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _suConfirmPinCtrl,
                      obscureText: _obscureSignUpPin,
                      keyboardType: TextInputType.number,
                      maxLength: 4,
                      decoration: const InputDecoration(
                        counterText: '',
                        hintText: 'Re-enter',
                      ),
                      validator: (v) {
                        if ((v ?? '').trim() != _suPinCtrl.text.trim()) {
                          return 'Mismatch';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          _buildSectionTitle('2. COACHING CREDENTIALS'),
          const SizedBox(height: 10),
          _buildTextInput(
            label: 'ACADEMY / ARENA NAME *',
            controller: _suAcademyCtrl,
            hint: 'e.g. HexGen Cricket Arena',
            icon: Icons.stadium_outlined,
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Academy name is required' : null,
          ),
          _buildTextInput(
            label: 'CITY / COACHING LOCATIONS *',
            controller: _suLocationCtrl,
            hint: 'e.g. Chennai Turf Arena & Online',
            icon: Icons.location_on_outlined,
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Location is required' : null,
          ),
          _buildTextInput(
            label: 'PRIMARY SPECIALIZATION *',
            controller: _suSpecializationCtrl,
            hint: 'e.g. Fast Bowling & Pace Analysis',
            icon: Icons.sports_cricket_rounded,
            validator: (v) => (v == null || v.trim().isEmpty)
                ? 'Primary specialization is required'
                : null,
          ),
          _buildTextInput(
            label: 'EXPERIENCE (YEARS) *',
            controller: _suExperienceCtrl,
            hint: 'e.g. 5',
            icon: Icons.timeline_rounded,
            keyboardType: TextInputType.number,
            validator: (v) {
              final n = int.tryParse((v ?? '').trim());
              if (n == null || n < 0) return 'Enter valid years of experience';
              return null;
            },
          ),
          _buildTextInput(
            label: 'CERTIFICATIONS (COMMA SEPARATED)',
            controller: _suCertificationsCtrl,
            hint: 'e.g. BCCI Level-2, AI Pose Certified',
            icon: Icons.verified_outlined,
          ),
          _buildTextInput(
            label: 'ADDITIONAL SPECIALIZATIONS',
            controller: _suExtraSpecsCtrl,
            hint: 'e.g. Wrist Position, Front Foot Brace',
            icon: Icons.auto_awesome_outlined,
          ),
          const SizedBox(height: 8),

          _buildSectionTitle('3. BIO & SESSION DETAILS'),
          const SizedBox(height: 10),
          _buildTextInput(
            label: 'ABOUT COACH / BIO & PHILOSOPHY *',
            controller: _suBioCtrl,
            hint: 'Share your playing background, coaching style & focus areas...',
            icon: Icons.description_outlined,
            maxLines: 3,
            validator: (v) => (v == null || v.trim().length < 10)
                ? 'Enter a short coaching bio (min 10 chars)'
                : null,
          ),
          _buildTextInput(
            label: 'TARGET ATHLETES',
            controller: _suTargetAthletesCtrl,
            hint: 'e.g. U-15, U-19, Senior Club Players',
            icon: Icons.groups_outlined,
          ),
          _buildTextInput(
            label: 'SESSION FORMATS',
            controller: _suSessionFormatsCtrl,
            hint: 'e.g. Video Reviews, 1-on-1 Net Sessions',
            icon: Icons.video_camera_front_outlined,
          ),
          _buildTextInput(
            label: 'AVAILABILITY',
            controller: _suAvailabilityCtrl,
            hint: 'e.g. Mon - Sat • 6:00 AM - 8:00 PM',
            icon: Icons.calendar_month_outlined,
          ),
          _buildTextInput(
            label: 'AWARDS & RECOGNITIONS (ONE PER LINE)',
            controller: _suAwardsCtrl,
            hint: 'State League Best Mentor 2024\nBCCI Level-2 Certified',
            icon: Icons.emoji_events_outlined,
            maxLines: 3,
          ),
          const SizedBox(height: 8),
          HexgenButton(
            text: _isSubmitting
                ? 'SUBMITTING TO ADMIN...'
                : 'SUBMIT APPLICATION TO ADMIN',
            icon: Icons.send_rounded,
            onPressed: _isSubmitting ? null : _submitSignUp,
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 10.5,
        fontWeight: FontWeight.w900,
        letterSpacing: 0.7,
        color: AppTheme.electricBlue,
      ),
    );
  }

  Widget _buildTextInput({
    required String label,
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildFieldLabel(label),
          const SizedBox(height: 6),
          TextFormField(
            controller: controller,
            maxLines: maxLines,
            keyboardType:
                maxLines > 1 ? TextInputType.multiline : keyboardType,
            textInputAction:
                maxLines > 1 ? TextInputAction.newline : TextInputAction.next,
            decoration: InputDecoration(
              hintText: hint,
              prefixIcon: Icon(icon, color: AppTheme.electricBlue, size: 19),
            ),
            validator: validator,
          ),
        ],
      ),
    );
  }

  Widget _buildCloudCoachSelector() {
    if (_loadingCloudCoaches) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppTheme.iceBlue,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.lightBlue),
        ),
        child: const Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppTheme.electricBlue,
              ),
            ),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Loading approved coaches from cloud...',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.navyBlue,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (_cloudCoaches.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.cardBorderColor),
        ),
        child: Row(
          children: [
            const Icon(Icons.cloud_off_rounded, size: 16, color: AppTheme.slateBlue),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _cloudError != null
                    ? 'Could not reach cloud coaches list. Enter ID manually or retry.'
                    : 'No approved cloud coaches found.',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppTheme.slateBlue,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            TextButton(
              onPressed: _fetchCloudCoaches,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: const Text(
                'RETRY',
                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _buildFieldLabel('CLOUD COACH ACCOUNT (ADMIN PANEL)'),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: _fetchCloudCoaches,
              child: const Text(
                'REFRESH',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.electricBlue,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: AppTheme.iceBlue.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.lightBlue),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<ApprovedCoachSummary>(
              value: _selectedCloudCoach,
              isExpanded: true,
              hint: const Text(
                'Select approved coach...',
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppTheme.slateBlue,
                  fontWeight: FontWeight.w600,
                ),
              ),
              items: _cloudCoaches.map((coach) {
                final label = (coach.displayName ?? '').trim().isNotEmpty
                    ? coach.displayName!.trim()
                    : coach.name;
                final spec = (coach.specialization ?? '').trim();
                return DropdownMenuItem<ApprovedCoachSummary>(
                  value: coach,
                  child: Text(
                    spec.isNotEmpty ? '$label • $spec' : label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.navyBlue,
                    ),
                  ),
                );
              }).toList(),
              onChanged: (coach) {
                if (coach != null) {
                  _applyCloudCoach(coach);
                }
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFieldLabel(String label) {
    return Text(
      label,
      style: const TextStyle(
        fontSize: 10.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.6,
        color: AppTheme.slateBlue,
      ),
    );
  }
}
