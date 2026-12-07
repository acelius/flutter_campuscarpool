import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class BookingManagementService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final FirebaseAuth _auth = FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _bookings =>
      _firestore.collection('bookings');

  CollectionReference<Map<String, dynamic>> get _rides =>
      _firestore.collection('rides');

  // ==========================================
  // HELPER TANGGAL
  // ==========================================

  DateTime _getDate(dynamic value) {
    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  // ==========================================
  // BOOKING MASUK UNTUK DRIVER
  // ==========================================

  Stream<List<Map<String, dynamic>>> watchIncomingBookings() {
    final user = _auth.currentUser;

    if (user == null) {
      return Stream.value([]);
    }

    return _bookings.where('driverId', isEqualTo: user.uid).snapshots().map((
      snapshot,
    ) {
      final bookings = snapshot.docs.map((doc) {
        return {'id': doc.id, ...doc.data()};
      }).toList();

      bookings.sort((a, b) {
        return _getDate(b['createdAt']).compareTo(_getDate(a['createdAt']));
      });

      return bookings;
    });
  }

  // ==========================================
  // BOOKING MILIK PASSENGER
  // ==========================================

  Stream<List<Map<String, dynamic>>> watchMyBookings() {
    final user = _auth.currentUser;

    if (user == null) {
      return Stream.value([]);
    }

    return _bookings.where('passengerId', isEqualTo: user.uid).snapshots().map((
      snapshot,
    ) {
      final bookings = snapshot.docs.map((doc) {
        return {'id': doc.id, ...doc.data()};
      }).toList();

      bookings.sort((a, b) {
        return _getDate(b['createdAt']).compareTo(_getDate(a['createdAt']));
      });

      return bookings;
    });
  }

  // ==========================================
  // BOOKING PADA PERJALANAN TERTENTU
  // KHUSUS DRIVER PEMILIK PERJALANAN
  // ==========================================

  Stream<List<Map<String, dynamic>>> watchBookingsForRide(String rideId) {
    return watchIncomingBookings().map((bookings) {
      return bookings.where((booking) {
        return booking['rideId'] == rideId;
      }).toList();
    });
  }

  // ==========================================
  // DRIVER MENERIMA BOOKING
  // ==========================================

  Future<void> approveBooking(String bookingId) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Kamu belum login.');
    }

    final bookingRef = _bookings.doc(bookingId);

    await _firestore.runTransaction((transaction) async {
      final bookingSnapshot = await transaction.get(bookingRef);

      if (!bookingSnapshot.exists) {
        throw Exception('Booking tidak ditemukan.');
      }

      final bookingData = bookingSnapshot.data()!;

      if (bookingData['driverId'] != user.uid) {
        throw Exception('Kamu tidak memiliki izin.');
      }

      if (bookingData['status'] != 'pending') {
        throw Exception('Booking ini sudah diproses sebelumnya.');
      }

      final rideId = bookingData['rideId']?.toString() ?? '';

      if (rideId.isEmpty) {
        throw Exception('ID perjalanan tidak ditemukan.');
      }

      final rideRef = _rides.doc(rideId);

      final rideSnapshot = await transaction.get(rideRef);

      if (!rideSnapshot.exists) {
        throw Exception('Perjalanan tidak ditemukan.');
      }

      final rideData = rideSnapshot.data()!;

      if (rideData['driverId'] != user.uid) {
        throw Exception('Perjalanan bukan milikmu.');
      }

      if (rideData['status'] != 'available') {
        throw Exception('Perjalanan sudah tidak tersedia.');
      }

      final availableSeats = (rideData['availableSeats'] as num?)?.toInt() ?? 0;

      final requestedSeats =
          (bookingData['seatsRequested'] as num?)?.toInt() ?? 1;

      if (requestedSeats < 1) {
        throw Exception('Jumlah kursi tidak valid.');
      }

      if (availableSeats < requestedSeats) {
        throw Exception('Kursi yang tersedia tidak mencukupi.');
      }

      // UPDATE BOOKING
      transaction.update(bookingRef, {
        'status': 'accepted',
        'acceptedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // KURANGI KURSI TERSEDIA
      transaction.update(rideRef, {
        'availableSeats': availableSeats - requestedSeats,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  // ==========================================
  // DRIVER MENOLAK BOOKING
  // ==========================================

  Future<void> rejectBooking(String bookingId) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Kamu belum login.');
    }

    final bookingRef = _bookings.doc(bookingId);

    await _firestore.runTransaction((transaction) async {
      final bookingSnapshot = await transaction.get(bookingRef);

      if (!bookingSnapshot.exists) {
        throw Exception('Booking tidak ditemukan.');
      }

      final bookingData = bookingSnapshot.data()!;

      if (bookingData['driverId'] != user.uid) {
        throw Exception('Kamu tidak memiliki izin.');
      }

      if (bookingData['status'] != 'pending') {
        throw Exception('Booking ini sudah diproses sebelumnya.');
      }

      transaction.update(bookingRef, {
        'status': 'rejected',
        'rejectedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  // ==========================================
  // DRIVER MEMULAI PERJALANAN
  // ==========================================

  Future<void> startRide(String rideId) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Kamu belum login.');
    }

    final rideRef = _rides.doc(rideId);

    // AMBIL BOOKING MILIK DRIVER
    final bookingQuery = await _bookings
        .where('driverId', isEqualTo: user.uid)
        .get();

    // FILTER BERDASARKAN ID PERJALANAN
    final allBookings = bookingQuery.docs.where((doc) {
      return doc.data()['rideId'] == rideId;
    }).toList();

    // CEK BOOKING PENDING
    final pendingBookings = allBookings.where((doc) {
      return doc.data()['status'] == 'pending';
    }).toList();

    if (pendingBookings.isNotEmpty) {
      throw Exception('Masih ada permintaan booking yang belum diproses.');
    }

    // CEK BOOKING ACCEPTED
    final acceptedBookings = allBookings.where((doc) {
      return doc.data()['status'] == 'accepted';
    }).toList();

    if (acceptedBookings.isEmpty) {
      throw Exception('Belum ada Passenger dengan booking yang diterima.');
    }

    await _firestore.runTransaction((transaction) async {
      // BACA PERJALANAN
      final rideSnapshot = await transaction.get(rideRef);

      if (!rideSnapshot.exists) {
        throw Exception('Perjalanan tidak ditemukan.');
      }

      final rideData = rideSnapshot.data()!;

      if (rideData['driverId'] != user.uid) {
        throw Exception('Perjalanan bukan milikmu.');
      }

      if (rideData['status'] != 'available') {
        throw Exception('Perjalanan tidak dapat dimulai.');
      }

      // BACA SEMUA BOOKING SEBELUM UPDATE
      final bookingSnapshots = <DocumentSnapshot<Map<String, dynamic>>>[];

      for (final doc in acceptedBookings) {
        final snapshot = await transaction.get(doc.reference);

        bookingSnapshots.add(snapshot);
      }

      // VALIDASI BOOKING
      for (final snapshot in bookingSnapshots) {
        if (!snapshot.exists) {
          throw Exception('Booking tidak ditemukan.');
        }

        final data = snapshot.data()!;

        if (data['status'] != 'accepted') {
          throw Exception('Status booking berubah. Silakan coba kembali.');
        }

        if (data['driverId'] != user.uid || data['rideId'] != rideId) {
          throw Exception('Data booking tidak valid.');
        }
      }

      // UPDATE SEMUA BOOKING
      for (final snapshot in bookingSnapshots) {
        transaction.update(snapshot.reference, {
          'status': 'in_progress',
          'startedAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      // UPDATE PERJALANAN
      transaction.update(rideRef, {
        'status': 'in_progress',
        'startedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  // ==========================================
  // PASSENGER KONFIRMASI KEDATANGAN
  // ==========================================

  Future<void> confirmArrival(String bookingId) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Kamu belum login.');
    }

    final bookingRef = _bookings.doc(bookingId);

    await _firestore.runTransaction((transaction) async {
      final bookingSnapshot = await transaction.get(bookingRef);

      if (!bookingSnapshot.exists) {
        throw Exception('Booking tidak ditemukan.');
      }

      final bookingData = bookingSnapshot.data()!;

      if (bookingData['passengerId'] != user.uid) {
        throw Exception('Kamu tidak memiliki izin untuk mengonfirmasi.');
      }

      if (bookingData['status'] != 'in_progress') {
        throw Exception('Booking belum berada dalam perjalanan.');
      }

      final rideId = bookingData['rideId']?.toString() ?? '';

      if (rideId.isEmpty) {
        throw Exception('ID perjalanan tidak ditemukan.');
      }

      final rideRef = _rides.doc(rideId);

      final rideSnapshot = await transaction.get(rideRef);

      if (!rideSnapshot.exists ||
          rideSnapshot.data()?['status'] != 'in_progress') {
        throw Exception('Status perjalanan tidak sesuai.');
      }

      transaction.update(bookingRef, {
        'status': 'completed',
        'passengerConfirmedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  // ==========================================
  // DRIVER MENYELESAIKAN PERJALANAN
  // SETELAH SEMUA PASSENGER KONFIRMASI
  // ==========================================

  Future<void> completeRide(String rideId) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Kamu belum login.');
    }

    final rideRef = _rides.doc(rideId);

    // AMBIL BOOKING MILIK DRIVER
    final bookingQuery = await _bookings
        .where('driverId', isEqualTo: user.uid)
        .get();

    final rideBookings = bookingQuery.docs.where((doc) {
      return doc.data()['rideId'] == rideId;
    }).toList();

    if (rideBookings.isEmpty) {
      throw Exception('Tidak ditemukan booking pada perjalanan ini.');
    }

    await _firestore.runTransaction((transaction) async {
      // BACA PERJALANAN
      final rideSnapshot = await transaction.get(rideRef);

      if (!rideSnapshot.exists) {
        throw Exception('Perjalanan tidak ditemukan.');
      }

      final rideData = rideSnapshot.data()!;

      if (rideData['driverId'] != user.uid) {
        throw Exception('Kamu bukan pemilik perjalanan.');
      }

      if (rideData['status'] != 'in_progress') {
        throw Exception('Perjalanan belum dimulai atau sudah selesai.');
      }

      // BACA SEMUA BOOKING SEBELUM UPDATE
      final bookingSnapshots = <DocumentSnapshot<Map<String, dynamic>>>[];

      for (final doc in rideBookings) {
        final snapshot = await transaction.get(doc.reference);

        bookingSnapshots.add(snapshot);
      }

      int completedCount = 0;

      // PASTIKAN SEMUA PENUMPANG SUDAH KONFIRMASI
      for (final snapshot in bookingSnapshots) {
        if (!snapshot.exists) {
          throw Exception('Data booking tidak ditemukan.');
        }

        final data = snapshot.data()!;

        if (data['driverId'] != user.uid || data['rideId'] != rideId) {
          throw Exception('Data booking tidak valid.');
        }

        final status = data['status'];

        // Booking ditolak tidak perlu konfirmasi.
        if (status == 'rejected') {
          continue;
        }

        // Passenger sudah menyelesaikan perjalanan.
        if (status == 'completed') {
          if (data['passengerConfirmedAt'] == null) {
            throw Exception('Konfirmasi kedatangan Passenger tidak ditemukan.');
          }

          completedCount++;
          continue;
        }

        // Masih ada booking yang belum selesai.
        throw Exception(
          'Masih ada Passenger yang belum mengonfirmasi kedatangan.',
        );
      }

      if (completedCount == 0) {
        throw Exception('Belum ada Passenger yang menyelesaikan perjalanan.');
      }

      // UPDATE STATUS PERJALANAN
      transaction.update(rideRef, {
        'status': 'completed',
        'completedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }
}
