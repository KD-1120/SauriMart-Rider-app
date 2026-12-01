import 'package:material_ui/material_ui.dart';

import '../../shared/app_theme.dart';

class RiderReview {
  const RiderReview({required this.rating, required this.date, this.comment})
    : assert(rating >= 0 && rating <= 5);

  final int rating;
  final DateTime date;
  final String? comment;
}

class RiderReviews extends StatelessWidget {
  const RiderReviews({super.key, this.reviews = const []});

  final List<RiderReview> reviews;

  @override
  Widget build(BuildContext context) {
    final ordered = [...reviews]..sort((a, b) => b.date.compareTo(a.date));
    final average = reviews.isEmpty
        ? null
        : reviews.fold<int>(0, (sum, review) => sum + review.rating) /
              reviews.length;
    return Scaffold(
      appBar: AppBar(backgroundColor: riderSurface),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Reviews',
                style: TextStyle(
                  fontFamily: 'Boing',
                  fontSize: 32,
                  color: riderInk,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Ratings from customers on your deliveries.',
                style: TextStyle(color: riderInk),
              ),
              const SizedBox(height: 20),
              _RatingSummary(average: average, count: reviews.length),
              const SizedBox(height: 24),
              const Text(
                'Review Details',
                style: TextStyle(
                  fontFamily: 'Boing',
                  fontSize: 22,
                  color: riderInk,
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ordered.isEmpty
                    ? const Center(
                        child: Text(
                          'No reviews yet.',
                          style: TextStyle(color: Color(0xFF526581)),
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
            ],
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
      color: const Color(0xFF092448),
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
              const Icon(
                Icons.workspace_premium_outlined,
                color: Color(0xFFFFA000),
                size: 32,
              ),
              const SizedBox(height: 6),
              Text(
                count == 0 ? 'Your ratings' : 'Your feedback',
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

class _Stars extends StatelessWidget {
  const _Stars({required this.rating, this.size = 19});
  final double rating, size;
  @override
  Widget build(BuildContext context) => Semantics(
    label: '$rating out of 5 stars',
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
            child: Icon(Icons.person, color: Color(0xFF526581)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Expanded(
                      child: Text(
                        'Customer',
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
                        color: Color(0xFF526581),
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
