import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/hexgen_badge.dart';
import '../../core/widgets/hexgen_button.dart';
import '../../services/demo_state.dart';

class CreateSquadSheet extends StatefulWidget {
  final SquadGroupModel? existingSquad;

  const CreateSquadSheet({super.key, this.existingSquad});

  @override
  State<CreateSquadSheet> createState() => _CreateSquadSheetState();
}

class _CreateSquadSheetState extends State<CreateSquadSheet> {
  final DemoState _demoState = DemoState();

  late final TextEditingController _nameCtrl;

  late String _selectedLevel;
  late String _selectedCategory;
  late String _selectedAcademy;

  late final Set<String> _selectedAthleteIds;

  static const List<String> _levels = [
    'Master Athlete',
    'Pro Athlete',
    'Emerging Athlete',
    'All Levels',
  ];

  static const List<String> _categories = [
    'Batting Biomechanics',
    'Pace Attack & Seam',
    'Spin Bowling & Flight',
    'Fielding & Agility',
    'Kinetic Chain & Power',
  ];

  bool get _isEditing => widget.existingSquad != null;

  @override
  void initState() {
    super.initState();
    final squad = widget.existingSquad;
    if (squad != null) {
      _nameCtrl = TextEditingController(text: squad.name);
      _selectedLevel = squad.level;
      _selectedCategory = squad.category;
      _selectedAcademy = squad.academy;
      _selectedAthleteIds = Set<String>.from(squad.athleteIds);
    } else {
      _nameCtrl = TextEditingController(text: 'U-19 Power Stroke Makers');
      _selectedLevel = 'Master Athlete';
      _selectedCategory = 'Batting Biomechanics';
      final academies = _demoState.academies;
      _selectedAcademy = academies.isNotEmpty ? academies.first : 'HexGen Cricket Academy';
      _selectedAthleteIds = {'HX-9821', 'HX-4011'};
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameCtrl.text.trim();

    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a squad name')),
      );
      return;
    }

