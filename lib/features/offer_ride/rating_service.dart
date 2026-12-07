import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class DriverRatingSummaryData {
  final double averageRating;
  final int totalRatings;

  const DriverRatingSummaryData({
    required this.averageRating,
    required this.totalRatings,
  });

  static const empty = DriverRatingSummaryData(
    averageRating: 0,
    totalRatings: 0,
  );

  factory DriverRatingSummaryData.fromRatings(
    Iterable<Map<String, dynamic>> ratings,
  ) {
    final values = ratings
        .map((item) => item['rating'])
        .where((value) => value is num && value >= 1 && value <= 5)
        .map((value) => (value as num).toDouble())
        .toList();

    if (values.isEmpty) return empty;

    final total = values.fold<double>(0, (sum, value) => sum + value);
    return DriverRatingSummaryData(
      averageRating: total / values.length,
      totalRatings: values.length,
    );
  }
}

class RatingService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final FirebaseAuth _auth = FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _ratings =>
      _firestore.collection('ratings');

  CollectionReference<Map<String, dynamic>> get _bookings =>
      _firestore.collection('bookings');

  // ==========================================
  // MEMANTAU RATING BERDASARKAN BOOKING
  // ==========================================

  Stream<Map<String, dynamic>?> watchRatingForBooking(String bookingId) {
    final user = _auth.currentUser;

    if (user == null) {
      return Stream.value(null);
    }

    return _ratings.doc(bookingId).snapshots().map((snapshot) {
      if (!snapshot.exists) {
        return null;
      }

      return {'id': snapshot.id, ...snapshot.data()!};
    });
  }

  // ==========================================
  // MENGIRIM RATING DAN ULASAN
  // ==========================================

  Future<void> submitRating({
    required String bookingId,
    required int rating,
    required String review,
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw Exception('Kamu belum login.');
    }

    if (rating < 1 || rating > 5) {
      throw Exception('Rating harus antara 1 sampai 5.');
    }

    final cleanReview = review.trim();

    if (cleanReview.length > 500) {
      throw Exception('Ulasan maksimal 500 karakter.');
    }

    final bookingRef = _bookings.doc(bookingId);
    final ratingRef = _ratings.doc(bookingId);

    await _firestore.runTransaction((transaction) async {
      final bookingSnapshot = await transaction.get(bookingRef);

      if (!bookingSnapshot.exists) {
        throw Exception('Booking tidak ditemukan.');
      }

      final bookingData = bookingSnapshot.data()!;

      if (bookingData['passengerId'] != user.uid) {
        throw Exception('Kamu tidak memiliki izin memberikan rating.');
      }

      if (bookingData['status'] != 'completed') {
        throw Exception(
          'Rating hanya dapat diberikan setelah perjalanan selesai.',
        );
      }

      final existingRating = await transaction.get(ratingRef);

      if (existingRating.exists) {
        throw Exception('Kamu sudah memberikan rating untuk perjalanan ini.');
      }

      final rideId = bookingData['rideId']?.toString() ?? '';

      final driverId = bookingData['driverId']?.toString() ?? '';

      if (rideId.isEmpty || driverId.isEmpty) {
        throw Exception('Informasi perjalanan tidak lengkap.');
      }

      transaction.set(ratingRef, {
        'bookingId': bookingId,
        'rideId': rideId,
        'driverId': driverId,
        'rating': rating,
        'review': cleanReview,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
  }

  // ==========================================
  // MEMANTAU SEMUA RATING DRIVER YANG LOGIN
  // ==========================================

  Stream<List<Map<String, dynamic>>> watchCurrentDriverRatings() {
    final user = _auth.currentUser;

    if (user == null) {
      return Stream.value([]);
    }

    return _ratings.where('driverId', isEqualTo: user.uid).snapshots().map((
      snapshot,
    ) {
      final ratings = snapshot.docs.map((doc) {
        return <String, dynamic>{'id': doc.id, ...doc.data()};
      }).toList();

      // Urutkan dari ulasan terbaru
      ratings.sort((a, b) {
        final dateA = _convertToDate(a['createdAt']);
        final dateB = _convertToDate(b['createdAt']);

        return (dateB ?? DateTime.fromMillisecondsSinceEpoch(0)).compareTo(
          dateA ?? DateTime.fromMillisecondsSinceEpoch(0),
        );
      });

      return ratings;
    });
  }

  // ==========================================
  // MEMANTAU RINGKASAN RATING DRIVER UNTUK PENCARIAN
  // ==========================================

  Stream<DriverRatingSummaryData> watchDriverRatingSummary(String driverId) {
    if (driverId.trim().isEmpty) {
      return Stream.value(DriverRatingSummaryData.empty);
    }

    return _ratings.where('driverId', isEqualTo: driverId).snapshots().map((
      snapshot,
    ) {
      final values = snapshot.docs.map((doc) => doc.data()).toList();
      return DriverRatingSummaryData.fromRatings(values);
    });
  }

  // ==========================================
  // KONVERSI TANGGAL FIRESTORE
  // ==========================================

  DateTime? _convertToDate(dynamic value) {
    if (value is Timestamp) {
      return value.toDate();
    }

    if (value is DateTime) {
      return value;
    }

    return null;
  }
}
