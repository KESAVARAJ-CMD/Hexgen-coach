import 'dart:convert';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/network/api_service.dart';
import '../../core/network/review_api.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/cyber_glass_backdrop.dart';
import '../../core/widgets/hexgen_badge.dart';
import '../../core/widgets/hexgen_button.dart';
import '../../core/widgets/hexgen_card.dart';
import '../../models/coach_profile_data.dart';
import '../../services/demo_state.dart';
import 'add_player_sheet.dart';
import 'coach_athlete_sessions_screen.dart';
import 'coach_feedback_studio_screen.dart';
import 'coach_login_screen.dart';
import 'coach_profile_editor_sheets.dart';
import 'create_squad_sheet.dart';
import 'dispatch_drill_sheet.dart';

class CoachDashboardScreen extends StatefulWidget {
  final String coachName;
  final String academyName;
  final String coachId;
  final String? accessToken;
  final int initialIndex;
  final ReviewApi? reviewApi;
  final ApprovedCoachSummary? initialCloudCoach;
  final Widget Function(BuildContext context, ReviewVideoPlayback playback)?
      studioVideoPlayerBuilder;

  const CoachDashboardScreen({
    super.key,
    this.coachName = 'Coach',
    this.academyName = '',
    this.coachId = '',
    this.accessToken,
    this.initialIndex = 0,
    this.reviewApi,
    this.initialCloudCoach,
    this.studioVideoPlayerBuilder,
  });

  @override
  State<CoachDashboardScreen> createState() => _CoachDashboardScreenState();
}

class _CoachDashboardScreenState extends State<CoachDashboardScreen> {
  static final RegExp _uuidRegex = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  final DemoState _demoState = DemoState();
  late final ReviewApi _reviewApi;
  late final bool _ownsReviewApi;
  late CoachProfileData _profile;
  String? _accessToken;
  List<CoachReviewRequest> _reviewRequests = [];
  bool _loadingReviews = false;
  bool _loadingProfile = false;
  String? _reviewError;
  int _reviewLoadVersion = 0;

  late int _currentIndex;

  // Requests page sub-toggle: 0 = Pending Queue, 1 = Submitted Reviews
  int _requestsSubTab = 0;

  // Squad page sub-toggle: 0 = Training Squads by Level, 1 = Athletes Roster
  int _squadSubTab = 0;
  String _selectedSquadLevelFilter = 'ALL';

  // Drills category filter
  String _selectedDrillsCategoryFilter = 'ALL';

  // Search & Academy filtering
  final TextEditingController _searchCtrl = TextEditingController();
  String _selectedAcademyFilter = 'ALL';

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _ownsReviewApi = widget.reviewApi == null;
    _accessToken = widget.accessToken?.trim();

    final passedUuid = _uuidRegex.hasMatch(widget.coachId.trim())
        ? widget.coachId.trim()
        : null;
    _reviewApi = widget.reviewApi ?? ReviewApi(coachId: passedUuid);
    if (_accessToken != null && _accessToken!.isNotEmpty) {
      _reviewApi.accessToken = _accessToken;
    }

    final effectiveCoachId = widget.coachId.trim().isNotEmpty
        ? widget.coachId.trim()
        : _reviewApi.coachId.trim();

    _profile = CoachProfileData(
      coachId: effectiveCoachId,
      name: widget.coachName,
      academyName: widget.academyName,
    );
    if (widget.initialCloudCoach != null) {
      _profile = _profile.mergeCloudSummary(widget.initialCloudCoach!);
    }

