import 'package:material_ui/material_ui.dart';

import '../../shared/app_theme.dart';
import '../../shared/widgets/rider_page_header.dart';
import '../../l10n/l10n.dart';

class RiderReview {
  const RiderReview({required this.rating, required this.date, this.comment})
    : assert(rating >= 0 && rating <= 5);

  final int rating;
  final DateTime date;
  final String? comment;
}

class RiderReviews extends StatelessWidget {
  const RiderReviews({
    super.key,
    this.reviews = const [],
    this.totalCount,
    this.overallAverage,
  });

  final List<RiderReview> reviews;
  final int? totalCount;
  final double? overallAverage;

  @override
  Widget build(BuildContext context) {
    final ordered = [...reviews]..sort((a, b) => b.date.compareTo(a.date));
    final average =
        overallAverage ??
        (reviews.isEmpty
            ? null
            : reviews.fold<int>(0, (sum, review) => sum + review.rating) /
                  reviews.length);
    return Scaffold(
      appBar: const RiderHeaderBar(),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
          child: NestedScrollView(
            headerSliverBuilder: (context, innerBoxIsScrolled) => [
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      context.l10n.reviewsReviews,
                      style: TextStyle(
                        fontFamily: 'Boing',
                        fontSize: 32,
                        color: riderInk,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      context.l10n.reviewsRatingsFromCustomersOnYour,
                      style: TextStyle(color: riderInk),
                    ),
                    const SizedBox(height: 20),
                    _RatingSummary(
                      average: average,
                      count: totalCount ?? reviews.length,
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            context.l10n.reviewsRatingBreakdown,
                            style: TextStyle(
                              fontFamily: 'Boing',
                              fontSize: 20,
                              color: riderInk,
                            ),
                          ),
                        ),
                        if (totalCount != null && totalCount! > reviews.length)
                          Text(
                            context.l10n.reviewsLatest(reviews.length),
                            style: const TextStyle(
                              color: RiderColors.inkMuted,
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _RatingBreakdown(reviews: reviews),
                    const SizedBox(height: 16),
                    Text(
                      context.l10n.reviewsReviewDetails,
                      style: TextStyle(
                        fontFamily: 'Boing',
                        fontSize: 22,
                        color: riderInk,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ],
            body: ordered.isEmpty
                ? Center(
                    child: Text(
                      context.l10n.reviewsNoReviewsYet,
                      style: TextStyle(color: RiderColors.inkMuted),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.only(bottom: 24),
                    itemCount: ordered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, index) =>
                        _ReviewCard(review: ordered[index]),
                  ),
          ),
        ),
      ),
    );
  }
}

class _RatingSummary extends StatelessWidget {
  const _RatingSummary({required this.average, required this.count});
  final double? average;
  final int count;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: RiderColors.navyDeep,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                average?.toStringAsFixed(1) ?? '—',
                style: const TextStyle(
                  fontFamily: 'Boing',
                  fontSize: 44,
                  color: Colors.white,
                  height: 1,
                ),
              ),
              const SizedBox(height: 8),
              _Stars(rating: average ?? 0, size: 20),
              const SizedBox(height: 7),
              Text(
                '$count ${count == 1 ? 'review' : 'reviews'}',
                style: const TextStyle(color: Colors.white70),
              ),
            ],
          ),
        ),
        Container(width: 1, height: 84, color: Colors.white24),
        const SizedBox(width: 18),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Image.asset(
                'assets/brand/review-medal.webp',
                width: 36,
                height: 36,
                excludeFromSemantics: true,
              ),
              const SizedBox(height: 6),
              Text(
                count == 0
                    ? 'Your ratings'
                    : (average != null && average! >= 4.5
                          ? 'Excellent work!'
                          : 'Your feedback'),
                style: const TextStyle(
                  fontFamily: 'Boing',
                  color: Colors.white,
                  fontSize: 17,
                ),
              ),
              Text(
                count == 0
                    ? 'Reviews will appear here.'
                    : 'From customers on your deliveries.',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _RatingBreakdown extends StatelessWidget {
  const _RatingBreakdown({required this.reviews});
  final List<RiderReview> reviews;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: riderBorder),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      children: [
        for (var rating = 5; rating >= 1; rating--)
          Builder(
            builder: (context) {
              final count = reviews
                  .where((review) => review.rating == rating)
                  .length;
              final fraction = reviews.isEmpty ? 0.0 : count / reviews.length;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Text(
                      '$rating',
                      style: const TextStyle(
                        color: riderInk,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Icon(
                      Icons.star_rounded,
                      size: 17,
                      color: Color(0xFFFFA000),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: fraction,
                          minHeight: 7,
                          backgroundColor: const Color(0xFFE2E8F0),
                          color: riderAccent,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 58,
                      child: Text(
                        '$count (${(fraction * 100).round()}%)',
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontSize: 11,
                          color: RiderColors.inkMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    ),
  );
}

class _Stars extends StatelessWidget {
  const _Stars({required this.rating, this.size = 19});
  final double rating, size;
  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l10n.reviewsOutOf5Stars(rating),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(
        5,
        (index) => Icon(
          index + 1 <= rating
              ? Icons.star_rounded
              : index < rating
              ? Icons.star_half_rounded
              : Icons.star_outline_rounded,
          size: size,
          color: const Color(0xFFFFA000),
        ),
      ),
    ),
  );
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.review});
  final RiderReview review;
  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  @override
  Widget build(BuildContext context) {
    final comment = review.comment?.trim();
    final date = review.date.toLocal();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: riderBorder),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CircleAvatar(
            backgroundColor: Color(0xFFE3EAF1),
            child: Icon(Icons.person, color: RiderColors.inkMuted),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        context.l10n.reviewsCustomer,
                        style: TextStyle(
                          fontFamily: 'Boing',
                          color: riderInk,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    Text(
                      '${_months[date.month - 1]} ${date.day}, ${date.year}',
                      style: const TextStyle(
                        color: RiderColors.inkMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                _Stars(rating: review.rating.toDouble()),
                if (comment != null && comment.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(comment, style: const TextStyle(color: riderInk)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
