import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/cyber_glass_backdrop.dart';
import '../../core/widgets/hexgen_button.dart';
import '../../core/widgets/hexgen_card.dart';
import '../../services/demo_state.dart';

class ViewCoachProfileScreen extends StatelessWidget {
  final Map<String, dynamic> coach;
  const ViewCoachProfileScreen({super.key, required this.coach});

  @override
  Widget build(BuildContext context) {
    final String name = coach['name'] ?? 'Coach Madhu';
    final String handle = coach['handle'] ?? '@coach.madhu';
    final String spec = coach['spec'] ?? coach['role'] ?? 'Batting Biomechanics Expert & Head Mentor';
    final String exp = coach['exp'] ?? coach['experience'] ?? '12+ Yrs Coaching';
    final String rating = coach['rating'] ?? '4.9 ★ (184 Reviews)';
    final String heroImage = coach['bannerImage'] ??
        'https://images.unsplash.com/photo-1540747913346-19e32dc3e97e?w=1000&auto=format&fit=crop&q=80';
    final String avatarImage = coach['avatarImage'] ??
        'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=200&auto=format&fit=crop&q=80';

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: CyberGlassBackdrop(
        showOrbs: false,
        child: Stack(
          children: [
            // Scrollable Content
            CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                // ── 1. Hero Cover Image (Like LinkedIn Banner) ───────────────
                SliverToBoxAdapter(
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // Banner Image
                      Container(
                        height: 200,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          image: DecorationImage(
                            image: NetworkImage(heroImage),
                            fit: BoxFit.cover,
                          ),
                        ),
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Colors.black.withValues(alpha: 0.4),
                                Colors.transparent,
                                Colors.black.withValues(alpha: 0.6),
                              ],
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                            ),
                          ),
                        ),
                      ),

