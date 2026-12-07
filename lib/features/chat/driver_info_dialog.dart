import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../core/profile_avatar.dart';
import '../offer_ride/rating_service.dart';
import 'chat_page.dart';

Future<void> showDriverInfoDialog(
  BuildContext context,
  Map<String, dynamic> booking,
) async {
  await showDialog<void>(
    context: context,
    builder: (_) => DriverInfoDialog(booking: booking),
  );
}

class DriverInfoDialog extends StatelessWidget {
  const DriverInfoDialog({super.key, required this.booking});

  final Map<String, dynamic> booking;

  @override
  Widget build(BuildContext context) {
    final rideId = booking['rideId']?.toString() ?? '';
    final driverId = booking['driverId']?.toString() ?? '';
    final bookingId = booking['id']?.toString() ?? '';

    final rideStream = FirebaseFirestore.instance
        .collection('rides')
        .doc(rideId)
        .snapshots();

    final ratingStream = RatingService().watchDriverRatingSummary(driverId);

    return AlertDialog(
      title: const Text(
        'Informasi Driver',
        style: TextStyle(fontWeight: FontWeight.bold),
      ),
      content: SizedBox(
        width: 360,
        child: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: rideStream,
          builder: (context, rideSnapshot) {
            if (rideSnapshot.connectionState == ConnectionState.waiting) {
              return const SizedBox(
                height: 150,
                child: Center(child: CircularProgressIndicator()),
              );
            }

            final ride = rideSnapshot.data?.data() ?? <String, dynamic>{};
            final driverName =
                ride['driverName']?.toString().trim().isNotEmpty == true
                ? ride['driverName'].toString().trim()
                : 'Driver';

            return SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ProfileAvatar(
                    photoBase64: ride['driverPhotoBase64']?.toString(),
                    radius: 42,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    driverName,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 5),
                  StreamBuilder<DriverRatingSummaryData>(
                    stream: ratingStream,
                    builder: (context, ratingSnapshot) {
                      final summary =
                          ratingSnapshot.data ?? DriverRatingSummaryData.empty;
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            color: Colors.amber,
                            size: 21,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            summary.totalRatings == 0
                                ? 'Belum ada rating'
                                : '${summary.averageRating.toStringAsFixed(1)} (${summary.totalRatings} ulasan)',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              color: Colors.black87,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                  _LocationInfo(
                    icon: Icons.trip_origin,
                    label: 'Penjemputan',
                    value: booking['origin']?.toString() ?? '-',
                  ),
                  const SizedBox(height: 12),
                  _LocationInfo(
                    icon: Icons.location_on_outlined,
                    label: 'Destinasi',
                    value: booking['destination']?.toString() ?? '-',
                  ),
                ],
              ),
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Tutup'),
        ),
        FilledButton.icon(
          onPressed: bookingId.isEmpty
              ? null
              : () {
                  final navigator = Navigator.of(context);
                  navigator.pop();
                  navigator.push(
                    MaterialPageRoute<void>(
                      builder: (_) => ChatPage(bookingId: bookingId),
                    ),
                  );
                },
          icon: const Icon(Icons.chat_bubble_outline),
          label: const Text('Chat Driver'),
        ),
      ],
    );
  }
}

class _LocationInfo extends StatelessWidget {
  const _LocationInfo({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F7FD),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: const Color(0xFF0A4EA2), size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label.toUpperCase(),
                  style: const TextStyle(
                    color: Colors.black54,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
