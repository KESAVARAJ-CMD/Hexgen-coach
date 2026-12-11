import 'dart:async';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import '../../core/network/review_api.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/hexgen_colors.dart';
import '../../core/widgets/cyber_glass_backdrop.dart';
import '../../core/widgets/hexgen_badge.dart';
import '../../core/widgets/hexgen_button.dart';
import '../../core/widgets/hexgen_card.dart';
import '../../models/pose_data.dart';
import '../../models/u15_pose_telemetry.dart';
import '../../services/demo_state.dart';
import '../../widgets/session_video_stage.dart';

const String _sessionVideoAsset = 'assets/U15S125O3B1.mp4';

class CoachFeedbackStudioScreen extends StatefulWidget {
  final String requestId;
  final String athleteId;
  final String athleteName;
  final String sessionTitle;
  final String ballTitle;
  final Map<String, String> metrics;
  final String aiAlert;
  final List<String> aiSuggestions;
  final CoachReviewRequest? liveRequest;
  final ReviewApi? reviewApi;
  final Widget Function(BuildContext context, ReviewVideoPlayback playback)?
      videoPlayerBuilder;

  const CoachFeedbackStudioScreen({
    super.key,
    required this.requestId,
    required this.athleteId,
    required this.athleteName,
    required this.sessionTitle,
    required this.ballTitle,
    required this.metrics,
    this.aiAlert = 'Elbow dropped to 138° at impact (Ideal: 165°-175°). Leading arm dropped early.',
    this.aiSuggestions = const [
      'AI Biomechanics: Leading elbow dropped to 138° at impact. Elevate elbow pointing towards mid-off.',
      'AI Posture: Head shifted 10cm to off-side outside the line of ball.',
      'AI Footwork: Front foot heel landed slightly across, restricting follow-through arc.',
    ],
    this.liveRequest,
    this.reviewApi,
    this.videoPlayerBuilder,
  });

  @override
  State<CoachFeedbackStudioScreen> createState() => _CoachFeedbackStudioScreenState();
}

class _CoachFeedbackStudioScreenState extends State<CoachFeedbackStudioScreen> {
  // Star rating
  double _rating = 4.8;

  // Live API video & submission state
  bool _isSubmitting = false;
  bool _loadingVideo = false;
  ReviewVideoPlayback? _playback;
  String? _videoError;

  bool get _isLiveMode => widget.liveRequest != null && widget.reviewApi != null;
  bool get _isReadOnly => widget.liveRequest != null && !widget.liveRequest!.isPending;

  // Controllers
  late TextEditingController _strengthCtrl;
  late TextEditingController _focusCtrl;
  late TextEditingController _notesCtrl;

  // AI suggestions acceptance state
  final Set<int> _acceptedAiSuggestions = {};
  final Set<int> _skippedAiSuggestions = {};

  // ── Biomechanical Categories for Checklist ──
  final List<String> _postureCategories = ['ALL', 'STANCE', 'TRIGGER', 'HEAD', 'STRIDE', 'IMPACT', 'FINISH'];
  String _selectedCategory = 'ALL';

  // 6-Phase Comprehensive Biomechanical Posture Verification Matrix with detailed metadata
  final Map<String, Map<String, dynamic>> _postureVerification = {
    'INITIAL STANCE & GRIP': {
      'category': 'STANCE',
      'phase': 'Phase 01',
      'checkpoint': 'Base width, balance center & V-grip check',
      'status': 'CHECK',
      'reason': 'WIDE BASE',
    },
    'BACKLIFT & TRIGGER': {
      'category': 'TRIGGER',
      'phase': 'Phase 02',
      'checkpoint': 'Trigger movement timing & blade elevation',
      'status': 'OK',
      'reason': 'BALANCED',
    },
    'HEAD POSITION & EYE LINE': {
      'category': 'HEAD',
      'phase': 'Phase 03',
      'checkpoint': 'Head still over ball & level eye plane',
      'status': 'CHECK',
      'reason': 'FALLING OVER',
    },
    'STRIDE & WEIGHT TRANSFER': {
      'category': 'STRIDE',
      'phase': 'Phase 04',
      'checkpoint': 'Front heel plant, hip drive & stride length',
      'status': 'CHECK',
      'reason': 'UNSTABLE',
    },
    'IMPACT & BAT PATH': {
      'category': 'IMPACT',
      'phase': 'Phase 05',
      'checkpoint': 'Contact point under eyes & leading elbow height',
      'status': 'CHECK',
      'reason': 'DROPPING ELBOW',
    },
    'FOLLOW-THROUGH & FINISH': {
      'category': 'FINISH',
      'phase': 'Phase 06',
      'checkpoint': 'High elbow finish, shoulder torque & balance hold',
      'status': 'OK',
      'reason': 'HIGH ELBOW',
    },
  };

  final Map<String, List<String>> _reasonMatrix = {
    'INITIAL STANCE & GRIP': ['SQUARE', 'OPEN', 'WIDE BASE', 'TOO NARROW', 'V-GRIP ALIGNED'],
    'BACKLIFT & TRIGGER': ['BALANCED', 'EARLY', 'LATE', 'TOWARDS SLIPS', 'HIGH LIFT'],
    'HEAD POSITION & EYE LINE': ['STABLE', 'FALLING OVER', 'OFF-SIDE SHIFT', 'LOCKED OVER BALL'],
    'STRIDE & WEIGHT TRANSFER': ['CLEAN TRANSFER', 'STUCK', 'UNSTABLE', 'ACROSS LINE', 'SHORT STRIDE'],
    'IMPACT & BAT PATH': ['UNDER EYES', 'DROPPING ELBOW', 'EARLY ROTATION', 'VERTICAL BLADE', 'HARD HANDS'],
    'FOLLOW-THROUGH & FINISH': ['HIGH ELBOW', 'CHECKED', 'AROUND BODY', 'CONTROLLED', 'BOTTOM HAND DOMINANT'],
  };

  // Anatomical Mistake Joint Tags (Expanded Biomechanical Chain)
  final Map<String, String> _jointFlags = {
    'Head Position': 'WATCH',
    'Leading Elbow': 'FLAW',
    'Bottom Wrist': 'WATCH',
    'Front Knee Flexion': 'GOOD',
    'Back Foot Pivot': 'WATCH',
    'Shoulder Plane': 'GOOD',
    'Hip Rotation': 'GOOD',
    'Bat Face Presentation': 'WATCH',
  };

  // Complete 18-Shot Cricket Matrix
  final List<String> _shotMatrix = [
    "Straight Drive", "Cover Drive", "On Drive", "Square Cut", "Pull Shot", "Hook", "Sweep", "Defense", 
    "Scoop", "Switch Hit", "Flick", "Leg Glance", "Reverse Sweep", "Dil-Scoop", "Paddle Sweep", "Upper Cut", "Square Drive", "Slog Sweep"
  ];

  static const Map<String, String> _shotCues = {
    "Straight Drive": "Present full face of the bat beneath eye line; maintain vertical blade path.",
    "Cover Drive": "Keep leading elbow firmly elevated towards mid-off; stride towards pitch of ball.",
    "On Drive": "Ensure head stays over the ball; swing through mid-on with soft wrists.",
    "Square Cut": "Transfer weight onto back foot quickly; strike down from high hands.",
    "Pull Shot": "Roll wrists at impact point to keep ball down; pivot firmly on back foot.",
    "Hook": "Keep eyes level on top of the bounce; swivel shoulders completely.",
    "Sweep": "Get low on front knee; strike across the line with extended arms.",
    "Defense": "Soft hands beneath the eyes; drop ball at toes with zero hard push.",
    "Scoop": "Use pace of delivery; hinge wrists late over the keeper.",
    "Switch Hit": "Fluid grip shift; maintain balance base through rotational hit.",
    "Flick": "Close bat face late with flick of wrists through mid-wicket.",
    "Leg Glance": "Deflect off hip line with soft angled bat face towards fine leg.",
    "Reverse Sweep": "Premeditate early stride; sweep cleanly against the spin to third man.",
    "Dil-Scoop": "Drop under bounce; ramp vertically over wicketkeeper head.",
    "Paddle Sweep": "Fine paddle touch using bowler's pace towards fine leg boundary.",
    "Upper Cut": "Guide high bouncer with open face over slips.",
    "Square Drive": "Reach through cover-point gap with high elbow extension.",
    "Slog Sweep": "Power arc through cow corner with high hip torque."
  };

  final Set<String> _selectedShots = {'Cover Drive', 'Straight Drive'};

  // Selected drill & YouTube reference link
  String? _selectedDrill = '6 Slow Shadow Drives with High Elbow Focus';
  late TextEditingController _drillCtrl;
  late TextEditingController _youtubeUrlCtrl;

  // Snapped Frame from Video (Real PNG Bytes or template fallback)
  bool _hasSnappedFrame = false;
  Uint8List? _snappedBytes;
  String _snappedFrameLabel = 'REAL VIDEO REPLAY SNAP';
  final String _snappedFrameUrl =
      'https://images.unsplash.com/photo-1540747913346-19e32dc3e97e?w=800&auto=format&fit=crop&q=80';

