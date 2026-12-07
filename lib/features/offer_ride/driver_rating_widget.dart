import 'package:flutter/material.dart';

import 'rating_service.dart';

class DriverRatingWidget extends StatefulWidget {
  final String driverId;
  final bool compact;

  const DriverRatingWidget({
    super.key,
    required this.driverId,
    this.compact = false,
  });

  @override
  State<DriverRatingWidget> createState() => _DriverRatingWidgetState();
}

class _DriverRatingWidgetState extends State<DriverRatingWidget> {
  late Stream<DriverRatingSummaryData> _summaryStream;
  final RatingService _ratingService = RatingService();

  @override
  void initState() {
    super.initState();
    _summaryStream = _ratingService.watchDriverRatingSummary(widget.driverId);
  }

  @override
  void didUpdateWidget(covariant DriverRatingWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.driverId != widget.driverId) {
      _summaryStream = _ratingService.watchDriverRatingSummary(widget.driverId);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.driverId.trim().isEmpty) {
      return const Text(
        'Rating belum tersedia',
        style: TextStyle(color: Colors.grey, fontSize: 11),
      );
    }

    return StreamBuilder<DriverRatingSummaryData>(
      stream: _summaryStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Text(
            'Rating tidak dapat dimuat',
            style: TextStyle(color: Colors.grey, fontSize: 11),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const SizedBox(
            height: 14,
            width: 14,
            child: CircularProgressIndicator(strokeWidth: 1.5),
          );
        }

        final summary = snapshot.data ?? DriverRatingSummaryData.empty;
        if (summary.totalRatings == 0) {
          return const Text(
            'Belum ada rating',
            style: TextStyle(color: Colors.grey, fontSize: 11),
          );
        }

        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.star, color: Colors.amber, size: 15),
            const SizedBox(width: 3),
            Text(
              summary.averageRating.toStringAsFixed(1),
              style: TextStyle(
                fontSize: widget.compact ? 11 : 13,
                fontWeight: FontWeight.w700,
                color: Colors.black87,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              '(${summary.totalRatings} ulasan)',
              style: TextStyle(
                fontSize: widget.compact ? 10 : 12,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        );
      },
    );
  }
}
