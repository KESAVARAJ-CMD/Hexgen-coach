import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/network/api_service.dart';
import 'core/theme/hexgen_theme.dart';
import 'core/widgets/cyber_glass_backdrop.dart';
import 'features/coach/coach_dashboard_screen.dart';
import 'features/coach/coach_login_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ApiService().init();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(const HexgenConnectApp());
}

class HexgenConnectApp extends StatelessWidget {
  const HexgenConnectApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Apply GoogleFonts Roboto as the global text theme
    final textTheme = GoogleFonts.robotoTextTheme(
      ThemeData.light().textTheme,
    );

    return MaterialApp(
      title: 'Hexgen Coach',
      debugShowCheckedModeBanner: false,
      theme: HexgenTheme.lightTheme.copyWith(textTheme: textTheme),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  @override
  void initState() {
    super.initState();
    _checkLogin();
  }

  Future<void> _checkLogin() async {
    final prefs = await SharedPreferences.getInstance();

    // Slight delay so the branded HexGen splash emblem displays smoothly
    await Future.delayed(const Duration(milliseconds: 600));

    if (!mounted) return;

    const envCoachUuid =
        String.fromEnvironment('REVIEW_COACH_UUID', defaultValue: '');
    final savedCoachId = prefs.getString('coach_id');
    final coachId = (savedCoachId != null && savedCoachId.trim().isNotEmpty)
        ? savedCoachId.trim()
        : envCoachUuid.trim();

    final isLoggedIn = prefs.getBool('is_logged_in') ?? coachId.isNotEmpty;
    if (!isLoggedIn || coachId.isEmpty) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => const CoachLoginScreen(),
        ),
      );
      return;
    }

    // Launch Coach Dashboard with stored / configured coach identity.
    final coachName = prefs.getString('coach_name') ?? 'Coach';
    final academy = prefs.getString('coach_academy') ?? '';
    final accessToken = prefs.getString('coach_access_token');

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => CoachDashboardScreen(
          coachName: coachName,
          academyName: academy,
          coachId: coachId,
          accessToken: accessToken,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: CyberGlassBackdrop(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF0066FF).withValues(alpha: 0.12),
                      blurRadius: 30,
                      spreadRadius: 6,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(12),
                child: Image.asset(
                  'assets/logo.png',
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) => const Icon(
                    Icons.sports_cricket_rounded,
                    size: 60,
                    color: Color(0xFF0066FF),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'HEXGEN COACH',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2.0,
                  color: Color(0xFF0B192C),
                  fontFamily: 'Roboto',
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'AI SPORTS TELEMETRY & SMART ARENAS',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.4,
                  color: Color(0xFF0066FF),
                  fontFamily: 'Roboto',
                ),
              ),
              const SizedBox(height: 32),
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF0066FF)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
