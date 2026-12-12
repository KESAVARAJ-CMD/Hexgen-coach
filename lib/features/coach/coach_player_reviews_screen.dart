import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/network/review_api.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/hexgen_badge.dart';
import '../../core/widgets/hexgen_card.dart';

List<CoachReviewRequest> submittedReviewsNewestFirst(
  Iterable<CoachReviewRequest> requests,
) {
  return requests.where((request) => request.isPublished).toList()
    ..sort((a, b) {
      final aDate = a.reviewedAt ?? a.createdAt;
      final bDate = b.reviewedAt ?? b.createdAt;
      if (aDate == null && bDate != null) return 1;
      if (bDate == null && aDate != null) return -1;
      final dateOrder = aDate == null ? 0 : bDate!.compareTo(aDate);
      return dateOrder == 0 ? a.id.compareTo(b.id) : dateOrder;
    });
}

class CoachPlayerReviewsScreen extends StatelessWidget {
  const CoachPlayerReviewsScreen({
    super.key,
    required this.playerId,
    required this.playerName,
    required this.requests,
    required this.onOpenReview,
  });

  final String playerId;
  final String playerName;
  final ValueListenable<List<CoachReviewRequest>> requests;
  final Future<void> Function(CoachReviewRequest) onOpenReview;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<CoachReviewRequest>>(
      valueListenable: requests,
      builder: (context, allRequests, _) {
        final submitted = submittedReviewsNewestFirst(
          allRequests.where((request) => request.playerId == playerId),
        );

        return Scaffold(
          appBar: AppBar(
            title: Text(
              playerName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          body: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: AppTheme.backgroundGradient,
            ),
            child: SafeArea(
              top: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Text(
                      'Submitted (${submitted.length})',
                      style: const TextStyle(
                        color: AppTheme.navyBlue,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Expanded(child: _buildReviewList(submitted)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildReviewList(List<CoachReviewRequest> reviews) {
    if (reviews.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'No submitted reviews for this player.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.slateBlue),
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: reviews.length,
      separatorBuilder: (context, index) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final review = reviews[index];
        final focus = review.focus?.trim() ?? '';
        final drill = review.drill?.trim() ?? '';
        return HexgenCard(
          padding: const EdgeInsets.all(14),
          borderRadius: 14,
          isGlass: false,
          onTap: () => onOpenReview(review),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      review.topic.trim().isEmpty
                          ? 'Video Review'
                          : review.topic,
                      style: const TextStyle(
                        color: AppTheme.navyBlue,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const HexgenBadge(
                      label: 'Submitted',
                      variant: HexgenBadgeVariant.volt,
                      fontSize: 9,
                    ),
                    if (focus.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Focus: $focus',
                        style: const TextStyle(color: AppTheme.slateBlue),
                      ),
                    ],
                    if (drill.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'Recommended Practice: $drill',
                        style: const TextStyle(color: AppTheme.electricBlue),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppTheme.slateBlue,
              ),
            ],
          ),
        );
      },
    );
  }
}
