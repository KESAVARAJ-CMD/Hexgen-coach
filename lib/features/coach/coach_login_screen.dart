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

  // Sign In controllers (Mobile Number + 4-digit PIN default 1234)
  final _phoneController = TextEditingController();
  final _pinController = TextEditingController(text: '1234');

  // Phase 1 Sign Up controllers (Essential initial details)
  final _suFullNameCtrl = TextEditingController();
  final _suEmailCtrl = TextEditingController();
  final _suMobileCtrl = TextEditingController();
  final _suAddressCtrl = TextEditingController();
  final _suSpecializationCtrl = TextEditingController();
  final _suExperienceCtrl = TextEditingController();
  final _suAcademyCtrl = TextEditingController();
  final _suCertificationsCtrl = TextEditingController();

  late final ReviewApi _reviewApi;
  late final bool _ownsReviewApi;

  bool _isSignUp = false;
  bool _obscurePin = true;
  bool _isSubmitting = false;
  bool _checkingApproval = false;
  String? _authError;
  String? _approvedNotice;
  CoachAuthResult? _blockedAuthStatus;

  // Kept strictly in memory for seamless auto-login right after approval
  String? _inMemorySignupPin;
  String? _inMemorySignupPhone;

  PendingCoachApplication? _pendingApplication;

  @override
  void initState() {
    super.initState();
    _ownsReviewApi = widget.reviewApi == null;
    _reviewApi = widget.reviewApi ?? ReviewApi();
    _restoreSavedState();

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

    final savedPhone = prefs.getString('coach_phone') ?? prefs.getString('coach_identifier');

    if (_phoneController.text.trim().isEmpty &&
        savedPhone != null &&
        savedPhone.trim().isNotEmpty) {
      _phoneController.text = savedPhone.trim();
    }
    if (_pinController.text.trim().isEmpty) {
      _pinController.text = '1234';
    }

    setState(() {
      _pendingApplication = pending;
    });
  }

  @override
  void dispose() {
    if (_ownsReviewApi) {
      _reviewApi.dispose();
    }
    _phoneController.dispose();
    _pinController.dispose();
    _suFullNameCtrl.dispose();
    _suEmailCtrl.dispose();
    _suMobileCtrl.dispose();
    _suAddressCtrl.dispose();
    _suSpecializationCtrl.dispose();
    _suExperienceCtrl.dispose();
    _suAcademyCtrl.dispose();
    _suCertificationsCtrl.dispose();
    super.dispose();
  }

  Future<void> _signInWithCredentials() async {
    if (_isSubmitting) return;
    if (!(_signInFormKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isSubmitting = true;
      _authError = null;
      _approvedNotice = null;
      _blockedAuthStatus = null;
    });

    final phone = _phoneController.text.trim();
    final pin = _pinController.text.trim();

    try {
      final result = await _reviewApi.coachLogin(
        phone: phone,
        pin: pin,
      );
      if (!mounted) return;

      if (result.hasAuthenticatedSession) {
        await _completeAuthenticatedLogin(result, phoneFallback: phone);
        return;
      }

      if (result.applicationId != null && result.applicationId!.isNotEmpty) {
        final pending = PendingCoachApplication(
          fullName: result.coach?.displayName ??
              result.coach?.name ??
              'Coach',
          email: result.coach?.email ?? '',
          mobileNumber: phone,
          applicationId: result.applicationId!,
          status:
              result.rawStatus.isNotEmpty ? result.rawStatus : result.status,
          message: result.message,
          submittedAtIso: result.submittedAt ?? '',
          updatedAtIso: result.updatedAt ?? '',
          missingInfoNote: result.missingInfoNote,
          rejectionReason: result.rejectionReason,
          rejectedBy: result.rejectedBy,
          assignedFranchiseIds: result.assignedFranchiseIds,
          assignedFranchises: result.assignedFranchises,
        );
        await CoachProfileStorage.savePendingApplication(pending);
        if (!mounted) return;
        setState(() {
          _isSubmitting = false;
          _pendingApplication = pending;
        });
        return;
      }

      setState(() {
        _isSubmitting = false;
        _blockedAuthStatus = result;
        _authError = result.message.isNotEmpty
            ? result.message
            : 'Invalid credentials or coach account not approved yet.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _blockedAuthStatus = null;
        _authError = e.toString();
      });
    }
  }

  List<String> _splitCommaList(String raw) {
    return raw
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();
  }

  CoachProfileData _buildSignUpDraftProfile() {
    final parsedExp = int.tryParse(_suExperienceCtrl.text.trim());
    return CoachProfileData(
      coachId: '',
      name: _suFullNameCtrl.text.trim(),
      displayName: _suFullNameCtrl.text.trim(),
      academyName: _suAcademyCtrl.text.trim(),
      experienceYears: parsedExp?.clamp(0, 100),
      cloudSpecialization: _suSpecializationCtrl.text.trim(),
      certifications: _splitCommaList(_suCertificationsCtrl.text),
      address: _suAddressCtrl.text.trim(),
    );
  }

  Future<void> _submitSignUp() async {
    if (_isSubmitting) return;
    if (!(_signUpFormKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isSubmitting = true;
      _authError = null;
      _approvedNotice = null;
    });

    final draftProfile = _buildSignUpDraftProfile();
    final payload = CoachSignupPayload(
      fullName: _suFullNameCtrl.text.trim(),
      email: _suEmailCtrl.text.trim(),
      mobileNumber: _suMobileCtrl.text.trim(),
      pin: '1234',
      displayName: draftProfile.displayName.trim().isNotEmpty
          ? draftProfile.displayName.trim()
          : null,
      address: _suAddressCtrl.text.trim().isNotEmpty
          ? _suAddressCtrl.text.trim()
          : null,
      experienceYears: draftProfile.experienceYears,
      specialization: draftProfile.cloudSpecialization.trim().isNotEmpty
          ? draftProfile.cloudSpecialization.trim()
          : null,
      academyName: draftProfile.academyName.trim().isNotEmpty
          ? draftProfile.academyName.trim()
          : null,
      certifications: draftProfile.certifications,
    );

    try {
      final result = await _reviewApi.coachSignup(payload);
      if (!mounted) return;

      _inMemorySignupPin = payload.pin;
      _inMemorySignupPhone = payload.mobileNumber;

      if (draftProfile.hasDraftProfileContent) {
        await CoachProfileStorage.saveSignupDraftForPhone(
          payload.mobileNumber,
          draftProfile,
        );
      } else {
        await CoachProfileStorage.clearSignupDraftForPhone(
          payload.mobileNumber,
        );
      }

      if (result.hasAuthenticatedSession) {
        await _completeAuthenticatedLogin(
          result,
          signupPayload: payload,
          phoneFallback: payload.mobileNumber,
        );
        return;
      }

      final appId = result.applicationId ?? '';
      final pending = PendingCoachApplication(
        fullName: payload.fullName,
        email: payload.email,
        mobileNumber: payload.mobileNumber,
        applicationId: appId,
        status: result.rawStatus.isNotEmpty ? result.rawStatus : result.status,
        message: result.message.isNotEmpty
            ? result.message
            : 'Application sent to Admin Panel for approval.',
        submittedAtIso: result.submittedAt ?? DateTime.now().toIso8601String(),
        updatedAtIso: result.updatedAt ?? '',
        missingInfoNote: result.missingInfoNote,
        rejectionReason: result.rejectionReason,
        rejectedBy: result.rejectedBy,
        assignedFranchiseIds: result.assignedFranchiseIds,
        assignedFranchises: result.assignedFranchises,
      );
      await CoachProfileStorage.savePendingApplication(pending);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('coach_phone', payload.mobileNumber);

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
        pending.applicationId,
      );
      if (!mounted) return;

      if (result.isApproved || result.isPartiallyApproved) {
        final memPin = _inMemorySignupPin ?? '1234';
        final memPhone = _inMemorySignupPhone;
        if (memPhone == null || memPhone == pending.mobileNumber) {
          try {
            final loginResult = await _reviewApi.coachLogin(
              phone: pending.mobileNumber,
              pin: memPin,
            );
            if (!mounted) return;
            if (loginResult.hasAuthenticatedSession) {
              await _completeAuthenticatedLogin(
                loginResult,
                signupPayload: CoachSignupPayload(
                  fullName: pending.fullName,
                  email: pending.email,
                  mobileNumber: pending.mobileNumber,
                  pin: memPin,
                ),
                phoneFallback: pending.mobileNumber,
              );
              return;
            }
          } catch (_) {
            // Fall back to prefilled Sign In screen below if auto-login fails.
          }
        }

        // Direct coach to Sign In tab.
        await CoachProfileStorage.clearPendingApplication();
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('coach_phone', pending.mobileNumber);
        if (!mounted) return;
        _phoneController.text = pending.mobileNumber;
        _pinController.text = '1234';
        setState(() {
          _pendingApplication = null;
          _checkingApproval = false;
          _isSignUp = false;
          _approvedNotice =
              'Application approved by Admin! Enter your phone number and PIN 1234 to sign in.';
        });
        return;
      }

      final updated = PendingCoachApplication(
        fullName: pending.fullName,
        email: pending.email,
        mobileNumber: pending.mobileNumber,
        applicationId: result.applicationId ?? pending.applicationId,
        status: result.rawStatus.isNotEmpty ? result.rawStatus : result.status,
        message: result.message.isNotEmpty ? result.message : pending.message,
        submittedAtIso: result.submittedAt ?? pending.submittedAtIso,
        updatedAtIso: result.updatedAt ?? pending.updatedAtIso,
        missingInfoNote: result.missingInfoNote ?? pending.missingInfoNote,
        rejectionReason: result.rejectionReason ?? pending.rejectionReason,
        rejectedBy: result.rejectedBy ?? pending.rejectedBy,
        assignedFranchiseIds: result.assignedFranchiseIds.isNotEmpty
            ? result.assignedFranchiseIds
            : pending.assignedFranchiseIds,
        assignedFranchises: result.assignedFranchises.isNotEmpty
            ? result.assignedFranchises
            : pending.assignedFranchises,
      );
      await CoachProfileStorage.savePendingApplication(updated);
      if (!mounted) return;
      setState(() {
        _pendingApplication = updated;
        _checkingApproval = false;
      });

      final statusText = result.isOnHold
          ? (result.missingInfoNote != null &&
                  result.missingInfoNote!.trim().isNotEmpty
              ? 'Account On Hold: ${result.missingInfoNote}'
              : 'Account is on hold — Admin requested additional info.')
          : result.isDisabled
              ? 'Account has been disabled by Admin.'
              : result.isRejected
                  ? (result.rejectionReason != null &&
                          result.rejectionReason!.trim().isNotEmpty
                      ? 'Application Rejected: ${result.rejectionReason}'
                      : 'Application was not approved.')
                  : (result.rawStatus == 'under_review'
                      ? 'Application is currently under Admin review.'
                      : 'Still waiting for Admin Panel approval.');

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(statusText),
            backgroundColor: (result.isRejected || result.isDisabled)
                ? const Color(0xFFEF4444)
                : (result.isOnHold
                    ? const Color(0xFFD97706)
                    : AppTheme.electricBlue),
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

  Future<void> _completeAuthenticatedLogin(
    CoachAuthResult result, {
    CoachSignupPayload? signupPayload,
    String phoneFallback = '',
  }) async {
    final coachId = result.coachId!;
    final token = (result.accessToken ?? '').trim();

    ApprovedCoachSummary? summary = result.coach;
    if (token.isNotEmpty) {
      try {
        summary = await _reviewApi.fetchMyCoachProfile(accessToken: token);
      } catch (_) {
        // Fallback to public coach endpoint if /api/v1/coach/profile fails.
      }
    }
    if (summary == null) {
      try {
        summary = await _reviewApi.fetchAvailableCoach(coachId);
      } catch (_) {}
    }

    final effectiveName = (summary?.displayName ?? '').trim().isNotEmpty
        ? summary!.displayName!.trim()
        : (summary?.name.trim().isNotEmpty == true
            ? summary!.name.trim()
            : (signupPayload?.fullName.trim().isNotEmpty == true
                ? signupPayload!.fullName.trim()
                : 'Coach'));
    final resolvedPhone = (summary?.phone ?? '').trim().isNotEmpty
        ? summary!.phone!.trim()
        : (phoneFallback.trim().isNotEmpty
            ? phoneFallback.trim()
            : result.identifier.trim());
    final resolvedEmail = (summary?.email ?? '').trim().isNotEmpty
        ? summary!.email!.trim()
        : (signupPayload?.email.trim() ?? '');

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_logged_in', true);
    await prefs.setString('user_role', 'coach');
    await prefs.setString('coach_id', coachId);
    await prefs.setString('coach_name', effectiveName);
    if (resolvedPhone.isNotEmpty) {
      await prefs.setString('coach_phone', resolvedPhone);
      await prefs.setString('coach_identifier', resolvedPhone);
    }
    if (token.isNotEmpty) {
      await prefs.setString('coach_access_token', token);
    } else {
      await prefs.remove('coach_access_token');
    }

    var profile = await CoachProfileStorage.loadForCoach(
      coachId: coachId,
      fallbackName: effectiveName,
      fallbackAcademy: prefs.getString('coach_academy') ?? '',
      cloudCoach: summary,
      preferCloud: summary != null,
    );
    if (signupPayload != null) {
      profile = profile.mergeSignupPayload(signupPayload);
    }
    if (resolvedPhone.isNotEmpty && profile.phone.trim().isEmpty) {
      profile = profile.copyWith(phone: resolvedPhone);
    }
    if (resolvedEmail.isNotEmpty && profile.email.trim().isEmpty) {
      profile = profile.copyWith(email: resolvedEmail);
    }

    final draftLookupPhone = resolvedPhone.isNotEmpty
        ? resolvedPhone
        : (phoneFallback.trim().isNotEmpty
            ? phoneFallback.trim()
            : (signupPayload?.mobileNumber.trim() ?? ''));
    final signupDraft = draftLookupPhone.isNotEmpty
        ? await CoachProfileStorage.loadSignupDraftForPhone(draftLookupPhone)
        : null;
    if (signupDraft != null && signupDraft.hasDraftProfileContent) {
      profile = profile.mergeSignupDraft(signupDraft);
      if (token.isNotEmpty) {
        try {
          final synced = await _reviewApi.updateMyCoachProfile(
            accessToken: token,
            displayName: signupDraft.displayName.trim().isNotEmpty
                ? signupDraft.displayName.trim()
                : null,
            bio: signupDraft.aboutBio.trim().isNotEmpty
                ? signupDraft.aboutBio.trim()
                : null,
            specialization: signupDraft.cloudSpecialization.trim().isNotEmpty
                ? signupDraft.cloudSpecialization.trim()
                : null,
            experienceYears: signupDraft.experienceYears,
            coachingPhilosophy: signupDraft.tagline.trim().isNotEmpty
                ? signupDraft.tagline.trim()
                : null,
            academyName: signupDraft.academyName.trim().isNotEmpty
                ? signupDraft.academyName.trim()
                : null,
            specializations: signupDraft.specializations.isNotEmpty
                ? signupDraft.specializations
                : null,
            certifications: signupDraft.certifications.isNotEmpty
                ? signupDraft.certifications
                : null,
            availability: signupDraft.availability.trim().isNotEmpty
                ? signupDraft.availability.trim()
                : null,
            targetAthletes: signupDraft.targetAthletes.trim().isNotEmpty
                ? signupDraft.targetAthletes.trim()
                : null,
            sessionFormats: signupDraft.sessionFormats.trim().isNotEmpty
                ? signupDraft.sessionFormats.trim()
                : null,
            coachingLocations: signupDraft.coachingLocations.trim().isNotEmpty
                ? signupDraft.coachingLocations.trim()
                : null,
            feePackages: signupDraft.feePackages.isNotEmpty
                ? signupDraft.feePackages
                : null,
            awards: signupDraft.awards.isNotEmpty ? signupDraft.awards : null,
          );
          if (synced != null) {
            summary = synced;
            profile = profile.mergeCloudSummary(synced, preferCloud: true);
          }
          await CoachProfileStorage.clearSignupDraftForPhone(draftLookupPhone);
        } catch (_) {
          // Keep draft in local profile so coach still sees and can re-sync it.
        }
      }
    }

    await CoachProfileStorage.saveForCoach(profile);
    await prefs.setString('coach_name', profile.effectiveName);
    if (profile.academyName.trim().isNotEmpty) {
      await prefs.setString('coach_academy', profile.academyName.trim());
    }
    await CoachProfileStorage.clearPendingApplication();
    _inMemorySignupPin = null;
    _inMemorySignupPhone = null;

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
          accessToken: token.isNotEmpty ? token : null,
          initialCloudCoach: summary,
          reviewApi: widget.reviewApi,
        ),
      ),
      (route) => false,
    );
  }

  Future<void> _prefillSignUpFromRejected(PendingCoachApplication app) async {
    _suFullNameCtrl.text = app.fullName;
    _suEmailCtrl.text = app.email;
    _suMobileCtrl.text = app.mobileNumber;

    final savedDraft =
        await CoachProfileStorage.loadSignupDraftForPhone(app.mobileNumber);
    if (!mounted) return;
    if (savedDraft != null) {
      if (_suAddressCtrl.text.trim().isEmpty) {
        _suAddressCtrl.text = savedDraft.address;
      }
      if (_suSpecializationCtrl.text.trim().isEmpty) {
        _suSpecializationCtrl.text = savedDraft.cloudSpecialization;
      }
      if (_suExperienceCtrl.text.trim().isEmpty &&
          savedDraft.experienceYears != null) {
        _suExperienceCtrl.text = '${savedDraft.experienceYears}';
      }
      if (_suAcademyCtrl.text.trim().isEmpty) {
        _suAcademyCtrl.text = savedDraft.academyName;
      }
      if (_suCertificationsCtrl.text.trim().isEmpty &&
          savedDraft.certifications.isNotEmpty) {
        _suCertificationsCtrl.text = savedDraft.certifications.join(', ');
      }
    }

    setState(() {
      _pendingApplication = null;
      _isSignUp = true;
      _authError = null;
      _approvedNotice = null;
    });
  }

  String? _validatePhone(String? val) {
    final v = (val ?? '').trim();
    if (v.length < 7 || v.length > 30) {
      return 'Enter your registered mobile number';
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
                                if (_approvedNotice != null) ...[
                                  _buildSuccessBanner(_approvedNotice!),
                                  const SizedBox(height: 14),
                                ],
                                if (_blockedAuthStatus != null) ...[
                                  _buildBlockedStatusBanner(
                                      _blockedAuthStatus!),
                                  const SizedBox(height: 14),
                                ] else if (_authError != null) ...[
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
                _approvedNotice = null;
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

  Widget _buildSuccessBanner(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFECFDF5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFA7F3D0)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.check_circle_outline_rounded,
              size: 18, color: Color(0xFF059669)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFF065F46),
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBlockedStatusBanner(CoachAuthResult result) {
    final isRejectedOrDisabled = result.isRejected || result.isDisabled;
    final isOnHold = result.isOnHold;
    final Color bg = isRejectedOrDisabled
        ? const Color(0xFFFEF2F2)
        : (isOnHold ? const Color(0xFFFFFBEB) : AppTheme.iceBlue);
    final Color border = isRejectedOrDisabled
        ? const Color(0xFFFECACA)
        : (isOnHold ? const Color(0xFFFDE68A) : AppTheme.lightBlue);
    final Color fg = isRejectedOrDisabled
        ? const Color(0xFF991B1B)
        : (isOnHold ? const Color(0xFF92400E) : AppTheme.navyBlue);
    final Color accent = isRejectedOrDisabled
        ? const Color(0xFFDC2626)
        : (isOnHold ? const Color(0xFFD97706) : AppTheme.electricBlue);
    final String statusLabel = result.isDisabled
        ? 'ACCOUNT DISABLED'
        : result.isRejected
            ? 'APPLICATION REJECTED'
            : result.isOnHold
                ? 'ON HOLD — INFO REQUESTED'
                : 'PENDING VERIFICATION';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                result.isDisabled
                    ? Icons.block_rounded
                    : (result.isRejected
                        ? Icons.cancel_rounded
                        : (isOnHold
                            ? Icons.pause_circle_filled_rounded
                            : Icons.hourglass_top_rounded)),
                size: 18,
                color: accent,
              ),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: border),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.4,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
          if (result.message.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              result.message.trim(),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: fg,
                height: 1.35,
              ),
            ),
          ],
          if (result.missingInfoNote != null &&
              result.missingInfoNote!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            _adminNoteCallout(
              title: 'Admin Request Note',
              body: result.missingInfoNote!.trim(),
              accent: const Color(0xFFD97706),
              background: Colors.white,
            ),
          ],
          if (result.rejectionReason != null &&
              result.rejectionReason!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            _adminNoteCallout(
              title: 'Rejection Reason',
              body: result.rejectionReason!.trim(),
              subtitle: (result.rejectedBy != null &&
                      result.rejectedBy!.trim().isNotEmpty)
                  ? 'Reviewed by ${result.rejectedBy!.trim()}'
                  : null,
              accent: const Color(0xFFDC2626),
              background: Colors.white,
            ),
          ],
        ],
      ),
    );
  }

  Widget _adminNoteCallout({
    required String title,
    required String body,
    String? subtitle,
    required Color accent,
    Color background = const Color(0xFFFFFBEB),
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toUpperCase(),
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.4,
              color: accent,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTheme.navyBlue,
              height: 1.35,
            ),
          ),
          if (subtitle != null && subtitle.trim().isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.slateBlue,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPendingApprovalCard(PendingCoachApplication app) {
    final normalized = CoachAuthResult.normalizeAccountStatus(app.status);
    final rawLow = app.status.trim().toLowerCase();
    final isRejected = normalized == 'rejected';
    final isDisabled = normalized == 'disabled';
    final isOnHold = normalized == 'on_hold';
    final isRedState = isRejected || isDisabled;

    final badgeLabel = switch (normalized) {
      'rejected' => 'APPLICATION REJECTED',
      'disabled' => 'ACCOUNT DISABLED',
      'on_hold' => 'ON HOLD — ACTION REQUIRED',
      'partially_approved' => 'PARTIALLY APPROVED — SIGN IN TO SETUP',
      _ => rawLow == 'under_review'
          ? 'UNDER ADMIN REVIEW'
          : 'PENDING ADMIN APPROVAL',
    };

    final arenaLabels = app.assignedFranchises.isNotEmpty
        ? app.assignedFranchises.map((f) => f.displayLabel).toList()
        : app.assignedFranchiseIds;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: isRedState
                    ? const Color(0xFFFEE2E2)
                    : const Color(0xFFFEF3C7),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isDisabled
                    ? Icons.block_rounded
                    : (isRejected
                        ? Icons.cancel_rounded
                        : (isOnHold
                            ? Icons.pause_circle_filled_rounded
                            : Icons.hourglass_top_rounded)),
                color: isRedState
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
                  if (isRedState)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEE2E2),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFFCA5A5)),
                      ),
                      child: Text(
                        badgeLabel,
                        style: const TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFFDC2626),
                        ),
                      ),
                    )
                  else
                    HexgenBadge(
                      label: badgeLabel,
                      variant: HexgenBadgeVariant.gold,
                      fontSize: 9,
                    ),
                  const SizedBox(height: 4),
                  Text(
                    app.fullName.trim().isNotEmpty ? app.fullName.trim() : 'Coach',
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
                    : (isDisabled
                        ? 'Your coach account has been disabled by the HexGen Admin team. Please contact support for assistance.'
                        : (isRejected
                            ? 'Your coach application was not approved by the admin team.'
                            : (isOnHold
                                ? 'Admin placed your application on hold pending requested details.'
                                : 'Your application has been submitted to the Admin Panel request queue. Once approved, tap Check Approval Status to sign in.'))),
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.navyBlue,
                  height: 1.4,
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (app.missingInfoNote != null &&
                  app.missingInfoNote!.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                _adminNoteCallout(
                  title: 'Admin Request Note',
                  body: app.missingInfoNote!.trim(),
                  accent: const Color(0xFFD97706),
                ),
              ],
              if (app.rejectionReason != null &&
                  app.rejectionReason!.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                _adminNoteCallout(
                  title: 'Rejection Reason',
                  body: app.rejectionReason!.trim(),
                  subtitle: (app.rejectedBy != null &&
                          app.rejectedBy!.trim().isNotEmpty)
                      ? 'Reviewed by ${app.rejectedBy!.trim()}'
                      : null,
                  accent: const Color(0xFFDC2626),
                  background: const Color(0xFFFEF2F2),
                ),
              ],
              const SizedBox(height: 10),
              if (app.applicationId.isNotEmpty)
                _pendingMetaRow('Application ID', app.applicationId),
              if (app.mobileNumber.isNotEmpty)
                _pendingMetaRow('Mobile', app.mobileNumber),
              if (app.email.isNotEmpty)
                _pendingMetaRow('Email', app.email),
              if (arenaLabels.isNotEmpty)
                _pendingMetaRow('Assigned Arenas', arenaLabels.join(', ')),
            ],
          ),
        ),
        const SizedBox(height: 16),
        HexgenButton(
          text: _checkingApproval ? 'CHECKING STATUS...' : 'CHECK APPROVAL STATUS',
          icon: Icons.refresh_rounded,
          onPressed: _checkingApproval ? null : _checkApprovalStatus,
        ),
        if (isRejected || isOnHold) ...[
          const SizedBox(height: 10),
          HexgenButton(
            text: isOnHold ? 'EDIT & RE-SUBMIT DETAILS' : 'EDIT & RE-APPLY',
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
              _inMemorySignupPin = null;
              _inMemorySignupPhone = null;
              if (!mounted) return;
              setState(() {
                _pendingApplication = null;
                _authError = null;
                _blockedAuthStatus = null;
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
            width: 96,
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
                'Already approved by Admin? Enter your registered mobile number and 4-digit PIN.',
                style: TextStyle(
                  fontSize: 12,
                  color: AppTheme.slateBlue,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 16),
              _buildFieldLabel('MOBILE NUMBER'),
              const SizedBox(height: 6),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  hintText: 'e.g. 9876543210',
                  prefixIcon: Icon(
                    Icons.phone_android_rounded,
                    color: AppTheme.electricBlue,
                    size: 20,
                  ),
                ),
                validator: _validatePhone,
              ),
              const SizedBox(height: 14),
              _buildFieldLabel('4-DIGIT PORTAL PIN'),
              const SizedBox(height: 6),
              TextFormField(
                controller: _pinController,
                obscureText: _obscurePin,
                keyboardType: TextInputType.number,
                maxLength: 4,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _signInWithCredentials(),
                decoration: InputDecoration(
                  counterText: '',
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
                  if (!RegExp(r'^\d{4}$').hasMatch(trimmed)) {
                    return 'Enter your 4-digit numeric PIN';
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
            'Enter your contact credentials and initial coaching details below. Once Admin approves your request, you can complete your full profile & fee packages inside the app.',
            style: TextStyle(
              fontSize: 12,
              color: AppTheme.slateBlue,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppTheme.iceBlue.withValues(alpha: 0.75),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.lightBlue),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.assignment_ind_outlined,
                    size: 16, color: AppTheme.electricBlue),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Phase 1 Registration: Submit your initial identity details for Admin review. You will complete your full coaching bio & pricing cards after initial approval.',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.navyBlue,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _buildTextInput(
            label: 'FULL NAME *',
            controller: _suFullNameCtrl,
            hint: 'e.g. Kavin Kumar',
            icon: Icons.person_outline_rounded,
            validator: (v) {
              final s = (v ?? '').trim();
              if (s.length < 2) return 'Enter at least 2 characters';
              if (s.length > 150) return 'Max 150 characters';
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
          _buildTextInput(
            label: 'MOBILE NUMBER *',
            controller: _suMobileCtrl,
            hint: 'e.g. 9876543210',
            icon: Icons.phone_android_rounded,
            keyboardType: TextInputType.phone,
            validator: (v) {
              final s = (v ?? '').trim();
              final digits = s.replaceAll(RegExp(r'\D'), '');
              if (s.length < 7 || s.length > 30 || digits.length < 7) {
                return 'Enter a valid mobile number (7-30 chars)';
              }
              return null;
            },
          ),
          _buildTextInput(
            label: 'RESIDENTIAL / ARENA ADDRESS',
            controller: _suAddressCtrl,
            hint: 'e.g. Plot 18, 5th Avenue, Anna Nagar, Chennai',
            icon: Icons.home_outlined,
            maxLines: 2,
          ),
          _buildTextInput(
            label: 'PRIMARY SPECIALIZATION',
            controller: _suSpecializationCtrl,
            hint: 'e.g. Fast Bowling & Pace Analysis',
            icon: Icons.bolt_rounded,
          ),
          _buildTextInput(
            label: 'EXPERIENCE (YEARS)',
            controller: _suExperienceCtrl,
            hint: 'e.g. 5',
            icon: Icons.timeline_rounded,
            keyboardType: TextInputType.number,
            validator: (v) {
              final s = (v ?? '').trim();
              if (s.isEmpty) return null;
              final parsed = int.tryParse(s);
              if (parsed == null || parsed < 0 || parsed > 100) {
                return 'Enter 0–100 years';
              }
              return null;
            },
          ),
          _buildTextInput(
            label: 'ACADEMY / ARENA NAME',
            controller: _suAcademyCtrl,
            hint: 'e.g. HexGen Cricket Arena',
            icon: Icons.stadium_outlined,
          ),
          _buildTextInput(
            label: 'CERTIFICATIONS / VERIFICATION DOCS',
            controller: _suCertificationsCtrl,
            hint: 'e.g. BCCI Level-2, AI Pose Certified',
            icon: Icons.verified_outlined,
          ),
          const SizedBox(height: 20),
          HexgenButton(
            text: _isSubmitting ? 'SUBMITTING APPLICATION...' : 'SUBMIT APPLICATION TO ADMIN',
            icon: Icons.send_rounded,
            onPressed: _isSubmitting ? null : _submitSignUp,
          ),
        ],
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
