import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/cyber_glass_backdrop.dart';
import '../../core/widgets/hexgen_badge.dart';
import '../../core/widgets/hexgen_button.dart';
import '../../core/widgets/hexgen_card.dart';
import 'coach_dashboard_screen.dart';

class CoachLoginScreen extends StatefulWidget {
  final bool showLoggedOutBanner;

  const CoachLoginScreen({
    super.key,
    this.showLoggedOutBanner = false,
  });

  @override
  State<CoachLoginScreen> createState() => _CoachLoginScreenState();
}

class _CoachLoginScreenState extends State<CoachLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _coachIdController = TextEditingController(text: 'CH-4092');
  final _coachNameController = TextEditingController(text: 'Coach Ken');
  final _academyController = TextEditingController(text: 'HexGen Sports Academy');
  final _pinController = TextEditingController(text: '1234');

  bool _obscurePin = true;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _loadSavedCoachDetails();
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
    }
    if (savedName != null && savedName.isNotEmpty) {
      _coachNameController.text = savedName;
    }
    if (savedAcademy != null && savedAcademy.isNotEmpty) {
      _academyController.text = savedAcademy;
    }
  }

  @override
  void dispose() {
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

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => CoachDashboardScreen(
          coachName: coachName,
          academyName: academy,
          coachId: coachId,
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
                              'Enter your coach credentials to access athlete queues, squads, and telemetry reviews.',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.slateBlue,
                                height: 1.35,
                              ),
                            ),
                            const SizedBox(height: 18),
                            _buildFieldLabel('COACH ID'),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _coachIdController,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                hintText: 'e.g. CH-4092',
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
                                hintText: 'e.g. Coach Ken',
                                prefixIcon: Icon(Icons.person_outline_rounded, color: AppTheme.electricBlue, size: 20),
                              ),
                              validator: (val) =>
                                  (val == null || val.trim().isEmpty) ? 'Coach name is required' : null,
                            ),
                            const SizedBox(height: 14),
                            _buildFieldLabel('ACADEMY / ARENA'),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _academyController,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                hintText: 'e.g. HexGen Sports Academy',
                                prefixIcon: Icon(Icons.stadium_outlined, color: AppTheme.electricBlue, size: 20),
                              ),
                              validator: (val) =>
                                  (val == null || val.trim().isEmpty) ? 'Academy name is required' : null,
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
                                hintText: 'Enter 4-digit PIN (1234)',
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