  // Reference Pro Image (Real Device Gallery / Camera / Template)
  bool _hasReferenceImage = true;
  Uint8List? _pickedReferenceBytes;
  String _referenceImageContentType = 'image/jpeg';
  String _referenceImageUrl =
      'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=800&auto=format&fit=crop&q=80';
  String _referenceImageLabel = 'PRO TEMPLATE: HIGH-ELBOW FINISH';

  String _detectImageContentType(String filename) {
    final lower = filename.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  // Pick real image from device gallery or camera
  Future<void> _pickImage(ImageSource source) async {
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? file = await picker.pickImage(
        source: source,
        imageQuality: 92,
        maxWidth: 1600,
      );
      if (file != null) {
        final bytes = await file.readAsBytes();
        setState(() {
          _hasReferenceImage = true;
          _pickedReferenceBytes = bytes;
          _referenceImageContentType = _detectImageContentType(file.name);
          _referenceImageLabel = source == ImageSource.camera
              ? 'CAMERA PHOTO: ${file.name}'
              : 'DEVICE GALLERY: ${file.name}';
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  const Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Real photo selected from device: ${file.name}',
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
                    ),
                  ),
                ],
              ),
              backgroundColor: const Color(0xFF10B981),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Error picking image: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to pick photo: $e'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  // Real audio recording & playback
  AudioRecorder? _audioRecorder;
  AudioPlayer? _audioPlayer;
  bool _isRecording = false;
  int _recordingSeconds = 0;
  Timer? _recordingTimer;
  bool _hasRecordedMemo = false;
  int _memoLength = 0; // seconds
  String? _recordedAudioPath;
  bool _isPlayingMemo = false;
  Duration _memoPlayPosition = Duration.zero;
  Duration _memoPlayDuration = Duration.zero;

  @override
  void initState() {
    super.initState();
    try {
      _audioRecorder = AudioRecorder();
      _audioPlayer = AudioPlayer();

      _audioPlayer?.onPlayerStateChanged.listen((state) {
        if (!mounted) return;
        setState(() {
          _isPlayingMemo = state == PlayerState.playing;
        });
      });
      _audioPlayer?.onPositionChanged.listen((pos) {
        if (!mounted) return;
        setState(() {
          _memoPlayPosition = pos;
        });
      });
      _audioPlayer?.onDurationChanged.listen((dur) {
        if (!mounted) return;
        setState(() {
          _memoPlayDuration = dur;
        });
      });
      _audioPlayer?.onPlayerComplete.listen((_) {
        if (!mounted) return;
        setState(() {
          _isPlayingMemo = false;
          _memoPlayPosition = Duration.zero;
        });
      });
    } catch (_) {
      // Headless / test environments without audio platform plugins.
    }

    final liveReq = widget.liveRequest;
    if (liveReq != null) {
      // Clear hardcoded demo defaults when displaying a real player request.
      for (final entry in _postureVerification.values) {
        entry['status'] = 'PENDING';
        entry['reason'] = null;
      }
      for (final key in _jointFlags.keys.toList()) {
        _jointFlags[key] = 'GOOD';
      }
      _selectedShots.clear();
      _hasReferenceImage = false;
      _referenceImageUrl = '';
      _referenceImageLabel = '';
      _selectedDrill = null;

      if (_isReadOnly) {
        _strengthCtrl = TextEditingController(text: liveReq.strength ?? '');
        _focusCtrl = TextEditingController(text: liveReq.focus ?? '');
        _notesCtrl = TextEditingController(text: liveReq.notes ?? '');
        _drillCtrl = TextEditingController(text: liveReq.drill ?? '');
        _youtubeUrlCtrl = TextEditingController();
      } else {
        _strengthCtrl = TextEditingController();
        _focusCtrl = TextEditingController();
        _notesCtrl = TextEditingController();
        _drillCtrl = TextEditingController();
        _youtubeUrlCtrl = TextEditingController();
      }

      if (liveReq.hasVideo && widget.reviewApi != null) {
        _loadLiveVideoPlaybackUrl();
      }
    } else {
      _strengthCtrl = TextEditingController(
        text: 'Superb initial trigger cadence and solid weight transfer onto front foot.',
      );
      _focusCtrl = TextEditingController(
        text: 'Keep leading elbow firmly elevated towards mid-off during drive completion.',
      );
      _notesCtrl = TextEditingController(
        text: '• Impact Phase: Head must remain locked vertically over ball.\n• Follow-through: Do not pull bottom hand across prematurely.',
      );
      _drillCtrl = TextEditingController(text: _selectedDrill ?? '');
      _youtubeUrlCtrl = TextEditingController(
        text: 'https://youtu.be/cricket_high_elbow_drive_drill',
      );
    }
  }

  Future<void> _loadLiveVideoPlaybackUrl() async {
    final liveReq = widget.liveRequest;
    final api = widget.reviewApi;
    if (liveReq == null || api == null || _loadingVideo) return;

    setState(() {
      _loadingVideo = true;
      _videoError = null;
    });
    try {
      final playback = await api.fetchVideoPlaybackUrl(liveReq.id);
      if (!mounted) return;
      setState(() {
        _playback = playback;
        _loadingVideo = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _videoError = error.toString();
        _loadingVideo = false;
      });
    }
  }

  @override
  void dispose() {
    _strengthCtrl.dispose();
    _focusCtrl.dispose();
    _notesCtrl.dispose();
    _drillCtrl.dispose();
    _youtubeUrlCtrl.dispose();
    _recordingTimer?.cancel();
    try {
      _audioPlayer?.dispose();
      _audioRecorder?.dispose();
    } catch (_) {}
    super.dispose();
  }

  void _toggleAiSuggestion(int index, bool accept) {
    setState(() {
      if (accept) {
        _acceptedAiSuggestions.add(index);
        _skippedAiSuggestions.remove(index);
        final suggestionText = widget.aiSuggestions[index];
        _notesCtrl.text += '\n• [AI Verified]: $suggestionText';
      } else {
        _skippedAiSuggestions.add(index);
        _acceptedAiSuggestions.remove(index);
      }
    });
  }

  void _setPostureStatus(String phase, String status) {
    setState(() {
      _postureVerification[phase]!['status'] = status;
      if (status == 'OK') {
        _notesCtrl.text += '\n• [Posture Verified] $phase: Correctly executed & aligned.';
      }
    });
  }

  void _setPostureReason(String phase, String reason) {
    setState(() {
      _postureVerification[phase]!['reason'] = reason;
      _postureVerification[phase]!['status'] = 'CHECK';
      _notesCtrl.text += '\n• [Posture Flaw] $phase: $reason detected during delivery stride.';
    });
  }

  void _toggleShot(String shot) {
    setState(() {
      if (_selectedShots.contains(shot)) {
        _selectedShots.remove(shot);
      } else {
        _selectedShots.add(shot);
        final cue = _shotCues[shot] ?? 'Focus on precise bat presentation and balance.';
        _notesCtrl.text += '\n• Suggested Shot ($shot): $cue';
      }
    });
  }

  Future<void> _startRecording() async {
    final recorder = _audioRecorder;
    if (recorder == null) return;
    try {
      if (await recorder.hasPermission()) {
        final dir = await getTemporaryDirectory();
        final path = '${dir.path}/coach_memo_${DateTime.now().millisecondsSinceEpoch}.m4a';
        await recorder.start(
          const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 128000, sampleRate: 44100),
          path: path,
        );
        setState(() {
          _isRecording = true;
          _recordingSeconds = 0;
          _recordedAudioPath = path;
          _hasRecordedMemo = false;
          _isPlayingMemo = false;
        });
        HapticFeedback.mediumImpact();
        _recordingTimer?.cancel();
        _recordingTimer = Timer.periodic(const Duration(seconds: 1), (t) {
          setState(() {
            _recordingSeconds++;
            if (_recordingSeconds >= 90) {
              _stopRecording();
            }
          });
        });
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Microphone permission required for audio recording.'),
              backgroundColor: Colors.redAccent,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Error starting audio recording: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Recording error: $e'),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _stopRecording() async {
    _recordingTimer?.cancel();
    final recorder = _audioRecorder;
    if (recorder == null) {
      setState(() => _isRecording = false);
      return;
    }
    try {
      final path = await recorder.stop();
      setState(() {
        _isRecording = false;
        _hasRecordedMemo = true;
        _memoLength = _recordingSeconds > 0 ? _recordingSeconds : 1;
        if (path != null && path.isNotEmpty) {
          _recordedAudioPath = path;
        }
      });
      HapticFeedback.lightImpact();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Text('Real voice memo recorded (${_recordingSeconds}s)! Tap Play to review.'),
              ],
            ),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      debugPrint('Error stopping recording: $e');
      setState(() => _isRecording = false);
    }
  }

