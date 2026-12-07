import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'ride_service.dart';
import 'booking_management_service.dart';
import 'history_page.dart';

const Color primaryBlue = Color(0xFF0A4EA2);
const Color backgroundColor = Color(0xFFF3F7FD);

// ==========================================
// FORMAT TANGGAL
// ==========================================

String formatDate(dynamic value) {
  DateTime? date;

  if (value is Timestamp) {
    date = value.toDate();
  } else if (value is DateTime) {
    date = value;
  } else if (value is String) {
    date = DateTime.tryParse(value);
  }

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
// FORMAT HARGA
// ==========================================

String formatPrice(dynamic value) {
  final price = value is num ? value.toInt() : 0;

  return 'Rp${price.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (match) => '.',
  )}';
}

// ==========================================
// LABEL STATUS
// ==========================================

String statusLabel(String status) {
  switch (status) {
    case 'pending':
      return 'Menunggu';
    case 'accepted':
    case 'approved':
    case 'confirmed':
      return 'Diterima';
    case 'rejected':
      return 'Ditolak';
    case 'available':
      return 'Tersedia';
    case 'in_progress':
      return 'Sedang Berjalan';
    case 'completed':
      return 'Selesai';
    case 'cancelled':
      return 'Dibatalkan';
    default:
      return status;
  }
}

// ==========================================
// WARNA STATUS
// ==========================================

Color statusColor(String status) {
  switch (status) {
    case 'pending':
      return Colors.orange;
    case 'accepted':
    case 'approved':
    case 'confirmed':
    case 'completed':
      return Colors.green;
    case 'rejected':
    case 'cancelled':
      return Colors.red;
    case 'available':
      return Colors.blue;
    case 'in_progress':
      return Colors.deepOrange;
    default:
      return Colors.grey;
  }
}

// ==========================================
// BADGE STATUS
// ==========================================

class StatusBadge extends StatelessWidget {
  final String status;

  const StatusBadge({
    super.key,
    required this.status,
  });

  @override
  Widget build(BuildContext context) {
    final color = statusColor(status);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 11,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        statusLabel(status),
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.bold,
          fontSize: 11,
        ),
      ),
    );
  }
}

// ==========================================
// WIDGET INFORMASI
// ==========================================

