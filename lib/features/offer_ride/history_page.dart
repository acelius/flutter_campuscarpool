import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'ride_service.dart';
import 'booking_management_service.dart';
import 'rating_service.dart';

const Color historyBlue = Color(0xFF0A4EA2);
const Color historyBackground = Color(0xFFF3F7FD);

// ==========================================
// HELPER FORMAT TANGGAL
// ==========================================

DateTime? _parseDate(dynamic value) {
  if (value is Timestamp) {
    return value.toDate();
  }

  if (value is DateTime) {
    return value;
  }

  if (value is String) {
    return DateTime.tryParse(value);
  }

  return null;
}

String _formatHistoryDate(dynamic value) {
  final date = _parseDate(value);

  if (date == null) return '-';

  const months = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  return '${date.day} ${months[date.month - 1]} ${date.year}';
}

// ==========================================
// HELPER FORMAT HARGA
// ==========================================

String _formatHistoryPrice(dynamic value) {
  final price = value is num ? value.toInt() : 0;

  final formatted = price.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (match) => '.',
  );

  return 'Rp$formatted';
}

// ==========================================
// HELPER STATUS
// ==========================================

String _historyStatusLabel(String status) {
  switch (status) {
    case 'completed':
      return 'Selesai';
    case 'cancelled':
      return 'Dibatalkan';
    case 'rejected':
      return 'Ditolak';
    default:
      return status;
  }
}

Color _historyStatusColor(String status) {
  switch (status) {
    case 'completed':
      return Colors.green;
    case 'cancelled':
    case 'rejected':
      return Colors.red;
    default:
      return Colors.grey;
  }
}

// ==========================================
// BADGE STATUS RIWAYAT
// ==========================================

class HistoryStatusBadge extends StatelessWidget {
  final String status;

  const HistoryStatusBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final color = _historyStatusColor(status);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        _historyStatusLabel(status),
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

// ==========================================
// HALAMAN UTAMA RIWAYAT
// ==========================================

class HistoryTab extends StatefulWidget {
  const HistoryTab({super.key});

