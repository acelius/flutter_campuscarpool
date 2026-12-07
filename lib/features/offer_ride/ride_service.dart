import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class RideService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final FirebaseAuth _auth = FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _rides =>
      _firestore.collection('rides');

  // ==========================================
  // MEMBUAT PUBLIKASI PERJALANAN
  // ==========================================

  Future<String> createRide({
    required String origin,
    required String destination,
    required DateTime departureDate,
    required String departureTime,
    required int availableSeats,
    required int pricePerSeat,
    String description = '',
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Kamu harus login terlebih dahulu.');
    }

    // VALIDASI LOKASI
    if (origin.trim().isEmpty || destination.trim().isEmpty) {
      throw Exception('Lokasi asal dan tujuan tidak boleh kosong.');
    }

    // VALIDASI KURSI DAN HARGA
    if (availableSeats < 1 || pricePerSeat < 0) {
      throw Exception('Jumlah kursi atau biaya tidak valid.');
    }

    // ==========================================
    // CEK PERJALANAN AKTIF DRIVER
    // DRIVER HANYA BOLEH MEMILIKI SATU
    // PERJALANAN AKTIF PADA SATU WAKTU
    // ==========================================

    final activeRides = await _rides
        .where('driverId', isEqualTo: user.uid)
        .get();

    final hasActiveRide = activeRides.docs.any((doc) {
      final status = doc.data()['status'];

      return status == 'available' || status == 'in_progress';
    });

    if (hasActiveRide) {
      throw Exception(
        'Kamu masih memiliki perjalanan yang belum selesai. '
        'Selesaikan perjalanan dan antar penumpang terlebih dahulu '
        'sebelum membuat tawaran baru.',
      );
    }

    // ==========================================
    // MENGAMBIL PROFIL DRIVER
    // ==========================================

    final profile = await _firestore.collection('users').doc(user.uid).get();

    final profileData = profile.data() ?? <String, dynamic>{};
    final profileName = profileData['name'] as String?;
    final driverPhotoBase64 = profileData['photoBase64']?.toString() ?? '';

    // ==========================================
    // MENYIMPAN PUBLIKASI KE FIRESTORE
    // ==========================================

    final document = await _rides.add({
      'driverId': user.uid,
      'driverName': profileName ?? 'Pengemudi',
      'driverPhotoBase64': driverPhotoBase64,
      'origin': origin.trim(),
      'destination': destination.trim(),
      'departureDate': Timestamp.fromDate(departureDate),
      'departureTime': departureTime,
      'availableSeats': availableSeats,
      'pricePerSeat': pricePerSeat,
      'description': description.trim(),
      'status': 'available',
      'createdAt': FieldValue.serverTimestamp(),
    });

    return document.id;
  }

  // ==========================================
  // MENAMPILKAN TUMPANGAN TERSEDIA
  // ==========================================

  Stream<List<Map<String, dynamic>>> watchAvailableRides() {
    return _rides.where('status', isEqualTo: 'available').snapshots().map((
      snapshot,
    ) {
      final rides = snapshot.docs.map((doc) {
        return {'id': doc.id, ...doc.data()};
      }).toList();

      // URUTKAN BERDASARKAN TANGGAL KEBERANGKATAN
      rides.sort((a, b) {
        final dateA = a['departureDate'];
        final dateB = b['departureDate'];

        final departureA = dateA is Timestamp
            ? dateA.toDate()
            : DateTime.fromMillisecondsSinceEpoch(0);

        final departureB = dateB is Timestamp
            ? dateB.toDate()
            : DateTime.fromMillisecondsSinceEpoch(0);

        return departureA.compareTo(departureB);
      });

      return rides;
    });
  }

  // ==========================================
  // MENAMPILKAN PERJALANAN MILIK DRIVER
  // ==========================================

  Stream<List<Map<String, dynamic>>> watchMyRides() {
    final user = _auth.currentUser;

    if (user == null) {
      return Stream.value([]);
    }

    return _rides.where('driverId', isEqualTo: user.uid).snapshots().map((
      snapshot,
    ) {
      final rides = snapshot.docs.map((doc) {
        return {'id': doc.id, ...doc.data()};
      }).toList();

      // URUTKAN PUBLIKASI TERBARU KE TERLAMA
      rides.sort((a, b) {
        final createdAtA = a['createdAt'];
        final createdAtB = b['createdAt'];

        final dateA = createdAtA is Timestamp
            ? createdAtA.toDate()
            : DateTime.fromMillisecondsSinceEpoch(0);

        final dateB = createdAtB is Timestamp
            ? createdAtB.toDate()
            : DateTime.fromMillisecondsSinceEpoch(0);

        return dateB.compareTo(dateA);
      });

      return rides;
    });
  }

  // ==========================================
  // MEMBATALKAN PUBLIKASI PERJALANAN
  // ==========================================

  Future<void> cancelRide(String rideId) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Kamu belum login.');
    }

    final document = await _rides.doc(rideId).get();

    if (!document.exists) {
      throw Exception('Perjalanan tidak ditemukan.');
    }

    final data = document.data()!;

    // MEMASTIKAN PEMILIK PERJALANAN
    if (data['driverId'] != user.uid) {
      throw Exception('Kamu tidak memiliki izin.');
    }

    final status = data['status'];

    if (status != 'available' && status != 'in_progress') {
      throw Exception('Perjalanan tidak dapat dibatalkan.');
    }

    await _rides.doc(rideId).update({
      'status': 'cancelled',
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // ==========================================
  // MENYELESAIKAN PERJALANAN
  // ==========================================

  Future<void> completeRide(String rideId) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Kamu belum login.');
    }

    final document = await _rides.doc(rideId).get();

    if (!document.exists) {
      throw Exception('Perjalanan tidak ditemukan.');
    }

    final data = document.data()!;

    // MEMASTIKAN PEMILIK PERJALANAN
    if (data['driverId'] != user.uid) {
      throw Exception('Kamu tidak memiliki izin.');
    }

    final status = data['status'];

    if (status != 'available' && status != 'in_progress') {
      throw Exception('Perjalanan tidak dapat diselesaikan.');
    }

    await _rides.doc(rideId).update({
      'status': 'completed',
      'completedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
