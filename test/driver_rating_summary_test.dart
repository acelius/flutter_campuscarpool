import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_campuscarpool/features/offer_ride/rating_service.dart';

void main() {
  group('DriverRatingSummaryData', () {
    test('menghitung rata-rata dan jumlah rating yang valid', () {
      final summary = DriverRatingSummaryData.fromRatings([
        {'rating': 5},
        {'rating': 3},
      ]);

      expect(summary.averageRating, 4.0);
      expect(summary.totalRatings, 2);
    });

    test('mengabaikan nilai rating di luar rentang 1 sampai 5', () {
      final summary = DriverRatingSummaryData.fromRatings([
        {'rating': 5},
        {'rating': 0},
        {'rating': 6},
        {'rating': 'empat'},
      ]);

      expect(summary.averageRating, 5.0);
      expect(summary.totalRatings, 1);
    });

    test('mengembalikan nilai kosong jika belum ada rating valid', () {
      final summary = DriverRatingSummaryData.fromRatings([
        {'rating': 0},
        {'review': 'belum ada rating'},
      ]);

      expect(summary.averageRating, 0.0);
      expect(summary.totalRatings, 0);
    });
  });
}