    if (_selectedAthleteIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select at least one athlete for the squad')),
      );
      return;
    }

    if (_isEditing) {
      _demoState.updateSquadGroup(
        squadId: widget.existingSquad!.id,
        name: name,
        level: _selectedLevel,
        category: _selectedCategory,
        academy: _selectedAcademy,
        athleteIds: _selectedAthleteIds.toList(),
      );
    } else {
      _demoState.createSquadGroup(
        name: name,
        level: _selectedLevel,
        category: _selectedCategory,
        academy: _selectedAcademy,
        athleteIds: _selectedAthleteIds.toList(),
        focusDrill: 'Form Alignment Shadow Sets',
      );
    }

    Navigator.pop(context);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _isEditing
              ? '⚡ Squad "$name" updated!'
              : '⚡ Squad "$name" created with ${_selectedAthleteIds.length} athletes!',
        ),
        backgroundColor: AppTheme.navyBlue,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final allAthletes = _demoState.athletes;
    final filteredByAcademy = allAthletes.where((a) => a.academy == _selectedAcademy).toList();
    final athletesToShow = filteredByAcademy.isNotEmpty ? filteredByAcademy : allAthletes;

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
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Drag Handle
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
              Row(
                children: [
                  Icon(
                    _isEditing ? Icons.edit_note_rounded : Icons.group_add_rounded,
                    color: AppTheme.electricBlue,
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _isEditing ? 'EDIT SQUAD COHORT' : 'CREATE TRAINING SQUAD',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.navyBlue,
                      letterSpacing: 0.4,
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
          Text(
            _isEditing
                ? 'Update squad cohort name, category, and assigned athletes.'
                : 'Group players playing at the same level into a cohort to organize and manage.',
            style: const TextStyle(fontSize: 11.5, color: AppTheme.slateBlue, height: 1.3),
          ),
          const SizedBox(height: 14),

          Expanded(
            child: ListView(
              physics: const BouncingScrollPhysics(),
              children: [
                // 1. Squad Name
                _fieldLabel('SQUAD / BATCH NAME'),
                const SizedBox(height: 6),
                TextField(
                  controller: _nameCtrl,
                  decoration: _inputDecoration('e.g. U-19 Elite Stroke Makers'),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.navyBlue),
                ),
                const SizedBox(height: 14),

                // 2. Academy
                _fieldLabel('TRAINING ACADEMY'),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.cardBorderColor),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _selectedAcademy,
                      isExpanded: true,
                      icon: const Icon(Icons.arrow_drop_down_rounded, color: AppTheme.electricBlue),
                      items: _demoState.academies.map((ac) {
                        return DropdownMenuItem(
                          value: ac,
                          child: Text(
                            ac,
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.navyBlue),
                          ),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedAcademy = val);
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // 3. Level Pill Filter
                _fieldLabel('ATHLETE LEVEL COHORT'),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _levels.map((lvl) {
                    final isSel = _selectedLevel == lvl;
                    return ChoiceChip(
                      label: Text(
                        lvl,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
                          color: isSel ? Colors.white : AppTheme.navyBlue,
                        ),
                      ),
                      selected: isSel,
                      selectedColor: AppTheme.electricBlue,
                      backgroundColor: const Color(0xFFF1F5F9),
                      onSelected: (_) => setState(() => _selectedLevel = lvl),
                      side: BorderSide(
                        color: isSel ? AppTheme.electricBlue : AppTheme.cardBorderColor,
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),

                // 4. Category
                _fieldLabel('TRAINING SPECIALIZATION'),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _categories.map((cat) {
                    final isSel = _selectedCategory == cat;
                    return ChoiceChip(
                      label: Text(
                        cat,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
                          color: isSel ? Colors.white : AppTheme.navyBlue,
                        ),
                      ),
                      selected: isSel,
                      selectedColor: AppTheme.navyBlue,
                      backgroundColor: const Color(0xFFF1F5F9),
                      onSelected: (_) => setState(() => _selectedCategory = cat),
                      side: BorderSide(
                        color: isSel ? AppTheme.navyBlue : AppTheme.cardBorderColor,
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),

                // 5. Select Athletes
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _fieldLabel('SELECT ENROLLED ATHLETES (${_selectedAthleteIds.length} SELECTED)'),
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          if (_selectedAthleteIds.length == athletesToShow.length) {
                            _selectedAthleteIds.clear();
                          } else {
                            _selectedAthleteIds.addAll(athletesToShow.map((a) => a.id));
                          }
                        });
                      },
                      child: Text(
                        _selectedAthleteIds.length == athletesToShow.length ? 'Clear All' : 'Select All',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppTheme.electricBlue),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ...athletesToShow.map((athlete) {
                  final isChecked = _selectedAthleteIds.contains(athlete.id);
                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    decoration: BoxDecoration(
                      color: isChecked ? AppTheme.iceBlue : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isChecked ? AppTheme.electricBlue : AppTheme.cardBorderColor,
                      ),
                    ),
                    child: CheckboxListTile(
                      value: isChecked,
                      onChanged: (val) {
                        setState(() {
                          if (val == true) {
                            _selectedAthleteIds.add(athlete.id);
                          } else {
                            _selectedAthleteIds.remove(athlete.id);
                          }
                        });
                      },
                      activeColor: AppTheme.electricBlue,
                      secondary: CircleAvatar(
                        radius: 16,
                        backgroundImage: NetworkImage(athlete.avatar),
                      ),
                      title: Row(
                        children: [
                          Text(
                            athlete.name,
                            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppTheme.navyBlue),
                          ),
                          const SizedBox(width: 6),
                          HexgenBadge(label: athlete.level, variant: HexgenBadgeVariant.volt, fontSize: 8),
                        ],
                      ),
                      subtitle: Text(
                        '${athlete.role} • ${athlete.id}',
                        style: const TextStyle(fontSize: 10.5, color: AppTheme.slateBlue, fontWeight: FontWeight.w500),
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 16),
              ],
            ),
          ),

          // Submit Button
          HexgenButton(
            text: _isEditing ? 'SAVE SQUAD CHANGES ⚡' : 'CREATE SQUAD BATCH ⚡',
            height: 44,
            fontSize: 11.5,
            onPressed: _submit,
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
        fontWeight: FontWeight.w700,
        color: AppTheme.navyBlue,
        letterSpacing: 0.5,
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
