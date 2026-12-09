import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/hexgen_badge.dart';
import '../../core/widgets/hexgen_button.dart';
import '../../services/demo_state.dart';

class DispatchDrillSheet extends StatefulWidget {
  final DrillModel? drill;
  final String? targetSquadId;
  final String? targetAthleteId;
  final int initialDispatchType; // 0 = Squad, 1 = Athlete

  const DispatchDrillSheet({
    super.key,
    this.drill,
    this.targetSquadId,
    this.targetAthleteId,
    this.initialDispatchType = 0,
  });

  @override
  State<DispatchDrillSheet> createState() => _DispatchDrillSheetState();
}

class _DispatchDrillSheetState extends State<DispatchDrillSheet> {
  final DemoState _demoState = DemoState();

  late int _dispatchMode; // 0 = Squad Group, 1 = Individual Athlete

  late TextEditingController _titleCtrl;
  late TextEditingController _repsCtrl;
  late TextEditingController _youtubeCtrl;
  late TextEditingController _notesCtrl;

  String? _selectedSquadId;
  String? _selectedAthleteId;

  @override
  void initState() {
    super.initState();
    _dispatchMode = widget.initialDispatchType;
    final d = widget.drill;
    _titleCtrl = TextEditingController(text: d?.title ?? 'High-Elbow Lead Arm Extension Drive');
    _repsCtrl = TextEditingController(text: d?.reps ?? '4 Sets • 12 Reps');
    _youtubeCtrl = TextEditingController(text: d?.youtubeUrl ?? 'https://youtu.be/cricket_high_elbow_drive_drill');
    _notesCtrl = TextEditingController(text: d?.description ?? 'Focus on keeping leading elbow pointed high towards mid-off.');

    final squads = _demoState.squadGroups;
    if (widget.targetSquadId != null && squads.any((s) => s.id == widget.targetSquadId)) {
      _selectedSquadId = widget.targetSquadId;
    } else if (squads.isNotEmpty) {
      _selectedSquadId = squads.first.id;
    }

    final athletes = _demoState.athletes;
    if (widget.targetAthleteId != null && athletes.any((a) => a.id == widget.targetAthleteId)) {
      _selectedAthleteId = widget.targetAthleteId;
    } else if (athletes.isNotEmpty) {
      _selectedAthleteId = athletes.first.id;
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _repsCtrl.dispose();
    _youtubeCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _dispatch() {
    final title = _titleCtrl.text.trim();
    final reps = _repsCtrl.text.trim();
    final yt = _youtubeCtrl.text.trim();

    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a drill title')),
      );
      return;
    }

    if (_dispatchMode == 0) {
      // Squad dispatch
      if (_selectedSquadId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select a squad group')),
        );
        return;
      }
      final squad = _demoState.squadGroups.firstWhere((g) => g.id == _selectedSquadId);
      _demoState.dispatchDrillToSquad(
        squadId: squad.id,
        drillTitle: title,
        reps: reps.isEmpty ? '3 Sets • 12 Reps' : reps,
      );

      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('🎯 Drill "$title" dispatched to entire squad "${squad.name}" (${squad.athleteIds.length} athletes)!'),
          backgroundColor: AppTheme.navyBlue,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      // Individual athlete dispatch
      if (_selectedAthleteId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select an athlete')),
        );
        return;
      }
      final athlete = _demoState.athletes.firstWhere((a) => a.id == _selectedAthleteId);
      _demoState.assignDrillToAthlete(
        title: title,
        reps: reps.isEmpty ? '3 Sets • 12 Reps' : reps,
        coach: _demoState.activeCoachName,
        athleteName: athlete.name,
        youtubeUrl: yt,
      );

      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('🎯 Drill "$title" sent to ${athlete.name} (${athlete.id})!'),
          backgroundColor: AppTheme.navyBlue,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final squads = _demoState.squadGroups;
    final athletes = _demoState.athletes;

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      padding: EdgeInsets.only(
        top: 14,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.90,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: const Color(0xFFCBD5E1),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.send_rounded, color: AppTheme.electricBlue, size: 20),
                  SizedBox(width: 8),
                  Text(
                    'DISPATCH TECHNICAL DRILL',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.navyBlue,
                      letterSpacing: 0.6,
                      fontFamily: 'Roboto',
                    ),
                  ),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded, color: AppTheme.slateBlue, size: 20),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Dispatch Target Mode Toggle (Squad vs Individual)
          Container(
            height: 42,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(21),
            ),
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _dispatchMode = 0),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      decoration: BoxDecoration(
                        gradient: _dispatchMode == 0 ? AppTheme.primaryCtaGradient : null,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Center(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.groups_rounded,
                              size: 15,
                              color: _dispatchMode == 0 ? Colors.white : AppTheme.navyBlue,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'ENTIRE SQUAD (${squads.length})',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                color: _dispatchMode == 0 ? Colors.white : AppTheme.navyBlue,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _dispatchMode = 1),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      decoration: BoxDecoration(
                        gradient: _dispatchMode == 1 ? AppTheme.primaryCtaGradient : null,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Center(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.person_rounded,
                              size: 15,
                              color: _dispatchMode == 1 ? Colors.white : AppTheme.navyBlue,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'INDIVIDUAL ATHLETE',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                color: _dispatchMode == 1 ? Colors.white : AppTheme.navyBlue,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          Expanded(
            child: ListView(
              physics: const BouncingScrollPhysics(),
              children: [
                // 1. Target Selector
                if (_dispatchMode == 0) ...[
                  _fieldLabel('SELECT TARGET SQUAD GROUP'),
                  const SizedBox(height: 6),
                  ...squads.map((sq) {
                    final isSel = _selectedSquadId == sq.id;
                    return GestureDetector(
                      onTap: () => setState(() => _selectedSquadId = sq.id),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isSel ? AppTheme.iceBlue : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSel ? AppTheme.electricBlue : AppTheme.cardBorderColor,
                            width: isSel ? 1.4 : 1.0,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: sq.color.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(Icons.groups_rounded, color: sq.color, size: 20),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          sq.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: AppTheme.navyBlue),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      HexgenBadge(label: sq.level, variant: HexgenBadgeVariant.volt, fontSize: 8),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${sq.athleteIds.length} Athletes • ${sq.category}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 10.5, color: AppTheme.slateBlue),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              isSel ? Icons.radio_button_checked : Icons.radio_button_off,
                              color: isSel ? AppTheme.electricBlue : AppTheme.slateBlue,
                              size: 18,
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ] else ...[
                  _fieldLabel('SELECT RECIPIENT ATHLETE'),
                  const SizedBox(height: 6),
                  ...athletes.map((ath) {
                    final isSel = _selectedAthleteId == ath.id;
                    return GestureDetector(
                      onTap: () => setState(() => _selectedAthleteId = ath.id),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isSel ? AppTheme.iceBlue : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSel ? AppTheme.electricBlue : AppTheme.cardBorderColor,
                            width: isSel ? 1.4 : 1.0,
                          ),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 18,
                              backgroundImage: NetworkImage(ath.avatar),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          ath.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: AppTheme.navyBlue),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      HexgenBadge(label: ath.level, variant: HexgenBadgeVariant.volt, fontSize: 8),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${ath.role} • ${ath.academy}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 10.5, color: AppTheme.slateBlue),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              isSel ? Icons.radio_button_checked : Icons.radio_button_off,
                              color: isSel ? AppTheme.electricBlue : AppTheme.slateBlue,
                              size: 18,
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],

                const SizedBox(height: 14),

                // 2. Drill Title
                _fieldLabel('DRILL TITLE'),
                const SizedBox(height: 6),
                TextField(
                  controller: _titleCtrl,
                  decoration: _inputDecoration('e.g. 6 Slow Shadow Drives with High Elbow Focus'),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppTheme.navyBlue),
                ),
                const SizedBox(height: 12),

                // 3. Reps & Sets
                _fieldLabel('SETS & REPETITIONS'),
                const SizedBox(height: 6),
                TextField(
                  controller: _repsCtrl,
                  decoration: _inputDecoration('e.g. 4 Sets • 12 Reps'),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppTheme.navyBlue),
                ),
                const SizedBox(height: 12),

                // 4. YouTube Reference Video URL
                _fieldLabel('YOUTUBE REFERENCE VIDEO URL'),
                const SizedBox(height: 6),
                TextField(
                  controller: _youtubeCtrl,
                  decoration: _inputDecoration('https://youtu.be/...').copyWith(
                    prefixIcon: const Icon(Icons.play_circle_fill_rounded, color: Color(0xFFEF4444), size: 18),
                  ),
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.navyBlue),
                ),
                const SizedBox(height: 12),

                // 5. Coaching Observations & Notes
                _fieldLabel('COACHING INSTRUCTIONS & FOCUS NOTE'),
                const SizedBox(height: 6),
                TextField(
                  controller: _notesCtrl,
                  maxLines: 2,
                  decoration: _inputDecoration('Enter specific technical cues...'),
                  style: const TextStyle(fontSize: 12, color: AppTheme.navyBlue),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),

          // Submit Action
          HexgenButton(
            text: _dispatchMode == 0 ? 'DISPATCH DRILL TO ENTIRE SQUAD ⚡' : 'SEND DRILL TO ATHLETE ⚡',
            height: 44,
            fontSize: 11.5,
            onPressed: _dispatch,
          ),
        ],
      ),
    );
  }

  Widget _fieldLabel(String label) {
    return Text(
      label,
      style: const TextStyle(
        fontSize: 10,
        fontWeight: FontWeight.w900,
        color: AppTheme.navyBlue,
        letterSpacing: 0.6,
      ),
    );
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: AppTheme.slateBlue, fontSize: 12),
      filled: true,
      fillColor: const Color(0xFFF8FAFC),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppTheme.cardBorderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppTheme.cardBorderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppTheme.electricBlue, width: 1.4),
      ),
    );
  }
}