                      // Navigation Bar (Back & Share)
                      SafeArea(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              CircleAvatar(
                                radius: 20,
                                backgroundColor: Colors.white.withValues(alpha: 0.9),
                                child: IconButton(
                                  icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppTheme.navyBlue, size: 18),
                                  onPressed: () => Navigator.pop(context),
                                ),
                              ),
                              CircleAvatar(
                                radius: 20,
                                backgroundColor: Colors.white.withValues(alpha: 0.9),
                                child: IconButton(
                                  icon: const Icon(Icons.share_rounded, color: AppTheme.navyBlue, size: 18),
                                  onPressed: () {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Profile link copied: hexgen.app/coach/${handle.replaceAll('@', '')}'),
                                        behavior: SnackBarBehavior.floating,
                                        backgroundColor: AppTheme.navyBlue,
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Social Proof Ribbon ("18 Athletes Enrolled This Month")
                      Positioned(
                        bottom: -14,
                        left: 20,
                        right: 20,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDCFCE7),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFF86EFAC)),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.08),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.bolt_rounded, size: 15, color: Color(0xFF15803D)),
                              SizedBox(width: 4),
                              Text(
                                'HIGH DEMAND • 14 Athletes Reviewed This Week',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF15803D),
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SliverToBoxAdapter(child: SizedBox(height: 24)),

                // ── 2. LinkedIn-Style Coach Hero Card ────────────────────────
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: HexgenCard(
                      hasGlow: true,
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          // Avatar with Pro ring
                          Center(
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(color: AppTheme.electricBlue, width: 2.5),
                              ),
                              child: CircleAvatar(
                                radius: 36,
                                backgroundImage: NetworkImage(avatarImage),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Name and Verified Badge
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                name,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.navyBlue,
                                  fontFamily: 'Roboto',
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Icon(Icons.verified_rounded, color: AppTheme.electricBlue, size: 18),
                            ],
                          ),
                          const SizedBox(height: 2),

                          Text(
                            handle,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.electricBlue,
                            ),
                          ),
                          const SizedBox(height: 10),

                          // Bio / Tagline (LinkedIn Headline Style)
                          const Text(
                            'Ex-First Class Cricketer & BCCI Certified Level-3 Coach. Specializing in High-Speed Batting Biomechanics, Kinetic Chain Sequencing & Match Pressure Conditioning.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppTheme.navyBlue,
                              height: 1.45,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Rating, Experience and Specialization Chips
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            alignment: WrapAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFEF3C7),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.star_rounded, size: 14, color: Color(0xFFD97706)),
                                    const SizedBox(width: 4),
                                    Text(
                                      rating,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFFB45309),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.history_edu_rounded, size: 13, color: AppTheme.slateBlue),
                                    const SizedBox(width: 4),
                                    Text(
                                      exp,
                                      style: const TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.navyBlue,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppTheme.iceBlue,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  spec,
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.electricBlue,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SliverToBoxAdapter(child: SizedBox(height: 16)),

                // ── 3. About Coach (Detailed Story & Philosophy) ──────────────
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: HexgenCard(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.person_pin_rounded, color: AppTheme.electricBlue, size: 20),
                              const SizedBox(width: 8),
                              Text(
                                'About $name',
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.navyBlue,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            "I'm a dedicated Cricket Mentor and Biomechanics Analyst with over 12 years of hands-on coaching across professional academies and Ranji Trophy camps.\n\n"
                            "My coaching philosophy blends physical movement precision with cognitive game awareness. Rather than reshaping your natural style, I use high-speed pose telemetry and video breakdowns to isolate power leaks, correct bat-swing arcs, and build rock-solid foundation balance.\n\n"
                            "Whether you're an emerging talent refining front-foot drives or an aggressive stroke maker sharpening power arcs, I provide clear, encouraging, and measurable steps in every session.",
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.navyBlue,
                              height: 1.5,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              _skillChip('Batting Biomechanics'),
                              _skillChip('Power Hitting Arc'),
                              _skillChip('Trigger Timing'),
                              _skillChip('Pose Telemetry Analysis'),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SliverToBoxAdapter(child: SizedBox(height: 16)),

                // ── 4. About the Sessions (Format & Schedule) ────────────────
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: HexgenCard(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: const [
                              Icon(Icons.menu_book_rounded, color: AppTheme.electricBlue, size: 20),
                              SizedBox(width: 8),
                              Text(
                                'About the Sessions 📖',
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.navyBlue,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          _sessionMetaRow(
                            Icons.calendar_month_rounded,
                            'Availability',
                            'Monday, Tuesday, Wednesday, Thursday, Friday, Saturday, Sunday',
                          ),
                          const Divider(height: 20, color: AppTheme.cardBorderColor),
                          _sessionMetaRow(
                            Icons.group_rounded,
                            'Target Athletes',
                            'Junior (U-15), Senior (U-19), Professional League Batsmen',
                          ),
                          const Divider(height: 20, color: AppTheme.cardBorderColor),
                          _sessionMetaRow(
                            Icons.video_camera_front_rounded,
                            'Session Formats',
                            '1-on-1 AI Net Sessions, Video Biomechanical Reviews, Live Zoom Mentorship',
                          ),
                          const Divider(height: 20, color: AppTheme.cardBorderColor),
                          _sessionMetaRow(
                            Icons.location_on_rounded,
                            'Coaching Locations',
                            'HexGen Cricket Arena (Chennai), Hybrid AI Lanes, Online Remote Reviews',
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SliverToBoxAdapter(child: SizedBox(height: 16)),

                // ── 5. Fee & Packages ─────────────────────────────────────────
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: HexgenCard(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.payments_rounded, color: Color(0xFF10B981), size: 20),
                              SizedBox(width: 8),
                              Text(
                                'Fee & Packages 💸',
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.navyBlue,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          _packageTile(
                            title: 'Standard Video Delivery Review',
                            tag: 'MOST POPULAR',
                            price: '₹799 / Review',
                            features: [
                              'Frame-by-frame pose skeleton breakdown',
                              'Voice memo & detailed posture verification',
                              'Custom shadow practice drill assignment',
                            ],
                            isHighlighted: true,
                          ),
                          const SizedBox(height: 10),
                          _packageTile(
                            title: 'Monthly Intensive Mentorship',
                            tag: 'COMPLETE ACCESS',
                            price: '₹3,499 / Month',
                            features: [
                              'Up to 8 in-depth delivery & net reviews',
                              'Weekly 1-on-1 video call analysis',
                              'Customized training drill program & tracking',
                            ],
                            isHighlighted: false,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SliverToBoxAdapter(child: SizedBox(height: 16)),

                // ── 6. Awards & Recognitions ──────────────────────────────────
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: HexgenCard(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.school_rounded, color: Color(0xFFF59E0B), size: 20),
                              SizedBox(width: 8),
                              Text(
                                'Awards & Recognitions 🎓',
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.navyBlue,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          _awardItem('BCCI Level-3 High Performance Certified Coach (2018)'),
                          _awardItem('TNCA Senior League Best Technical Mentor of the Year (2022)'),
                          _awardItem('Ex-Ranji Trophy Top-Order Batsman with 48 First-Class Caps'),
                          _awardItem('Author: "The Biomechanics of Power Hitting in T20"'),
                        ],
                      ),
                    ),
                  ),
                ),

                // Bottom padding to avoid CTA overlap
                const SliverToBoxAdapter(child: SizedBox(height: 100)),
              ],
            ),

            // ── Floating Action Bar ("Instant Connect 🚀" & "Select Coach") ─
            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppTheme.cardBorderColor),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.navyBlue.withValues(alpha: 0.12),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: HexgenButton(
                        text: 'INSTANT CONNECT 🚀',
                        height: 46,
                        fontSize: 12,
                        onPressed: () {
                          DemoState().coachId = coach['id'] ?? 'madhu';
                          DemoState().activeCoachName = name;
                          DemoState().activeCoachHandle = handle;
                          DemoState().save();
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('⚡ Connected with $name! Set as active coach.'),
                              backgroundColor: AppTheme.navyBlue,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _skillChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.cardBorderColor),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: AppTheme.navyBlue,
        ),
      ),
    );
  }

  Widget _sessionMetaRow(IconData icon, String title, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: AppTheme.electricBlue),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.slateBlue,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.navyBlue,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _packageTile({
    required String title,
    required String tag,
    required String price,
    required List<String> features,
    required bool isHighlighted,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isHighlighted ? AppTheme.iceBlue : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isHighlighted ? AppTheme.electricBlue : AppTheme.cardBorderColor,
          width: isHighlighted ? 1.4 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.navyBlue,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: isHighlighted ? AppTheme.electricBlue : AppTheme.slateBlue,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  tag,
                  style: const TextStyle(fontSize: 8.5, fontWeight: FontWeight.w800, color: Colors.white),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            price,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: isHighlighted ? AppTheme.electricBlue : AppTheme.navyBlue,
            ),
          ),
          const SizedBox(height: 8),
          ...features.map((f) => Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Row(
                  children: [
                    Icon(Icons.check_circle_rounded, size: 12, color: isHighlighted ? AppTheme.electricBlue : const Color(0xFF10B981)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        f,
                        style: const TextStyle(fontSize: 11, color: AppTheme.slateBlue, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
              )),
        ],
      ),
    );
  }

  Widget _awardItem(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('• ', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppTheme.electricBlue)),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppTheme.navyBlue,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
