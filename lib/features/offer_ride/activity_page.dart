import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'booking_management_service.dart';

class ActivityPage extends StatefulWidget {
  const ActivityPage({super.key});

  @override
  State<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends State<ActivityPage> {
  late final BookingManagementService _bookingService;
  late final Stream<List<Map<String, dynamic>>> _driverBookings;
  late final Stream<List<Map<String, dynamic>>> _passengerBookings;

  @override
  void initState() {
    super.initState();
    _bookingService = BookingManagementService();
    _driverBookings = _bookingService.watchIncomingBookings();
    _passengerBookings = _bookingService.watchMyBookings();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text(
            'Aktivitas Booking',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.directions_car), text: 'Driver'),
              Tab(icon: Icon(Icons.person), text: 'Passenger'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _BookingActivityList(stream: _driverBookings, isDriver: true),
            _BookingActivityList(stream: _passengerBookings, isDriver: false),
          ],
        ),
      ),
    );
  }
}

class _BookingActivityList extends StatelessWidget {
  final Stream<List<Map<String, dynamic>>> stream;
  final bool isDriver;

  const _BookingActivityList({required this.stream, required this.isDriver});

  DateTime _dateOf(Map<String, dynamic> booking) {
    final value = booking['updatedAt'] ?? booking['createdAt'];
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  String _formatDate(DateTime date) {
    if (date.millisecondsSinceEpoch == 0) return 'Waktu tidak tersedia';
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$day/$month/${date.year} • $hour:$minute';
  }

  String _statusTitle(String status) {
    switch (status) {
      case 'pending':
        return isDriver
            ? 'Ada pengajuan booking baru'
            : 'Pengajuan booking terkirim';
      case 'accepted':
      case 'approved':
      case 'confirmed':
        return isDriver
            ? 'Booking berhasil diterima'
            : 'Booking diterima Driver';
      case 'rejected':
        return isDriver
            ? 'Pengajuan booking ditolak'
            : 'Booking ditolak Driver';
      case 'in_progress':
        return 'Perjalanan sedang berlangsung';
      case 'completed':
        return 'Perjalanan telah selesai';
      case 'cancelled':
        return 'Perjalanan dibatalkan';
      default:
        return 'Pembaruan booking';
    }
  }

  String _statusDescription(String status) {
    switch (status) {
      case 'pending':
        return isDriver
            ? 'Periksa tab Booking Masuk untuk menerima atau menolak permintaan.'
            : 'Menunggu Driver memproses pengajuan perjalananmu.';
      case 'accepted':
      case 'approved':
      case 'confirmed':
        return 'Booking sudah disetujui. Periksa detail perjalanan untuk informasi selanjutnya.';
      case 'rejected':
        return 'Kamu dapat mencari perjalanan lain yang tersedia.';
      case 'in_progress':
        return 'Perjalanan sedang berjalan. Ikuti proses konfirmasi kedatangan di menu Perjalanan.';
      case 'completed':
        return isDriver
            ? 'Passenger sudah mengonfirmasi perjalanan selesai.'
            : 'Perjalanan selesai. Kamu dapat memberikan rating kepada Driver melalui Riwayat.';
      case 'cancelled':
        return 'Perjalanan ini tidak lagi berlangsung.';
      default:
        return 'Status booking telah diperbarui.';
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'accepted':
      case 'approved':
      case 'confirmed':
      case 'completed':
        return Colors.green;
      case 'rejected':
      case 'cancelled':
        return Colors.red;
      case 'in_progress':
        return Colors.blue;
      default:
        return Colors.orange;
    }
  }

  IconData _statusIcon(String status) {
    switch (status) {
      case 'accepted':
      case 'approved':
      case 'confirmed':
        return Icons.check_circle_outline;
      case 'rejected':
      case 'cancelled':
        return Icons.cancel_outlined;
      case 'in_progress':
        return Icons.directions_car;
      case 'completed':
        return Icons.flag_outlined;
      default:
        return Icons.notifications_active_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Aktivitas belum dapat dimuat. Periksa koneksi dan Firestore Rules.\n\n${snapshot.error}',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        final bookings = [...(snapshot.data ?? [])];
        bookings.sort((a, b) => _dateOf(b).compareTo(_dateOf(a)));

        if (bookings.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.notifications_none,
                    size: 54,
                    color: Colors.grey.shade400,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Belum ada aktivitas booking',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Perubahan status booking akan tampil di halaman ini.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey),
                  ),
                ],
              ),
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: bookings.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, index) {
            final booking = bookings[index];
            final status = (booking['status'] ?? '').toString();
            final origin = (booking['origin'] ?? '-').toString();
            final destination = (booking['destination'] ?? '-').toString();
            final passengerName = (booking['passengerName'] ?? 'Passenger')
                .toString();
            final date = _formatDate(_dateOf(booking));
            final color = _statusColor(status);

            return Card(
              color: Colors.white,
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      backgroundColor: color.withValues(alpha: 0.12),
                      child: Icon(_statusIcon(status), color: color),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _statusTitle(status),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            '$origin → $destination',
                            style: const TextStyle(fontSize: 13),
                          ),
                          if (isDriver) ...[
                            const SizedBox(height: 3),
                            Text(
                              'Passenger: $passengerName',
                              style: const TextStyle(
                                color: Colors.grey,
                                fontSize: 12,
                              ),
                            ),
                          ],
                          const SizedBox(height: 7),
                          Text(
                            _statusDescription(status),
                            style: const TextStyle(
                              color: Colors.black54,
                              fontSize: 12,
                              height: 1.35,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            date,
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        status.isEmpty ? '-' : status.replaceAll('_', ' '),
                        style: TextStyle(
                          color: color,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
