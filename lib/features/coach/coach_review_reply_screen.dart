import 'package:flutter/material.dart';

import '../../core/network/review_api.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/cyber_glass_backdrop.dart';
import '../../core/widgets/hexgen_badge.dart';
import '../../core/widgets/hexgen_button.dart';
import '../../core/widgets/hexgen_card.dart';
import '../../widgets/session_video_stage.dart';

class CoachReviewReplyScreen extends StatefulWidget {
  const CoachReviewReplyScreen({
    super.key,
    required this.request,
    required this.api,
    this.videoPlayerBuilder,
  });

  final CoachReviewRequest request;
  final ReviewApi api;
  final Widget Function(BuildContext context, ReviewVideoPlayback playback)?
      videoPlayerBuilder;

  @override
  State<CoachReviewReplyScreen> createState() => _CoachReviewReplyScreenState();
}

class _CoachReviewReplyScreenState extends State<CoachReviewReplyScreen> {
  final _strength = TextEditingController();
  final _focus = TextEditingController();
  final _notes = TextEditingController();
  final _drill = TextEditingController();

  bool _sending = false;
  bool _loadingVideo = false;
  ReviewVideoPlayback? _playback;
  String? _videoError;

  @override
  void initState() {
    super.initState();
    if (widget.request.hasVideo) {
      _loadVideoPlaybackUrl();
    }
  }

  @override
  void dispose() {
    _strength.dispose();
    _focus.dispose();
    _notes.dispose();
    _drill.dispose();
    super.dispose();
  }

  Future<void> _loadVideoPlaybackUrl() async {
    if (_loadingVideo) return;
    setState(() {
      _loadingVideo = true;
      _videoError = null;
    });
    try {
      final playback = await widget.api.fetchVideoPlaybackUrl(widget.request.id);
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

  Future<void> _submit() async {
    if (_sending) return;
    if (_focus.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter an area of focus.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    setState(() => _sending = true);
    try {
      await widget.api.reply(
        widget.request.id,
        strength: _strength.text.trim(),
        focus: _focus.text.trim(),
        notes: _notes.text.trim(),
        drill: _drill.text.trim(),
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
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final request = widget.request;
    final isPending = request.isPending;

    return PopScope(
      canPop: !_sending,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: CyberGlassBackdrop(
          child: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 6, 16, 6),
                  child: Row(
                    children: [
                      IconButton(
                        onPressed: _sending ? null : () => Navigator.pop(context),
                        icon: const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          color: AppTheme.navyBlue,
                          size: 18,
                        ),
                      ),
                      const Expanded(
                        child: Text(
                          'Coach Feedback Studio',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: AppTheme.navyBlue,
                          ),
                        ),
                      ),
                      HexgenBadge(
                        label: isPending ? 'PENDING' : 'PUBLISHED',
                        variant: isPending
                            ? HexgenBadgeVariant.volt
                            : HexgenBadgeVariant.gold,
                        fontSize: 9,
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    children: [
                      HexgenCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    request.playerName,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w900,
                                      color: AppTheme.navyBlue,
                                    ),
                                  ),
                                ),
                                HexgenBadge(
                                  label: 'PLAYER #${request.playerId}',
                                  variant: HexgenBadgeVariant.primary,
                                  fontSize: 9,
                                ),
                              ],
                            ),
                            if (request.location.isNotEmpty) ...[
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
                                      request.location,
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
                            Text(
                              request.topic,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.navyBlue,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              request.question,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppTheme.slateBlue,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (request.hasVideo) ...[
                        const SizedBox(height: 14),
                        _buildVideoSection(request),
                      ],
                      const SizedBox(height: 16),
                      if (isPending) ...[
                        HexgenCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'YOUR FEEDBACK',
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  color: AppTheme.navyBlue,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              const SizedBox(height: 12),
                              _field(_strength, 'Strength', 5000),
                              _field(_focus, 'Focus (required)', 5000),
                              _field(_notes, 'Notes', 10000),
                              _field(_drill, 'Recommended drill', 5000),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Only the text fields above are sent with this review.',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.slateBlue,
                          ),
                        ),
                      ] else
                        _buildPublishedSummary(request),
                    ],
                  ),
                ),
                if (isPending)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    child: HexgenButton(
                      text: _sending
                          ? 'SENDING...'
                          : 'PUBLISH & SEND REPORT TO ATHLETE',
                      icon: Icons.check_circle_rounded,
                      onPressed: _sending ? null : _submit,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildVideoSection(CoachReviewRequest request) {
    if (_loadingVideo) {
      return HexgenCard(
        child: Row(
          children: const [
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: const [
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
              onPressed: _loadVideoPlaybackUrl,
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
            title: request.topic,
            subtitle: request.location,
            height: 220,
            compact: true,
          ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              playback.expiresInSeconds != null
                  ? 'Signed R2 stream • expires in ${playback.expiresInSeconds}s'
                  : 'Signed R2 stream',
              style: const TextStyle(
                fontSize: 11,
                color: AppTheme.slateBlue,
                fontWeight: FontWeight.w600,
              ),
            ),
            TextButton.icon(
              onPressed: _loadVideoPlaybackUrl,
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

  Widget _buildPublishedSummary(CoachReviewRequest request) {
    return HexgenCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'PUBLISHED FEEDBACK',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              color: AppTheme.navyBlue,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 12),
          _readOnlyRow('Strength', request.strength),
          _readOnlyRow('Focus', request.focus),
          _readOnlyRow('Notes', request.notes),
          _readOnlyRow('Recommended Drill', request.drill),
        ],
      ),
    );
  }

  Widget _readOnlyRow(String label, String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return const SizedBox.shrink();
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
          const SizedBox(height: 4),
          Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppTheme.navyBlue,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(TextEditingController controller, String label, int maxLength) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        maxLines: 3,
        maxLength: maxLength,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }
}
