import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/cyber_glass_backdrop.dart';
import '../../core/widgets/hexgen_badge.dart';
import '../../core/widgets/hexgen_card.dart';
import '../../services/demo_state.dart';
import 'coach_feedback_studio_screen.dart';

class CoachAthleteSessionsScreen extends StatefulWidget {
  final AthleteModel athlete;

  const CoachAthleteSessionsScreen({
    super.key,
    required this.athlete,
  });

  @override
  State<CoachAthleteSessionsScreen> createState() => _CoachAthleteSessionsScreenState();
}

class _CoachAthleteSessionsScreenState extends State<CoachAthleteSessionsScreen> {
  final DemoState _demoState = DemoState();

  @override
  void initState() {
    super.initState();
    _demoState.addListener(_onStateChange);
  }

  @override
  void dispose() {
    _demoState.removeListener(_onStateChange);
    super.dispose();
  }

  void _onStateChange() {
    if (mounted) setState(() {});
  }

  bool _isBallReviewed(String ballTitle) {
    return _demoState.allReviews.any((r) =>
        r['athleteId'] == widget.athlete.id &&
        (r['ball'] == ballTitle ||
            r['session'] == ballTitle ||
            (ballTitle.contains('Cover Drive') && r['ballTitle'] == ballTitle)));
  }

  static const _baseSessions = [
    {
      'id': 'SES-U15S125',
      'title': 'High Elbow Front Foot Drive Session',
      'date': 'Today • 06:00 PM',
      'lane': 'Right-Hand Lane 3 (Hexgen Turf Arena)',
      'speed': '112 km/h Fast Seam',
      'status': 'NEEDS REVIEW',
      'overs': [
        {
          'over': 'OVER 01 (Pace Seam • 112 km/h)',
          'balls': [
            {
              'ball': 'Ball 1',
              'title': 'Over 1 - Ball 1 (Front Defense)',
              'speed': '110 km/h',
              'line': 'Middle stump',
              'length': 'Good length',
              'swing': '1.2° seam',
              'initialStatus': 'REVIEWED',
            },
            {
              'ball': 'Ball 2',
              'title': 'Over 1 - Ball 2 (Leave outside off)',
              'speed': '114 km/h',
              'line': '4th stump',
              'length': 'Good length',
              'swing': '2.0° away',
              'initialStatus': 'NOT REVIEWED',
            },
            {
              'ball': 'Ball 3',
              'title': 'Over 1 - Ball 3 (Cover Drive)',
              'speed': '112 km/h',
              'line': 'Outside off stump',
              'length': 'Full pitched',
              'swing': '2.4° away shape',
              'initialStatus': 'NEEDS REVIEW',
              'aiAlert': 'Elbow angle at impact: 138° (Ideal: 165°-175°). Leading arm dropped early.',
            },
            {
              'ball': 'Ball 4',
              'title': 'Over 1 - Ball 4 (Beaten by seam)',
              'speed': '116 km/h',
              'line': 'Off stump',
              'length': 'Good length',
              'swing': '2.8° cut in',
              'initialStatus': 'NOT REVIEWED',
            },
            {
              'ball': 'Ball 5',
              'title': 'Over 1 - Ball 5 (Square Cut)',
              'speed': '108 km/h',
              'line': 'Wide outside off',
              'length': 'Short of length',
              'swing': '1.1° away',
              'initialStatus': 'NOT REVIEWED',
            },
            {
              'ball': 'Ball 6',
              'title': 'Over 1 - Ball 6 (Straight Drive)',
              'speed': '111 km/h',
              'line': 'Middle & off',
              'length': 'Full',
              'swing': '0.9° straight',
              'initialStatus': 'NOT REVIEWED',
            },
          ],
        },
        {
          'over': 'OVER 02 (Pace In-Swinger • 120 km/h)',
          'balls': [
            {
              'ball': 'Ball 1',
              'title': 'Over 2 - Ball 1 (In-Swing Defense)',
              'speed': '124 km/h',
              'line': 'Middle & leg stump',
              'length': 'Good length',
              'swing': '1.8° in-swinger',
              'initialStatus': 'NEEDS REVIEW',
              'aiAlert': 'Brace knee collapsed 14° on front foot entry. Weight shifted back.',
            },
            {
              'ball': 'Ball 2',
              'title': 'Over 2 - Ball 2 (On Drive)',
              'speed': '119 km/h',
              'line': 'Leg stump',
              'length': 'Full',
              'swing': '1.5° in',
              'initialStatus': 'NOT REVIEWED',
            },
          ],
        },
      ],
    },
    {
      'id': 'SES-U15S121',
      'title': 'Pace Defense & Stance Stability Hold',
      'date': '12 Sep 2025 • 07:00 AM',
      'lane': 'Lane 1 • Hybrid Synthetic Track',
      'speed': '124 km/h In-Swinger',
      'status': 'REVIEWED',
      'overs': [
        {
          'over': 'OVER 01 (In-Swing Practice)',
          'balls': [
            {
              'ball': 'Ball 1',
              'title': 'Over 1 - Ball 1 (Forward Block)',
              'speed': '121 km/h',
              'line': 'Off stump',
              'length': 'Good length',
              'swing': '1.4° in',
              'initialStatus': 'REVIEWED',
            },
          ],
        },
      ],
    },
  ];