class InfoLine extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const InfoLine({
    super.key,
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
          Icon(
            icon,
            color: primaryBlue,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.grey,
                fontSize: 12,
              ),
            ),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ==========================================
// EMPTY STATE
// ==========================================

class EmptyMessage extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;

  const EmptyMessage({
    super.key,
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
            Icon(
              icon,
              size: 75,
              color: Colors.blueGrey,
            ),
            const SizedBox(height: 15),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              description,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.grey,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// HALAMAN UTAMA PERJALANAN SAYA
// ==========================================

class MyRidesPage extends StatelessWidget {
  const MyRidesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final rideService = RideService();
    final bookingService = BookingManagementService();

    return Container(
      color: backgroundColor,
      child: DefaultTabController(
        length: 4,
        child: Column(
          children: [
            Material(
              color: Colors.white,
              child: const TabBar(
                isScrollable: true,
                labelColor: primaryBlue,
                unselectedLabelColor: Colors.grey,
                indicatorColor: primaryBlue,
                tabs: [
                  Tab(
                    icon: Icon(Icons.directions_car),
                    text: 'Tawaran Saya',
                  ),
                  Tab(
                    icon: Icon(Icons.assignment),
                    text: 'Booking Masuk',
                  ),
                  Tab(
                    icon: Icon(Icons.confirmation_number),
                    text: 'Booking Saya',
                  ),
                  Tab(
                    icon: Icon(Icons.history),
                    text: 'Riwayat',
                  ),
                ],
              ),
            ),
            Expanded(
              child: TabBarView(
                children: [
                  DriverRidesTab(
                    service: rideService,
                    bookingService: bookingService,
                  ),
                  IncomingBookingsTab(
                    service: bookingService,
                  ),
                  MyBookingsTab(
                    service: bookingService,
                  ),
                  const HistoryTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// TAB 1: TAWARAN DRIVER
// ==========================================

class DriverRidesTab extends StatelessWidget {
  final RideService service;
  final BookingManagementService bookingService;

  const DriverRidesTab({
    super.key,
    required this.service,
    required this.bookingService,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: service.watchMyRides(),
      builder: (context, snapshot) {
        if (snapshot.connectionState ==
            ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(),
          );
        }

        if (snapshot.hasError) {
          return Center(
            child: Text(
              'Gagal mengambil perjalanan: ${snapshot.error}',
            ),
          );
        }

        final rides = snapshot.data ?? [];

        if (rides.isEmpty) {
          return const EmptyMessage(
            icon: Icons.directions_car_outlined,
            title: 'Belum Ada Tawaran',
            description:
                'Perjalanan yang kamu publikasikan akan muncul di sini.',
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(14),
          itemCount: rides.length,
          itemBuilder: (context, index) {
            return DriverRideCard(
              ride: rides[index],
              service: service,
              bookingService: bookingService,
            );
          },
        );
      },
    );
  }
}

// ==========================================
// CARD PERJALANAN DRIVER
// ==========================================

class DriverRideCard extends StatelessWidget {
  final Map<String, dynamic> ride;
  final RideService service;
  final BookingManagementService bookingService;

  const DriverRideCard({
    super.key,
    required this.ride,
    required this.service,
    required this.bookingService,
  });

  // ==========================================
  // EKSEKUSI AKSI
  // ==========================================

  Future<void> executeAction(
    BuildContext context, {
    required String title,
    required String message,
    required String successMessage,
    required Future<void> Function() action,
  }) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Kembali'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Ya, Lanjutkan'),
            ),
          ],
        );
      },
    );

    if (confirm != true) return;

    try {
      await action();

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(successMessage),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.toString().replaceFirst('Exception: ', ''),
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final rideId = ride['id'].toString();
    final status = ride['status']?.toString() ?? 'available';

    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: bookingService.watchBookingsForRide(rideId),
      builder: (context, bookingSnapshot) {
        final bookings = bookingSnapshot.data ?? [];

        final loading =
            bookingSnapshot.connectionState ==
                ConnectionState.waiting;

        final pendingCount = bookings
            .where((b) => b['status'] == 'pending')
            .length;

        final acceptedCount = bookings
            .where((b) => b['status'] == 'accepted')
            .length;

        final inProgressCount = bookings
            .where((b) => b['status'] == 'in_progress')
            .length;

        final completedCount = bookings
            .where((b) => b['status'] == 'completed')
            .length;

        final rejectedCount = bookings
            .where((b) => b['status'] == 'rejected')
            .length;

        final canStart =
            status == 'available' &&
            !loading &&
            !bookingSnapshot.hasError &&
            pendingCount == 0 &&
            acceptedCount > 0 &&
            bookings.every(
              (b) =>
                  b['status'] == 'accepted' ||
                  b['status'] == 'rejected',
            );

        final canComplete =
            status == 'in_progress' &&
            !loading &&
            !bookingSnapshot.hasError &&
            completedCount > 0 &&
            bookings.every(
              (b) =>
                  b['status'] == 'completed' ||
                  b['status'] == 'rejected',
            );

        final canCancel =
            status == 'available' &&
            !loading &&
            !bookingSnapshot.hasError &&
            bookings.every(
              (b) => b['status'] == 'rejected',
            );

        return Card(
          color: Colors.white,
          margin: const EdgeInsets.only(bottom: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment:
                      MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Publikasi Perjalanan',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    StatusBadge(status: status),
                  ],
                ),

                const SizedBox(height: 16),

                Text(
                  '${ride['origin']} → ${ride['destination']}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: primaryBlue,
                  ),
                ),

                const Divider(height: 25),

                InfoLine(
                  icon: Icons.calendar_month,
                  label: 'Tanggal',
                  value: formatDate(ride['departureDate']),
                ),

                InfoLine(
                  icon: Icons.access_time,
                  label: 'Waktu',
                  value: '${ride['departureTime'] ?? '-'}',
                ),

                InfoLine(
                  icon: Icons.event_seat,
                  label: 'Kursi tersedia',
                  value: '${ride['availableSeats'] ?? 0}',
                ),

                InfoLine(
                  icon: Icons.payments,
                  label: 'Harga per kursi',
                  value: formatPrice(ride['pricePerSeat']),
                ),

                const Divider(height: 25),

                const Text(
                  'Informasi Booking',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 10),

                if (bookingSnapshot.hasError)
                  Text(
                    'Gagal mengambil booking: ${bookingSnapshot.error}',
                    style: const TextStyle(
                      color: Colors.red,
                      fontSize: 12,
                    ),
                  )
                else if (loading)
                  const Center(
                    child: CircularProgressIndicator(),
                  )
                else if (bookings.isEmpty)
                  const Text(
                    'Belum ada Passenger yang mengajukan booking.',
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: 12,
                    ),
                  )
                else ...[
                  InfoLine(
                    icon: Icons.hourglass_empty,
                    label: 'Menunggu',
                    value: '$pendingCount Passenger',
                  ),
                  InfoLine(
                    icon: Icons.check_circle_outline,
                    label: 'Diterima',
                    value: '$acceptedCount Passenger',
                  ),
                  InfoLine(
                    icon: Icons.directions_car,
                    label: 'Sedang berjalan',
                    value: '$inProgressCount Passenger',
                  ),
                  InfoLine(
                    icon: Icons.flag,
                    label: 'Selesai konfirmasi',
                    value: '$completedCount Passenger',
                  ),
                  InfoLine(
                    icon: Icons.close,
                    label: 'Ditolak',
                    value: '$rejectedCount Passenger',
                  ),

                  const SizedBox(height: 8),

                  ...bookings.map((booking) {
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const CircleAvatar(
                        radius: 17,
                        child: Icon(
                          Icons.person,
                          size: 18,
                        ),
                      ),
                      title: Text(
                        booking['passengerName']?.toString() ??
                            'Passenger',
                        style: const TextStyle(fontSize: 13),
                      ),
                      trailing: StatusBadge(
                        status: booking['status']?.toString() ??
                            'pending',
                      ),
                    );
                  }),
                ],

                const SizedBox(height: 15),

                // AKSI PERJALANAN TERSEDIA
                if (status == 'available') ...[
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: canCancel
                              ? () => executeAction(
                                    context,
                                    title: 'Batalkan Perjalanan?',
                                    message:
                                        'Apakah kamu yakin ingin membatalkan perjalanan ini?',
                                    successMessage:
                                        'Perjalanan berhasil dibatalkan.',
                                    action: () =>
                                        service.cancelRide(rideId),
                                  )
                              : null,
                          child: const Text(
                            'Batalkan',
                            style: TextStyle(color: Colors.red),
                          ),
                        ),
                      ),

                      const SizedBox(width: 10),

                      Expanded(
                        child: FilledButton.icon(
                          onPressed: canStart
                              ? () => executeAction(
                                    context,
                                    title: 'Mulai Perjalanan?',
                                    message:
                                        'Pastikan kamu siap mengantar seluruh Passenger yang diterima.',
                                    successMessage:
                                        'Perjalanan berhasil dimulai.',
                                    action: () => bookingService
                                        .startRide(rideId),
                                  )
                              : null,
                          icon: const Icon(Icons.play_arrow),
                          label: const Text('Mulai'),
                        ),
                      ),
                    ],
                  ),

                  if (pendingCount > 0)
                    const Padding(
                      padding: EdgeInsets.only(top: 10),
                      child: Text(
                        'Proses seluruh permintaan booking sebelum memulai perjalanan.',
                        style: TextStyle(
                          color: Colors.orange,
                          fontSize: 12,
                        ),
                      ),
                    )
                  else if (acceptedCount == 0)
                    const Padding(
                      padding: EdgeInsets.only(top: 10),
                      child: Text(
                        'Belum ada Passenger dengan booking yang diterima.',
                        style: TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                    ),
                ],

                // AKSI PERJALANAN BERJALAN
                if (status == 'in_progress') ...[
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: canComplete
                          ? () => executeAction(
                                context,
                                title: 'Selesaikan Perjalanan?',
                                message:
                                    'Seluruh Passenger sudah mengonfirmasi kedatangan. Selesaikan perjalanan ini?',
                                successMessage:
                                    'Perjalanan berhasil diselesaikan.',
                                action: () => bookingService
                                    .completeRide(rideId),
                              )
                          : null,
                      icon: const Icon(Icons.flag),
                      label: const Text(
                        'Selesaikan Perjalanan',
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.green,
                      ),
                    ),
                  ),

                  if (!canComplete)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        inProgressCount > 0
                            ? 'Menunggu $inProgressCount Passenger mengonfirmasi kedatangan.'
                            : 'Perjalanan belum dapat diselesaikan. Periksa status booking Passenger.',
                        style: const TextStyle(
                          color: Colors.orange,
                          fontSize: 12,
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

// ==========================================
// TAB 2: BOOKING MASUK
// ==========================================

class IncomingBookingsTab extends StatelessWidget {
  final BookingManagementService service;

  const IncomingBookingsTab({
    super.key,
    required this.service,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: service.watchIncomingBookings(),
      builder: (context, snapshot) {
        if (snapshot.connectionState ==
            ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(),
          );
        }

        if (snapshot.hasError) {
          return Center(
            child: Text(
              'Gagal mengambil booking: ${snapshot.error}',
            ),
          );
        }

        final bookings = snapshot.data ?? [];

        if (bookings.isEmpty) {
          return const EmptyMessage(
            icon: Icons.inbox_outlined,
            title: 'Belum Ada Booking Masuk',
            description:
                'Permintaan dari Passenger akan muncul di halaman ini.',
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(14),
          itemCount: bookings.length,
          itemBuilder: (context, index) {
            return IncomingBookingCard(
              booking: bookings[index],
              service: service,
            );
          },
        );
      },
    );
  }
}

// ==========================================
// CARD BOOKING MASUK
// ==========================================

class IncomingBookingCard extends StatelessWidget {
  final Map<String, dynamic> booking;
  final BookingManagementService service;

  const IncomingBookingCard({
    super.key,
    required this.booking,
    required this.service,
  });

  Future<void> processBooking(
    BuildContext context, {
    required bool approve,
  }) async {
    final bookingId = booking['id'].toString();

    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(
            approve ? 'Terima Booking?' : 'Tolak Booking?',
          ),
          content: Text(
            approve
                ? 'Kamu akan menerima permintaan perjalanan dari Passenger ini.'
                : 'Kamu akan menolak permintaan perjalanan ini.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Kembali'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              style: FilledButton.styleFrom(
                backgroundColor:
                    approve ? Colors.green : Colors.red,
              ),
              child: Text(approve ? 'Terima' : 'Tolak'),
            ),
          ],
        );
      },
    );

    if (confirm != true) return;

    try {
      if (approve) {
        await service.approveBooking(bookingId);
      } else {
        await service.rejectBooking(bookingId);
      }

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            approve
                ? 'Booking berhasil diterima.'
                : 'Booking berhasil ditolak.',
          ),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.toString().replaceFirst('Exception: ', ''),
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final status =
        booking['status']?.toString() ?? 'pending';

    final isPending = status == 'pending';

    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment:
                  MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Permintaan Booking',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                StatusBadge(status: status),
              ],
            ),

            const SizedBox(height: 16),

            Row(
              children: [
                const CircleAvatar(
                  backgroundColor: Color(0xFFEAF3FF),
                  child: Icon(
                    Icons.person,
                    color: primaryBlue,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      Text(
                        booking['passengerName']?.toString() ??
                            'Passenger',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const Text(
                        'Passenger',
                        style: TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const Divider(height: 25),

            Text(
              '${booking['origin'] ?? '-'} → ${booking['destination'] ?? '-'}',
              style: const TextStyle(
                color: primaryBlue,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 10),

            InfoLine(
              icon: Icons.calendar_month,
              label: 'Tanggal',
              value: formatDate(booking['departureDate']),
            ),

            InfoLine(
              icon: Icons.access_time,
              label: 'Waktu',
              value: '${booking['departureTime'] ?? '-'}',
            ),

            InfoLine(
              icon: Icons.event_seat,
              label: 'Kursi diminta',
              value: '${booking['seatsRequested'] ?? 1}',
            ),

            InfoLine(
              icon: Icons.payments,
              label: 'Harga per kursi',
              value: formatPrice(booking['pricePerSeat']),
            ),

            if (isPending) ...[
              const SizedBox(height: 16),

              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        processBooking(
                          context,
                          approve: false,
                        );
                      },
                      icon: const Icon(
                        Icons.close,
                        color: Colors.red,
                      ),
                      label: const Text(
                        'Tolak',
                        style: TextStyle(color: Colors.red),
                      ),
                    ),
                  ),

                  const SizedBox(width: 10),

                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () {
                        processBooking(
                          context,
                          approve: true,
                        );
                      },
                      icon: const Icon(Icons.check),
                      label: const Text('Terima'),
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.green,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ==========================================
// TAB 3: BOOKING SAYA
// ==========================================

class MyBookingsTab extends StatelessWidget {
  final BookingManagementService service;

  const MyBookingsTab({
    super.key,
    required this.service,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: service.watchMyBookings(),
      builder: (context, snapshot) {
        if (snapshot.connectionState ==
            ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(),
          );
        }

        if (snapshot.hasError) {
          return Center(
            child: Text(
              'Gagal mengambil booking: ${snapshot.error}',
            ),
          );
        }

        final bookings = snapshot.data ?? [];

        if (bookings.isEmpty) {
          return const EmptyMessage(
            icon: Icons.confirmation_number_outlined,
            title: 'Belum Ada Booking',
            description:
                'Pengajuan tumpangan yang kamu buat akan muncul di sini.',
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(14),
          itemCount: bookings.length,
          itemBuilder: (context, index) {
            return PassengerBookingCard(
              booking: bookings[index],
              service: service,
            );
          },
        );
      },
    );
  }
}

// ==========================================
// CARD BOOKING PASSENGER
// ==========================================

class PassengerBookingCard extends StatelessWidget {
  final Map<String, dynamic> booking;
  final BookingManagementService service;

  const PassengerBookingCard({
    super.key,
    required this.booking,
    required this.service,
  });

  Future<void> confirmArrival(BuildContext context) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Konfirmasi Kedatangan'),
          content: const Text(
            'Apakah kamu sudah sampai di lokasi tujuan dengan selamat?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Belum'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              style: FilledButton.styleFrom(
                backgroundColor: Colors.green,
              ),
              child: const Text('Ya, Sudah Sampai'),
            ),
          ],
        );
      },
    );

    if (confirm != true) return;

    try {
      await service.confirmArrival(
        booking['id'].toString(),
      );

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Konfirmasi kedatangan berhasil dikirim.',
          ),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.toString().replaceFirst('Exception: ', ''),
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final status =
        booking['status']?.toString() ?? 'pending';

    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment:
                  MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Booking Perjalanan',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                StatusBadge(status: status),
              ],
            ),

            const SizedBox(height: 16),

            Text(
              '${booking['origin'] ?? '-'} → ${booking['destination'] ?? '-'}',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: primaryBlue,
              ),
            ),

            const Divider(height: 25),

            InfoLine(
              icon: Icons.calendar_month,
              label: 'Tanggal',
              value: formatDate(booking['departureDate']),
            ),

            InfoLine(
              icon: Icons.access_time,
              label: 'Waktu',
              value: '${booking['departureTime'] ?? '-'}',
            ),

            InfoLine(
              icon: Icons.event_seat,
              label: 'Kursi',
              value: '${booking['seatsRequested'] ?? 1}',
            ),

            InfoLine(
              icon: Icons.payments,
              label: 'Harga per kursi',
              value: formatPrice(booking['pricePerSeat']),
            ),

            const SizedBox(height: 12),

            if (status == 'pending')
              const Text(
                'Menunggu persetujuan Driver.',
                style: TextStyle(
                  color: Colors.orange,
                  fontSize: 12,
                ),
              ),

            if (status == 'accepted')
              const Text(
                'Booking diterima. Menunggu Driver memulai perjalanan.',
                style: TextStyle(
                  color: Colors.green,
                  fontSize: 12,
                ),
              ),

            if (status == 'in_progress') ...[
              const Text(
                'Perjalanan sedang berlangsung. Konfirmasikan setelah sampai.',
                style: TextStyle(
                  color: Colors.blue,
                  fontSize: 12,
                ),
              ),

              const SizedBox(height: 15),

              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () {
                    confirmArrival(context);
                  },
                  icon: const Icon(Icons.check_circle),
                  label: const Text(
                    'Konfirmasi Sudah Sampai',
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.green,
                  ),
                ),
              ),
            ],

            if (status == 'completed')
              const Row(
                children: [
                  Icon(
                    Icons.verified,
                    color: Colors.green,
                    size: 18,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Kedatangan berhasil dikonfirmasi. Perjalanan selesai.',
                      style: TextStyle(
                        color: Colors.green,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),

            if (status == 'rejected')
              const Text(
                'Maaf, permintaan booking kamu ditolak Driver.',
                style: TextStyle(
                  color: Colors.red,
                  fontSize: 12,
                ),
              ),

            if (status == 'cancelled')
              const Text(
                'Perjalanan dibatalkan.',
                style: TextStyle(
                  color: Colors.red,
                  fontSize: 12,
                ),
              ),
          ],
        ),
      ),
    );
  }
}