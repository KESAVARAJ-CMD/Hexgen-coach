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

  // Sign In controllers (Mobile Number + 4-digit PIN)
  final _phoneController = TextEditingController();
  final _pinController = TextEditingController();

  // Optional Approved Coach UUID quick access controllers
  final _coachIdController = TextEditingController();
  final _coachNameController = TextEditingController();

  // Sign Up controllers (strict CoachApplicationCreate fields)
  final _suFullNameCtrl = TextEditingController();
  final _suEmailCtrl = TextEditingController();
  final _suMobileCtrl = TextEditingController();
  final _suPinCtrl = TextEditingController();
  final _suConfirmPinCtrl = TextEditingController();

  late final ReviewApi _reviewApi;
  late final bool _ownsReviewApi;

  bool _isSignUp = false;
  bool _showUuidFallback = false;
  bool _obscurePin = true;
  bool _obscureSignUpPin = true;
  bool _isSubmitting = false;
  bool _checkingApproval = false;
  String? _authError;
  String? _approvedNotice;

  // Kept strictly in memory for seamless auto-login right after approval
  // during the current session (never persisted to disk).
  String? _inMemorySignupPin;
  String? _inMemorySignupPhone;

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

    final savedPhone = prefs.getString('coach_phone') ?? prefs.getString('coach_identifier');
    final savedId = prefs.getString('coach_id');
    final savedName = prefs.getString('coach_name');

    if (savedPhone != null && savedPhone.trim().isNotEmpty) {
      _phoneController.text = savedPhone.trim();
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
    _phoneController.dispose();
    _pinController.dispose();
    _coachIdController.dispose();
    _coachNameController.dispose();
    _suFullNameCtrl.dispose();
    _suEmailCtrl.dispose();
    _suMobileCtrl.dispose();
    _suPinCtrl.dispose();
    _suConfirmPinCtrl.dispose();
    super.dispose();
  }

  Future<void> _signInWithCredentials() async {
    if (_isSubmitting) return;
    if (!(_signInFormKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isSubmitting = true;
      _authError = null;
      _approvedNotice = null;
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

      setState(() {
        _isSubmitting = false;
        _authError = result.message.isNotEmpty
            ? result.message
            : 'Invalid credentials or coach account not approved yet.';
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
      _approvedNotice = null;
    });

    final payload = CoachSignupPayload(
      fullName: _suFullNameCtrl.text.trim(),
      email: _suEmailCtrl.text.trim(),
      mobileNumber: _suMobileCtrl.text.trim(),
      pin: _suPinCtrl.text.trim(),
    );

    try {
      final result = await _reviewApi.coachSignup(payload);
      if (!mounted) return;

      _inMemorySignupPin = payload.pin;
      _inMemorySignupPhone = payload.mobileNumber;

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

      if (result.isApproved) {
        final memPin = _inMemorySignupPin;
        final memPhone = _inMemorySignupPhone;
        if (memPin != null &&
            memPin.isNotEmpty &&
            (memPhone == null || memPhone == pending.mobileNumber)) {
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
                  pin: '',
                ),
                phoneFallback: pending.mobileNumber,
              );
              return;
            }
          } catch (_) {
            // Fall back to prefilled Sign In screen below if auto-login fails.
          }
        }

        // No in-memory PIN (e.g. app restarted) -> direct coach to Sign In tab.
        await CoachProfileStorage.clearPendingApplication();
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('coach_phone', pending.mobileNumber);
        if (!mounted) return;
        _phoneController.text = pending.mobileNumber;
        _pinController.clear();
        setState(() {
          _pendingApplication = null;
          _checkingApproval = false;
          _isSignUp = false;
          _approvedNotice =
              'Application approved by Admin! Enter your 4-digit PIN to sign in.';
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
      );
      await CoachProfileStorage.savePendingApplication(updated);
      if (!mounted) return;
      setState(() {
        _pendingApplication = updated;
        _checkingApproval = false;
      });

      final statusText = switch (result.rawStatus) {
        'under_review' => 'Application is currently under Admin review.',
        'needs_documents' => 'Admin requested additional documents.',
        'rejected' || 'withdrawn' => 'Application was not approved.',
        _ => 'Still waiting for Admin Panel approval.',
      };

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(statusText),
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
    await CoachProfileStorage.saveForCoach(profile);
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

  Future<void> _signInWithCloudUuid() async {
    if (_isSubmitting) return;
    if (!(_uuidFormKey.currentState?.validate() ?? false)) return;

    setState(() => _isSubmitting = true);

    final coachId = _coachIdController.text.trim();
    final coachName = _coachNameController.text.trim();

    ApprovedCoachSummary? cloudCoach = _selectedCloudCoach;
    if (cloudCoach == null || cloudCoach.id != coachId) {
      try {
        cloudCoach = await _reviewApi.fetchAvailableCoach(coachId);
      } catch (_) {}
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_logged_in', true);
    await prefs.setString('user_role', 'coach');
    await prefs.setString('coach_id', coachId);
    await prefs.setString('coach_name', coachName);
    await prefs.remove('coach_access_token');

    final loadedProfile = await CoachProfileStorage.loadForCoach(
      coachId: coachId,
      fallbackName: coachName,
      fallbackAcademy: prefs.getString('coach_academy') ?? '',
      cloudCoach: cloudCoach,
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
          initialCloudCoach: cloudCoach,
          reviewApi: widget.reviewApi,
        ),
      ),
      (route) => false,
    );
  }

  void _prefillSignUpFromRejected(PendingCoachApplication app) {
    _suFullNameCtrl.text = app.fullName;
    _suEmailCtrl.text = app.email;
    _suMobileCtrl.text = app.mobileNumber;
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

  Widget _buildPendingApprovalCard(PendingCoachApplication app) {
    final normalized = app.status.toLowerCase();
    final isRejected = normalized == 'rejected' || normalized == 'withdrawn';
    final badgeLabel = switch (normalized) {
      'under_review' => 'UNDER ADMIN REVIEW',
      'needs_documents' => 'NEEDS DOCUMENTS',
      'rejected' || 'withdrawn' => 'APPLICATION REJECTED',
      _ => 'PENDING ADMIN APPROVAL',
    };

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
                    : (isRejected
                        ? 'Your coach application was not approved by the admin team.'
                        : 'Your application has been submitted to the Admin Panel request queue. Once approved, tap Check Approval Status to sign in.'),
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.navyBlue,
                  height: 1.4,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 10),
              if (app.applicationId.isNotEmpty)
                _pendingMetaRow('Application ID', app.applicationId),
              if (app.mobileNumber.isNotEmpty)
                _pendingMetaRow('Mobile', app.mobileNumber),
              if (app.email.isNotEmpty)
                _pendingMetaRow('Email', app.email),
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
              _inMemorySignupPin = null;
              _inMemorySignupPhone = null;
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
            'Register with your details and 4-digit PIN. Once Admin approves your request, you can sign in and complete your full coaching profile.',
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
                Icon(Icons.info_outline_rounded,
                    size: 16, color: AppTheme.electricBlue),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Bio, Specialization, Sessions, Fee Packages & Awards are filled in your Profile tab immediately after Admin approval.',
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
