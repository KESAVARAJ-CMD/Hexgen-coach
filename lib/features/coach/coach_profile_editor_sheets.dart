import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/hexgen_button.dart';
import '../../models/coach_profile_data.dart';

Future<CoachProfileData?> showEditAboutCoachSheet(
  BuildContext context,
  CoachProfileData current,
) {
  final displayNameCtrl = TextEditingController(text: current.effectiveName);
  final primarySpecCtrl =
      TextEditingController(text: current.cloudSpecialization);
  final academyCtrl = TextEditingController(text: current.academyName);
  final taglineCtrl = TextEditingController(text: current.tagline);
  final expCtrl = TextEditingController(
    text: current.experienceYears != null ? '${current.experienceYears}' : '',
  );
  final certsCtrl = TextEditingController(text: current.certifications.join(', '));
  final bioCtrl = TextEditingController(text: current.aboutBio);
  final specsCtrl = TextEditingController(text: current.specializations.join(', '));

  return showModalBottomSheet<CoachProfileData>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _EditorSheetWrapper(
      title: 'EDIT COACH PROFILE & BIO',
      subtitle:
          'Profile details sync to cloud when signed in with Mobile + PIN.',
      children: [
        _field('Display Name', displayNameCtrl, hint: 'e.g., Coach Kavin'),
        _field('Primary Specialization', primarySpecCtrl,
            hint: 'e.g., Fast Bowling & Pace Analysis'),
        _field('Coaching Philosophy / Headline', taglineCtrl,
            maxLines: 2,
            hint: 'e.g., Blending biomechanical precision with match awareness'),
        _field('Experience (Years)', expCtrl,
            keyboardType: TextInputType.number, hint: 'e.g., 5'),
        _field('About Coach (Bio)', bioCtrl,
            maxLines: 4, hint: 'Describe your coaching experience and philosophy...'),
        _field('Academy / Arena', academyCtrl, hint: 'e.g., HexGen Cricket Arena'),
        _field('Certifications (comma separated)', certsCtrl,
            hint: 'e.g., BCCI Level-2, AI Pose Certified'),
        _field('Additional Specializations (comma separated)', specsCtrl,
            hint: 'e.g., Footwork, High Elbow Drive, Seam Position'),
        const SizedBox(height: 8),
        HexgenButton(
          text: 'SAVE PROFILE DETAILS',
          icon: Icons.check_circle_rounded,
          onPressed: () {
            final parsedExp = int.tryParse(expCtrl.text.trim());
            final clampedExp = parsedExp != null
                ? parsedExp.clamp(0, 100)
                : current.experienceYears;
            final updated = current.copyWith(
              displayName: displayNameCtrl.text.trim(),
              cloudSpecialization: primarySpecCtrl.text.trim(),
              academyName: academyCtrl.text.trim(),
              tagline: taglineCtrl.text.trim(),
              experienceYears: clampedExp,
              certifications: _splitCommaList(certsCtrl.text),
              aboutBio: bioCtrl.text.trim(),
              specializations: _splitCommaList(specsCtrl.text),
            );
            Navigator.pop(ctx, updated);
          },
        ),
      ],
    ),
  );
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

  Widget _buildSessionSectionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required List<String> options,
    required TextEditingController controller,
    required bool showCustom,
    required VoidCallback onToggleCustom,
    bool isMultiSelect = true,
    String? hintText,
  }) {
    final currentText = controller.text.trim();
    final selectedSet = isMultiSelect
        ? currentText
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toSet()
        : <String>{};

    final isCustomVisible =
        showCustom || (currentText.isNotEmpty && !_matchesPresets(currentText, options));

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: [
          BoxShadow(
            color: AppTheme.navyBlue.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppTheme.iceBlue,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, size: 15, color: AppTheme.electricBlue),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                        color: AppTheme.navyBlue,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 9.5,
                        color: AppTheme.slateBlue,
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: onToggleCustom,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: isCustomVisible
                        ? AppTheme.iceBlue
                        : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isCustomVisible
                            ? Icons.check_rounded
                            : Icons.edit_outlined,
                        size: 12,
                        color: AppTheme.electricBlue,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        isCustomVisible ? 'Done' : 'Custom',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.electricBlue,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: options.map((option) {
              final isSelected = isMultiSelect
                  ? selectedSet.contains(option)
                  : currentText == option;
              return GestureDetector(
                onTap: () {
                  if (isMultiSelect) {
                    _toggleMultiSelectChip(controller, option);
                  } else {
                    _selectSingleChip(controller, option);
                  }
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? const Color(0xFFEFF6FF)
                        : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isSelected
                          ? AppTheme.electricBlue
                          : const Color(0xFFE2E8F0),
                      width: isSelected ? 1.4 : 1.0,
                    ),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: AppTheme.electricBlue
                                  .withValues(alpha: 0.12),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            )
                          ]
                        : null,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isSelected) ...[
                        const Icon(
                          Icons.check_circle_rounded,
                          size: 13,
                          color: AppTheme.electricBlue,
                        ),
                        const SizedBox(width: 4),
                      ],
                      Text(
                        option,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight:
                              isSelected ? FontWeight.w800 : FontWeight.w600,
                          color: isSelected
                              ? AppTheme.navyBlue
                              : const Color(0xFF475569),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: controller,
            maxLines: 2,
            style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.navyBlue),
            decoration: InputDecoration(
              hintText: hintText ?? 'Type custom $title details...',
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              isDense: true,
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
          'Tap preset chips to instantly configure your session settings.',
      children: [
        _buildSessionSectionCard(
          icon: Icons.calendar_month_rounded,
          title: 'Availability',
          subtitle: 'Select available coaching days & hours',
          options: _availabilityPresets,
          controller: _availabilityCtrl,
          showCustom: _showCustomAvailability,
          onToggleCustom: () =>
              setState(() => _showCustomAvailability = !_showCustomAvailability),
          isMultiSelect: false,
          hintText: 'e.g., Mon - Sat • 6:00 AM - 8:00 PM',
        ),
        _buildSessionSectionCard(
          icon: Icons.group_rounded,
          title: 'Target Athletes',
          subtitle: 'Select athlete categories you mentor',
          options: _targetPresets,
          controller: _targetCtrl,
          showCustom: _showCustomTarget,
          onToggleCustom: () =>
              setState(() => _showCustomTarget = !_showCustomTarget),
          isMultiSelect: true,
          hintText: 'e.g., U-15, U-19, Senior Club Batters',
        ),
        _buildSessionSectionCard(
          icon: Icons.video_camera_front_rounded,
          title: 'Session Formats',
          subtitle: 'Select offered review & coaching formats',
          options: _formatPresets,
          controller: _formatsCtrl,
          showCustom: _showCustomFormats,
          onToggleCustom: () =>
              setState(() => _showCustomFormats = !_showCustomFormats),
          isMultiSelect: true,
          hintText: 'e.g., Video Reviews, 1-on-1 Net Sessions',
        ),
        _buildSessionSectionCard(
          icon: Icons.location_on_rounded,
          title: 'Coaching Locations',
          subtitle: 'Select physical arenas or remote coaching',
          options: _locationPresets,
          controller: _locationsCtrl,
          showCustom: _showCustomLocations,
          onToggleCustom: () =>
              setState(() => _showCustomLocations = !_showCustomLocations),
          isMultiSelect: false,
          hintText: 'e.g., Chennai Turf Arena & Online Remote',
        ),
        const SizedBox(height: 10),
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
  final existing = editIndex != null ? current.feePackages[editIndex] : null;
  final titleCtrl = TextEditingController(text: existing?.title ?? '');
  final tagCtrl = TextEditingController(text: existing?.tag ?? '');
  final priceCtrl = TextEditingController(text: existing?.price ?? '');
  final featuresCtrl = TextEditingController(
    text: existing != null ? existing.features.join('\n') : '',
  );
  bool highlighted = existing?.isHighlighted ?? (editIndex == null && current.feePackages.isEmpty);

  return showModalBottomSheet<CoachProfileData>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) => _EditorSheetWrapper(
        title: existing != null ? 'EDIT FEE PACKAGE' : 'ADD FEE PACKAGE',
        subtitle: 'Configure coaching review or mentorship package details.',
        children: [
          _field('Package Title *', titleCtrl, hint: 'e.g., Video Delivery Review'),
          _field('Badge Tag', tagCtrl, hint: 'e.g., MOST POPULAR'),
          _field('Price *', priceCtrl, hint: 'e.g., ₹799 / Review'),
          _field('Included Features (one per line)', featuresCtrl,
              maxLines: 4, hint: 'Frame-by-frame pose breakdown\nCustom drill routine'),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'Highlight as Featured Package',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppTheme.navyBlue),
            ),
            value: highlighted,
            activeTrackColor: AppTheme.electricBlue,
            onChanged: (v) => setSheetState(() => highlighted = v),
          ),
          const SizedBox(height: 8),
          HexgenButton(
            text: existing != null ? 'UPDATE PACKAGE' : 'ADD PACKAGE',
            icon: Icons.check_circle_rounded,
            onPressed: () {
              final title = titleCtrl.text.trim();
              final price = priceCtrl.text.trim();
              if (title.isEmpty || price.isEmpty) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(
                    content: Text('Package title and price are required.'),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
                return;
              }
              final pkg = CoachFeePackage(
                title: title,
                tag: tagCtrl.text.trim().isEmpty ? 'PACKAGE' : tagCtrl.text.trim().toUpperCase(),
                price: price,
                features: _splitLines(featuresCtrl.text),
                isHighlighted: highlighted,
              );
              final next = List<CoachFeePackage>.from(current.feePackages);
              if (editIndex != null) {
                next[editIndex] = pkg;
              } else {
                next.add(pkg);
              }
              Navigator.pop(ctx, current.copyWith(feePackages: next));
            },
          ),
          if (editIndex != null) ...[
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: TextButton.icon(
                onPressed: () {
                  final next = List<CoachFeePackage>.from(current.feePackages)
                    ..removeAt(editIndex);
                  Navigator.pop(ctx, current.copyWith(feePackages: next));
                },
                icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444), size: 18),
                label: const Text(
                  'DELETE PACKAGE',
                  style: TextStyle(color: Color(0xFFEF4444), fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ],
      ),
    ),
  );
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
