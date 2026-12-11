import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/hexgen_button.dart';
import '../../models/coach_profile_data.dart';

Future<CoachProfileData?> showEditAboutCoachSheet(
  BuildContext context,
  CoachProfileData current,
) {
  return showModalBottomSheet<CoachProfileData>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _AboutCoachSheetContent(current: current),
  );
}

class _AboutCoachSheetContent extends StatefulWidget {
  final CoachProfileData current;
  const _AboutCoachSheetContent({required this.current});

  @override
  State<_AboutCoachSheetContent> createState() =>
      _AboutCoachSheetContentState();
}

class _AboutCoachSheetContentState extends State<_AboutCoachSheetContent> {
  late final TextEditingController _displayNameCtrl;
  late final TextEditingController _primarySpecCtrl;
  late final TextEditingController _taglineCtrl;
  late final TextEditingController _expCtrl;
  late final TextEditingController _bioCtrl;
  late final TextEditingController _academyCtrl;
  late final TextEditingController _certsCtrl;
  late final TextEditingController _specsCtrl;

  static const _specPresets = [
    '⚡ Fast Bowling & Pace Analysis',
    '🌀 Wrist Spin & Flight Mechanics',
    '🏏 Batting Biomechanics & Stance',
    '🧤 Wicketkeeping & Agility',
    '🎯 Off-Spin & Seam Positioning',
    '💪 All-Rounder Athletic Performance',
  ];

  static const _philosophyPresets = [
    'Precision movement & balance before pace.',
    'Blending biomechanics precision with match awareness.',
    'Deception through seam rotation & flight.',
    'Keep the head still and let the hands flow.',
    'Data-driven video breakdown for quick gains.',
  ];

  static const _bioTemplates = [
    'Former state bowler with 5+ years experience in bowling mechanics and pose analysis.',
    'Level-2 certified coach specializing in batting stance alignment, bat path & video telemetry.',
    'Spin bowling specialist focusing on wrist release, flight deception, and crease angles.',
  ];

  static const _certPresets = [
    'BCCI Level-1',
    'BCCI Level-2',
    'ICC Certified',
    'AI Pose Certified',
    'Biomechanics Analyst',
  ];

  static const _extraSpecPresets = [
    'Footwork',
    'High Elbow Drive',
    'Wrist Release',
    'Seam Position',
    'Front-Foot Brace',
    'Crease Angles',
  ];

  @override
  void initState() {
    super.initState();
    _displayNameCtrl =
        TextEditingController(text: widget.current.effectiveName);
    _primarySpecCtrl =
        TextEditingController(text: widget.current.cloudSpecialization);
    _taglineCtrl = TextEditingController(text: widget.current.tagline);
    _expCtrl = TextEditingController(
      text: widget.current.experienceYears != null
          ? '${widget.current.experienceYears}'
          : '',
    );
    _bioCtrl = TextEditingController(text: widget.current.aboutBio);
    _academyCtrl = TextEditingController(text: widget.current.academyName);
    _certsCtrl =
        TextEditingController(text: widget.current.certifications.join(', '));
    _specsCtrl =
        TextEditingController(text: widget.current.specializations.join(', '));
  }

  @override
  void dispose() {
    _displayNameCtrl.dispose();
    _primarySpecCtrl.dispose();
    _taglineCtrl.dispose();
    _expCtrl.dispose();
    _bioCtrl.dispose();
    _academyCtrl.dispose();
    _certsCtrl.dispose();
    _specsCtrl.dispose();
    super.dispose();
  }

  void _toggleMultiSelectChip(TextEditingController controller, String item) {
    final currentList = controller.text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (currentList.contains(item)) {
      currentList.remove(item);
    } else {
      currentList.add(item);
    }
    setState(() {
      controller.text = currentList.join(', ');
    });
  }

  void _selectSingleChip(TextEditingController controller, String value) {
    setState(() {
      controller.text = value;
    });
  }