  Future<void> _togglePlayback({String? remoteAudioUrl}) async {
    final player = _audioPlayer;
    if (player == null) return;
    final hasLocal = _recordedAudioPath != null;
    final hasRemote = remoteAudioUrl != null && remoteAudioUrl.trim().isNotEmpty;
    if (!hasLocal && !hasRemote) return;
    try {
      if (_isPlayingMemo) {
        await player.pause();
        setState(() => _isPlayingMemo = false);
      } else {
        if (hasRemote && !hasLocal) {
          await player.play(UrlSource(remoteAudioUrl.trim()));
        } else {
          await player.play(DeviceFileSource(_recordedAudioPath!));
        }
        setState(() => _isPlayingMemo = true);
      }
    } catch (e) {
      debugPrint('Error playing voice note: $e');
    }
  }

  Future<void> _deleteVoiceMemo() async {
    try {
      await _audioPlayer?.stop();
      if (_recordedAudioPath != null) {
        final f = File(_recordedAudioPath!);
        if (await f.exists()) await f.delete();
      }
    } catch (_) {}
    setState(() {
      _hasRecordedMemo = false;
      _recordedAudioPath = null;
      _isPlayingMemo = false;
      _recordingSeconds = 0;
      _memoPlayPosition = Duration.zero;
      _memoPlayDuration = Duration.zero;
    });
  }

