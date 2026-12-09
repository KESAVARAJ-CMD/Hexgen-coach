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
  final _formKey = GlobalKey<FormState>();
  final _coachIdController = TextEditingController();
  final _coachNameController = TextEditingController();
  final _academyController = TextEditingController();
  final _pinController = TextEditingController(text: '1234');

  late final ReviewApi _reviewApi;
  late final bool _ownsReviewApi;

  List<ApprovedCoachSummary> _cloudCoaches = [];
  ApprovedCoachSummary? _selectedCloudCoach;
  bool _loadingCloudCoaches = false;
  String? _cloudError;

  bool _obscurePin = true;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _ownsReviewApi = widget.reviewApi == null;
    _reviewApi = widget.reviewApi ?? ReviewApi();
    _loadSavedCoachDetails();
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

  Future<void> _loadSavedCoachDetails() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    final savedId = prefs.getString('coach_id');
    final savedName = prefs.getString('coach_name');
    final savedAcademy = prefs.getString('coach_academy');

    if (savedId != null && savedId.isNotEmpty) {
      _coachIdController.text = savedId;
    } else {
      const envUuid = String.fromEnvironment('REVIEW_COACH_UUID', defaultValue: '');
      if (envUuid.trim().isNotEmpty) {
        _coachIdController.text = envUuid.trim();
      }
    }
    if (savedName != null && savedName.isNotEmpty) {
      _coachNameController.text = savedName;
    }
    if (savedAcademy != null && savedAcademy.isNotEmpty) {
      _academyController.text = savedAcademy;
    }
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
    _coachIdController.dispose();
    _coachNameController.dispose();
    _academyController.dispose();
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (_isSubmitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isSubmitting = true);

    final coachId = _coachIdController.text.trim();
    final coachName = _coachNameController.text.trim();
    final academy = _academyController.text.trim();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('is_logged_in', true);
    await prefs.setString('user_role', 'coach');
    await prefs.setString('coach_id', coachId);
    await prefs.setString('coach_name', coachName);
    await prefs.setString('coach_academy', academy);

    final loadedProfile = await CoachProfileStorage.loadForCoach(
      coachId: coachId,
      fallbackName: coachName,
      fallbackAcademy: academy,
      cloudCoach: _selectedCloudCoach,
    );
    final updatedProfile = loadedProfile.copyWith(
      displayName: coachName,
      academyName: academy,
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
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 88,
                      height: 88,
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
                          size: 46,
                          color: AppTheme.electricBlue,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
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
                    const SizedBox(height: 22),
                    HexgenCard(
                      padding: const EdgeInsets.all(20),
                      child: Form(
                        key: _formKey,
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
                              'Select your Admin Panel approved coach profile or enter your coach UUID to access live reviews and fill your profile.',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.slateBlue,
                                height: 1.35,
                              ),
                            ),
                            const SizedBox(height: 14),
                            _buildCloudCoachSelector(),
                            const SizedBox(height: 14),
                            _buildFieldLabel('COACH UUID / ID'),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _coachIdController,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                hintText: 'Select cloud coach above or paste UUID',
                                prefixIcon: Icon(Icons.badge_outlined, color: AppTheme.electricBlue, size: 20),
                              ),
                              validator: (val) =>
                                  (val == null || val.trim().isEmpty) ? 'Coach ID is required' : null,
                            ),
                            const SizedBox(height: 14),
                            _buildFieldLabel('COACH NAME'),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _coachNameController,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                hintText: 'Your display name',
                                prefixIcon: Icon(Icons.person_outline_rounded, color: AppTheme.electricBlue, size: 20),
                              ),
                              validator: (val) =>
                                  (val == null || val.trim().isEmpty) ? 'Coach name is required' : null,
                            ),
                            const SizedBox(height: 14),
                            _buildFieldLabel('ACADEMY / ARENA (OPTIONAL)'),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _academyController,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                hintText: 'e.g. HexGen Sports Academy',
                                prefixIcon: Icon(Icons.stadium_outlined, color: AppTheme.electricBlue, size: 20),
                              ),
                            ),
                            const SizedBox(height: 14),
                            _buildFieldLabel('PORTAL PIN'),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _pinController,
                              obscureText: _obscurePin,
                              keyboardType: TextInputType.number,
                              textInputAction: TextInputAction.done,
                              onFieldSubmitted: (_) => _signIn(),
                              decoration: InputDecoration(
                                hintText: 'Enter 4-digit PIN',
                                prefixIcon: const Icon(Icons.lock_outline_rounded, color: AppTheme.electricBlue, size: 20),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscurePin ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                    color: AppTheme.slateBlue,
                                    size: 20,
                                  ),
                                  onPressed: () => setState(() => _obscurePin = !_obscurePin),
                                ),
                              ),
                              validator: (val) {
                                final trimmed = val?.trim() ?? '';
                                if (trimmed.length < 4) {
                                  return 'Enter at least 4 characters';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 22),
                            HexgenButton(
                              text: _isSubmitting ? 'SIGNING IN...' : 'SIGN IN TO COACH PORTAL',
                              icon: Icons.login_rounded,
                              onPressed: _isSubmitting ? null : _signIn,
                            ),
                          ],
                        ),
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
              child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.electricBlue),
            ),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Loading approved coaches from cloud...',
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppTheme.navyBlue),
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
                style: const TextStyle(fontSize: 11, color: AppTheme.slateBlue, fontWeight: FontWeight.w600),
              ),
            ),
            TextButton(
              onPressed: _fetchCloudCoaches,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: const Text('RETRY', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800)),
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
                style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: AppTheme.electricBlue),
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
                style: TextStyle(fontSize: 12.5, color: AppTheme.slateBlue, fontWeight: FontWeight.w600),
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
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppTheme.navyBlue),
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
