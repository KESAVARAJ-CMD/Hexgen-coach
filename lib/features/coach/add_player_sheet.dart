import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/hexgen_button.dart';
import '../../services/demo_state.dart';

class AddPlayerSheet extends StatefulWidget {
  const AddPlayerSheet({super.key});

  @override
  State<AddPlayerSheet> createState() => _AddPlayerSheetState();
}

class _AddPlayerSheetState extends State<AddPlayerSheet> {
  final _nameCtrl = TextEditingController();
  final _idCtrl = TextEditingController(text: 'HX-9830');
  final _locationCtrl = TextEditingController(text: 'Chennai, Tamil Nadu');
  final _customAcademyCtrl = TextEditingController();

  String _selectedAcademy = 'HexGen Cricket Academy';
  bool _isCustomAcademy = false;

  String _selectedRole = 'Top-Order Batsman';
  String _selectedLevel = 'Pro Athlete';

  final List<String> _roles = [
    'Top-Order Batsman',
    'Middle-Order Batsman',
    'Right-Arm Fast Seamer',
    'Left-Arm Fast Bowler',
    'Off-Break Spinner',
    'Leg-Break Spinner',
    'All-Rounder',
    'Wicket-Keeper Batsman',
  ];

  final List<String> _levels = [
    'Grassroots Talent',
    'Emerging Athlete',
    'Pro Athlete',
    'Master Athlete',
  ];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _idCtrl.dispose();
    _locationCtrl.dispose();
    _customAcademyCtrl.dispose();
    super.dispose();
  }

  void _onSavePlayer() {
    final name = _nameCtrl.text.trim();
    final id = _idCtrl.text.trim();
    final location = _locationCtrl.text.trim();
    final academy = _isCustomAcademy
        ? (_customAcademyCtrl.text.trim().isEmpty ? 'HexGen Cricket Academy' : _customAcademyCtrl.text.trim())
        : _selectedAcademy;

    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter player name'),
          backgroundColor: Color(0xFFEF4444),
        ),
      );
      return;
    }

    DemoState().addAthlete(
      name: name,
      id: id.isEmpty ? 'HX-${(1000 + (DateTime.now().millisecondsSinceEpoch % 9000))}' : id,
      academy: academy,
      location: location.isEmpty ? 'Chennai, Tamil Nadu' : location,
      role: _selectedRole,
      level: _selectedLevel,
    );

    Navigator.pop(context);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Player "$name" successfully enrolled in $academy!'),
        backgroundColor: AppTheme.navyBlue,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final existingAcademies = DemoState().academies;

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      padding: EdgeInsets.only(
        top: 14,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Drag Pill
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.cardBorderColor,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Modal Header
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ENROLL NEW ATHLETE',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: AppTheme.navyBlue,
                        letterSpacing: 0.6,
                        fontFamily: 'Roboto',
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Assign academy, location, and technical specialization',
                      style: TextStyle(fontSize: 11, color: AppTheme.slateBlue, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: AppTheme.navyBlue, size: 20),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Player Name Field
            _fieldLabel('PLAYER FULL NAME *'),
            TextField(
              controller: _nameCtrl,
              decoration: _inputDecoration(
                hint: 'e.g. Karthik Raja',
                icon: Icons.person_rounded,
              ),
              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppTheme.navyBlue),
            ),
            const SizedBox(height: 14),

            // Player ID & Location Row
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _fieldLabel('PLAYER ID'),
                      TextField(
                        controller: _idCtrl,
                        decoration: _inputDecoration(
                          hint: 'HX-9830',
                          icon: Icons.badge_rounded,
                        ),
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppTheme.navyBlue),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _fieldLabel('LOCATION / CITY'),
                      TextField(
                        controller: _locationCtrl,
                        decoration: _inputDecoration(
                          hint: 'Chennai, TN',
                          icon: Icons.location_on_rounded,
                        ),
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppTheme.navyBlue),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Academy Selection
            _fieldLabel('ACADEMY SPLIT / ENROLLMENT *'),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.cardBorderColor),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _isCustomAcademy ? '__NEW__' : _selectedAcademy,
                  isExpanded: true,
                  items: [
                    ...existingAcademies.map((ac) => DropdownMenuItem(
                          value: ac,
                          child: Text(ac, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppTheme.navyBlue)),
                        )),
                    const DropdownMenuItem(
                      value: '__NEW__',
                      child: Row(
                        children: [
                          Icon(Icons.add_circle_outline_rounded, size: 16, color: AppTheme.electricBlue),
                          SizedBox(width: 6),
                          Text('+ Enter New Academy Name', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppTheme.electricBlue)),
                        ],
                      ),
                    ),
                  ],
                  onChanged: (val) {
                    if (val == '__NEW__') {
                      setState(() => _isCustomAcademy = true);
                    } else if (val != null) {
                      setState(() {
                        _selectedAcademy = val;
                        _isCustomAcademy = false;
                      });
                    }
                  },
                ),
              ),
            ),
            if (_isCustomAcademy) ...[
              const SizedBox(height: 10),
              TextField(
                controller: _customAcademyCtrl,
                decoration: _inputDecoration(
                  hint: 'Enter New Academy Name (e.g. Velachery Cricket Hub)',
                  icon: Icons.school_rounded,
                ),
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppTheme.navyBlue),
              ),
            ],
            const SizedBox(height: 14),

            // Role / Specialization
            _fieldLabel('PLAYER ROLE / POSITION'),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.cardBorderColor),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _selectedRole,
                  isExpanded: true,
                  items: _roles.map((r) => DropdownMenuItem(
                        value: r,
                        child: Text(r, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppTheme.navyBlue)),
                      )).toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedRole = val);
                  },
                ),
              ),
            ),
            const SizedBox(height: 14),

            // Skill Level
            _fieldLabel('ATHLETE SKILL LEVEL'),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.cardBorderColor),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _selectedLevel,
                  isExpanded: true,
                  items: _levels.map((l) => DropdownMenuItem(
                        value: l,
                        child: Text(l, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppTheme.navyBlue)),
                      )).toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedLevel = val);
                  },
                ),
              ),
            ),
            const SizedBox(height: 24),

            // Submit Button
            HexgenButton(
              text: 'ENROLL ATHLETE & SAVE TO ROSTER',
              icon: Icons.check_circle_rounded,
              height: 48,
              borderRadius: 16,
              onPressed: _onSavePlayer,
            ),
          ],
        ),
      ),
    );
  }

  Widget _fieldLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w900,
          color: AppTheme.navyBlue,
          letterSpacing: 0.6,
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({required String hint, required IconData icon}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 12, color: AppTheme.slateBlue, fontWeight: FontWeight.w500),
      prefixIcon: Icon(icon, size: 18, color: AppTheme.electricBlue),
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
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppTheme.electricBlue, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    );
  }
}