  String _formatDuration(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _clampText(String value, int maxLength) {
    if (value.length <= maxLength) return value;
    return value.substring(0, maxLength);
  }

  String _buildLiveNotesPayload() {
    final baseNotes = _notesCtrl.text.trim();
    final buffer = StringBuffer();
    if (baseNotes.isNotEmpty) {
      buffer.writeln(baseNotes);
    }

    final checklistLines = <String>[];
    _postureVerification.forEach((phase, data) {
      final status = data['status'] as String? ?? 'PENDING';
      final reason = data['reason'] as String?;
      if (status == 'OK' || status == 'CHECK') {
        final label = status == 'OK' ? 'PASS' : 'REVIEW';
        checklistLines.add(
          '• $phase: $label${reason != null ? ' ($reason)' : ''}',
        );
      }
    });

    final jointLines = _jointFlags.entries
        .where((e) => e.value == 'FLAW' || e.value == 'WATCH')
        .map((e) => '• ${e.key}: ${e.value}')
        .toList();

    final summaryParts = <String>[
      'Coach Rating: ${_rating.toStringAsFixed(1)}/5.0',
      if (checklistLines.isNotEmpty) 'Checklist:\n${checklistLines.join('\n')}',
      if (jointLines.isNotEmpty) 'Key Joints:\n${jointLines.join('\n')}',
      if (_selectedShots.isNotEmpty)
        'Recommended Shots: ${_selectedShots.join(', ')}',
    ];

    if (summaryParts.isNotEmpty) {
      if (buffer.isNotEmpty) buffer.writeln();
      buffer.write(summaryParts.join('\n\n'));
    }

    return _clampText(buffer.toString().trim(), 10000);
  }

  String _buildDrillPayload() {
    final drillText = _drillCtrl.text.trim();
    final youtubeText = _youtubeUrlCtrl.text.trim();
    final combined = [
      if (drillText.isNotEmpty) drillText,
      if (youtubeText.isNotEmpty) 'Video: $youtubeText',
    ].join(' • ');
    return _clampText(combined, 5000);
  }

  Future<void> _submitReport() async {
    if (_isLiveMode) {
      if (_isSubmitting || _isReadOnly) return;
      final focus = _clampText(_focusCtrl.text.trim(), 5000);
      if (focus.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please enter Primary Focus & Correction (required).'),
            backgroundColor: Color(0xFFD97706),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }

      setState(() => _isSubmitting = true);
      try {
        final api = widget.reviewApi!;
        final requestId = widget.liveRequest!.id;

        String? audioPath;
        int? audioDurationSeconds;
        String? snapFramePath;
        String? referenceImagePath;

        final uploadFutures = <Future<void>>[];

        if (_hasRecordedMemo && _recordedAudioPath != null) {
          final audioFile = File(_recordedAudioPath!);
          if (await audioFile.exists()) {
            final audioBytes = await audioFile.readAsBytes();
            if (audioBytes.isNotEmpty) {
              audioDurationSeconds = _memoLength > 0
                  ? _memoLength
                  : (_recordingSeconds > 0 ? _recordingSeconds : 1);
              uploadFutures.add(
                api
                    .uploadReviewMedia(
                      requestId,
                      mediaType: 'audio',
                      contentType: 'audio/mp4',
                      bytes: audioBytes,
                    )
                    .then((key) => audioPath = key),
              );
            }
          }
        }

        if (_hasSnappedFrame &&
            _snappedBytes != null &&
            _snappedBytes!.isNotEmpty) {
          uploadFutures.add(
            api
                .uploadReviewMedia(
                  requestId,
                  mediaType: 'snap_frame',
                  contentType: 'image/png',
                  bytes: _snappedBytes!,
                )
                .then((key) => snapFramePath = key),
          );
        }

        if (_hasReferenceImage &&
            _pickedReferenceBytes != null &&
            _pickedReferenceBytes!.isNotEmpty) {
          uploadFutures.add(
            api
                .uploadReviewMedia(
                  requestId,
                  mediaType: 'reference_image',
                  contentType: _referenceImageContentType,
                  bytes: _pickedReferenceBytes!,
                )
                .then((key) => referenceImagePath = key),
          );
        }

        if (uploadFutures.isNotEmpty) {
          await Future.wait(uploadFutures);
        }

        await api.reply(
          requestId,
          strength: _clampText(_strengthCtrl.text.trim(), 5000),
          focus: focus,
          notes: _buildLiveNotesPayload(),
          drill: _buildDrillPayload(),
          audioPath: audioPath,
          audioDurationSeconds: audioDurationSeconds,
          snapFramePath: snapFramePath,
          referenceImagePath: referenceImagePath,
        );
        if (!mounted) return;
        Navigator.pop(context, true);
      } catch (error) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString()),
            backgroundColor: const Color(0xFFEF4444),
            behavior: SnackBarBehavior.floating,
          ),
        );
      } finally {
        if (mounted) setState(() => _isSubmitting = false);
      }
      return;
    }

    DemoState().submitCoachReport(
      requestId: widget.requestId,
      athleteId: widget.athleteId,
      athleteName: widget.athleteName,
      sessionTitle: widget.sessionTitle,
      ballTitle: widget.ballTitle,
      rating: _rating,
      strength: _strengthCtrl.text.trim(),
      focus: _focusCtrl.text.trim(),
      note: _notesCtrl.text.trim(),
      checklist: _postureVerification.map(
        (k, v) => MapEntry(k, '${v['status'] ?? 'CHECK'}${v['reason'] != null ? ' (${v['reason']})' : ''}'),
      ),
      suggestedShots: _selectedShots.toList(),
      referenceImage: _hasReferenceImage ? _referenceImageUrl : null,
      voiceNoteDuration: _hasRecordedMemo ? _formatDuration(Duration(seconds: _memoLength)) : null,
      voiceNotePath: _recordedAudioPath,
      drill: _buildDrillPayload(),
      snappedBytes: _snappedBytes,
      referenceBytes: _pickedReferenceBytes,
    );

    Navigator.pop(context);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Feedback report dispatched to ${widget.athleteName} (${widget.athleteId})!'),
        backgroundColor: AppTheme.navyBlue,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final liveReq = widget.liveRequest;

    return PopScope(
      canPop: !_isSubmitting,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: CyberGlassBackdrop(
          showOrbs: false,
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                _buildTopBar(context),
                Expanded(
                  child: Column(
                    children: [
                      Expanded(
                        child: ListView(
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                          children: [
                            if (liveReq != null) ...[
                              _buildLiveRequestHeaderCard(liveReq),
                              const SizedBox(height: 12),
                            ],

                            // ── 1. Video & Biomechanical Pose Stage ──────────────────────────
                            _buildVideoSection(liveReq),
                            const SizedBox(height: 12),

                            // ── 2. Ball Delivery Telemetry Snapshot (only when data exists) ──
                            if (liveReq == null || widget.metrics.isNotEmpty) ...[
                              _buildDeliveryTelemetryBar(),
                              const SizedBox(height: 16),
                            ],

                            // ── 3. AI Biomechanics Suggestions (only when data exists) ───────
                            if (widget.aiSuggestions.isNotEmpty) ...[
                              _buildAiSuggestionsSection(),
                              const SizedBox(height: 16),
                            ],

                            if (_isReadOnly && liveReq != null) ...[
                              _buildPublishedReviewCard(liveReq),
                              const SizedBox(height: 20),
                            ] else ...[
                              // ── 4. Form Checklist by Position (Posture Verification Matrix) ──
                              _buildPostureVerificationMatrixSection(),
                              const SizedBox(height: 16),

                              // ── 5. Point Out Mistakes & Joint Flags ──────────────────────────
                              _buildMistakePinpointingSection(),
                              const SizedBox(height: 16),

                              // ── 6. Reference Pro Image Attachment ────────────────────────────
                              _buildReferenceImageSection(),
                              const SizedBox(height: 16),

                              // ── 7. Suggested Shots for this Ball ─────────────────────────────
                              _buildSuggestedShotsSection(),
                              const SizedBox(height: 16),

                              // ── 8. Voice Memo Audio Recording ────────────────────────────────
                              _buildVoiceMemoSection(),
                              const SizedBox(height: 16),

                              // ── 9. Rating & Coaching Observations ────────────────────────────
                              _buildObservationsCard(),
                              const SizedBox(height: 16),

                              // ── 10. Assign Practice Drill ────────────────────────────────────
                              _buildDrillSelectionCard(),
                              const SizedBox(height: 20),
                            ],
                          ],
                        ),
                      ),

                      // ── Sticky Dispatch Bottom Bar ─────────────────────────────────
                      if (!_isReadOnly) _buildBottomDispatchBar(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLiveRequestHeaderCard(CoachReviewRequest req) {
    return HexgenCard(
      hasTopAccent: true,
      hasGlow: true,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  req.playerName,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.navyBlue,
                  ),
                ),
              ),
              HexgenBadge(
                label: 'PLAYER #${req.playerId}',
                variant: HexgenBadgeVariant.primary,
                fontSize: 9,
              ),
            ],
          ),
          if (req.location.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(
                  Icons.sports_cricket_rounded,
                  size: 14,
                  color: AppTheme.electricBlue,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    req.location,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.electricBlue,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.cardBorderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  req.topic.isNotEmpty ? req.topic : 'Player Question',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.navyBlue,
                  ),
                ),
                if (req.question.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    req.question,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.slateBlue,
                      height: 1.4,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVideoSection(CoachReviewRequest? liveReq) {
    void handleSnap(Uint8List bytes) {
      setState(() {
        _hasSnappedFrame = true;
        _snappedBytes = bytes;
        _snappedFrameLabel = 'REAL VIDEO REPLAY SNAP';
      });
      HapticFeedback.heavyImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Row(
            children: [
              Icon(Icons.camera_alt_rounded, color: Colors.white, size: 16),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  '⚡ Real video frame captured & loaded into Visual Evidence!',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5),
                ),
              ),
            ],
          ),
          backgroundColor: Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 2),
        ),
      );
    }

    if (liveReq == null) {
      return SessionVideoStage(
        assetPath: _sessionVideoAsset,
        keypoints: sampleSessionPose(),
        poseData: u15ClipPoseData,
        title: widget.ballTitle,
        subtitle: widget.sessionTitle,
        height: 220,
        compact: false,
        onSnapFrame: handleSnap,
      );
    }

    if (!liveReq.hasVideo) {
      return HexgenCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.iceBlue,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.videocam_off_outlined,
                color: AppTheme.electricBlue,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'NO SESSION VIDEO ATTACHED',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.navyBlue,
                      letterSpacing: 0.3,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${liveReq.playerName} submitted this request without a video clip.',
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
      );
    }

    if (_loadingVideo) {
      return HexgenCard(
        padding: const EdgeInsets.all(16),
        child: const Row(
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: AppTheme.electricBlue,
              ),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'Loading attached session video from R2...',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.navyBlue,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (_videoError != null) {
      return HexgenCard(
        borderColor: const Color(0xFFFECACA),
        backgroundColor: const Color(0xFFFEF2F2),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.videocam_off_rounded, color: Color(0xFFEF4444), size: 18),
                SizedBox(width: 8),
                Text(
                  'Video Playback Unavailable',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF991B1B),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              _videoError!,
              style: const TextStyle(
                fontSize: 11.5,
                color: Color(0xFF7F1D1D),
                height: 1.35,
              ),
            ),
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: _loadLiveVideoPlaybackUrl,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text(
                'RETRY VIDEO',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      );
    }

    final playback = _playback;
    if (playback == null) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.videoPlayerBuilder != null)
          widget.videoPlayerBuilder!(context, playback)
        else
          SessionVideoStage(
            networkUrl: playback.playbackUrl,
            keypoints: const {},
            poseData: null,
            title: liveReq.topic,
            subtitle: liveReq.location,
            height: 220,
            compact: false,
            onSnapFrame: _isReadOnly ? null : handleSnap,
          ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                playback.expiresInSeconds != null
                    ? 'Signed R2 stream • expires in ${playback.expiresInSeconds}s'
                    : 'Signed R2 stream',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppTheme.slateBlue,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: _loadLiveVideoPlaybackUrl,
              icon: const Icon(Icons.refresh_rounded, size: 15),
              label: const Text(
                'Refresh Link',
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPublishedReviewCard(CoachReviewRequest req) {
    Widget infoTile(String title, String? value, Color accent, Color bg) {
      final text = (value ?? '').trim();
      if (text.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: accent.withValues(alpha: 0.25)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  color: accent,
                  letterSpacing: 0.6,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                text,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppTheme.navyBlue,
                  height: 1.4,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return HexgenCard(
      hasGlow: true,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'PUBLISHED FEEDBACK REPORT',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                  color: AppTheme.navyBlue,
                  letterSpacing: 0.4,
                ),
              ),
              const HexgenBadge(
                label: 'SENT TO PLAYER',
                variant: HexgenBadgeVariant.gold,
                fontSize: 8.5,
              ),
            ],
          ),
          const SizedBox(height: 12),
          infoTile(
            'KEY STRENGTH OBSERVED',
            req.strength,
            const Color(0xFF059669),
            const Color(0xFFF0FDF4),
          ),
          infoTile(
            'PRIMARY FOCUS & CORRECTION',
            req.focus,
            AppTheme.electricBlue,
            AppTheme.iceBlue,
          ),
          infoTile(
            'DETAILED TECHNICAL OBSERVATIONS',
            req.notes,
            AppTheme.navyBlue,
            const Color(0xFFF8FAFC),
          ),
          infoTile(
            'RECOMMENDED DRILL',
            req.drill,
            const Color(0xFFDC2626),
            const Color(0xFFFEF2F2),
          ),
          if (req.hasAudio) ...[
            const SizedBox(height: 4),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF86EFAC)),
              ),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => _togglePlayback(remoteAudioUrl: req.audioUrl),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0xFF059669),
                      ),
                      child: Icon(
                        _isPlayingMemo
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'COACH VOICE MEMO',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF059669),
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _isPlayingMemo
                              ? 'Playing... ${_formatDuration(_memoPlayPosition)}'
                              : 'Tap play to listen (${_formatDuration(Duration(seconds: req.audioDurationSeconds ?? 0))})',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.navyBlue,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (req.hasSnapFrame || req.hasReferenceImage) ...[
            const SizedBox(height: 12),
            const Text(
              'ATTACHED VISUAL EVIDENCE',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w900,
                color: AppTheme.navyBlue,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                if (req.hasSnapFrame)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'SNAPPED FRAME',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF059669),
                          ),
                        ),
                        const SizedBox(height: 4),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.network(
                            req.snapFrameUrl!,
                            height: 130,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (c, e, s) => Container(
                              height: 130,
                              color: AppTheme.iceBlue,
                              alignment: Alignment.center,
                              child: const Icon(Icons.broken_image_outlined),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (req.hasSnapFrame && req.hasReferenceImage)
                  const SizedBox(width: 10),
                if (req.hasReferenceImage)
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'PRO REFERENCE',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.electricBlue,
                          ),
                        ),
                        const SizedBox(height: 4),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.network(
                            req.referenceImageUrl!,
                            height: 130,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (c, e, s) => Container(
                              height: 130,
                              color: AppTheme.iceBlue,
                              alignment: Alignment.center,
                              child: const Icon(Icons.broken_image_outlined),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    final liveReq = widget.liveRequest;
    final badgeLabel = liveReq == null
        ? 'COACH MODE'
        : (liveReq.isPending ? 'PENDING' : 'PUBLISHED');
    final badgeColor = liveReq != null && !liveReq.isPending
        ? const Color(0xFFD97706)
        : const Color(0xFF10B981);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 14, 8),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppTheme.navyBlue, size: 18),
            onPressed: _isSubmitting ? null : () => Navigator.pop(context),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'COACH ANALYSIS STUDIO',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.navyBlue,
                    letterSpacing: 0.5,
                    fontFamily: 'Roboto',
                  ),
                ),
                Text(
                  'Target: ${widget.athleteName} • ${widget.athleteId}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.electricBlue,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: badgeColor.withValues(alpha: 0.3)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.sports_cricket_rounded, size: 14, color: badgeColor),
                const SizedBox(width: 4),
                Text(
                  badgeLabel,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    color: liveReq != null && !liveReq.isPending
                        ? const Color(0xFF92400E)
                        : const Color(0xFF065F46),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDeliveryTelemetryBar() {
    final speed = widget.metrics['speed'] ?? (widget.liveRequest == null ? '112 km/h' : null);
    final line = widget.metrics['line'] ?? (widget.liveRequest == null ? 'Outside Off' : null);
    final length = widget.metrics['length'] ?? (widget.liveRequest == null ? 'Full Pitched' : null);
    final swing = widget.metrics['swing'] ?? (widget.liveRequest == null ? '2.4° Away' : null);

    final items = <Widget>[];
    void addMetric(String label, String? val, IconData icon, Color color) {
      if (val == null || val.trim().isEmpty) return;
      if (items.isNotEmpty) items.add(_metricDivider());
      items.add(_metricItem(label, val, icon, color));
    }

    addMetric('SPEED', speed, Icons.speed_rounded, AppTheme.electricBlue);
    addMetric('LINE', line, Icons.timeline_rounded, AppTheme.navyBlue);
    addMetric('LENGTH', length, Icons.straighten_rounded, AppTheme.navyBlue);
    addMetric('SWING', swing, Icons.trending_up_rounded, const Color(0xFF10B981));

    if (items.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.cardBorderColor),
        boxShadow: [
          BoxShadow(
            color: AppTheme.navyBlue.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: items,
      ),
    );
  }

  Widget _metricItem(String label, String value, IconData icon, Color color) {
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 11, color: AppTheme.slateBlue),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w800,
                color: AppTheme.slateBlue,
                letterSpacing: 0.4,
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w900,
            color: color,
            fontFamily: 'Roboto',
          ),
        ),
      ],
    );
  }

  Widget _metricDivider() => Container(width: 1, height: 26, color: const Color(0xFFE2E8F0));

  // ── AI Biomechanics Suggestions ────────────────────────────────────────────
  Widget _buildAiSuggestionsSection() {
    return HexgenCard(
      hasGlow: true,
      hasTopAccent: true,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppTheme.electricBlue.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.auto_awesome_rounded, color: AppTheme.electricBlue, size: 18),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'AI POSE TELEMETRY SUGGESTIONS',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                        color: AppTheme.navyBlue,
                        letterSpacing: 0.5,
                      ),
                    ),
                    Text(
                      'Accept to automatically append into report or skip',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: AppTheme.slateBlue,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const HexgenBadge(
                label: 'AI 60FPS',
                variant: HexgenBadgeVariant.volt,
                fontSize: 8.5,
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...widget.aiSuggestions.asMap().entries.map((entry) {
            final idx = entry.key;
            final text = entry.value;
            final isAccepted = _acceptedAiSuggestions.contains(idx);
            final isSkipped = _skippedAiSuggestions.contains(idx);

            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isAccepted
                    ? const Color(0xFFF0FDF4)
                    : (isSkipped ? const Color(0xFFF8FAFC) : AppTheme.iceBlue.withValues(alpha: 0.6)),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isAccepted
                      ? const Color(0xFF86EFAC)
                      : (isSkipped ? AppTheme.cardBorderColor : AppTheme.lightBlue),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        isAccepted
                            ? Icons.check_circle_rounded
                            : (isSkipped ? Icons.cancel_outlined : Icons.lightbulb_outline_rounded),
                        color: isAccepted
                            ? const Color(0xFF10B981)
                            : (isSkipped ? AppTheme.slateBlue : AppTheme.electricBlue),
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          text,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: isSkipped ? AppTheme.slateBlue : AppTheme.navyBlue,
                            decoration: isSkipped ? TextDecoration.lineThrough : null,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      // Skip button
                      InkWell(
                        onTap: () => _toggleAiSuggestion(idx, false),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: isSkipped ? Colors.grey[200] : Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppTheme.cardBorderColor),
                          ),
                          child: Text(
                            isSkipped ? 'SKIPPED' : 'SKIP',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: isSkipped ? AppTheme.slateBlue : AppTheme.slateBlue,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Accept button
                      InkWell(
                        onTap: () => _toggleAiSuggestion(idx, true),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            color: isAccepted ? const Color(0xFF10B981) : AppTheme.electricBlue,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isAccepted ? Icons.done_all_rounded : Icons.add_rounded,
                                size: 12,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                isAccepted ? 'ACCEPTED' : 'ACCEPT',
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  // ── 4. Form Checklist by Position (Professional Biomechanical Checklist) ──
  Widget _buildPostureVerificationMatrixSection() {
    final okCount = _postureVerification.values.where((v) => v['status'] == 'OK').length;
    final totalCount = _postureVerification.length;
    final scorePercent = ((okCount / totalCount) * 100).round();

    final filteredPhases = _selectedCategory == 'ALL'
        ? _postureVerification.keys.toList()
        : _postureVerification.keys.where((k) => _postureVerification[k]!['category'] == _selectedCategory).toList();

    return HexgenCard(
      hasGlow: true,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with Overall Score Summary
          Row(
            children: [
              const Expanded(
                child: Row(
                  children: [
                    Icon(Icons.checklist_rtl_rounded, size: 17, color: AppTheme.electricBlue),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'BIOMECHANICAL FORM CHECKLIST',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.navyBlue,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppTheme.iceBlue,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppTheme.lightBlue),
                ),
                child: Text(
                  '$okCount/$totalCount ALIGNED • $scorePercent%',
                  style: const TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.navyBlue,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Systematic kinetic chain breakdown from initial stance to ball impact & finish.',
            style: TextStyle(fontSize: 10.5, color: AppTheme.slateBlue, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 12),

          // Horizontal Phase Category Filter Pills
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _postureCategories.map((cat) {
                final isSelected = _selectedCategory == cat;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: InkWell(
                    onTap: () => setState(() => _selectedCategory = cat),
                    borderRadius: BorderRadius.circular(6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: isSelected ? AppTheme.navyBlue : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: isSelected ? AppTheme.navyBlue : const Color(0xFFE2E8F0),
                          width: 0.8,
                        ),
                      ),
                      child: Text(
                        cat,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                          color: isSelected ? Colors.white : AppTheme.slateBlue,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 14),

          // Clean Structured Checklist Cards
          ...filteredPhases.map((phase) {
            final data = _postureVerification[phase]!;
            final phaseLabel = data['phase'] as String? ?? 'Phase';
            final checkpoint = data['checkpoint'] as String? ?? '';
            final currentStatus = data['status'] as String? ?? 'PENDING';
            final currentReason = data['reason'] as String?;
            final reasons = _reasonMatrix[phase] ?? [];

            final isOk = currentStatus == 'OK';
            final isReview = currentStatus == 'CHECK';

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isOk ? const Color(0xFFE2E8F0) : const Color(0xFFCBD5E1),
                  width: 0.9,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.02),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Checklist Header Item Row
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Phase step marker
                        Container(
                          margin: const EdgeInsets.only(top: 1),
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            phaseLabel,
                            style: const TextStyle(
                              fontSize: 8.5,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.slateBlue,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),

                        // Title + Checkpoint description
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                phase,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.navyBlue,
                                ),
                              ),
                              if (checkpoint.isNotEmpty) ...[
                                const SizedBox(height: 1),
                                Text(
                                  checkpoint,
                                  style: const TextStyle(
                                    fontSize: 9.5,
                                    color: AppTheme.slateBlue,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),

                        // Segmented OK / CHECK Status Toggle
                        Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: const Color(0xFFE2E8F0), width: 0.8),
                          ),
                          padding: const EdgeInsets.all(2),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Pass / OK
                              InkWell(
                                onTap: () => _setPostureStatus(phase, 'OK'),
                                borderRadius: BorderRadius.circular(4),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: isOk ? Colors.white : Colors.transparent,
                                    borderRadius: BorderRadius.circular(4),
                                    boxShadow: isOk
                                        ? [
                                            BoxShadow(
                                              color: Colors.black.withValues(alpha: 0.05),
                                              blurRadius: 2,
                                              offset: const Offset(0, 1),
                                            ),
                                          ]
                                        : null,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.check_rounded,
                                        size: 11,
                                        color: isOk ? const Color(0xFF0F766E) : AppTheme.slateBlue,
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        'PASS',
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: isOk ? FontWeight.w800 : FontWeight.w600,
                                          color: isOk ? const Color(0xFF0F766E) : AppTheme.slateBlue,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 2),

                              // Review / Check
                              InkWell(
                                onTap: () => _setPostureStatus(phase, 'CHECK'),
                                borderRadius: BorderRadius.circular(4),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: isReview ? AppTheme.navyBlue : Colors.transparent,
                                    borderRadius: BorderRadius.circular(4),
                                    boxShadow: isReview
                                        ? [
                                            BoxShadow(
                                              color: AppTheme.navyBlue.withValues(alpha: 0.15),
                                              blurRadius: 2,
                                              offset: const Offset(0, 1),
                                            ),
                                          ]
                                        : null,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.edit_note_rounded,
                                        size: 11,
                                        color: isReview ? Colors.white : AppTheme.slateBlue,
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        'REVIEW',
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: isReview ? FontWeight.w800 : FontWeight.w600,
                                          color: isReview ? Colors.white : AppTheme.slateBlue,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Divider
                  const Divider(height: 1, thickness: 0.6, color: Color(0xFFF1F5F9)),

                  // Granular Coaching Observation Chips
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 4, right: 6),
                          child: Text(
                            'CUE:',
                            style: TextStyle(
                              fontSize: 8.5,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.slateBlue,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Wrap(
                            spacing: 5,
                            runSpacing: 5,
                            children: reasons.map((r) {
                              final isSelected = currentReason == r;
                              return InkWell(
                                onTap: () => _setPostureReason(phase, r),
                                borderRadius: BorderRadius.circular(6),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: isSelected ? const Color(0xFF0B1F3A) : const Color(0xFFF8FAFC),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: isSelected ? const Color(0xFF0B1F3A) : const Color(0xFFE2E8F0),
                                      width: 0.8,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (isSelected) ...[
                                        const Icon(Icons.check_circle_rounded, size: 9, color: HexgenColors.voltGreen),
                                        const SizedBox(width: 3),
                                      ],
                                      Text(
                                        r,
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                                          color: isSelected ? Colors.white : AppTheme.slateBlue,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],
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

  // ── 5. Point Out Mistakes & Joint Flags (Split Anatomical Categories) ────
  Widget _buildMistakePinpointingSection() {
    final flawedCount = _jointFlags.values.where((s) => s == 'FLAW').length;
    final watchCount = _jointFlags.values.where((s) => s == 'WATCH').length;

    // Grouping into Upper Body & Lower Kinetic Chain
    final upperBodyJoints = ['Head Position', 'Leading Elbow', 'Bottom Wrist', 'Shoulder Plane', 'Bat Face Presentation'];
    final lowerKineticJoints = ['Front Knee Flexion', 'Back Foot Pivot', 'Hip Rotation'];

    Widget buildJointChip(String joint) {
      final status = _jointFlags[joint] ?? 'GOOD';
      final isFlaw = status == 'FLAW';
      final isWatch = status == 'WATCH';

      Color indicatorColor;
      String statusText;
      if (status == 'GOOD') {
        indicatorColor = const Color(0xFF0F766E);
        statusText = 'ALIGNED';
      } else if (isWatch) {
        indicatorColor = const Color(0xFFD97706);
        statusText = 'WATCH';
      } else {
        indicatorColor = const Color(0xFFBE123C);
        statusText = 'FLAW';
      }

      return InkWell(
        onTap: () {
          setState(() {
            if (status == 'GOOD') {
              _jointFlags[joint] = 'WATCH';
              _notesCtrl.text += '\n• Joint Focus ($joint): Needs subtle monitoring during stance.';
            } else if (status == 'WATCH') {
              _jointFlags[joint] = 'FLAW';
              _notesCtrl.text += '\n• Joint Flaw ($joint): Pronounced error detected at impact.';
            } else {
              _jointFlags[joint] = 'GOOD';
            }
          });
        },
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: (isFlaw || isWatch) ? const Color(0xFFF8FAFC) : Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isFlaw
                  ? const Color(0xFFFDA4AF)
                  : (isWatch ? const Color(0xFFFDE68A) : const Color(0xFFE2E8F0)),
              width: 0.8,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 5.5,
                height: 5.5,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: indicatorColor,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                joint,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.navyBlue,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                statusText,
                style: TextStyle(
                  fontSize: 8.5,
                  fontWeight: FontWeight.w800,
                  color: indicatorColor,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return HexgenCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Row(
                  children: [
                    Icon(Icons.accessibility_new_rounded, size: 16, color: AppTheme.electricBlue),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'POINT OUT MISTAKES (KEY JOINTS)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.navyBlue,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (flawedCount > 0 || watchCount > 0) ...[
                const SizedBox(width: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (flawedCount > 0)
                      Container(
                        margin: const EdgeInsets.only(right: 6),
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Text(
                          '$flawedCount FLAWS',
                          style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w800, color: Color(0xFFBE123C)),
                        ),
                      ),
                    if (watchCount > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Text(
                          '$watchCount WATCH',
                          style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w800, color: Color(0xFFD97706)),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Tap joint chips to toggle biomechanical state: ALIGNED ➔ WATCH ➔ FLAW',
            style: TextStyle(fontSize: 10.5, color: AppTheme.slateBlue, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 12),

          // Upper Body Kinetic Chain
          const Row(
            children: [
              Text(
                'UPPER BODY & BLADE PATH',
                style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: AppTheme.slateBlue, letterSpacing: 0.4),
              ),
              SizedBox(width: 6),
              Expanded(child: Divider(height: 1, thickness: 0.6, color: Color(0xFFF1F5F9))),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: upperBodyJoints.where((j) => _jointFlags.containsKey(j)).map(buildJointChip).toList(),
          ),
          const SizedBox(height: 12),

          // Lower Kinetic Chain & Base
          const Row(
            children: [
              Text(
                'LOWER BASE & TORQUE',
                style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: AppTheme.slateBlue, letterSpacing: 0.4),
              ),
              SizedBox(width: 6),
              Expanded(child: Divider(height: 1, thickness: 0.6, color: Color(0xFFF1F5F9))),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: lowerKineticJoints.where((j) => _jointFlags.containsKey(j)).map(buildJointChip).toList(),
          ),
        ],
      ),
    );
  }

  // ── 6. Snapped Video Frame + Pro Reference Image Attachment ──────────────
  Widget _buildReferenceImageSection() {
    return HexgenCard(
      hasGlow: true,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            children: [
              const Expanded(
                child: Row(
                  children: [
                    Icon(Icons.collections_rounded, size: 16, color: AppTheme.electricBlue),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'VISUAL EVIDENCE & COMPARISON',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.navyBlue,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                value: _hasReferenceImage,
                activeTrackColor: AppTheme.electricBlue,
                activeThumbColor: Colors.white,
                onChanged: (val) => setState(() => _hasReferenceImage = val),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            _isLiveMode
                ? 'Snapped replay frames & pro reference photos upload and sync to the player report.'
                : 'Compare the snapped replay frame against pro model reference from device.',
            style: const TextStyle(fontSize: 10.5, color: AppTheme.slateBlue, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 12),

          // ── A. Snapped Video Frame Box ──
          if (!_isLiveMode || (widget.liveRequest?.hasVideo ?? false))
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _hasSnappedFrame ? const Color(0xFF86EFAC) : AppTheme.cardBorderColor,
                  width: _hasSnappedFrame ? 1.4 : 1.0,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.camera_alt_rounded,
                            size: 15,
                            color: _hasSnappedFrame ? const Color(0xFF10B981) : AppTheme.slateBlue,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'VIDEO SNAPPED FRAME',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: _hasSnappedFrame ? const Color(0xFF065F46) : AppTheme.navyBlue,
                            ),
                          ),
                        ],
                      ),
                      if (_hasSnappedFrame)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981).withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            'ATTACHED',
                            style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w800, color: Color(0xFF065F46)),
                          ),
                        )
                      else
                        const Text(
                          'Tap "SNAP FRAME ⚡" on video',
                          style: TextStyle(fontSize: 10, color: AppTheme.slateBlue, fontWeight: FontWeight.w500),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_hasSnappedFrame)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Stack(
                        children: [
                          if (_snappedBytes != null)
                            Image.memory(
                              _snappedBytes!,
                              height: 140,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            )
                          else
                            Image.network(
                              _snappedFrameUrl,
                              height: 140,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                          Positioned(
                            bottom: 8,
                            left: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.75),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.check_circle_rounded, size: 11, color: HexgenColors.voltGreen),
                                  const SizedBox(width: 4),
                                  Text(
                                    _snappedBytes != null ? 'REAL CAPTURED FRAME' : _snappedFrameLabel,
                                    style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: Colors.white),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Container(
                      height: 54,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: AppTheme.iceBlue,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFD6E8FD)),
                      ),
                      child: const Center(
                        child: Text(
                          'No frame snapped yet. Tap "SNAP FRAME ⚡" above on the video player.',
                          style: TextStyle(fontSize: 10.5, color: AppTheme.electricBlue, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          if (!_isLiveMode || (widget.liveRequest?.hasVideo ?? false))
            const SizedBox(height: 12),

          // ── B. Pro Reference Image (from Device Gallery or Template) ──
          if (_hasReferenceImage)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppTheme.cardBorderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.photo_library_rounded, size: 15, color: AppTheme.electricBlue),
                          SizedBox(width: 6),
                          Text(
                            'PRO REFERENCE ATTACHMENT',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.navyBlue,
                            ),
                          ),
                        ],
                      ),
                      InkWell(
                        onTap: () {
                          // Device Photo Selector Dialog / Mock Gallery Picker
                          showModalBottomSheet(
                            context: context,
                            backgroundColor: Colors.transparent,
                            builder: (ctx) => Container(
                              padding: const EdgeInsets.all(20),
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'SELECT REFERENCE IMAGE',
                                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.navyBlue),
                                  ),
                                  const SizedBox(height: 4),
                                  const Text(
                                    'Select ideal posture reference photo from real device gallery, take camera shot, or choose pro templates.',
                                    style: TextStyle(fontSize: 11.5, color: AppTheme.slateBlue),
                                  ),
                                  const SizedBox(height: 14),
                                  ListTile(
                                    leading: const CircleAvatar(
                                      backgroundColor: AppTheme.iceBlue,
                                      child: Icon(Icons.photo_library_rounded, color: AppTheme.electricBlue),
                                    ),
                                    title: const Text('Choose from Device Photos / Gallery', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                    subtitle: const Text('Select downloaded reference photo on your phone', style: TextStyle(fontSize: 11)),
                                    onTap: () {
                                      Navigator.pop(ctx);
                                      _pickImage(ImageSource.gallery);
                                    },
                                  ),
                                  ListTile(
                                    leading: const CircleAvatar(
                                      backgroundColor: Color(0xFFF0FDF4),
                                      child: Icon(Icons.camera_alt_rounded, color: Color(0xFF10B981)),
                                    ),
                                    title: const Text('Take Photo with Camera', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                    subtitle: const Text('Capture direct coaching manual or posture demonstration', style: TextStyle(fontSize: 11)),
                                    onTap: () {
                                      Navigator.pop(ctx);
                                      _pickImage(ImageSource.camera);
                                    },
                                  ),
                                  if (!_isLiveMode)
                                    ListTile(
                                      leading: const CircleAvatar(
                                        backgroundColor: Color(0xFFEFF6FF),
                                        child: Icon(Icons.star_rounded, color: AppTheme.electricBlue),
                                      ),
                                      title: const Text('Pro Template: High-Elbow Drive', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                                      subtitle: const Text('Virat Kohli / Joe Root textbook cover drive model', style: TextStyle(fontSize: 11)),
                                      onTap: () {
                                        Navigator.pop(ctx);
                                        setState(() {
                                          _pickedReferenceBytes = null;
                                          _referenceImageLabel = 'PRO TEMPLATE: HIGH-ELBOW COVER DRIVE';
                                          _referenceImageUrl =
                                              'https://images.unsplash.com/photo-1534528741775-53994a69daeb?w=800&auto=format&fit=crop&q=80';
                                        });
                                      },
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppTheme.iceBlue,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppTheme.lightBlue),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.add_photo_alternate_rounded, size: 12, color: AppTheme.electricBlue),
                              SizedBox(width: 4),
                              Text(
                                'DEVICE / CHANGE',
                                style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: AppTheme.electricBlue),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_pickedReferenceBytes != null || _referenceImageUrl.isNotEmpty)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Stack(
                        children: [
                          if (_pickedReferenceBytes != null)
                            Image.memory(
                              _pickedReferenceBytes!,
                              height: 140,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            )
                          else
                            Image.network(
                              _referenceImageUrl,
                              height: 140,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              errorBuilder: (ctx, err, stack) => Container(
                                height: 120,
                                color: AppTheme.iceBlue,
                                child: const Center(
                                  child: Icon(Icons.sports_cricket_rounded, size: 40, color: AppTheme.electricBlue),
                                ),
                              ),
                            ),
                          Positioned(
                            bottom: 8,
                            left: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.75),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.verified_rounded, size: 11, color: HexgenColors.voltGreen),
                                  const SizedBox(width: 4),
                                  Text(
                                    _referenceImageLabel,
                                    style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: Colors.white),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (_pickedReferenceBytes != null || _referenceImageUrl.isNotEmpty)
                    const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () => _pickImage(ImageSource.gallery),
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: AppTheme.iceBlue,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppTheme.lightBlue),
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.photo_library_rounded, size: 13, color: AppTheme.electricBlue),
                                SizedBox(width: 5),
                                Text(
                                  'PICK FROM GALLERY',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.electricBlue,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: InkWell(
                          onTap: () => _pickImage(ImageSource.camera),
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF0FDF4),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFF86EFAC)),
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.camera_alt_rounded, size: 13, color: Color(0xFF10B981)),
                                SizedBox(width: 5),
                                Text(
                                  'TAKE CAMERA PHOTO',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF065F46),
                                  ),
                                ),
                              ],
                            ),
                          ),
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

  // ── Suggested Shots for this Ball (Complete 18-Shot Matrix) ───────────────
  Widget _buildSuggestedShotsSection() {
    return HexgenCard(
      hasGlow: true,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Row(
                children: [
                  Icon(Icons.sports_cricket_rounded, size: 16, color: AppTheme.electricBlue),
                  SizedBox(width: 8),
                  Text(
                    'RECOMMENDED SHOT SELECTION',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.navyBlue,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppTheme.iceBlue,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${_selectedShots.length} Selected',
                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: AppTheme.electricBlue),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Tap shots suited for this length/line. Coaching cues will auto-populate into your notes.',
            style: TextStyle(fontSize: 10.5, color: AppTheme.slateBlue, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: _shotMatrix.map((shot) {
              final isSelected = _selectedShots.contains(shot);
              return InkWell(
                onTap: () => _toggleShot(shot),
                borderRadius: BorderRadius.circular(8),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    gradient: isSelected ? AppTheme.primaryCtaGradient : null,
                    color: isSelected ? null : Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isSelected ? Colors.transparent : AppTheme.cardBorderColor,
                    ),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: AppTheme.electricBlue.withValues(alpha: 0.3),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isSelected) ...[
                        const Icon(Icons.check_rounded, size: 12, color: Colors.white),
                        const SizedBox(width: 4),
                      ],
                      Text(
                        shot,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: isSelected ? FontWeight.w900 : FontWeight.w700,
                          color: isSelected ? Colors.white : AppTheme.navyBlue,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  // ── Voice Memo Recording ───────────────────────────────────────────────────
  Widget _buildVoiceMemoSection() {
    final maxDurMs = (_memoPlayDuration.inMilliseconds > 0
            ? _memoPlayDuration.inMilliseconds
            : _memoLength * 1000)
        .toDouble();
    final currentPosMs = _memoPlayPosition.inMilliseconds.toDouble().clamp(0.0, maxDurMs > 0 ? maxDurMs : 1000.0);

    return HexgenCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'COACH AUDIO VOICE MEMO',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                  color: AppTheme.navyBlue,
                  letterSpacing: 0.5,
                ),
              ),
              if (_isRecording)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEE2E2),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFFFCA5A5)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.fiber_manual_record, size: 10, color: Color(0xFFDC2626)),
                      SizedBox(width: 4),
                      Text(
                        'LIVE RECORDING',
                        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, color: Color(0xFFDC2626)),
                      ),
                    ],
                  ),
                )
              else if (_hasRecordedMemo)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFF86EFAC)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.headphones_rounded, size: 10, color: Color(0xFF059669)),
                      SizedBox(width: 4),
                      Text(
                        'REAL MEMO ATTACHED',
                        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, color: Color(0xFF059669)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            _isLiveMode
                ? 'Record verbal feedback directly via your microphone — synced to the player report.'
                : 'Record verbal feedback directly via your microphone & listen back',
            style: const TextStyle(fontSize: 10.5, color: AppTheme.slateBlue, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),

          // ── State 1: Active Recording ──
          if (_isRecording)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFF87171), width: 1.2),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      GestureDetector(
                        onTap: _stopRecording,
                        child: Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFFDC2626),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFDC2626).withValues(alpha: 0.35),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: const Icon(Icons.stop_rounded, color: Colors.white, size: 28),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'RECORDING MIC... ${_formatDuration(Duration(seconds: _recordingSeconds))} / 01:30',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF991B1B),
                              ),
                            ),
                            const SizedBox(height: 6),
                            // Animated recording sound waves
                            Row(
                              children: List.generate(24, (i) {
                                final h = 6.0 + ((i * 11 + _recordingSeconds * 5) % 22);
                                return Container(
                                  width: 3,
                                  height: h,
                                  margin: const EdgeInsets.only(right: 3),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEF4444),
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                );
                              }),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Cancel recording',
                        icon: const Icon(Icons.close_rounded, color: Color(0xFF991B1B), size: 20),
                        onPressed: () {
                          _recordingTimer?.cancel();
                          _audioRecorder?.stop();
                          setState(() {
                            _isRecording = false;
                            _recordingSeconds = 0;
                          });
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Speak clearly near device microphone · Tap red stop button when done',
                    style: TextStyle(fontSize: 10, color: Color(0xFF991B1B), fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            )

          // ── State 2: Has Recorded Memo (Real Playback) ──
          else if (_hasRecordedMemo)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF86EFAC), width: 1.2),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      // Play / Pause Button
                      GestureDetector(
                        onTap: _togglePlayback,
                        child: Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const LinearGradient(
                              colors: [Color(0xFF059669), Color(0xFF10B981)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF10B981).withValues(alpha: 0.35),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Icon(
                            _isPlayingMemo ? Icons.pause_rounded : Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _isPlayingMemo ? 'PLAYING COACH MEMO 🔊' : 'REAL VOICE MEMO ATTACHED',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w900,
                                    color: _isPlayingMemo ? const Color(0xFF047857) : AppTheme.navyBlue,
                                  ),
                                ),
                                Text(
                                  '${_formatDuration(_memoPlayPosition)} / ${_formatDuration(_memoPlayDuration.inSeconds > 0 ? _memoPlayDuration : Duration(seconds: _memoLength))}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF047857),
                                    fontFamily: 'Roboto',
                                  ),
                                ),
                              ],
                            ),
                            // Scrubbing Slider
                            SliderTheme(
                              data: SliderTheme.of(context).copyWith(
                                trackHeight: 3.5,
                                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                                overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
                                activeTrackColor: const Color(0xFF059669),
                                inactiveTrackColor: const Color(0xFFBBF7D0),
                                thumbColor: const Color(0xFF059669),
                              ),
                              child: Slider(
                                value: currentPosMs,
                                min: 0.0,
                                max: maxDurMs > 0 ? maxDurMs : 1000.0,
                                onChanged: (v) {
                                  _audioPlayer?.seek(Duration(milliseconds: v.toInt()));
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const Divider(color: Color(0xFFBBF7D0), height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Animated wave visualizer while playing
                      Row(
                        children: List.generate(16, (i) {
                          final h = _isPlayingMemo
                              ? (5.0 + ((i * 7 + _memoPlayPosition.inMilliseconds ~/ 100) % 18))
                              : (4.0 + ((i * 3) % 8));
                          return Container(
                            width: 3,
                            height: h,
                            margin: const EdgeInsets.only(right: 2.5),
                            decoration: BoxDecoration(
                              color: _isPlayingMemo ? const Color(0xFF059669) : const Color(0xFF86EFAC),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          );
                        }),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(Icons.refresh_rounded, size: 14, color: AppTheme.electricBlue),
                            label: const Text(
                              'RE-RECORD',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w900,
                                color: AppTheme.electricBlue,
                              ),
                            ),
                            onPressed: _startRecording,
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFDC2626), size: 18),
                            tooltip: 'Delete voice note',
                            visualDensity: VisualDensity.compact,
                            onPressed: _deleteVoiceMemo,
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            )

          // ── State 3: Idle / No Memo Yet ──
          else
            GestureDetector(
              onTap: _startRecording,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.cardBorderColor, width: 1.2),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: AppTheme.primaryCtaGradient,
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.electricBlue.withValues(alpha: 0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: const Icon(Icons.mic_rounded, color: Colors.white, size: 24),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tap Mic to Record 60s Voice Memo',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.navyBlue,
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'Provide vocal tone, rhythm cadence & technical cues',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: AppTheme.slateBlue,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppTheme.iceBlue,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppTheme.lightBlue),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.mic_none_rounded, size: 13, color: AppTheme.electricBlue),
                          SizedBox(width: 4),
                          Text(
                            'RECORD',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              color: AppTheme.electricBlue,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ── Rating & Observations Card ─────────────────────────────────────────────
  Widget _buildObservationsCard() {
    return HexgenCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'COACH RATING & WRITTEN NOTES',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                  color: AppTheme.navyBlue,
                  letterSpacing: 0.5,
                ),
              ),
              Row(
                children: [
                  const Icon(Icons.star_rounded, color: Color(0xFFF59E0B), size: 18),
                  const SizedBox(width: 4),
                  Text(
                    '${_rating.toStringAsFixed(1)} / 5.0',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.navyBlue,
                    ),
                  ),
                ],
              ),
            ],
          ),
          Slider(
            value: _rating,
            min: 1.0,
            max: 5.0,
            divisions: 8,
            activeColor: const Color(0xFFF59E0B),
            onChanged: (val) => setState(() => _rating = val),
          ),
          const SizedBox(height: 8),

          // Observed Strength
          const Text(
            'KEY STRENGTH OBSERVED',
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Color(0xFF10B981), letterSpacing: 0.8),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _strengthCtrl,
            maxLines: 2,
            decoration: InputDecoration(
              hintText: 'Key strength observed in player technique...',
              filled: true,
              fillColor: const Color(0xFFF0FDF4),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.navyBlue),
          ),
          const SizedBox(height: 12),

          // Primary Focus & Correction
          Text(
            _isLiveMode ? 'PRIMARY FOCUS & CORRECTION *' : 'PRIMARY FOCUS & CORRECTION',
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: AppTheme.electricBlue, letterSpacing: 0.8),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _focusCtrl,
            maxLines: 2,
            decoration: InputDecoration(
              hintText: 'Primary focus & correction (required)...',
              filled: true,
              fillColor: AppTheme.iceBlue,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.navyBlue),
          ),
          const SizedBox(height: 12),

          // Shot-by-shot Technical Notes
          const Text(
            'DETAILED TECHNICAL OBSERVATIONS',
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: AppTheme.navyBlue, letterSpacing: 0.8),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _notesCtrl,
            maxLines: 4,
            decoration: InputDecoration(
              hintText: 'Detailed observations and technical coaching cues...',
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.navyBlue),
          ),
        ],
      ),
    );
  }

  // ── Practice Drill Selection & YouTube Reference Video ─────────────────────
  Widget _buildDrillSelectionCard() {
    final drills = DemoState().drillsLibrary;

    return HexgenCard(
      hasGlow: true,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.fitness_center_rounded, size: 16, color: AppTheme.electricBlue),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'ASSIGN DRILL & YOUTUBE TUTORIAL',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.navyBlue,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Drill and tutorial video link will be dispatched directly to athlete dashboard',
            style: TextStyle(fontSize: 10.5, color: AppTheme.slateBlue, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),

          // Drill Preset Dropdown
          const Text(
            'SELECT DRILL PRESET',
            style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, color: AppTheme.navyBlue),
          ),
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
                value: _selectedDrill != null && drills.any((d) => d.title == _selectedDrill)
                    ? _selectedDrill
                    : null,
                hint: const Text(
                  'Choose preset drill (optional)',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.slateBlue),
                ),
                isExpanded: true,
                items: drills.map((d) {
                  return DropdownMenuItem<String>(
                    value: d.title,
                    child: Text(
                      '${d.title} (${d.reps})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.navyBlue),
                    ),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) {
                    setState(() {
                      _selectedDrill = val;
                      _drillCtrl.text = val;
                      final match = drills.firstWhere((d) => d.title == val, orElse: () => drills.first);
                      if (match.youtubeUrl != null && match.youtubeUrl!.isNotEmpty) {
                        _youtubeUrlCtrl.text = match.youtubeUrl!;
                      }
                    });
                  }
                },
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Custom / Editable Drill Routine
          const Text(
            'RECOMMENDED DRILL ROUTINE',
            style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, color: AppTheme.navyBlue),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _drillCtrl,
            maxLines: 2,
            decoration: InputDecoration(
              hintText: 'Enter custom drill or reps (e.g., 3x20 shadow footwork steps)...',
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
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.navyBlue),
          ),
          const SizedBox(height: 14),

          // YouTube Video Reference URL Field
          const Text(
            'YOUTUBE VIDEO DEMONSTRATION LINK',
            style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, color: Color(0xFFDC2626)),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _youtubeUrlCtrl,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'https://youtube.com/watch?v=... (optional)',
              filled: true,
              fillColor: const Color(0xFFFEF2F2),
              prefixIcon: const Icon(Icons.smart_display_rounded, color: Color(0xFFDC2626), size: 18),
              suffixIcon: IconButton(
                icon: const Icon(Icons.paste_rounded, color: Color(0xFFDC2626), size: 18),
                tooltip: 'Paste URL',
                onPressed: () async {
                  final data = await Clipboard.getData('text/plain');
                  if (data?.text != null) {
                    setState(() => _youtubeUrlCtrl.text = data!.text!);
                  }
                },
              ),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFFECACA))),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFFECACA))),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFDC2626), width: 1.5)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppTheme.navyBlue),
          ),
          if (_youtubeUrlCtrl.text.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            // Video Preview Chip
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.cardBorderColor),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.play_circle_fill_rounded, color: Color(0xFFDC2626), size: 18),
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Video Tutorial Stream Available',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppTheme.navyBlue),
                        ),
                        Text(
                          'Athlete can watch breakdown right inside their review card',
                          style: TextStyle(fontSize: 9.5, color: AppTheme.slateBlue),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDC2626),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text('ATTACHED', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: Colors.white)),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── Bottom Dispatch Bar ────────────────────────────────────────────────────
  Widget _buildBottomDispatchBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(top: BorderSide(color: AppTheme.cardBorderColor, width: 1)),
        boxShadow: [
          BoxShadow(
            color: AppTheme.navyBlue.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    const Icon(Icons.send_rounded, size: 14, color: AppTheme.electricBlue),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'DISPATCHING TO: ${widget.athleteName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: AppTheme.navyBlue,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppTheme.iceBlue,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  widget.athleteId,
                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: AppTheme.electricBlue),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          HexgenButton(
            text: _isSubmitting ? 'SENDING...' : 'PUBLISH & SEND REPORT TO ATHLETE',
            icon: Icons.check_circle_rounded,
            height: 48,
            borderRadius: 16,
            onPressed: _isSubmitting ? null : _submitReport,
          ),
        ],
      ),
    );
  }
}