  @override
  State<HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<HistoryTab> {
  late final RideService _rideService;
  late final BookingManagementService _bookingService;
  late final RatingService _ratingService;

  @override
  void initState() {
    super.initState();
    _rideService = RideService();
    _bookingService = BookingManagementService();
    _ratingService = RatingService();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: historyBackground,
      child: DefaultTabController(
        length: 2,
        child: Column(
          children: [
            Material(
              color: Colors.white,
              child: const TabBar(
                labelColor: historyBlue,
                unselectedLabelColor: Colors.grey,
                indicatorColor: historyBlue,
                tabs: [
                  Tab(icon: Icon(Icons.directions_car), text: 'Sebagai Driver'),
                  Tab(icon: Icon(Icons.person), text: 'Sebagai Passenger'),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  DriverHistoryList(service: _rideService),
                  PassengerHistoryList(
                    service: _bookingService,
                    ratingService: _ratingService,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DriverHistoryList extends StatefulWidget {
  final RideService service;

  const DriverHistoryList({super.key, required this.service});

  @override
  State<DriverHistoryList> createState() => _DriverHistoryListState();
}

class _DriverHistoryListState extends State<DriverHistoryList> {
  late Stream<List<Map<String, dynamic>>> _ridesStream;

  @override
  void initState() {
    super.initState();
    _ridesStream = widget.service.watchMyRides();
  }

  @override
  void didUpdateWidget(covariant DriverHistoryList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.service != widget.service) {
      _ridesStream = widget.service.watchMyRides();
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _ridesStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                'Gagal mengambil riwayat Driver: ${snapshot.error}',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        final histories = (snapshot.data ?? []).where((ride) {
          final status = ride['status'];
          return status == 'completed' || status == 'cancelled';
        }).toList();

        histories.sort((a, b) {
          final dateA =
              _parseDate(a['departureDate']) ??
              DateTime.fromMillisecondsSinceEpoch(0);
          final dateB =
              _parseDate(b['departureDate']) ??
              DateTime.fromMillisecondsSinceEpoch(0);
          return dateB.compareTo(dateA);
        });

        if (histories.isEmpty) {
          return const _HistoryEmptyState(
            icon: Icons.directions_car_outlined,
            title: 'Belum Ada Riwayat Perjalanan',
            description: 'Perjalanan yang sudah selesai atau dibatalkan akan muncul di sini.',
          );
        }

        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            _HistorySummary(
              count: histories.length,
              title: 'Total Riwayat Driver',
            ),
            const SizedBox(height: 14),
            ...histories.map(
              (ride) =>
                  DriverHistoryCard(key: ValueKey(ride['id']), ride: ride),
            ),
          ],
        );
      },
    );
  }
}

class DriverHistoryCard extends StatelessWidget {
  final Map<String, dynamic> ride;

  const DriverHistoryCard({super.key, required this.ride});

  @override
  Widget build(BuildContext context) {
    final status = ride['status']?.toString() ?? 'completed';

    return Card(
      color: Colors.white,
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Riwayat Perjalanan',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                HistoryStatusBadge(status: status),
              ],
            ),

            const Divider(height: 25),

            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.trip_origin, color: historyBlue, size: 19),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    ride['origin']?.toString() ?? '-',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),

            const Padding(
              padding: EdgeInsets.only(left: 8),
              child: SizedBox(
                height: 22,
                child: VerticalDivider(color: Colors.grey, thickness: 1.5),
              ),
            ),

            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.location_on,
                  color: Colors.redAccent,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    ride['destination']?.toString() ?? '-',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),

            const Divider(height: 25),

            _HistoryInfoRow(
              icon: Icons.calendar_month,
              label: 'Tanggal',
              value: _formatHistoryDate(ride['departureDate']),
            ),

            _HistoryInfoRow(
              icon: Icons.access_time,
              label: 'Waktu',
              value: ride['departureTime']?.toString() ?? '-',
            ),

            _HistoryInfoRow(
              icon: Icons.event_seat,
              label: 'Kursi tersedia',
              value: '${ride['availableSeats'] ?? 0}',
            ),

            _HistoryInfoRow(
              icon: Icons.payments,
              label: 'Harga per kursi',
              value: _formatHistoryPrice(ride['pricePerSeat']),
            ),

            if (status == 'completed' && ride['completedAt'] != null)
              _HistoryInfoRow(
                icon: Icons.check_circle,
                label: 'Selesai pada',
                value: _formatHistoryDate(ride['completedAt']),
              ),

            if (status == 'cancelled')
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Text(
                  'Perjalanan ini telah dibatalkan.',
                  style: TextStyle(color: Colors.red, fontSize: 12),
                ),
              ),

            if (status == 'completed')
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Text(
                  'Perjalanan berhasil diselesaikan.',
                  style: TextStyle(color: Colors.green, fontSize: 12),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// RIWAYAT PASSENGER
// ==========================================

class PassengerHistoryList extends StatefulWidget {
  final BookingManagementService service;
  final RatingService ratingService;

  const PassengerHistoryList({
    super.key,
    required this.service,
    required this.ratingService,
  });

  @override
  State<PassengerHistoryList> createState() => _PassengerHistoryListState();
}

class _PassengerHistoryListState extends State<PassengerHistoryList> {
  late Stream<List<Map<String, dynamic>>> _bookingsStream;

  @override
  void initState() {
    super.initState();
    _bookingsStream = widget.service.watchMyBookings();
  }

  @override
  void didUpdateWidget(covariant PassengerHistoryList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.service != widget.service) {
      _bookingsStream = widget.service.watchMyBookings();
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: _bookingsStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                'Gagal mengambil riwayat Passenger: ${snapshot.error}',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        final histories = (snapshot.data ?? []).where((booking) {
          final status = booking['status'];
          return status == 'completed' ||
              status == 'rejected' ||
              status == 'cancelled';
        }).toList();

        histories.sort((a, b) {
          final dateA =
              _parseDate(a['createdAt']) ??
              DateTime.fromMillisecondsSinceEpoch(0);
          final dateB =
              _parseDate(b['createdAt']) ??
              DateTime.fromMillisecondsSinceEpoch(0);
          return dateB.compareTo(dateA);
        });

        if (histories.isEmpty) {
          return const _HistoryEmptyState(
            icon: Icons.history,
            title: 'Belum Ada Riwayat Booking',
            description:
                'Booking yang sudah selesai atau ditolak akan muncul di sini.',
          );
        }

        return ListView(
          padding: const EdgeInsets.all(14),
          children: [
            _HistorySummary(
              count: histories.length,
              title: 'Total Riwayat Passenger',
            ),
            const SizedBox(height: 14),
            ...histories.map(
              (booking) => PassengerHistoryCard(
                key: ValueKey(booking['id']),
                booking: booking,
                ratingService: widget.ratingService,
              ),
            ),
          ],
        );
      },
    );
  }
}

class PassengerHistoryCard extends StatelessWidget {
  final Map<String, dynamic> booking;
  final RatingService ratingService;

  const PassengerHistoryCard({
    super.key,
    required this.booking,
    required this.ratingService,
  });

  @override
  Widget build(BuildContext context) {
    final status = booking['status']?.toString() ?? 'completed';

    return Card(
      color: Colors.white,
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Riwayat Booking',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                HistoryStatusBadge(status: status),
              ],
            ),

            const Divider(height: 25),

            Text(
              '${booking['origin'] ?? '-'} → ${booking['destination'] ?? '-'}',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                color: historyBlue,
              ),
            ),

            const SizedBox(height: 14),

            _HistoryInfoRow(
              icon: Icons.calendar_month,
              label: 'Tanggal perjalanan',
              value: _formatHistoryDate(booking['departureDate']),
            ),

            _HistoryInfoRow(
              icon: Icons.access_time,
              label: 'Waktu',
              value: booking['departureTime']?.toString() ?? '-',
            ),

            _HistoryInfoRow(
              icon: Icons.event_seat,
              label: 'Jumlah kursi',
              value: '${booking['seatsRequested'] ?? 1}',
            ),

            _HistoryInfoRow(
              icon: Icons.payments,
              label: 'Biaya',
              value: _formatHistoryPrice(booking['pricePerSeat']),
            ),

            if (status == 'completed') ...[
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Text(
                  'Kedatangan telah dikonfirmasi.',
                  style: TextStyle(color: Colors.green, fontSize: 12),
                ),
              ),

              const SizedBox(height: 12),

              _PassengerRatingSection(
                bookingId: booking['id'].toString(),
                service: ratingService,
              ),
            ],