  Widget _buildChipSection({
    required IconData icon,
    required String title,
    required List<String> options,
    required TextEditingController controller,
    required String hintText,
    bool isMultiSelect = true,
    int maxLines = 1,
  }) {
    final currentText = controller.text.trim();
    final selectedSet = isMultiSelect
        ? currentText
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toSet()
        : <String>{};

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: AppTheme.electricBlue),
              const SizedBox(width: 7),
              Text(
                title.toUpperCase(),
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                  color: AppTheme.navyBlue,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: options.map((option) {
              final isSelected = isMultiSelect
                  ? selectedSet.contains(option)
                  : currentText == option;
              return InkWell(
                onTap: () {
                  if (isMultiSelect) {
                    _toggleMultiSelectChip(controller, option);
                  } else {
                    _selectSingleChip(controller, option);
                  }
                },
                borderRadius: BorderRadius.circular(20),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppTheme.electricBlue
                        : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isSelected
                          ? AppTheme.electricBlue
                          : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isSelected) ...[
                        const Icon(
                          Icons.check_rounded,
                          size: 13,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 4),
                      ],
                      Flexible(
                        child: Text(
                          option,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight:
                                isSelected ? FontWeight.w700 : FontWeight.w500,
                            color:
                                isSelected ? Colors.white : AppTheme.navyBlue,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 7),
          TextFormField(
            controller: controller,
            maxLines: maxLines,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTheme.navyBlue,
            ),
            decoration: InputDecoration(
              hintText: hintText,
              isDense: true,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _EditorSheetWrapper(
      title: 'EDIT COACH PROFILE & BIO',
      subtitle:
          'Tap preset chips below for instant pre-fill or type custom details.',
      children: [
        _field('Display Name', _displayNameCtrl, hint: 'e.g., Coach Kavin'),
        _buildChipSection(
          icon: Icons.bolt_rounded,
          title: 'Primary Specialization',
          options: _specPresets,
          controller: _primarySpecCtrl,
          isMultiSelect: false,
          hintText: 'e.g., Fast Bowling & Pace Analysis',
        ),
        _buildChipSection(
          icon: Icons.format_quote_rounded,
          title: 'Coaching Philosophy / Headline',
          options: _philosophyPresets,
          controller: _taglineCtrl,
          isMultiSelect: false,
          maxLines: 2,
          hintText:
              'e.g., Blending biomechanical precision with match awareness',
        ),
        _field('Experience (Years)', _expCtrl,
            keyboardType: TextInputType.number, hint: 'e.g., 5'),
        _buildChipSection(
          icon: Icons.notes_rounded,
          title: 'About Coach (Bio Templates)',
          options: _bioTemplates,
          controller: _bioCtrl,
          isMultiSelect: false,
          maxLines: 3,
          hintText: 'Describe your coaching experience and philosophy...',
        ),
        _field('Academy / Arena', _academyCtrl,
            hint: 'e.g., HexGen Cricket Arena'),
        _buildChipSection(
          icon: Icons.verified_outlined,
          title: 'Certifications',
          options: _certPresets,
          controller: _certsCtrl,
          isMultiSelect: true,
          hintText: 'e.g., BCCI Level-2, AI Pose Certified',
        ),
        _buildChipSection(
          icon: Icons.category_outlined,
          title: 'Additional Specializations',
          options: _extraSpecPresets,
          controller: _specsCtrl,
          isMultiSelect: true,
          hintText: 'e.g., Footwork, High Elbow Drive, Seam Position',
        ),
        const SizedBox(height: 8),
        HexgenButton(
          text: 'SAVE PROFILE DETAILS',
          icon: Icons.check_circle_rounded,
          onPressed: () {
            final parsedExp = int.tryParse(_expCtrl.text.trim());
            final clampedExp = parsedExp != null
                ? parsedExp.clamp(0, 100)
                : widget.current.experienceYears;
            final updated = widget.current.copyWith(
              displayName: _displayNameCtrl.text.trim(),
              cloudSpecialization: _primarySpecCtrl.text.trim(),
              academyName: _academyCtrl.text.trim(),
              tagline: _taglineCtrl.text.trim(),
              experienceYears: clampedExp,
              certifications: _splitCommaList(_certsCtrl.text),
              aboutBio: _bioCtrl.text.trim(),
              specializations: _splitCommaList(_specsCtrl.text),
            );
            Navigator.pop(context, updated);
          },
        ),
      ],
    );
  }
}

Future<CoachProfileData?> showEditSessionInfoSheet(
  BuildContext context,
  CoachProfileData current,
) {
  return showModalBottomSheet<CoachProfileData>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _SessionInfoSheetContent(current: current),
  );
}

class _SessionInfoSheetContent extends StatefulWidget {
  final CoachProfileData current;
  const _SessionInfoSheetContent({required this.current});

  @override
  State<_SessionInfoSheetContent> createState() =>
      _SessionInfoSheetContentState();
}

class _SessionInfoSheetContentState extends State<_SessionInfoSheetContent> {
  late final TextEditingController _availabilityCtrl;
  late final TextEditingController _targetCtrl;
  late final TextEditingController _formatsCtrl;
  late final TextEditingController _locationsCtrl;

  bool _showCustomAvailability = false;
  bool _showCustomTarget = false;
  bool _showCustomFormats = false;
  bool _showCustomLocations = false;

  static const _availabilityPresets = [
    'Mon - Sat • 6:00 AM - 8:00 PM',
    'Mon - Fri • 9:00 AM - 6:00 PM',
    'Weekends Only • 7:00 AM - 7:00 PM',
    'All Days • Flexible Hours',
  ];

  static const _targetPresets = [
    'U-13 Beginners',
    'U-15 Juniors',
    'U-19 Candidates',
    'Senior Club Batters',
    'League Bowlers',
    'Professional Athletes',
  ];

  static const _formatPresets = [
    '🎥 Video Reviews',
    '🏏 1-on-1 Net Sessions',
    '⚡ Biomechanics Analysis',
    '🎯 Remote Video Feedback',
    '🏢 Arena On-Site Coaching',
    '📊 Telemetry & Pose Audit',
  ];

  static const _locationPresets = [
    'Chennai Turf Arena & Online',
    'Anna Nagar Net Complex & Remote',
    'HexGen Performance Arena',
    'Online Remote Reviews Only',
  ];

  @override
  void initState() {
    super.initState();
    _availabilityCtrl =
        TextEditingController(text: widget.current.availability);
    _targetCtrl =
        TextEditingController(text: widget.current.targetAthletes);
    _formatsCtrl =
        TextEditingController(text: widget.current.sessionFormats);
    _locationsCtrl =
        TextEditingController(text: widget.current.coachingLocations);
  }

  @override
  void dispose() {
    _availabilityCtrl.dispose();
    _targetCtrl.dispose();
    _formatsCtrl.dispose();
    _locationsCtrl.dispose();
    super.dispose();
  }

  void _toggleMultiSelectChip(TextEditingController controller, String item) {
    final currentList = controller.text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (currentList.contains(item)) {
      currentList.remove(item);
    } else {
      currentList.add(item);
    }
    setState(() {
      controller.text = currentList.join(', ');
    });
  }

  void _selectSingleChip(TextEditingController controller, String value) {
    setState(() {
      controller.text = value;
    });
  }

  bool _matchesPresets(String current, List<String> options) {
    if (current.isEmpty) return true;
    final items =
        current.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty);
    return items.every((item) => options.contains(item));
  }

  Widget _buildSimpleSection({
    required IconData icon,
    required String title,
    required List<String> options,
    required TextEditingController controller,
    required String hintText,
    bool isMultiSelect = true,
  }) {
    final currentText = controller.text.trim();
    final selectedSet = isMultiSelect
        ? currentText
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toSet()
        : <String>{};

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: AppTheme.electricBlue),
              const SizedBox(width: 7),
              Text(
                title.toUpperCase(),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                  color: AppTheme.navyBlue,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: options.map((option) {
              final isSelected = isMultiSelect
                  ? selectedSet.contains(option)
                  : currentText == option;
              return InkWell(
                onTap: () {
                  if (isMultiSelect) {
                    _toggleMultiSelectChip(controller, option);
                  } else {
                    _selectSingleChip(controller, option);
                  }
                },
                borderRadius: BorderRadius.circular(20),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppTheme.electricBlue
                        : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isSelected
                          ? AppTheme.electricBlue
                          : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isSelected) ...[
                        const Icon(
                          Icons.check_rounded,
                          size: 13,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 4),
                      ],
                      Text(
                        option,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: isSelected ? Colors.white : AppTheme.navyBlue,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: controller,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTheme.navyBlue,
            ),
            decoration: InputDecoration(
              hintText: hintText,
              isDense: true,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _EditorSheetWrapper(
      title: 'ABOUT THE SESSIONS',
      subtitle:
          'Tap preset chips for instant filling or type custom details below.',
      children: [
        _buildSimpleSection(
          icon: Icons.calendar_month_rounded,
          title: 'Availability',
          options: _availabilityPresets,
          controller: _availabilityCtrl,
          isMultiSelect: false,
          hintText: 'e.g., Mon - Sat • 6:00 AM - 8:00 PM',
        ),
        _buildSimpleSection(
          icon: Icons.group_rounded,
          title: 'Target Athletes',
          options: _targetPresets,
          controller: _targetCtrl,
          isMultiSelect: true,
          hintText: 'e.g., U-15, U-19, Senior Club Batters',
        ),
        _buildSimpleSection(
          icon: Icons.video_camera_front_rounded,
          title: 'Session Formats',
          options: _formatPresets,
          controller: _formatsCtrl,
          isMultiSelect: true,
          hintText: 'e.g., Video Reviews, 1-on-1 Net Sessions',
        ),
        _buildSimpleSection(
          icon: Icons.location_on_rounded,
          title: 'Coaching Locations',
          options: _locationPresets,
          controller: _locationsCtrl,
          isMultiSelect: false,
          hintText: 'e.g., Chennai Turf Arena & Online Remote',
        ),
        const SizedBox(height: 8),
        HexgenButton(
          text: 'SAVE SESSION DETAILS',
          icon: Icons.check_circle_rounded,
          onPressed: () {
            Navigator.pop(
              context,
              widget.current.copyWith(
                availability: _availabilityCtrl.text.trim(),
                targetAthletes: _targetCtrl.text.trim(),
                sessionFormats: _formatsCtrl.text.trim(),
                coachingLocations: _locationsCtrl.text.trim(),
              ),
            );
          },
        ),
      ],
    );
  }
}

Future<CoachProfileData?> showEditFeePackageSheet(
  BuildContext context,
  CoachProfileData current, {
  int? editIndex,
}) {
  return showModalBottomSheet<CoachProfileData>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _FeePackageSheetContent(
      current: current,
      editIndex: editIndex,
    ),
  );
}

class _FeePackageSheetContent extends StatefulWidget {
  final CoachProfileData current;
  final int? editIndex;

  const _FeePackageSheetContent({
    required this.current,
    this.editIndex,
  });

  @override
  State<_FeePackageSheetContent> createState() =>
      _FeePackageSheetContentState();
}

class _FeePackageSheetContentState extends State<_FeePackageSheetContent> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _tagCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _featuresCtrl;
  late bool _highlighted;

  static const _titlePresets = [
    '🎥 Video Delivery Review',
    '🏏 1-on-1 Net Coaching',
    '⚡ Biomechanics Pose Audit',
    '🎯 Monthly Retainer Pass',
    '📦 3-Session Review Pack',
  ];

  static const _tagPresets = [
    'MOST POPULAR',
    'BEST VALUE',
    'PRO SPECIAL',
    'NEW',
    'FEATURED',
  ];

  static const _pricePresets = [
    '₹499 / Review',
    '₹799 / Review',
    '₹1,499 / Session',
    '₹2,999 / Month',
  ];

  @override
  void initState() {
    super.initState();
    final existing = widget.editIndex != null
        ? widget.current.feePackages[widget.editIndex!]
        : null;
    _titleCtrl = TextEditingController(text: existing?.title ?? '');
    _tagCtrl = TextEditingController(text: existing?.tag ?? '');
    _priceCtrl = TextEditingController(text: existing?.price ?? '');
    _featuresCtrl = TextEditingController(
      text: existing != null ? existing.features.join('\n') : '',
    );
    _highlighted = existing?.isHighlighted ??
        (widget.editIndex == null && widget.current.feePackages.isEmpty);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _tagCtrl.dispose();
    _priceCtrl.dispose();
    _featuresCtrl.dispose();
    super.dispose();
  }

  Widget _buildChipSection({
    required IconData icon,
    required String title,
    required List<String> options,
    required TextEditingController controller,
    required String hintText,
    int maxLines = 1,
  }) {
    final currentText = controller.text.trim();

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: AppTheme.electricBlue),
              const SizedBox(width: 7),
              Text(
                title.toUpperCase(),
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                  color: AppTheme.navyBlue,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: options.map((option) {
              final isSelected = currentText == option;
              return InkWell(
                onTap: () {
                  setState(() {
                    controller.text = option;
                  });
                },
                borderRadius: BorderRadius.circular(20),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppTheme.electricBlue
                        : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isSelected
                          ? AppTheme.electricBlue
                          : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isSelected) ...[
                        const Icon(
                          Icons.check_rounded,
                          size: 13,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 4),
                      ],
                      Text(
                        option,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: isSelected ? Colors.white : AppTheme.navyBlue,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 7),
          TextFormField(
            controller: controller,
            maxLines: maxLines,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTheme.navyBlue,
            ),
            decoration: InputDecoration(
              hintText: hintText,
              isDense: true,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _EditorSheetWrapper(
      title: widget.editIndex != null ? 'EDIT FEE PACKAGE' : 'ADD FEE PACKAGE',
      subtitle: 'Configure coaching review or mentorship package details.',
      children: [
        _buildChipSection(
          icon: Icons.title_rounded,
          title: 'Package Title *',
          options: _titlePresets,
          controller: _titleCtrl,
          hintText: 'e.g., Video Delivery Review',
        ),
        _buildChipSection(
          icon: Icons.style_outlined,
          title: 'Badge Tag',
          options: _tagPresets,
          controller: _tagCtrl,
          hintText: 'e.g., MOST POPULAR',
        ),
        _buildChipSection(
          icon: Icons.payments_outlined,
          title: 'Price *',
          options: _pricePresets,
          controller: _priceCtrl,
          hintText: 'e.g., ₹799 / Review',
        ),
        _field(
          'Included Features (one per line)',
          _featuresCtrl,
          maxLines: 4,
          hint: 'Frame-by-frame pose breakdown\nCustom drill routine',
        ),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text(
            'Highlight as Featured Package',
            style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppTheme.navyBlue),
          ),
          value: _highlighted,
          activeTrackColor: AppTheme.electricBlue,
          onChanged: (v) => setState(() => _highlighted = v),
        ),
        const SizedBox(height: 8),
        HexgenButton(
          text: widget.editIndex != null ? 'UPDATE PACKAGE' : 'ADD PACKAGE',
          icon: Icons.check_circle_rounded,
          onPressed: () {
            final title = _titleCtrl.text.trim();
            final price = _priceCtrl.text.trim();
            if (title.isEmpty || price.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Package title and price are required.'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
              return;
            }
            final pkg = CoachFeePackage(
              title: title,
              tag: _tagCtrl.text.trim().isEmpty
                  ? 'PACKAGE'
                  : _tagCtrl.text.trim().toUpperCase(),
              price: price,
              features: _splitLines(_featuresCtrl.text),
              isHighlighted: _highlighted,
            );
            final next = List<CoachFeePackage>.from(widget.current.feePackages);
            if (widget.editIndex != null) {
              next[widget.editIndex!] = pkg;
            } else {
              next.add(pkg);
            }
            Navigator.pop(context, widget.current.copyWith(feePackages: next));
          },
        ),
        if (widget.editIndex != null) ...[
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: TextButton.icon(
              onPressed: () {
                final next = List<CoachFeePackage>.from(widget.current.feePackages)
                  ..removeAt(widget.editIndex!);
                Navigator.pop(context, widget.current.copyWith(feePackages: next));
              },
              icon: const Icon(Icons.delete_outline_rounded,
                  size: 16, color: Color(0xFFEF4444)),
              label: const Text(
                'REMOVE PACKAGE',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFFEF4444),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

Future<CoachProfileData?> showEditAwardsSheet(
  BuildContext context,
  CoachProfileData current,
) {
  final awardsCtrl = TextEditingController(text: current.awards.join('\n'));

  return showModalBottomSheet<CoachProfileData>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _EditorSheetWrapper(
      title: 'AWARDS & RECOGNITIONS',
      subtitle: 'Enter each award, playing credential, or certification on a new line.',
      children: [
        _field('Awards & Credentials (one per line)', awardsCtrl,
            maxLines: 5, hint: 'BCCI Level-2 Certified Coach\nState League Coach (2024)'),
        const SizedBox(height: 8),
        HexgenButton(
          text: 'SAVE AWARDS',
          icon: Icons.check_circle_rounded,
          onPressed: () {
            Navigator.pop(
              ctx,
              current.copyWith(awards: _splitLines(awardsCtrl.text)),
            );
          },
        ),
      ],
    ),
  );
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

Widget _field(
  String label,
  TextEditingController controller, {
  String? hint,
  int maxLines = 1,
  TextInputType keyboardType = TextInputType.text,
}) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            color: AppTheme.slateBlue,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 5),
        TextField(
          controller: controller,
          maxLines: maxLines,
          keyboardType: maxLines > 1 ? TextInputType.multiline : keyboardType,
          decoration: InputDecoration(
            hintText: hint,
            filled: true,
            fillColor: const Color(0xFFF8FAFC),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppTheme.cardBorderColor),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppTheme.cardBorderColor),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          ),
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: AppTheme.navyBlue,
          ),
        ),
      ],
    ),
  );
}

class _EditorSheetWrapper extends StatelessWidget {
  const _EditorSheetWrapper({
    required this.title,
    required this.subtitle,
    required this.children,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final bottomInset = mq.viewInsets.bottom;
    return Material(
      color: Colors.white,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: Container(
        constraints: BoxConstraints(maxHeight: mq.size.height * 0.88),
        padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFFE2E8F0),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w900,
                color: AppTheme.navyBlue,
                letterSpacing: 0.4,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 11.5,
                color: AppTheme.slateBlue,
              ),
            ),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      ),
      ),
    );
  }
}