  void _openDeliveryReview(BuildContext context, Map<String, dynamic> session, Map<String, dynamic> ball) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CoachFeedbackStudioScreen(
          requestId: 'REQ-${session['id']}-${ball['ball']}',
          athleteId: widget.athlete.id,
          athleteName: widget.athlete.name,
          sessionTitle: session['title'] as String,
          ballTitle: ball['title'] as String,
          metrics: {
            'speed': ball['speed'] as String? ?? '112 km/h',
            'line': ball['line'] as String? ?? 'Outside off',
            'length': ball['length'] as String? ?? 'Full pitched',
            'swing': ball['swing'] as String? ?? '2.4° away',
          },
          aiAlert: ball['aiAlert'] as String? ??
              'AI Pose Telemetry: Optimal release trajectory observed. Check leading elbow height.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Collect all completed coach reviews for this athlete
    final athleteReviews = _demoState.allReviews.where((r) => r['athleteId'] == widget.athlete.id).toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: CyberGlassBackdrop(
        showOrbs: false,
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _buildTopBar(context),
              Expanded(
                child: ListView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
                  children: [
                    // ── Athlete Dossier Card ───────────────────────────────────────
                    _buildAthleteDossierCard(),
                    const SizedBox(height: 16),

                    // ── KPI Telemetry Strip ─────────────────────────────────────────
                    _buildKpiTelemetryStrip(),
                    const SizedBox(height: 20),

                    // ── Sessions & Deliveries Breakdown ────────────────────────────
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'RECORDED SESSIONS & CLIPS',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.navyBlue,
                            letterSpacing: 0.4,
                            fontFamily: 'Roboto',
                          ),
                        ),
                        HexgenBadge(
                          label: 'TAP CLIP TO GRADE',
                          variant: HexgenBadgeVariant.volt,
                          fontSize: 8.5,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    ..._baseSessions.map((session) => _buildSessionBlock(context, session)),

                    // ── Completed Reviews Section ──────────────────────────────────
                    if (athleteReviews.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.verified_rounded, size: 16, color: Color(0xFF10B981)),
                              const SizedBox(width: 6),
                              Text(
                                'COACH REVIEWS COMPLETED (${athleteReviews.length})',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.navyBlue,
                                  letterSpacing: 0.4,
                                  fontFamily: 'Roboto',
                                ),
                              ),
                            ],
                          ),
                          const HexgenBadge(
                            label: 'PUBLISHED',
                            variant: HexgenBadgeVariant.primary,
                            fontSize: 8.5,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ...athleteReviews.map((rev) => _buildPublishedReviewCard(rev)),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 16, 8),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppTheme.navyBlue, size: 20),
            onPressed: () => Navigator.pop(context),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.athlete.name.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.navyBlue,
                    letterSpacing: 0.4,
                    fontFamily: 'Roboto',
                  ),
                ),
                Text(
                  '${widget.athlete.id} • ${widget.athlete.academy}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.slateBlue,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppTheme.iceBlue,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.lightBlue),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.place_rounded, size: 12, color: AppTheme.electricBlue),
                const SizedBox(width: 4),
                Text(
                  widget.athlete.location,
                  style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppTheme.electricBlue),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAthleteDossierCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.cardBorderColor),
        boxShadow: [
          BoxShadow(
            color: AppTheme.navyBlue.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(2.5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppTheme.electricBlue, width: 2),
            ),
            child: CircleAvatar(
              radius: 28,
              backgroundImage: NetworkImage(widget.athlete.avatar),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        widget.athlete.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.navyBlue,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    HexgenBadge(label: widget.athlete.level, variant: HexgenBadgeVariant.volt, fontSize: 8),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  '${widget.athlete.role} • ${widget.athlete.handle}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: AppTheme.slateBlue),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.verified_rounded, size: 13, color: AppTheme.electricBlue),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        widget.athlete.academy,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.navyBlue),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKpiTelemetryStrip() {
    final cleanSessions = widget.athlete.sessions.replaceAll(' Sessions', '').trim();
    final cleanSpeed = widget.athlete.avgSpeed.replaceAll(' km/h', '').trim();

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.cardBorderColor),
        boxShadow: [
          BoxShadow(
            color: AppTheme.navyBlue.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(child: _buildKpiMetric(cleanSessions, 'Sessions', AppTheme.electricBlue)),
          Container(height: 24, width: 1, color: AppTheme.cardBorderColor),
          Expanded(child: _buildKpiMetric('$cleanSpeed km/h', 'Avg Speed', const Color(0xFF10B981))),
          Container(height: 24, width: 1, color: AppTheme.cardBorderColor),
          Expanded(child: _buildKpiMetric('94%', 'Sweet Spot', const Color(0xFF8B5CF6))),
          Container(height: 24, width: 1, color: AppTheme.cardBorderColor),
          Expanded(child: _buildKpiMetric('4.9★', 'Rating', const Color(0xFFF59E0B))),
        ],
      ),
    );
  }

  Widget _buildKpiMetric(String value, String label, Color accentColor) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            maxLines: 1,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              color: accentColor,
              fontFamily: 'Roboto',
            ),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: AppTheme.slateBlue,
          ),
        ),
      ],
    );
  }

  Widget _buildSessionBlock(BuildContext context, Map<String, dynamic> session) {
    final overs = session['overs'] as List<dynamic>? ?? [];

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      child: HexgenCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        session['title'] as String,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.navyBlue,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${session['date']} • ${session['lane']}',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: AppTheme.slateBlue),
                      ),
                    ],
                  ),
                ),
                HexgenBadge(
                  label: session['status'] as String,
                  variant: session['status'] == 'NEEDS REVIEW'
                      ? HexgenBadgeVariant.volt
                      : HexgenBadgeVariant.primary,
                  fontSize: 8.5,
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Divider(height: 1, color: AppTheme.cardBorderColor),
            const SizedBox(height: 14),

            // Overs & Deliveries
            ...overs.map((overData) {
              final over = overData as Map<String, dynamic>;
              final balls = over['balls'] as List<dynamic>? ?? [];

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppTheme.iceBlue,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      over['over'] as String,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.electricBlue,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Deliveries list
                  ...balls.map((ballData) {
                    final ball = ballData as Map<String, dynamic>;
                    final ballTitle = ball['title'] as String;

                    // Dynamically check if reviewed in DemoState
                    final bool alreadyReviewed = _isBallReviewed(ballTitle) || ball['initialStatus'] == 'REVIEWED';
                    final bool needsReview = !alreadyReviewed && ball['initialStatus'] == 'NEEDS REVIEW';

                    return InkWell(
                      onTap: () => _openDeliveryReview(context, session, ball),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: needsReview
                              ? const Color(0xFFF0FDF4)
                              : (alreadyReviewed ? const Color(0xFFF1F5F9) : Colors.white),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: needsReview
                                ? const Color(0xFF86EFAC)
                                : (alreadyReviewed ? const Color(0xFFCBD5E1) : AppTheme.cardBorderColor),
                            width: needsReview ? 1.2 : 1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: AppTheme.navyBlue.withValues(alpha: 0.02),
                              blurRadius: 4,
                              offset: const Offset(0, 1),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: alreadyReviewed
                                    ? const Color(0xFF64748B)
                                    : (needsReview ? const Color(0xFF10B981) : AppTheme.electricBlue),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Center(
                                child: Text(
                                  (ball['ball'] as String).replaceFirst('Ball ', 'B'),
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          ballTitle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            color: alreadyReviewed ? AppTheme.slateBlue : AppTheme.navyBlue,
                                          ),
                                        ),
                                      ),
                                      if (needsReview)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF10B981).withValues(alpha: 0.15),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: const Text(
                                            'GRADE NOW',
                                            style: TextStyle(
                                              fontSize: 8.5,
                                              fontWeight: FontWeight.w800,
                                              color: Color(0xFF065F46),
                                            ),
                                          ),
                                        )
                                      else if (alreadyReviewed)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF0057FF).withValues(alpha: 0.1),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: const Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(Icons.check_circle_rounded, size: 10, color: AppTheme.electricBlue),
                                              SizedBox(width: 3),
                                              Text(
                                                'REVIEWED',
                                                style: TextStyle(
                                                  fontSize: 8.5,
                                                  fontWeight: FontWeight.w800,
                                                  color: AppTheme.electricBlue,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${ball['speed']} • ${ball['line']} • ${ball['length']}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w500,
                                      color: AppTheme.slateBlue,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              alreadyReviewed ? Icons.rate_review_rounded : Icons.play_circle_fill_rounded,
                              color: alreadyReviewed ? const Color(0xFF64748B) : AppTheme.electricBlue,
                              size: 24,
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 10),
                ],
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildPublishedReviewCard(Map<String, dynamic> review) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: HexgenCard(
        hasGlow: true,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.verified_rounded, size: 16, color: Color(0xFF10B981)),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          review['session'] as String? ?? 'Delivery Review',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppTheme.navyBlue),
                        ),
                        Text(
                          '${review['date']} • By ${review['coachName']}',
                          style: const TextStyle(fontSize: 10.5, color: AppTheme.slateBlue, fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.star_rounded, size: 12, color: Color(0xFFD97706)),
                      const SizedBox(width: 3),
                      Text(
                        '${review['rating']}',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFFD97706)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (review['focus'] != null && (review['focus'] as String).isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.iceBlue,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFD6E8FD)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.lightbulb_outline_rounded, size: 14, color: AppTheme.electricBlue),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        review['focus'] as String,
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.navyBlue),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
            if (review['drill'] != null && (review['drill'] as String).isNotEmpty)
              Row(
                children: [
                  const Icon(Icons.fitness_center_rounded, size: 13, color: AppTheme.slateBlue),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      'Drill Assigned: ${review['drill']}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: AppTheme.slateBlue),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