            if (status == 'rejected')
              const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Text(
                  'Permintaan booking ditolak oleh Driver.',
                  style: TextStyle(color: Colors.red, fontSize: 12),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// BAGIAN RATING PASSENGER
// ==========================================

class _PassengerRatingSection extends StatefulWidget {
  final String bookingId;
  final RatingService service;

  const _PassengerRatingSection({
    required this.bookingId,
    required this.service,
  });

  @override
  State<_PassengerRatingSection> createState() =>
      _PassengerRatingSectionState();
}

class _PassengerRatingSectionState extends State<_PassengerRatingSection> {
  late Stream<Map<String, dynamic>?> _ratingStream;

  @override
  void initState() {
    super.initState();
    _ratingStream = widget.service.watchRatingForBooking(widget.bookingId);
  }

  @override
  void didUpdateWidget(covariant _PassengerRatingSection oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.bookingId != widget.bookingId ||
        oldWidget.service != widget.service) {
      _ratingStream = widget.service.watchRatingForBooking(widget.bookingId);
    }
  }

  Future<void> _showRatingDialog() async {
    final submitted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return _RatingDialog(
          bookingId: widget.bookingId,
          service: widget.service,
        );
      },
    );

    if (!mounted || submitted != true) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Rating berhasil dikirim.'),
        backgroundColor: Colors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Map<String, dynamic>?>(
      stream: _ratingStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(8),
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }

        if (snapshot.hasError) {
          return const Text(
            'Gagal mengambil informasi rating.',
            style: TextStyle(color: Colors.red, fontSize: 12),
          );
        }

        final ratingData = snapshot.data;

        if (ratingData == null) {
          return SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _showRatingDialog,
              icon: const Icon(Icons.star, color: Colors.amber),
              label: const Text('Berikan Rating'),
            ),
          );
        }

        final ratingValue = (ratingData['rating'] as num?)?.toInt() ?? 0;
        final review = ratingData['review']?.toString() ?? '';

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFEAF3FF),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Rating yang Kamu Berikan',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  ...List.generate(5, (index) {
                    return Icon(
                      index < ratingValue ? Icons.star : Icons.star_border,
                      color: Colors.amber,
                      size: 21,
                    );
                  }),
                  const SizedBox(width: 8),
                  Text(
                    '$ratingValue/5',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              if (review.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(review, style: const TextStyle(fontSize: 12)),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _RatingDialog extends StatefulWidget {
  final String bookingId;
  final RatingService service;

  const _RatingDialog({required this.bookingId, required this.service});

  @override
  State<_RatingDialog> createState() => _RatingDialogState();
}

class _RatingDialogState extends State<_RatingDialog> {
  late final TextEditingController _reviewController;

  int _selectedRating = 5;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _reviewController = TextEditingController();
  }

  @override
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  Future<void> _submitRating() async {
    if (_isSubmitting) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      await widget.service.submitRating(
        bookingId: widget.bookingId,
        rating: _selectedRating,
        review: _reviewController.text,
      );

      if (!mounted) return;

      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isSubmitting = false;
        _errorMessage = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isSubmitting,
      child: AlertDialog(
        title: const Text('Beri Rating untuk Driver'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Bagaimana pengalaman perjalananmu?',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 15),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (index) {
                  final value = index + 1;

                  return IconButton(
                    onPressed: _isSubmitting
                        ? null
                        : () {
                            setState(() {
                              _selectedRating = value;
                            });
                          },
                    icon: Icon(
                      value <= _selectedRating ? Icons.star : Icons.star_border,
                      color: Colors.amber,
                      size: 32,
                    ),
                  );
                }),
              ),
              Text(
                '$_selectedRating dari 5 bintang',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 15),
              TextField(
                controller: _reviewController,
                maxLength: 500,
                maxLines: 4,
                enabled: !_isSubmitting,
                decoration: const InputDecoration(
                  labelText: 'Ulasan',
                  hintText: 'Tuliskan pengalaman perjalananmu...',
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _errorMessage!,
                    style: const TextStyle(color: Colors.red, fontSize: 12),
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _isSubmitting
                ? null
                : () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: _isSubmitting ? null : _submitRating,
            child: _isSubmitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text('Kirim Rating'),
          ),
        ],
      ),
    );
  }
}

// RINGKASAN RIWAYAT
// ==========================================

class _HistorySummary extends StatelessWidget {
  final int count;
  final String title;

  const _HistorySummary({required this.count, required this.title});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const CircleAvatar(
            backgroundColor: Color(0xFFEAF3FF),
            child: Icon(Icons.history, color: historyBlue),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                ),
                const SizedBox(height: 3),
                Text(
                  '$count perjalanan',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                    color: historyBlue,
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

// ==========================================
// BARIS INFORMASI RIWAYAT
// ==========================================

class _HistoryInfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _HistoryInfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Icon(icon, size: 18, color: historyBlue),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

// ==========================================
// EMPTY STATE RIWAYAT
// ==========================================

class _HistoryEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;

  const _HistoryEmptyState({
    required this.icon,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 75, color: Colors.blueGrey),
            const SizedBox(height: 15),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              description,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}
