import 'package:flutter/material.dart';

typedef HomeSearchCallback = void Function(String origin, String destination);

class HomePage extends StatefulWidget {
  final HomeSearchCallback? onSearchTap;
  final VoidCallback? onOfferTap;

  const HomePage({super.key, this.onSearchTap, this.onOfferTap});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const Color primaryBlue = Color(0xFF0A4EA2);
  static const Color lightBlue = Color(0xFFEAF3FF);

  final TextEditingController _originController = TextEditingController();
  final TextEditingController _destinationController = TextEditingController();

  @override
  void dispose() {
    _originController.dispose();
    _destinationController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _openSearch() {
    final callback = widget.onSearchTap;
    if (callback == null) {
      _showMessage('Menu pencarian belum tersedia.');
      return;
    }

    callback(_originController.text.trim(), _destinationController.text.trim());
  }

  void _openOffer() {
    final callback = widget.onOfferTap;
    if (callback == null) {
      _showMessage('Menu penawaran belum tersedia.');
      return;
    }
    callback();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // HEADER
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0A4EA2), Color(0xFF287BE0)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.waving_hand, color: Colors.white, size: 32),
                const SizedBox(height: 14),
                const Text(
                  'Halo, Selamat Datang!',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Perjalanan ke kampus jadi lebih mudah '
                  'bersama CampusCarpool.',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'Berangkat bersama, hemat bersama!',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 28),

          // SEARCH TITLE
          const Text(
            'Cari Tumpangan',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          const Text(
            'Temukan perjalanan bersama mahasiswa lainnya.',
            style: TextStyle(color: Colors.grey),
          ),

          const SizedBox(height: 16),

          // SEARCH CARD
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.grey.shade200),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                TextField(
                  controller: _originController,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: 'Lokasi Penjemputan',
                    prefixIcon: const Icon(
                      Icons.my_location,
                      color: primaryBlue,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),

                const SizedBox(height: 14),

                TextField(
                  controller: _destinationController,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _openSearch(),
                  decoration: InputDecoration(
                    labelText: 'Tujuan',
                    prefixIcon: const Icon(
                      Icons.location_on_outlined,
                      color: primaryBlue,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),

                const SizedBox(height: 18),

                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: FilledButton.icon(
                    onPressed: _openSearch,
                    icon: const Icon(Icons.search),
                    label: const Text(
                      'Cari Tumpangan',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: primaryBlue,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 28),

          // OFFER RIDE
          const Text(
            'Punya Kendaraan?',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 12),

          InkWell(
            onTap: _openOffer,
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: lightBlue,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  const CircleAvatar(
                    radius: 27,
                    backgroundColor: primaryBlue,
                    child: Icon(
                      Icons.directions_car,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tawarkan Tumpangan',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: primaryBlue,
                          ),
                        ),
                        SizedBox(height: 5),
                        Text(
                          'Bagikan perjalanan dan biaya '
                          'dengan mahasiswa lain.',
                          style: TextStyle(fontSize: 12, color: Colors.black87),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.arrow_forward_ios,
                    color: primaryBlue,
                    size: 18,
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 28),

          // HOW IT WORKS
          const Text(
            'Cara Kerja CampusCarpool',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),

          const SizedBox(height: 14),

          const _InfoItem(
            icon: Icons.search,
            title: 'Cari atau tawarkan perjalanan',
            description: 'Kamu bisa menjadi penumpang maupun driver.',
          ),

          const _InfoItem(
            icon: Icons.check_circle_outline,
            title: 'Tunggu persetujuan driver',
            description: 'Booking harus disetujui oleh driver.',
          ),

          const _InfoItem(
            icon: Icons.lock_outline,
            title: 'Informasi kontak terlindungi',
            description: 'Informasi hanya dibagikan setelah booking disetujui.',
          ),

          const SizedBox(height: 20),
        ],
      ),
    );
  }
}

class _InfoItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;

  const _InfoItem({
    required this.icon,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFEAF3FF),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: const Color(0xFF0A4EA2)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: const TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