    _demoState.addListener(_onStateChanged);
    _loadCoachProfile();
    if (_reviewApi.isConfigured) {
      _loadReviewRequests();
    }
  }

  Future<void> _loadCoachProfile() async {
    final prefs = await SharedPreferences.getInstance();
    if (_accessToken == null || _accessToken!.isEmpty) {
      final storedToken = prefs.getString('coach_access_token')?.trim();
      if (storedToken != null && storedToken.isNotEmpty) {
        _accessToken = storedToken;
        _reviewApi.accessToken = storedToken;
      }
    } else if (_reviewApi.accessToken != _accessToken) {
      _reviewApi.accessToken = _accessToken;
    }

    final targetId = _profile.coachId.trim().isNotEmpty
        ? _profile.coachId.trim()
        : _reviewApi.coachId.trim();
    if (targetId.isEmpty && (_accessToken == null || _accessToken!.isEmpty)) {
      return;
    }

    if (mounted) {
      setState(() => _loadingProfile = true);
    }

    ApprovedCoachSummary? matchedCloud;
    var preferCloud = false;

    if (_accessToken != null && _accessToken!.isNotEmpty) {
      try {
        matchedCloud =
            await _reviewApi.fetchMyCoachProfile(accessToken: _accessToken!);
        preferCloud = true;
      } on ReviewApiException catch (e) {
        if (e.statusCode == 401) {
          _accessToken = null;
          _reviewApi.accessToken = null;
          await prefs.remove('coach_access_token');
        }
      } catch (_) {}
    }

    matchedCloud ??= widget.initialCloudCoach;

    if (matchedCloud == null && targetId.isNotEmpty) {
      try {
        matchedCloud = await _reviewApi.fetchAvailableCoach(targetId);
      } catch (_) {
        try {
          final coaches = await _reviewApi.fetchApprovedCoaches(limit: 50);
          for (final coach in coaches) {
            if (coach.id == targetId || coach.coachCode == targetId) {
              matchedCloud = coach;
              break;
            }
          }
        } catch (_) {
          // Offline or unreachable cloud coaches endpoint — continue with local profile.
        }
      }
    }

    final effectiveId = targetId.isNotEmpty
        ? targetId
        : (matchedCloud?.id ?? '');
    if (effectiveId.isEmpty) {
      if (mounted) setState(() => _loadingProfile = false);
      return;
    }

    final loaded = await CoachProfileStorage.loadForCoach(
      coachId: effectiveId,
      fallbackName: widget.coachName,
      fallbackAcademy: widget.academyName,
      cloudCoach: matchedCloud,
      preferCloud: preferCloud,
    );
    if (!mounted) return;
    setState(() {
      _profile = loaded;
      _loadingProfile = false;
    });

    if (matchedCloud != null) {
      await CoachProfileStorage.saveForCoach(loaded);
      await prefs.setString('coach_name', loaded.effectiveName);
    }

    if (_reviewApi.isConfigured &&
        (_accessToken != null && _accessToken!.isNotEmpty) &&
        (_reviewError != null || _reviewRequests.isEmpty)) {
      await _loadReviewRequests();
    }
  }

  Future<void> _saveUpdatedProfile(
    CoachProfileData updated, {
    bool syncToCloud = false,
    bool syncAbout = false,
    bool syncSessions = false,
    bool syncFeePackages = false,
    bool syncAwards = false,
  }) async {
    setState(() => _profile = updated);
    await CoachProfileStorage.saveForCoach(updated);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('coach_name', updated.effectiveName);
    await prefs.setString('coach_academy', updated.academyName);

    String statusMessage = 'Coach profile saved.';
    Color bannerColor = const Color(0xFF10B981);

    final shouldSyncAbout =
        syncAbout || (syncToCloud && !syncSessions && !syncFeePackages && !syncAwards);

    if (syncToCloud) {
      final token = _accessToken?.trim().isNotEmpty == true
          ? _accessToken!.trim()
          : prefs.getString('coach_access_token')?.trim();
      if (token != null && token.isNotEmpty) {
        try {
          final cloudUpdated = await _reviewApi.updateMyCoachProfile(
            accessToken: token,
            displayName: shouldSyncAbout ? updated.effectiveName : null,
            bio: shouldSyncAbout ? updated.aboutBio : null,
            specialization:
                shouldSyncAbout ? updated.cloudSpecialization : null,
            experienceYears: shouldSyncAbout ? updated.experienceYears : null,
            coachingPhilosophy: shouldSyncAbout ? updated.tagline : null,
            academyName: shouldSyncAbout ? updated.academyName : null,
            specializations: shouldSyncAbout ? updated.specializations : null,
            certifications: shouldSyncAbout ? updated.certifications : null,
            availability: syncSessions ? updated.availability : null,
            targetAthletes: syncSessions ? updated.targetAthletes : null,
            sessionFormats: syncSessions ? updated.sessionFormats : null,
            coachingLocations: syncSessions ? updated.coachingLocations : null,
            feePackages: syncFeePackages ? updated.feePackages : null,
            awards: syncAwards ? updated.awards : null,
          );
          if (cloudUpdated != null) {
            final merged = updated.mergeCloudSummary(
              cloudUpdated,
              preferCloud: true,
              allowLegacyCertificationFallback:
                  !(shouldSyncAbout && updated.certifications.isEmpty),
            );
            await CoachProfileStorage.saveForCoach(merged);
            if (mounted) {
              setState(() => _profile = merged);
            }
          } else {
            final marked = updated.copyWith(isCloudSynced: true);
            await CoachProfileStorage.saveForCoach(marked);
            if (mounted) {
              setState(() => _profile = marked);
            }
          }
          statusMessage = 'Profile saved & synced to cloud!';
        } on ReviewApiException catch (e) {
          bannerColor = const Color(0xFFD97706);
          if (e.statusCode == 401) {
            _accessToken = null;
            _reviewApi.accessToken = null;
            await prefs.remove('coach_access_token');
            statusMessage =
                'Saved locally. Session expired — sign in with Mobile + PIN to sync to cloud.';
          } else {
            statusMessage = 'Saved locally (cloud sync failed: ${e.message}).';
          }
        } catch (_) {
          bannerColor = const Color(0xFFD97706);
          statusMessage = 'Saved locally (unable to reach cloud server).';
        }
      } else {
        statusMessage =
            'Saved on device. Sign in with Mobile + PIN to sync profile to cloud.';
      }
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(statusMessage),
        backgroundColor: bannerColor,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _onStateChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _reviewLoadVersion++;
    if (_ownsReviewApi) {
      _reviewApi.dispose();
    }
    _demoState.removeListener(_onStateChanged);
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadReviewRequests({bool isPostReplyRefresh = false}) async {
    final version = ++_reviewLoadVersion;
    if (mounted) {
      setState(() {
        _loadingReviews = true;
        if (!isPostReplyRefresh) _reviewError = null;
      });
    }
    try {
      if (_accessToken == null || _accessToken!.trim().isEmpty) {
        final prefs = await SharedPreferences.getInstance();
        final storedToken = prefs.getString('coach_access_token')?.trim();
        if (storedToken != null && storedToken.isNotEmpty) {
          _accessToken = storedToken;
          _reviewApi.accessToken = storedToken;
        }
      } else {
        _reviewApi.accessToken = _accessToken;
      }

      final requests = await _reviewApi.fetchRequests();
      if (!mounted || version != _reviewLoadVersion) return;
      setState(() {
        _reviewRequests = requests;
        _loadingReviews = false;
        _reviewError = null;
      });
    } catch (error) {
      if (!mounted || version != _reviewLoadVersion) return;
      String errMsg = error.toString();
      if (error is ReviewApiException) {
        errMsg = error.message;
      }
      setState(() {
        _loadingReviews = false;
        _reviewError = errMsg;
      });
      if (isPostReplyRefresh) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Feedback sent, but queue refresh failed: $errMsg'),
            backgroundColor: const Color(0xFFD97706),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _openAddPlayerSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const AddPlayerSheet(),
    );
  }

  void _openCreateSquadSheet({SquadGroupModel? existingSquad}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => CreateSquadSheet(existingSquad: existingSquad),
    );
  }

  void _openDispatchDrillSheet({
    DrillModel? drill,
    String? targetSquadId,
    String? targetAthleteId,
    int initialDispatchType = 0,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DispatchDrillSheet(
        drill: drill,
        targetSquadId: targetSquadId,
        targetAthleteId: targetAthleteId,
        initialDispatchType: initialDispatchType,
      ),
    );
  }

  Future<void> _openRequestFeedbackStudio(CoachReviewRequest req) async {
    final submitted = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => CoachFeedbackStudioScreen(
          requestId: req.id,
          athleteId: 'PLAYER #${req.playerId}',
          athleteName: req.playerName,
          sessionTitle: req.location.isNotEmpty ? req.location : 'Review Request',
          ballTitle: req.topic,
          metrics: const {},
          aiAlert: '',
          aiSuggestions: const [],
          liveRequest: req,
          reviewApi: _reviewApi,
          videoPlayerBuilder: widget.studioVideoPlayerBuilder,
        ),
      ),
    );
    if (submitted == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Feedback sent to ${req.playerName}!'),
          backgroundColor: AppTheme.navyBlue,
          behavior: SnackBarBehavior.floating,
        ),
      );
      await _loadReviewRequests(isPostReplyRefresh: true);
    }
  }

  void _openAthleteSessions(AthleteModel athlete) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CoachAthleteSessionsScreen(athlete: athlete),
      ),
    );
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Row(
          children: [
            Icon(Icons.logout_rounded, color: Color(0xFFEF4444), size: 22),
            SizedBox(width: 8),
            Text(
              'Log Out of Portal',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppTheme.navyBlue),
            ),
          ],
        ),
        content: const Text(
          'Are you sure you want to log out from the Coach Portal? You will need to log in again to review athlete telemetry.',
          style: TextStyle(fontSize: 12.5, color: AppTheme.slateBlue, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('CANCEL', style: TextStyle(fontWeight: FontWeight.w800, color: AppTheme.slateBlue)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('LOG OUT', style: TextStyle(fontWeight: FontWeight.w900, color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      await ApiService().logout();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('is_logged_in', false);
      await prefs.remove('user_role');
      await prefs.remove('coach_access_token');
      if (_profile.coachId.isNotEmpty) {
        await prefs.setString('coach_id', _profile.coachId);
      }
      if (_profile.effectiveName.isNotEmpty) {
        await prefs.setString('coach_name', _profile.effectiveName);
      }
      if (_profile.academyName.isNotEmpty) {
        await prefs.setString('coach_academy', _profile.academyName);
      }
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(
            builder: (_) => const CoachLoginScreen(showLoggedOutBanner: true),
          ),
          (route) => false,
        );
      }
    }
  }

  Future<void> _pickAndUploadProfileImage({bool isCover = false}) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      if (bytes.isEmpty) return;

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                isCover ? 'Uploading cover banner...' : 'Uploading profile image...'),
            backgroundColor: AppTheme.electricBlue,
            duration: const Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }

      String? uploadedUrl;
      try {
        uploadedUrl = await _reviewApi.uploadProfileImage(
          bytes: bytes,
          contentType: 'image/jpeg',
          accessToken: _accessToken,
        );
      } catch (_) {
        final base64Str = base64Encode(bytes);
        uploadedUrl = 'data:image/jpeg;base64,$base64Str';
      }

      final updated = isCover
          ? _profile.copyWith(profileImageUrl: uploadedUrl)
          : _profile.copyWith(profileImageUrl: uploadedUrl);
      await _saveUpdatedProfile(updated, syncToCloud: true, syncAbout: true);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content:
                Text(isCover ? 'Cover banner updated!' : 'Profile avatar updated!'),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Unable to select image: $e'),
            backgroundColor: const Color(0xFFEF4444),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // PAGE 1: PLAYERS TAB (Player-Wise Reviews & Practice Assignment)
  // ═══════════════════════════════════════════════════════════════════════════
  Widget _buildPlayersTab() {
    final search = _searchCtrl.text.trim().toLowerCase();

    final Map<String, List<CoachReviewRequest>> playerReviewsMap = {};
    for (final r in _reviewRequests) {
      playerReviewsMap.putIfAbsent(r.playerId, () => []).add(r);
    }

    final demoAthletes = _demoState.athletes;
    final List<Map<String, dynamic>> playerList = [];

    final allPlayerIds = <String>{
      ...playerReviewsMap.keys,
      ...demoAthletes.map((a) => a.id),
    }.where((id) => id.isNotEmpty).toList();

    for (final pId in allPlayerIds) {
      final reviews = playerReviewsMap[pId] ?? [];
      final demoMatches = demoAthletes.where((a) => a.id == pId);
      final demoMatch = demoMatches.isNotEmpty ? demoMatches.first : null;

      final playerName = reviews.isNotEmpty
          ? reviews.first.playerName
          : (demoMatch?.name ?? 'Player $pId');

      final role = demoMatch?.role ?? 'Batter / Bowler';

      if (search.isNotEmpty &&
          !playerName.toLowerCase().contains(search) &&
          !pId.toLowerCase().contains(search) &&
          !role.toLowerCase().contains(search)) {
        continue;
      }

      playerList.add({
        'id': pId,
        'name': playerName,
        'role': role,
        'reviews': reviews,
        'completedCount': reviews.where((r) => r.isPublished).length,
        'pendingCount': reviews.where((r) => r.isPending).length,
      });
    }

    return RefreshIndicator(
      onRefresh: _loadReviewRequests,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: AppTheme.primaryCtaGradient,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.electricBlue.withValues(alpha: 0.2),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.people_rounded,
                    size: 24,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'PLAYER-WISE REVIEWS & PRACTICE',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          letterSpacing: 0.4,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'View review history per athlete & assign next practice routines directly.',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.white.withValues(alpha: 0.9),
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _searchCtrl,
            onChanged: (_) => setState(() {}),
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.navyBlue,
            ),
            decoration: InputDecoration(
              hintText: 'Search player name or role...',
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: AppTheme.electricBlue,
                size: 20,
              ),
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded, size: 18),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() {});
                      },
                    )
                  : null,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 11,
              ),
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (playerList.isEmpty)
            _buildEmptyState(
              icon: Icons.person_search_rounded,
              title: 'No Athletes Found',
              subtitle: _searchCtrl.text.isNotEmpty
                  ? 'No player matches your search query.'
                  : 'Player submissions & review histories will appear here.',
              color: AppTheme.electricBlue,
            )
          else
            ...playerList.map((player) {
              final pId = player['id'] as String;
              final pName = player['name'] as String;
              final pRole = player['role'] as String;
              final reviews = player['reviews'] as List<CoachReviewRequest>;
              final completedCount = player['completedCount'] as int;
              final pendingCount = player['pendingCount'] as int;

              return Container(
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.navyBlue.withValues(alpha: 0.04),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: const BoxDecoration(
                        color: Color(0xFFF8FAFC),
                        borderRadius:
                            BorderRadius.vertical(top: Radius.circular(18)),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 20,
                            backgroundColor: AppTheme.iceBlue,
                            child: Text(
                              pName.isNotEmpty ? pName[0].toUpperCase() : 'P',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                color: AppTheme.electricBlue,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  pName,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.navyBlue,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '$pRole • ID: ${pId.length > 8 ? pId.substring(0, 8) : pId}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppTheme.slateBlue,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: pendingCount > 0
                                  ? const Color(0xFFFEF3C7)
                                  : AppTheme.iceBlue,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              pendingCount > 0
                                  ? '$pendingCount PENDING'
                                  : '$completedCount REVIEWED',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                color: pendingCount > 0
                                    ? const Color(0xFFD97706)
                                    : AppTheme.electricBlue,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1, color: Color(0xFFE2E8F0)),
                    if (reviews.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(14),
                        child: Text(
                          'No review requests submitted by this player yet.',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.slateBlue,
                          ),
                        ),
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'REVIEW HISTORY & FEEDBACK',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.5,
                                color: AppTheme.slateBlue,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ...reviews.map((req) {
                              return InkWell(
                                onTap: () => _openRequestFeedbackStudio(req),
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: const Color(0xFFE2E8F0),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Flexible(
                                            child: Text(
                                              req.topic.isNotEmpty
                                                  ? req.topic
                                                  : 'Video Review',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w800,
                                                color: AppTheme.navyBlue,
                                              ),
                                            ),
                                          ),
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 6,
                                                  vertical: 2,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: req.isPublished
                                                      ? const Color(0xFFECFDF5)
                                                      : const Color(0xFFFEF3C7),
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                ),
                                                child: Text(
                                                  req.status.toUpperCase(),
                                                  style: TextStyle(
                                                    fontSize: 8.5,
                                                    fontWeight: FontWeight.w900,
                                                    color: req.isPublished
                                                        ? const Color(
                                                            0xFF059669)
                                                        : const Color(
                                                            0xFFD97706),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                              const Icon(
                                                Icons.chevron_right_rounded,
                                                size: 16,
                                                color: AppTheme.slateBlue,
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                      if (req.focus != null &&
                                          req.focus!.trim().isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          'Focus: ${req.focus}',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: AppTheme.slateBlue,
                                          ),
                                        ),
                                      ],
                                      if (req.drill != null &&
                                          req.drill!.trim().isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          'Recommended Practice: ${req.drill}',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.electricBlue,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      child: HexgenButton(
                        text: 'ASSIGN NEXT PRACTICE ROUTINE',
                        icon: Icons.fitness_center_rounded,
                        isOutlined: true,
                        height: 38,
                        fontSize: 11,
                        onPressed: () {
                          _openDispatchDrillSheet(
                            targetAthleteId: pId,
                          );
                        },
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  bool get _isRestrictedProfileMode =>
      _profile.isPartiallyApproved ||
      _profile.accountStatus.toUpperCase().contains('PARTIAL') ||
      _profile.accountStatus.toUpperCase().contains('SETUP');

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = [
      _buildRequestsPage(),
      _buildPlayersTab(),
      _buildProfilePage(),
    ];

    final effectiveTab = _isRestrictedProfileMode ? 2 : _currentIndex.clamp(0, 2);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: CyberGlassBackdrop(
        showOrbs: true,
        showPattern: true,
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _buildTopBar(),
              Expanded(
                child: pages[effectiveTab],
              ),
              _buildNormalBottomNavBar(),
            ],
          ),
        ),
      ),
    );
  }

  // ── Top Bar (Clean & Compact, No Overflow, Logout in Profile) ─────────────
  Widget _buildTopBar() {
    final badgeLabel = _profile.certifications.isNotEmpty
        ? _profile.certifications.first
        : (_profile.cloudSpecialization.isNotEmpty
            ? _profile.cloudSpecialization
            : (_profile.isCloudSynced ? 'Cloud Coach' : 'Coach Portal'));

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 14, 4),
      child: Row(
        children: [
          const Text(
            'HEXGEN COACH',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 16.5,
              color: AppTheme.navyBlue,
              letterSpacing: 0.6,
              fontFamily: 'Roboto',
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
              decoration: BoxDecoration(
                color: const Color(0xFFE0F2FE).withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white.withValues(alpha: 0.8)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.verified_user_rounded, size: 11, color: AppTheme.electricBlue),
                  const SizedBox(width: 3),
                  Flexible(
                    child: Text(
                      badgeLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.electricBlue,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          // Coach Avatar -> Profile Tab (where full logout is located)
          GestureDetector(
            onTap: () => setState(() => _currentIndex = 3),
            child: CircleAvatar(
              radius: 16,
              backgroundColor: AppTheme.electricBlue,
              backgroundImage: (_profile.profileImageUrl != null &&
                      _profile.profileImageUrl!.trim().isNotEmpty)
                  ? NetworkImage(_profile.profileImageUrl!)
                  : null,
              child: (_profile.profileImageUrl == null ||
                      _profile.profileImageUrl!.trim().isEmpty)
                  ? Text(
                      _profile.effectiveName.isNotEmpty
                          ? _profile.effectiveName[0].toUpperCase()
                          : 'C',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                        fontFamily: 'Roboto',
                      ),
                    )
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // PAGE 0: REQUESTS & REVIEWS (Live ReviewApi Integration)
  // ═══════════════════════════════════════════════════════════════════════════
  Widget _buildRequestsPage() {
    final pendingRequests =
        _reviewRequests.where((r) => r.isPending).toList();
    final submittedReviews =
        _reviewRequests.where((r) => r.isPublished).toList();

    return RefreshIndicator(
      onRefresh: () => _loadReviewRequests(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
        children: [
          // ── 1. Top Segmented Selector (Matching SessionsTab) ─────────────────
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(23),
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: Container(
                  height: 46,
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(23),
                    border: Border.all(
                        color: Colors.white.withValues(alpha: 0.85), width: 1.2),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF1C3E78).withValues(alpha: 0.06),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _requestsSubTab = 0),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            decoration: BoxDecoration(
                              gradient: _requestsSubTab == 0
                                  ? AppTheme.primaryCtaGradient
                                  : null,
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: _requestsSubTab == 0
                                  ? [
                                      BoxShadow(
                                        color: AppTheme.electricBlue
                                            .withValues(alpha: 0.35),
                                        blurRadius: 8,
                                        offset: const Offset(0, 2),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Center(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.pending_actions_rounded,
                                    size: 15,
                                    color: _requestsSubTab == 0
                                        ? Colors.white
                                        : AppTheme.navyBlue,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'PENDING QUEUE (${pendingRequests.length})',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.3,
                                      color: _requestsSubTab == 0
                                          ? Colors.white
                                          : AppTheme.navyBlue,
                                      fontFamily: 'Roboto',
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
                          onTap: () => setState(() => _requestsSubTab = 1),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            decoration: BoxDecoration(
                              gradient: _requestsSubTab == 1
                                  ? AppTheme.primaryCtaGradient
                                  : null,
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: _requestsSubTab == 1
                                  ? [
                                      BoxShadow(
                                        color: AppTheme.electricBlue
                                            .withValues(alpha: 0.35),
                                        blurRadius: 8,
                                        offset: const Offset(0, 2),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Center(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.history_rounded,
                                    size: 15,
                                    color: _requestsSubTab == 1
                                        ? Colors.white
                                        : AppTheme.navyBlue,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'SUBMITTED (${submittedReviews.length})',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.3,
                                      color: _requestsSubTab == 1
                                          ? Colors.white
                                          : AppTheme.navyBlue,
                                      fontFamily: 'Roboto',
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
              ),
            ),
          ),

          // ── Admin Notice Banner (ON_HOLD / DISABLED / Request Note) ──────────
          if (_profile.hasAdminNotice) ...[
            _buildAdminStatusNoticeCard(),
            const SizedBox(height: 12),
          ],

          // ── 2. Live AI HUD Banner ────────────────────────────────────────────
          _buildCoachLiveHudBanner(pendingRequests),
          const SizedBox(height: 12),

          // ── 3. Telemetry KPI Snapshot Bar ────────────────────────────────────
          _buildCoachTelemetryKpiBar(
            pending: pendingRequests.length,
            reviewed: submittedReviews.length,
            athletes: _demoState.athletes.length,
          ),
          const SizedBox(height: 8),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _reviewApi.isConfigured
                    ? 'COACH QUEUE • LIVE SYNC'
                    : 'DEMO REVIEW CONFIG REQUIRED',
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.slateBlue,
                  letterSpacing: 0.5,
                ),
              ),
              TextButton.icon(
                onPressed: _loadingReviews ? null : () => _loadReviewRequests(),
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text(
                  'REFRESH',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),

          if (!_reviewApi.isConfigured)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              child: HexgenCard(
                borderColor: const Color(0xFFFDE68A),
                backgroundColor: const Color(0xFFFFFBEB),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Row(
                      children: [
                        Icon(Icons.info_outline_rounded,
                            size: 16, color: Color(0xFFD97706)),
                        SizedBox(width: 8),
                        Text(
                          'Configure Live Review API',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF92400E),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Run with --dart-define=REVIEW_COACH_UUID=<uuid>, --dart-define=REVIEW_DEMO_KEY=<key>, and --dart-define=REVIEW_API_BASE_URL=<backend-url> to load live player requests.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF92400E),
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ),

          if (_reviewError != null)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              child: HexgenCard(
                borderColor: const Color(0xFFFECACA),
                backgroundColor: const Color(0xFFFEF2F2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: const [
                        Icon(Icons.error_outline_rounded,
                            size: 16, color: Color(0xFFEF4444)),
                        SizedBox(width: 8),
                        Text(
                          'Unable to Load Queue',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF991B1B),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _reviewError!,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Color(0xFF7F1D1D),
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        TextButton.icon(
                          onPressed: _loadingReviews
                              ? null
                              : () => _loadReviewRequests(),
                          icon: const Icon(Icons.refresh_rounded, size: 15),
                          label: const Text('RETRY',
                              style: TextStyle(fontWeight: FontWeight.w800)),
                        ),
                        if (_reviewError!.toLowerCase().contains('auth') ||
                            _reviewError!.toLowerCase().contains('token') ||
                            _reviewError!.toLowerCase().contains('login') ||
                            _reviewError!.contains('401')) ...[
                          const SizedBox(width: 8),
                          ElevatedButton.icon(
                            onPressed: () {
                              Navigator.of(context).pushAndRemoveUntil(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      const CoachLoginScreen(showLoggedOutBanner: false),
                                ),
                                (route) => false,
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.electricBlue,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                            ),
                            icon: const Icon(Icons.login_rounded, size: 14),
                            label: const Text(
                              'LOG IN AGAIN',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),

          // ── 4. Main Queue or History Content ─────────────────────────────────
          if (_loadingReviews && _reviewRequests.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(
                child: CircularProgressIndicator(color: AppTheme.electricBlue),
              ),
            )
          else if (_requestsSubTab == 0) ...[
            if (pendingRequests.isEmpty)
              _buildEmptyState(
                icon: Icons.done_all_rounded,
                title: 'Review Queue Clear!',
                subtitle: _reviewApi.isConfigured
                    ? 'No pending player requests for this coach right now.'
                    : 'Connect REVIEW_COACH_UUID and REVIEW_DEMO_KEY to fetch live requests.',
                color: const Color(0xFF10B981),
              )
            else
              ...pendingRequests.asMap().entries.map((entry) {
                return _buildLiveReviewRequestCard(entry.key, entry.value);
              }),
          ] else ...[
            if (submittedReviews.isEmpty)
              _buildEmptyState(
                icon: Icons.rate_review_outlined,
                title: 'No Reviews Submitted Yet',
                subtitle:
                    'Feedbacks you publish to player requests will appear here.',
                color: AppTheme.electricBlue,
              )
            else
              ...submittedReviews.asMap().entries.map((entry) {
                return _buildLiveSubmittedReviewCard(entry.key, entry.value);
              }),
          ],
        ],
      ),
    );
  }

  // ── Quick Live Session HUD Action Banner ───────────────────────────────────
  Widget _buildCoachLiveHudBanner(List<CoachReviewRequest> pendingRequests) {
    final hasPending = pendingRequests.isNotEmpty;
    final nextReq = hasPending ? pendingRequests.first : null;

    final badgeText = hasPending
        ? '⚡ NEXT UP IN QUEUE • ${pendingRequests.length} PENDING'
        : '✓ ALL REVIEWS COMPLETED';
    final titleText = hasPending
        ? '${nextReq!.playerName} • ${nextReq.topic}'
        : 'Review Queue Clear';
    final subtitleText = hasPending
        ? (nextReq!.location.isNotEmpty
            ? nextReq.location
            : nextReq.question)
        : 'All athlete submissions reviewed.';
    final buttonText = hasPending
        ? 'Review ${nextReq!.playerName.split(" ").first} ⚡'
        : 'Browse Athletes ⚡';

    return Container(
      margin: const EdgeInsets.only(bottom: 2),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0038B8), Color(0xFF0057FF), Color(0xFF00D4FF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppTheme.electricBlue.withValues(alpha: 0.35),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    badgeText,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  titleText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15.5,
                    fontWeight: FontWeight.w900,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitleText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 12),
                GestureDetector(
                  onTap: () {
                    if (hasPending && nextReq != null) {
                      _openRequestFeedbackStudio(nextReq);
                    } else {
                      setState(() => _currentIndex = 1);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.1),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Text(
                      buttonText,
                      style: const TextStyle(
                        color: AppTheme.electricBlue,
                        fontWeight: FontWeight.w900,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              shape: BoxShape.circle,
              border: Border.all(
                  color: Colors.white.withValues(alpha: 0.4), width: 1.5),
            ),
            child: Center(
              child: Text(
                hasPending ? '🏏' : '🏆',
                style: const TextStyle(fontSize: 34),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Telemetry KPI Snapshot Bar (Exact Style of SessionsTab) ────────────────
  Widget _buildCoachTelemetryKpiBar({
    required int pending,
    required int reviewed,
    required int athletes,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.95), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: AppTheme.navyBlue.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildKpiItem('QUEUE', '$pending', 'Clips', const Color(0xFFEF4444)),
          Container(width: 1, height: 32, color: const Color(0xFFE2E8F0)),
          _buildKpiItem('REVIEWED', '$reviewed', 'Done', const Color(0xFF10B981)),
          Container(width: 1, height: 32, color: const Color(0xFFE2E8F0)),
          _buildKpiItem('ATHLETES', '$athletes', 'Active', const Color(0xFF0057FF)),
          Container(width: 1, height: 32, color: const Color(0xFFE2E8F0)),
          _buildKpiItem('SCORE', '4.9★', 'Top Coach', const Color(0xFFF59E0B)),
        ],
      ),
    );
  }

  Widget _buildKpiItem(String label, String value, String unit, Color accent) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.w800,
            color: AppTheme.slateBlue,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 2),
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w900,
                color: accent,
                fontFamily: 'Roboto',
              ),
            ),
            const SizedBox(width: 3),
            Text(
              unit,
              style: const TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.slateBlue,
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ── Live Review Request Card ──────────────────────────────────────────────
  Widget _buildLiveReviewRequestCard(int index, CoachReviewRequest req) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: HexgenCard(
        hasGlow: true,
        hasTopAccent: index == 0,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                HexgenBadge(
                  label: 'PLAYER #${req.playerId}',
                  variant: HexgenBadgeVariant.primary,
                  fontSize: 9,
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (req.hasVideo) ...[
                      const HexgenBadge(
                        label: 'VIDEO ATTACHED',
                        variant: HexgenBadgeVariant.gold,
                        fontSize: 8.5,
                      ),
                      const SizedBox(width: 6),
                    ],
                    const HexgenBadge(
                      label: 'ACTION REQUIRED',
                      variant: HexgenBadgeVariant.volt,
                      fontSize: 8.5,
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: AppTheme.iceBlue,
                  child: Text(
                    req.playerName.isNotEmpty
                        ? req.playerName[0].toUpperCase()
                        : 'P',
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      color: AppTheme.electricBlue,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        req.playerName,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w900,
                          color: AppTheme.navyBlue,
                          fontFamily: 'Roboto',
                        ),
                      ),
                      if (req.location.isNotEmpty)
                        Text(
                          req.location,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppTheme.electricBlue,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              req.topic,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w900,
                color: AppTheme.navyBlue,
                fontFamily: 'Roboto',
              ),
            ),
            const SizedBox(height: 4),
            Text(
              req.question,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                color: AppTheme.slateBlue,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 12),
            HexgenButton(
              text: req.hasVideo ? 'WATCH VIDEO & REVIEW ⚡' : 'START REVIEW ⚡',
              icon: Icons.play_circle_fill_rounded,
              height: 38,
              fontSize: 11,
              onPressed: () => _openRequestFeedbackStudio(req),
            ),
          ],
        ),
      ),
    );
  }

  // ── Live Submitted Review Card ─────────────────────────────────────────────
  Widget _buildLiveSubmittedReviewCard(int index, CoachReviewRequest req) {
    final focusText = (req.focus ?? '').trim();
    final drillText = (req.drill ?? '').trim();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: HexgenCard(
        hasGlow: true,
        hasTopAccent: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                HexgenBadge(
                  label: 'PLAYER #${req.playerId}',
                  variant: HexgenBadgeVariant.primary,
                  fontSize: 9,
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (req.hasVideo) ...[
                      const HexgenBadge(
                        label: 'VIDEO',
                        variant: HexgenBadgeVariant.primary,
                        fontSize: 8.5,
                      ),
                      const SizedBox(width: 6),
                    ],
                    const HexgenBadge(
                      label: 'PUBLISHED',
                      variant: HexgenBadgeVariant.gold,
                      fontSize: 8.5,
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.task_alt_rounded,
                    color: Color(0xFF10B981),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        req.playerName,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w900,
                          color: AppTheme.navyBlue,
                        ),
                      ),
                      Text(
                        req.location.isNotEmpty
                            ? '${req.topic} • ${req.location}'
                            : req.topic,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppTheme.slateBlue,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (focusText.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFF86EFAC)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.format_quote_rounded,
                      size: 15,
                      color: Color(0xFF10B981),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        focusText,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF065F46),
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (drillText.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.iceBlue,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.fitness_center_rounded,
                      size: 11,
                      color: AppTheme.electricBlue,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        drillText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.electricBlue,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            HexgenButton(
              text: 'VIEW PUBLISHED FEEDBACK',
              isOutlined: true,
              height: 38,
              fontSize: 10.5,
              onPressed: () => _openRequestFeedbackStudio(req),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState({required IconData icon, required String title, required String subtitle, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 36),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.1), shape: BoxShape.circle),
            child: Icon(icon, size: 32, color: color),
          ),
          const SizedBox(height: 12),
          Text(title, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w900, color: AppTheme.navyBlue)),
          const SizedBox(height: 4),
          Text(subtitle, style: const TextStyle(fontSize: 11.5, color: AppTheme.slateBlue)),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // PAGE 1: SQUAD & ATHLETES (Cohort Level Batches + Roster)
  // ═══════════════════════════════════════════════════════════════════════════
  Widget _buildAthletesPage() {
    return Column(
      children: [
        // Sub-toggle: Training Squads vs Athletes Roster
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(23),
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Container(
                height: 44,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(23),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.85), width: 1.2),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF1C3E78).withValues(alpha: 0.06),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _squadSubTab = 0),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          decoration: BoxDecoration(
                            gradient: _squadSubTab == 0 ? AppTheme.primaryCtaGradient : null,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: _squadSubTab == 0
                                ? [
                                    BoxShadow(
                                      color: AppTheme.electricBlue.withValues(alpha: 0.35),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Center(
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.groups_rounded,
                                  size: 15,
                                  color: _squadSubTab == 0 ? Colors.white : AppTheme.navyBlue,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'TRAINING SQUADS (${_demoState.squadGroups.length})',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.3,
                                    color: _squadSubTab == 0 ? Colors.white : AppTheme.navyBlue,
                                    fontFamily: 'Roboto',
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
                        onTap: () => setState(() => _squadSubTab = 1),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          decoration: BoxDecoration(
                            gradient: _squadSubTab == 1 ? AppTheme.primaryCtaGradient : null,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: _squadSubTab == 1
                                ? [
                                    BoxShadow(
                                      color: AppTheme.electricBlue.withValues(alpha: 0.35),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Center(
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.person_search_rounded,
                                  size: 15,
                                  color: _squadSubTab == 1 ? Colors.white : AppTheme.navyBlue,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'ATHLETES ROSTER (${_demoState.athletes.length})',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.3,
                                    color: _squadSubTab == 1 ? Colors.white : AppTheme.navyBlue,
                                    fontFamily: 'Roboto',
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
            ),
          ),
        ),

        Expanded(
          child: _squadSubTab == 0 ? _buildSquadGroupsView() : _buildAthletesRosterView(),
        ),
      ],
    );
  }

  // ── Training Squad Cohorts View (Filtered by Level) ────────────────────────
  Widget _buildSquadGroupsView() {
    final allSquads = _demoState.squadGroups;
    var filtered = allSquads;
    if (_selectedSquadLevelFilter != 'ALL') {
      filtered = filtered.where((s) => s.level == _selectedSquadLevelFilter).toList();
    }

    const levels = [
      {'key': 'ALL', 'label': '⚡ All Cohorts'},
      {'key': 'Master Athlete', 'label': '🌟 Master Level'},
      {'key': 'Pro Athlete', 'label': '🎯 Pro Level'},
      {'key': 'Emerging Athlete', 'label': '🌱 Emerging'},
    ];

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
      children: [
        // Action Hero Banner for Squad Cohorts (Exact Style as Player Booking Tab)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0038B8), Color(0xFF0057FF), Color(0xFF00D4FF)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: AppTheme.electricBlue.withValues(alpha: 0.35),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '⚡ ${allSquads.length} TIER-CALIBRATED COHORTS',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Manage Squad Batches',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Group athletes by level & manage coaching cohorts.',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 12),
                    GestureDetector(
                      onTap: () => _openCreateSquadSheet(),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.1),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Text(
                          '+ Create Squad Batch ⚡',
                          style: TextStyle(
                            color: AppTheme.electricBlue,
                            fontWeight: FontWeight.w900,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: Text(
                    '👥',
                    style: TextStyle(fontSize: 40),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Level Filter Chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: levels.map((lvl) {
              final isSel = _selectedSquadLevelFilter == lvl['key'];
              return GestureDetector(
                onTap: () => setState(() => _selectedSquadLevelFilter = lvl['key']!),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                  decoration: BoxDecoration(
                    gradient: isSel ? AppTheme.primaryCtaGradient : null,
                    color: isSel ? null : Colors.white.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(20),
                    border: isSel ? null : Border.all(color: Colors.white.withValues(alpha: 0.85), width: 1.2),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF1C3E78).withValues(alpha: isSel ? 0.2 : 0.04),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Text(
                    lvl['label']!,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
                      color: isSel ? Colors.white : AppTheme.navyBlue,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),

        if (filtered.isEmpty)
          _buildEmptyState(
            icon: Icons.groups_outlined,
            title: 'No Squads at this Level',
            subtitle: 'Create a new training cohort with "+ CREATE SQUAD BATCH".',
            color: AppTheme.electricBlue,
          )
        else
          ...filtered.map((squad) => _buildHighClaritySquadCard(squad)),
      ],
    );
  }

  Widget _buildHighClaritySquadCard(SquadGroupModel group) {
    // Look up athletes in this squad
    final squadAthletes = _demoState.athletes
        .where((a) => group.athleteIds.contains(a.id))
        .toList();

    HexgenBadgeVariant levelVariant;
    if (group.level.contains('Master')) {
      levelVariant = HexgenBadgeVariant.volt;
    } else if (group.level.contains('Pro')) {
      levelVariant = HexgenBadgeVariant.primary;
    } else {
      levelVariant = HexgenBadgeVariant.gold;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: HexgenCard(
        hasGlow: true,
        hasTopAccent: group.level.contains('Master'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Badge Row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                HexgenBadge(
                  label: group.level.toUpperCase(),
                  variant: levelVariant,
                  fontSize: 9,
                ),
                HexgenBadge(
                  label: group.category.toUpperCase(),
                  variant: HexgenBadgeVariant.primary,
                  fontSize: 8.5,
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Squad Name & Academy
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppTheme.electricBlue.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.electricBlue.withValues(alpha: 0.2)),
                  ),
                  child: const Icon(Icons.sports_cricket_rounded, color: AppTheme.electricBlue, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        group.name,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.navyBlue,
                          fontFamily: 'Roboto',
                        ),
                      ),
                      Text(
                        '${group.academy} • ${group.athleteIds.length} Athletes',
                        style: const TextStyle(fontSize: 11, color: AppTheme.slateBlue, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Enrolled Athletes Avatar Stack & Names
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.cardBorderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'ENROLLED ATHLETES',
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.slateBlue,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      // Avatars overlap
                      SizedBox(
                        height: 28,
                        width: (squadAthletes.length * 20.0 + 10.0).clamp(28.0, 100.0),
                        child: Stack(
                          children: squadAthletes.asMap().entries.map((entry) {
                            final idx = entry.key;
                            final a = entry.value;
                            return Positioned(
                              left: idx * 18.0,
                              child: Container(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white, width: 2),
                                ),
                                child: CircleAvatar(
                                  radius: 12,
                                  backgroundImage: NetworkImage(a.avatar),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          squadAthletes.map((a) => a.name.split(' ').first).join(', '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.navyBlue,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Focus Drill & Avg Speed strip
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.iceBlue,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFD6E8FD)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.fitness_center_rounded, size: 14, color: AppTheme.electricBlue),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Drill: ${group.focusDrill}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.navyBlue,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.speed_rounded, size: 12, color: AppTheme.electricBlue),
                        const SizedBox(width: 3),
                        Text(
                          group.avgSpeed,
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                            color: AppTheme.navyBlue,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Squad Management Actions (Pure Squad Management)
            Row(
              children: [
                Expanded(
                  child: HexgenButton(
                    text: 'EDIT SQUAD ✏️',
                    icon: Icons.edit_note_rounded,
                    height: 38,
                    fontSize: 10.5,
                    onPressed: () => _openCreateSquadSheet(existingSquad: group),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: () {
                    showDialog(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        backgroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                        title: const Text(
                          'Delete Squad Cohort?',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppTheme.navyBlue),
                        ),
                        content: Text(
                          'Are you sure you want to remove "${group.name}"? Athletes will remain in your academy roster.',
                          style: const TextStyle(fontSize: 12, color: AppTheme.slateBlue),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text('Cancel', style: TextStyle(color: AppTheme.slateBlue, fontWeight: FontWeight.w600)),
                          ),
                          TextButton(
                            onPressed: () {
                              _demoState.deleteSquadGroup(group.id);
                              Navigator.pop(ctx);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Squad "${group.name}" deleted.'),
                                  backgroundColor: AppTheme.navyBlue,
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            },
                            child: const Text('Delete', style: TextStyle(color: Color(0xFFEF4444), fontWeight: FontWeight.w700)),
                          ),
                        ],
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    height: 38,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEE2E2),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFECACA)),
                    ),
                    child: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444), size: 18),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ── Athletes Roster View (Academy Roster) ──────────────────────────────────
  Widget _buildAthletesRosterView() {
    final allAthletes = _demoState.athletes;
    final search = _searchCtrl.text.trim().toLowerCase();

    var filtered = allAthletes.where((a) {
      if (search.isEmpty) return true;
      return a.name.toLowerCase().contains(search) ||
          a.id.toLowerCase().contains(search) ||
          a.academy.toLowerCase().contains(search) ||
          a.location.toLowerCase().contains(search) ||
          a.role.toLowerCase().contains(search);
    }).toList();

    if (_selectedAcademyFilter != 'ALL') {
      filtered = filtered.where((a) => a.academy == _selectedAcademyFilter).toList();
    }

    final Map<String, List<AthleteModel>> grouped = {};
    for (var a in filtered) {
      grouped.putIfAbsent(a.academy, () => []).add(a);
    }

    final academies = _demoState.academies;

    return Column(
      children: [
        // ── 1. Search Field ──────────────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.85), width: 1.2),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF1C3E78).withValues(alpha: 0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (value) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search athletes by name, ID, or city...',
                    hintStyle: const TextStyle(color: AppTheme.slateBlue, fontSize: 13),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: AppTheme.electricBlue,
                      size: 20,
                    ),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.person_add_rounded, color: AppTheme.electricBlue, size: 20),
                      onPressed: _openAddPlayerSheet,
                    ),
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    border: InputBorder.none,
                  ),
                ),
              ),
            ),
          ),
        ),

        // ── 2. Interactive Academy Filter Pills ───────────────────────────────
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                _buildAcademyFilterPill('ALL', '🏆 All Academies (${allAthletes.length})'),
                ...academies.map((ac) => _buildAcademyFilterPill(ac, '🏏 $ac')),
              ],
            ),
          ),
        ),

        // ── 3. Athletes List ─────────────────────────────────────────────────
        Expanded(
          child: grouped.isEmpty
              ? const Center(
                  child: Text('No athletes match your search.', style: TextStyle(fontSize: 12, color: AppTheme.slateBlue)),
                )
              : ListView.builder(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 120),
                  itemCount: grouped.keys.length,
                  itemBuilder: (ctx, i) {
                    final academyName = grouped.keys.elementAt(i);
                    final roster = grouped[academyName]!;

                    return Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Academy Header
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                            child: Row(
                              children: [
                                const Icon(Icons.school_rounded, size: 14, color: AppTheme.electricBlue),
                                const SizedBox(width: 6),
                                Text(
                                  academyName.toUpperCase(),
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w900,
                                    color: AppTheme.navyBlue,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  '${roster.length} ATHLETES',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.electricBlue,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          ...roster.map((athlete) => _buildHighClarityAthleteCard(athlete)),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildAcademyFilterPill(String value, String label) {
    final isSelected = _selectedAcademyFilter == value;
    return GestureDetector(
      onTap: () => setState(() => _selectedAcademyFilter = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          gradient: isSelected ? AppTheme.primaryCtaGradient : null,
          color: isSelected ? null : Colors.white.withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(20),
          border: isSelected
              ? null
              : Border.all(color: Colors.white.withValues(alpha: 0.85), width: 1.2),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppTheme.electricBlue.withValues(alpha: 0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ]
              : [
                  BoxShadow(
                    color: const Color(0xFF1C3E78).withValues(alpha: 0.05),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            color: isSelected ? Colors.white : AppTheme.navyBlue,
          ),
        ),
      ),
    );
  }

  Widget _buildHighClarityAthleteCard(AthleteModel athlete) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      child: HexgenCard(
        hasGlow: true,
        onTap: () => _openAthleteSessions(athlete),
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundImage: NetworkImage(athlete.avatar),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            athlete.name,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w900,
                              color: AppTheme.navyBlue,
                              fontFamily: 'Roboto',
                            ),
                          ),
                          const SizedBox(width: 6),
                          HexgenBadge(
                            label: athlete.level,
                            variant: HexgenBadgeVariant.volt,
                            fontSize: 8.5,
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${athlete.role} • ${athlete.id}',
                        style: const TextStyle(fontSize: 11.5, color: AppTheme.slateBlue, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          const Icon(Icons.location_on_outlined, size: 12, color: AppTheme.slateBlue),
                          const SizedBox(width: 3),
                          Text(
                            athlete.location,
                            style: const TextStyle(fontSize: 11, color: AppTheme.slateBlue),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_ios_rounded, color: AppTheme.electricBlue, size: 16),
              ],
            ),
            const SizedBox(height: 10),
            // Telemetry Snapshot Bar Inside Athlete Card
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppTheme.iceBlue,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFD6E8FD)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _athleteMiniStat('SESSIONS', athlete.sessions, Icons.videocam_rounded),
                  _athleteMiniStat('AVG SPEED', athlete.avgSpeed, Icons.speed_rounded),
                  _athleteMiniStat('LAST ACTIVE', athlete.lastActive, Icons.history_rounded),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _athleteMiniStat(String label, String value, IconData icon) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: AppTheme.electricBlue),
        const SizedBox(width: 4),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w800, color: AppTheme.slateBlue)),
            Text(value, style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: AppTheme.navyBlue)),
          ],
        ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // PAGE 2: DRILLS (Practice Prescription & YouTube Video Integration)
  // ═══════════════════════════════════════════════════════════════════════════
  Widget _buildDrillsPage() {
    final allDrills = _demoState.drillsLibrary;

    var filtered = allDrills;
    if (_selectedDrillsCategoryFilter != 'ALL') {
      filtered = filtered.where((d) => d.category.toUpperCase().contains(_selectedDrillsCategoryFilter)).toList();
    }

    const categories = [
      {'key': 'ALL', 'label': '⚡ All Drills'},
      {'key': 'BATTING', 'label': '🏏 Batting'},
      {'key': 'PACE', 'label': '⚡ Pace & Seam'},
      {'key': 'SPIN', 'label': '🔄 Spin & Turn'},
      {'key': 'KINETIC', 'label': '🧬 Kinetic Chain'},
    ];

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
      children: [
        // Create Drill Action Banner (Exact Style as Player Booking Tab)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF0038B8), Color(0xFF0057FF), Color(0xFF00D4FF)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: AppTheme.electricBlue.withValues(alpha: 0.35),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '⚡ ${allDrills.length} YOUTUBE DRILLS READY',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Prescribe Technical Drills',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Assign video practice sets directly to squads or athletes.',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 12),
                    GestureDetector(
                      onTap: () => _openDispatchDrillSheet(),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.1),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Text(
                          '+ Create Custom Drill ⚡',
                          style: TextStyle(
                            color: AppTheme.electricBlue,
                            fontWeight: FontWeight.w900,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: Text(
                    '🎯',
                    style: TextStyle(fontSize: 40),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Category Filter Chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: categories.map((cat) {
              final isSel = _selectedDrillsCategoryFilter == cat['key'];
              return GestureDetector(
                onTap: () => setState(() => _selectedDrillsCategoryFilter = cat['key']!),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                  decoration: BoxDecoration(
                    gradient: isSel ? AppTheme.primaryCtaGradient : null,
                    color: isSel ? null : Colors.white.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(20),
                    border: isSel ? null : Border.all(color: Colors.white.withValues(alpha: 0.85), width: 1.2),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF1C3E78).withValues(alpha: isSel ? 0.2 : 0.04),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Text(
                    cat['label']!,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: isSel ? FontWeight.w800 : FontWeight.w600,
                      color: isSel ? Colors.white : AppTheme.navyBlue,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),

        ...filtered.map((drill) {
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            child: HexgenCard(
              hasGlow: true,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppTheme.electricBlue.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppTheme.electricBlue.withValues(alpha: 0.2)),
                        ),
                        child: const Icon(Icons.fitness_center_rounded, color: AppTheme.electricBlue, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    drill.title,
                                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: AppTheme.navyBlue),
                                  ),
                                ),
                                HexgenBadge(
                                  label: drill.level,
                                  variant: drill.level.contains('Master')
                                      ? HexgenBadgeVariant.volt
                                      : (drill.level.contains('Pro') ? HexgenBadgeVariant.primary : HexgenBadgeVariant.gold),
                                  fontSize: 8,
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${drill.reps} • ${drill.category}',
                              style: const TextStyle(fontSize: 11, color: AppTheme.electricBlue, fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  Text(
                    drill.description,
                    style: const TextStyle(fontSize: 11.5, color: AppTheme.slateBlue, height: 1.3),
                  ),
                  const SizedBox(height: 10),

                  // YouTube Video Tutorial Reference Chip
                  if (drill.youtubeUrl != null && drill.youtubeUrl!.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFFFECACA)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.smart_display_rounded, size: 16, color: Color(0xFFDC2626)),
                          const SizedBox(width: 6),
                          const Expanded(
                            child: Text(
                              'YouTube Reference Tutorial Attached',
                              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFF991B1B)),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFDC2626),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              'WATCH',
                              style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w900, color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // Action Buttons: Dispatch to Squad vs Assign to Athlete
                  Row(
                    children: [
                      Expanded(
                        child: HexgenButton(
                          text: 'TO SQUAD 👥',
                          icon: Icons.groups_rounded,
                          height: 36,
                          fontSize: 10,
                          onPressed: () => _openDispatchDrillSheet(drill: drill, initialDispatchType: 0),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: HexgenButton(
                          text: 'TO ATHLETE 👤',
                          icon: Icons.person_rounded,
                          isOutlined: true,
                          height: 36,
                          fontSize: 10,
                          onPressed: () => _openDispatchDrillSheet(drill: drill, initialDispatchType: 1),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildPartiallyApprovedBanner() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          Row(
            children: [
              Icon(Icons.hourglass_top_rounded, size: 18, color: Color(0xFFD97706)),
              SizedBox(width: 8),
              Text(
                'ACCOUNT PARTIALLY APPROVED',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.4,
                  color: Color(0xFF92400E),
                ),
              ),
            ],
          ),
          SizedBox(height: 6),
          Text(
            'Your account is partially approved by Admin. Please complete your Coaching Profile (Bio, Philosophy, Availability & Fee Packages) below to request full activation of your Live Review Queue & Athlete Squads.',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: Color(0xFF78350F),
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // PAGE 3: COACH PROFILE & CREDENTIALS (Cloud Synced + Coach Editable)
  // ═══════════════════════════════════════════════════════════════════════════
  Widget _buildProfilePage() {
    final pendingCount = _reviewRequests.where((r) => r.isPending).length;
    final publishedCount = _reviewRequests.where((r) => r.isPublished).length;
    final specs = _profile.effectiveSpecializations;
    final hasCloudImage = _profile.profileImageUrl != null &&
        _profile.profileImageUrl!.trim().isNotEmpty;

    final expText = _profile.experienceYears != null
        ? '${_profile.experienceYears} Yrs'
        : '—';
    final ratingText =
        (_profile.averageRating != null && _profile.averageRating! > 0)
            ? '${_profile.averageRating!.toStringAsFixed(1)}★'
            : '—';

    return RefreshIndicator(
      onRefresh: _loadCoachProfile,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
        children: [
          if (_isRestrictedProfileMode) _buildPartiallyApprovedBanner(),
          // ── 1. Header Hero Card (Real Cloud + Coach-Edited Fields) ─────────
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppTheme.cardBorderColor),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.navyBlue.withValues(alpha: 0.05),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                // Cover banner
                Container(
                  height: 96,
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF0B1F3A), Color(0xFF0057FF), Color(0xFF00C2FF)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Stack(
                    children: [
                      if (_loadingProfile)
                        const Positioned(
                          top: 12,
                          left: 14,
                          child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      Positioned(
                        top: 10,
                        right: 12,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            InkWell(
                              onTap: () => _pickAndUploadProfileImage(isCover: true),
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.25),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Row(
                                  children: [
                                    Icon(Icons.photo_camera_rounded,
                                        size: 12, color: Colors.white),
                                    SizedBox(width: 4),
                                    Text(
                                      'COVER',
                                      style: TextStyle(
                                        fontSize: 8.5,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                        letterSpacing: 0.4,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                _profile.isCloudSynced
                                    ? 'CLOUD SYNCED'
                                    : 'LOCAL PROFILE',
                                style: const TextStyle(
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // Avatar overlapping banner
                Transform.translate(
                  offset: const Offset(0, -32),
                  child: Column(
                    children: [
                      GestureDetector(
                        onTap: () => _pickAndUploadProfileImage(isCover: false),
                        child: Stack(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                border: Border.all(
                                    color: AppTheme.electricBlue, width: 2.5),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.1),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: CircleAvatar(
                                radius: 36,
                                backgroundColor: AppTheme.iceBlue,
                                backgroundImage: hasCloudImage
                                    ? NetworkImage(_profile.profileImageUrl!)
                                    : null,
                                child: !hasCloudImage
                                    ? Text(
                                        _profile.effectiveName.isNotEmpty
                                            ? _profile.effectiveName[0]
                                                .toUpperCase()
                                            : 'C',
                                        style: const TextStyle(
                                          fontSize: 26,
                                          fontWeight: FontWeight.w900,
                                          color: AppTheme.electricBlue,
                                        ),
                                      )
                                    : null,
                              ),
                            ),
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: Container(
                                padding: const EdgeInsets.all(5),
                                decoration: const BoxDecoration(
                                  color: AppTheme.electricBlue,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black26,
                                      blurRadius: 4,
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.camera_alt_rounded,
                                  size: 13,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),

                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: Text(
                                _profile.effectiveName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.navyBlue,
                                  fontFamily: 'Roboto',
                                ),
                              ),
                            ),
                            if (_profile.isCloudSynced) ...[
                              const SizedBox(width: 6),
                              const Icon(Icons.verified_rounded, color: AppTheme.electricBlue, size: 18),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 3),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Text(
                          _profile.academyName.trim().isNotEmpty
                              ? 'ID: ${_profile.shortIdLabel} • ${_profile.academyName}'
                              : 'ID: ${_profile.shortIdLabel}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.slateBlue,
                          ),
                        ),
                      ),
                      if (_profile.phone.trim().isNotEmpty ||
                          _profile.email.trim().isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Text(
                            [
                              if (_profile.phone.trim().isNotEmpty)
                                _profile.phone.trim(),
                              if (_profile.email.trim().isNotEmpty)
                                _profile.email.trim(),
                            ].join(' • '),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: AppTheme.slateBlue,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),

                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Text(
                          _profile.tagline.trim().isNotEmpty
                              ? _profile.tagline
                              : (_profile.cloudSpecialization.trim().isNotEmpty
                                  ? _profile.cloudSpecialization
                                  : 'Tap Edit Profile to add your headline, academy & certifications.'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: _profile.tagline.trim().isNotEmpty ||
                                    _profile.cloudSpecialization.trim().isNotEmpty
                                ? AppTheme.navyBlue
                                : AppTheme.slateBlue,
                            height: 1.4,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      if (_profile.certifications.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Wrap(
                            alignment: WrapAlignment.center,
                            spacing: 6,
                            runSpacing: 6,
                            children: _profile.certifications
                                .map(
                                  (cert) => HexgenBadge(
                                    label: cert.toUpperCase(),
                                    variant: HexgenBadgeVariant.primary,
                                    fontSize: 8.5,
                                  ),
                                )
                                .toList(),
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: HexgenButton(
                          text: 'EDIT PROFILE & BIO',
                          icon: Icons.edit_rounded,
                          isOutlined: true,
                          height: 38,
                          fontSize: 11,
                          onPressed: () async {
                            final updated = await showEditAboutCoachSheet(context, _profile);
                            if (updated != null) {
                              await _saveUpdatedProfile(updated, syncToCloud: true);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Real Career & Live Queue Stats Strip
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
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
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildCareerStat(expText, 'Experience'),
                _careerDivider(),
                _buildCareerStat('$pendingCount', 'Pending'),
                _careerDivider(),
                _buildCareerStat(ratingText, 'Rating'),
                _careerDivider(),
                _buildCareerStat('$publishedCount', 'Reviews'),
              ],
            ),
          ),
          const SizedBox(height: 14),

          if (_profile.hasAdminNotice) ...[
            _buildAdminStatusNoticeCard(),
            const SizedBox(height: 14),
          ],

          // ── 2. About Coach (Editable) ──────────────────────────────────────
          HexgenCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.person_pin_rounded, color: AppTheme.electricBlue, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'About ${_profile.effectiveName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.navyBlue,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () async {
                        final updated = await showEditAboutCoachSheet(context, _profile);
                        if (updated != null) {
                          await _saveUpdatedProfile(updated, syncToCloud: true);
                        }
                      },
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      icon: const Icon(Icons.edit_rounded, size: 14),
                      label: Text(
                        _profile.aboutBio.trim().isEmpty ? 'FILL' : 'EDIT',
                        style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  _profile.aboutBio.trim().isNotEmpty
                      ? _profile.aboutBio
                      : 'No bio added yet. Tap Fill to share your coaching background and philosophy.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: _profile.aboutBio.trim().isNotEmpty
                        ? AppTheme.navyBlue
                        : AppTheme.slateBlue,
                    height: 1.45,
                    fontWeight: FontWeight.w400,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'BIOMECHANICAL SPECIALIZATIONS',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppTheme.slateBlue, letterSpacing: 0.5),
                ),
                const SizedBox(height: 8),
                if (specs.isNotEmpty)
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: specs.map((s) => _SpecChip(s)).toList(),
                  )
                else
                  const Text(
                    'No specializations added yet.',
                    style: TextStyle(fontSize: 11, color: AppTheme.slateBlue),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // ── 3. About the Sessions (Editable) ───────────────────────────────
          HexgenCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.menu_book_rounded, color: AppTheme.electricBlue, size: 18),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'About the Sessions 📖',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.navyBlue,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () async {
                        final updated = await showEditSessionInfoSheet(context, _profile);
                        if (updated != null) {
                          await _saveUpdatedProfile(
                            updated,
                            syncToCloud: true,
                            syncSessions: true,
                          );
                        }
                      },
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      icon: const Icon(Icons.edit_rounded, size: 14),
                      label: Text(
                        _profile.availability.trim().isEmpty ? 'FILL' : 'EDIT',
                        style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _buildSessionRow(
                  Icons.calendar_month_rounded,
                  'Availability',
                  _profile.availability.trim().isNotEmpty
                      ? _profile.availability
                      : 'Not set — tap Fill to add your coaching schedule',
                ),
                const Divider(height: 18, color: AppTheme.cardBorderColor),
                _buildSessionRow(
                  Icons.group_rounded,
                  'Target Athletes',
                  _profile.targetAthletes.trim().isNotEmpty
                      ? _profile.targetAthletes
                      : 'Not set',
                ),
                const Divider(height: 18, color: AppTheme.cardBorderColor),
                _buildSessionRow(
                  Icons.video_camera_front_rounded,
                  'Session Formats',
                  _profile.sessionFormats.trim().isNotEmpty
                      ? _profile.sessionFormats
                      : 'Not set',
                ),
                const Divider(height: 18, color: AppTheme.cardBorderColor),
                _buildSessionRow(
                  Icons.location_on_rounded,
                  'Coaching Locations',
                  _profile.coachingLocations.trim().isNotEmpty
                      ? _profile.coachingLocations
                      : 'Not set',
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // ── 4. Fee & Packages (Editable) ───────────────────────────────────
          HexgenCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.payments_rounded, color: Color(0xFF10B981), size: 18),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Fee & Packages 💸',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.navyBlue,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () async {
                        final updated = await showEditFeePackageSheet(context, _profile);
                        if (updated != null) {
                          await _saveUpdatedProfile(
                            updated,
                            syncToCloud: true,
                            syncFeePackages: true,
                          );
                        }
                      },
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      icon: const Icon(Icons.add_rounded, size: 16),
                      label: const Text(
                        'ADD',
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_profile.feePackages.isEmpty)
                  const Text(
                    'No fee packages added yet. Tap Add to configure your review & coaching fees.',
                    style: TextStyle(fontSize: 11.5, color: AppTheme.slateBlue, height: 1.35),
                  )
                else
                  ..._profile.feePackages.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final pkg = entry.value;
                    return Padding(
                      padding: EdgeInsets.only(
                        bottom: idx == _profile.feePackages.length - 1 ? 0 : 10,
                      ),
                      child: GestureDetector(
                        onTap: () async {
                          final updated = await showEditFeePackageSheet(
                            context,
                            _profile,
                            editIndex: idx,
                          );
                          if (updated != null) {
                            await _saveUpdatedProfile(
                              updated,
                              syncToCloud: true,
                              syncFeePackages: true,
                            );
                          }
                        },
                        child: _buildPackageCard(
                          title: pkg.title,
                          tag: pkg.tag,
                          price: pkg.price,
                          features: pkg.features,
                          isHighlighted: pkg.isHighlighted,
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // ── 5. Awards & Recognitions (Editable) ────────────────────────────
          HexgenCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.school_rounded, color: Color(0xFFF59E0B), size: 18),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Awards & Recognitions 🎓',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.navyBlue,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () async {
                        final updated = await showEditAwardsSheet(context, _profile);
                        if (updated != null) {
                          await _saveUpdatedProfile(
                            updated,
                            syncToCloud: true,
                            syncAwards: true,
                          );
                        }
                      },
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      icon: const Icon(Icons.edit_rounded, size: 14),
                      label: Text(
                        _profile.awards.isEmpty ? 'FILL' : 'EDIT',
                        style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_profile.awards.isEmpty)
                  const Text(
                    'No awards or certifications added yet. Tap Fill to list your achievements.',
                    style: TextStyle(fontSize: 11.5, color: AppTheme.slateBlue, height: 1.35),
                  )
                else
                  ..._profile.awards.map(_buildAwardItem),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // ── 6. Retainer Pass & Subscription Quota ──────────────────────────
          _buildRetainerSubscriptionCard(),
          const SizedBox(height: 14),

          // ── 7. Assigned Franchise Arenas ───────────────────────────────────
          _buildAssignedArenasCard(),
          const SizedBox(height: 10),

          Text(
            _accessToken != null && _accessToken!.isNotEmpty
                ? 'Signed in with Coach JWT • Profile, sessions, fees & awards sync to cloud.'
                : (_profile.isCloudSynced
                    ? 'Cloud identity synced • Sign in with Mobile + PIN to sync profile edits to cloud.'
                    : 'Profile details are saved on this device for this coach ID.'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 10.5, color: AppTheme.slateBlue),
          ),
          const SizedBox(height: 16),

          // DIRECT LOG OUT BUTTON
          Container(
            width: double.infinity,
            height: 48,
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFFECACA), width: 1.2),
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                onTap: _logout,
                borderRadius: BorderRadius.circular(14),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.logout_rounded, color: Color(0xFFEF4444), size: 18),
                    SizedBox(width: 8),
                    Text(
                      'LOG OUT OF COACH PORTAL',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFEF4444),
                        letterSpacing: 0.4,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAdminStatusNoticeCard() {
    final status = _profile.accountStatus.trim().toUpperCase();
    final isDisabled = status == 'DISABLED';
    final isRejected = status == 'REJECTED';
    final isOnHold = status == 'ON_HOLD';
    final isPending = status == 'PENDING_VERIFICATION';
    final isRed = isDisabled || isRejected;

    final Color bg = isRed
        ? const Color(0xFFFEF2F2)
        : (isOnHold ? const Color(0xFFFFFBEB) : AppTheme.iceBlue);
    final Color border = isRed
        ? const Color(0xFFFECACA)
        : (isOnHold ? const Color(0xFFFDE68A) : AppTheme.lightBlue);
    final Color accent = isRed
        ? const Color(0xFFDC2626)
        : (isOnHold ? const Color(0xFFD97706) : AppTheme.electricBlue);
    final String statusLabel = isDisabled
        ? 'ACCOUNT DISABLED'
        : isRejected
            ? 'APPLICATION REJECTED'
            : isOnHold
                ? 'ON HOLD — ACTION REQUIRED'
                : (isPending ? 'PENDING VERIFICATION' : 'ADMIN NOTICE');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(
                isDisabled
                    ? Icons.block_rounded
                    : (isRejected
                        ? Icons.cancel_rounded
                        : (isOnHold
                            ? Icons.pause_circle_filled_rounded
                            : Icons.info_outline_rounded)),
                size: 18,
                color: accent,
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: border),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.4,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
          if (_profile.missingInfoNote != null &&
              _profile.missingInfoNote!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Admin Request: ${_profile.missingInfoNote!.trim()}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppTheme.navyBlue,
                height: 1.35,
              ),
            ),
          ],
          if (_profile.rejectionReason != null &&
              _profile.rejectionReason!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Reason: ${_profile.rejectionReason!.trim()}',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Color(0xFF991B1B),
                height: 1.35,
              ),
            ),
            if (_profile.rejectedBy != null &&
                _profile.rejectedBy!.trim().isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                'Reviewed by ${_profile.rejectedBy!.trim()}',
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.slateBlue,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildRetainerSubscriptionCard() {
    final hasInfo = _profile.hasSubscriptionInfo;
    final subStatus = _profile.subscriptionStatus.trim().toUpperCase();
    final Color statusBg;
    final Color statusFg;
    final Color statusBorder;

    if (subStatus == 'ACTIVE') {
      statusBg = const Color(0xFFECFDF5);
      statusFg = const Color(0xFF047857);
      statusBorder = const Color(0xFFA7F3D0);
    } else if (subStatus.contains('EXPIRING')) {
      statusBg = const Color(0xFFFFFBEB);
      statusFg = const Color(0xFFB45309);
      statusBorder = const Color(0xFFFDE68A);
    } else if (subStatus == 'EXPIRED') {
      statusBg = const Color(0xFFFEF2F2);
      statusFg = const Color(0xFFB91C1C);
      statusBorder = const Color(0xFFFECACA);
    } else {
      statusBg = AppTheme.iceBlue;
      statusFg = AppTheme.electricBlue;
      statusBorder = AppTheme.lightBlue;
    }

    return HexgenCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.workspace_premium_rounded,
                  color: AppTheme.electricBlue, size: 18),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Retainer Pass & Quota',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.navyBlue,
                  ),
                ),
              ),
              if (subStatus.isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: statusBorder),
                  ),
                  child: Text(
                    subStatus,
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.4,
                      color: statusFg,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (!hasInfo)
            const Text(
              'Retainer plan, expiry, and remaining review quota from HexGen Admin will appear here once synced.',
              style: TextStyle(
                fontSize: 11.5,
                color: AppTheme.slateBlue,
                height: 1.35,
              ),
            )
          else ...[
            if (_profile.subscriptionPlan.trim().isNotEmpty)
              Text(
                _profile.subscriptionPlan.trim(),
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.navyBlue,
                ),
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (_profile.sessionsRemaining != null)
                  _subMetricChip(
                    icon: Icons.bolt_rounded,
                    label: '${_profile.sessionsRemaining} Reviews Left',
                    accent: const Color(0xFF047857),
                    bg: const Color(0xFFECFDF5),
                  ),
                if (_profile.subscriptionExpiresOn.trim().isNotEmpty)
                  _subMetricChip(
                    icon: Icons.event_available_rounded,
                    label: 'Valid till ${_profile.subscriptionExpiresOn.trim()}',
                    accent: AppTheme.navyBlue,
                    bg: const Color(0xFFF8FAFC),
                  ),
                if (_profile.subscriptionPrice != null &&
                    _profile.subscriptionPrice! > 0)
                  _subMetricChip(
                    icon: Icons.currency_rupee_rounded,
                    label: '₹${_profile.subscriptionPrice} / Plan',
                    accent: AppTheme.electricBlue,
                    bg: AppTheme.iceBlue,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _subMetricChip({
    required IconData icon,
    required String label,
    required Color accent,
    required Color bg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.5, color: accent),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAssignedArenasCard() {
    final labels = _profile.effectiveAssignedArenaLabels;
    return HexgenCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.stadium_rounded,
                  color: AppTheme.electricBlue, size: 18),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Assigned Franchise Arenas',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.navyBlue,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (labels.isEmpty)
            const Text(
              'No franchise arenas assigned yet by HexGen Admin.',
              style: TextStyle(
                fontSize: 11.5,
                color: AppTheme.slateBlue,
                height: 1.35,
              ),
            )
          else if (_profile.assignedFranchises.isNotEmpty)
            Column(
              children: _profile.assignedFranchises.asMap().entries.map((entry) {
                final idx = entry.key;
                final f = entry.value;
                return Padding(
                  padding: EdgeInsets.only(
                    bottom: idx == _profile.assignedFranchises.length - 1 ? 0 : 8,
                  ),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.cardBorderColor),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.location_on_rounded,
                            size: 16, color: AppTheme.electricBlue),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                f.name.isNotEmpty ? f.name : f.id,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.navyBlue,
                                ),
                              ),
                              if (f.address.isNotEmpty || f.city.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    f.address.isNotEmpty ? f.address : f.city,
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      color: AppTheme.slateBlue,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            )
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: labels
                  .map(
                    (id) => HexgenBadge(
                      label: 'ARENA $id',
                      icon: Icons.location_on_rounded,
                      variant: HexgenBadgeVariant.primary,
                      fontSize: 9.5,
                    ),
                  )
                  .toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildSessionRow(IconData icon, String title, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 15, color: AppTheme.electricBlue),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppTheme.slateBlue),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: AppTheme.navyBlue, height: 1.3),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPackageCard({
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
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.navyBlue),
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
                  style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w700, color: Colors.white),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            price,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: isHighlighted ? AppTheme.electricBlue : AppTheme.navyBlue,
            ),
          ),
          const SizedBox(height: 6),
          ...features.map((f) => Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Row(
                  children: [
                    Icon(Icons.check_circle_rounded, size: 11, color: isHighlighted ? AppTheme.electricBlue : const Color(0xFF10B981)),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        f,
                        style: const TextStyle(fontSize: 10.5, color: AppTheme.slateBlue, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
              )),
        ],
      ),
    );
  }

  Widget _buildAwardItem(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('• ', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppTheme.electricBlue)),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: AppTheme.navyBlue, height: 1.3),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCareerStat(String value, String label) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: AppTheme.electricBlue, fontFamily: 'Roboto'),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: AppTheme.slateBlue),
        ),
      ],
    );
  }

  Widget _careerDivider() => Container(width: 1, height: 26, color: const Color(0xFFE2E8F0));

  // ── Bottom Navigation Bar (Identical to PlayerDashboardScreen) ─────────────
  Widget _buildNormalBottomNavBar() {
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 4, 16, 10),
        height: 64,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: BackdropFilter(
            filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.85),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF1C3E78).withValues(alpha: 0.08),
                    blurRadius: 18,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildNavItem(
                    index: 0,
                    label: 'Reviews',
                    icon: Icons.rate_review_outlined,
                    activeIcon: Icons.rate_review_rounded,
                  ),
                  _buildNavItem(
                    index: 1,
                    label: 'Players',
                    icon: Icons.people_outline_rounded,
                    activeIcon: Icons.people_rounded,
                  ),
                  _buildNavItem(
                    index: 2,
                    label: 'Profile',
                    icon: Icons.person_outline_rounded,
                    activeIcon: Icons.person_rounded,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required int index,
    required String label,
    required IconData icon,
    required IconData activeIcon,
  }) {
    final isRestricted = _isRestrictedProfileMode && index != 2;
    final effectiveTab = _isRestrictedProfileMode ? 2 : _currentIndex.clamp(0, 2);
    final isSelected = effectiveTab == index;

    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: isRestricted
            ? () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Account Partially Approved — Please complete your Coaching Profile below to unlock this tab.',
                    ),
                    backgroundColor: Color(0xFFD97706),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              }
            : () => setState(() => _currentIndex = index),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isRestricted
                  ? Icons.lock_outline_rounded
                  : (isSelected ? activeIcon : icon),
              size: 24,
              color: isRestricted
                  ? AppTheme.slateBlue.withValues(alpha: 0.45)
                  : (isSelected ? AppTheme.electricBlue : AppTheme.slateBlue),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isRestricted
                    ? AppTheme.slateBlue.withValues(alpha: 0.45)
                    : (isSelected ? AppTheme.electricBlue : AppTheme.slateBlue),
                letterSpacing: 0.1,
                fontFamily: 'Roboto',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SpecChip extends StatelessWidget {
  final String label;
  const _SpecChip(this.label);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppTheme.iceBlue,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.lightBlue),
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppTheme.electricBlue),
      ),
    );
  }
}
