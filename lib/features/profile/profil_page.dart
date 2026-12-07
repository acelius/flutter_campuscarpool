import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../core/auth_service.dart';
import '../offer_ride/rating_service.dart';
import 'profil_service.dart';

class ProfilPage extends StatefulWidget {
  const ProfilPage({super.key});

  @override
  State<ProfilPage> createState() => _ProfilPageState();
}

class _ProfilPageState extends State<ProfilPage> {
  final ProfilService _profilService = ProfilService();
  final AuthService _authService = AuthService();
  final RatingService _ratingService = RatingService();

  late Future<Map<String, dynamic>?> _profilFuture;
  late Stream<List<Map<String, dynamic>>> _ratingsStream;

  @override
  void initState() {
    super.initState();

    _profilFuture = _profilService.getCurrentUserProfile();

    _ratingsStream = _ratingService.watchCurrentDriverRatings();
  }

  // ==========================================
  // REFRESH PROFIL
  // ==========================================

  Future<void> _refreshProfile() async {
    final future = _profilService.getCurrentUserProfile();

    setState(() {
      _profilFuture = future;
    });

    await future;
  }

  // ==========================================
  // EDIT PROFIL
  // ==========================================

  Future<void> _editProfile(Map<String, dynamic> data) async {
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) {
        return EditProfilDialog(data: data);
      },
    );

    if (!mounted || result == null) return;

    try {
      await _profilService.updateCurrentUserProfile(
        name: result['name']!,
        nim: result['nim']!,
        prodi: result['prodi']!,
        phone: result['phone']!,
      );

      if (!mounted) return;

      await _refreshProfile();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profil berhasil diperbarui.'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memperbarui profil: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // ==========================================
  // LOGOUT
  // ==========================================

  Future<void> _logout() async {
    try {
      await _authService.logout();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Gagal logout: $e')));
    }
  }

  // ==========================================
  // TAMPILAN PROFIL
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>?>(
      future: _profilFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Text('Gagal mengambil profil: ${snapshot.error}'),
          );
        }

        final data = snapshot.data ?? {};

        final name = data['name']?.toString() ?? 'Mahasiswa';

        final nim = data['nim']?.toString() ?? '-';

        final prodi = data['prodi']?.toString() ?? '-';

        final phone = data['phone']?.toString() ?? '-';

        final email = data['email']?.toString() ?? '-';

        return RefreshIndicator(
          onRefresh: _refreshProfile,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const SizedBox(height: 15),

              const CircleAvatar(
                radius: 45,
                backgroundColor: Color(0xFFE1ECFA),
                child: Icon(Icons.person, size: 55, color: Color(0xFF0A4EA2)),
              ),

              const SizedBox(height: 15),

              Text(
                name.isEmpty ? 'Mahasiswa' : name,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 5),

              Text(
                email,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.grey),
              ),

              const SizedBox(height: 25),

              // INFORMASI MAHASISWA
              Card(
                color: Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Informasi Mahasiswa',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const Divider(height: 25),

                      _profileItem('Nama', name),
                      _profileItem('NIM', nim),
                      _profileItem('Program Studi', prodi),
                      _profileItem('WhatsApp', phone),
                      _profileItem('Email', email),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 18),

              // RATING DRIVER
              DriverRatingSection(ratingsStream: _ratingsStream),

              const SizedBox(height: 20),

              // EDIT PROFIL
              FilledButton.icon(
                onPressed: () => _editProfile(data),
                icon: const Icon(Icons.edit),
                label: const Text('Edit Profil'),
              ),

              const SizedBox(height: 10),

              // LOGOUT
              OutlinedButton.icon(
                onPressed: _logout,
                icon: const Icon(Icons.logout),
                label: const Text('Keluar dari Akun'),
                style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
              ),
            ],
          ),
        );
      },
    );
  }

  // ==========================================
  // INFORMASI PROFIL
  // ==========================================

  Widget _profileItem(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey, fontSize: 12)),

          const SizedBox(height: 4),

          Text(
            value.isEmpty ? '-' : value,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}

// ==========================================
// KOMPONEN RATING DRIVER
// ==========================================

class DriverRatingSection extends StatelessWidget {
  final Stream<List<Map<String, dynamic>>> ratingsStream;

  const DriverRatingSection({super.key, required this.ratingsStream});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: ratingsStream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Card(
            color: Colors.white,
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }

        if (snapshot.hasError) {
          return Card(
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Gagal mengambil rating: ${snapshot.error}',
                style: const TextStyle(color: Colors.red, fontSize: 12),
              ),
            ),
          );
        }

        final ratings = snapshot.data ?? [];

        final validRatings = ratings.where((item) {
          return item['rating'] is num;
        }).toList();

        final totalRating = validRatings.fold<double>(0, (sum, item) {
          return sum + (item['rating'] as num).toDouble();
        });

        final averageRating = validRatings.isEmpty
            ? 0.0
            : totalRating / validRatings.length;

        final totalReviews = validRatings.length;

        final latestReviews = validRatings.take(5).toList();

        return Card(
          color: Colors.white,
          elevation: 1,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Penilaian Driver',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),

                const Divider(height: 25),

                Row(
                  children: [
                    Text(
                      averageRating.toStringAsFixed(1),
                      style: const TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0A4EA2),
                      ),
                    ),

                    const SizedBox(width: 12),

                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildStars(averageRating),

                          const SizedBox(height: 5),

                          Text(
                            '$totalReviews ulasan',
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                const Divider(),

                const Text(
                  'Ulasan Passenger',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),

                const SizedBox(height: 12),

                if (latestReviews.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 15),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(
                            Icons.rate_review_outlined,
                            size: 40,
                            color: Colors.grey,
                          ),
                          SizedBox(height: 8),
                          Text(
                            'Belum ada ulasan.',
                            style: TextStyle(color: Colors.grey, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ...latestReviews.map((review) => _ReviewItem(review: review)),
              ],
            ),
          ),
        );
      },
    );
  }

  // ==========================================
  // TAMPILAN BINTANG
  // ==========================================

  Widget _buildStars(double rating) {
    return Row(
      children: List.generate(5, (index) {
        final position = index + 1;

        IconData icon;

        if (rating >= position) {
          icon = Icons.star;
        } else if (rating >= position - 0.5) {
          icon = Icons.star_half;
        } else {
          icon = Icons.star_border;
        }

        return Icon(icon, color: Colors.amber, size: 21);
      }),
    );
  }
}

// ==========================================
// KOMPONEN ULASAN
// ==========================================

class _ReviewItem extends StatelessWidget {
  final Map<String, dynamic> review;

  const _ReviewItem({required this.review});

  String _formatDate(dynamic value) {
    DateTime? date;

    if (value is Timestamp) {
      date = value.toDate();
    } else if (value is DateTime) {
      date = value;
    }

    if (date == null) {
      return 'Tanggal tidak tersedia';
    }

    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final rating = (review['rating'] as num?)?.toInt() ?? 0;

    final comment = review['review']?.toString().trim() ?? '';

    final date = _formatDate(review['createdAt']);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F7FD),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CircleAvatar(
                radius: 17,
                backgroundColor: Color(0xFFE1ECFA),
                child: Icon(Icons.person, size: 19, color: Color(0xFF0A4EA2)),
              ),

              const SizedBox(width: 9),

              const Expanded(
                child: Text(
                  'Passenger',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ),

              Text(
                date,
                style: const TextStyle(color: Colors.grey, fontSize: 10),
              ),
            ],
          ),

          const SizedBox(height: 9),

          Row(
            children: List.generate(5, (index) {
              return Icon(
                index < rating ? Icons.star : Icons.star_border,
                color: Colors.amber,
                size: 17,
              );
            }),
          ),

          if (comment.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(comment, style: const TextStyle(fontSize: 13, height: 1.4)),
          ] else
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'Passenger tidak menuliskan komentar.',
                style: TextStyle(
                  color: Colors.grey,
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ==========================================
// DIALOG EDIT PROFIL
// ==========================================

class EditProfilDialog extends StatefulWidget {
  final Map<String, dynamic> data;

  const EditProfilDialog({super.key, required this.data});

  @override
  State<EditProfilDialog> createState() => _EditProfilDialogState();
}

class _EditProfilDialogState extends State<EditProfilDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _nimController;
  late final TextEditingController _prodiController;
  late final TextEditingController _phoneController;

  @override
  void initState() {
    super.initState();

    _nameController = TextEditingController(
      text: widget.data['name']?.toString() ?? '',
    );

    _nimController = TextEditingController(
      text: widget.data['nim']?.toString() ?? '',
    );

    _prodiController = TextEditingController(
      text: widget.data['prodi']?.toString() ?? '',
    );

    _phoneController = TextEditingController(
      text: widget.data['phone']?.toString() ?? '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nimController.dispose();
    _prodiController.dispose();
    _phoneController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit Profil'),

      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'Nama Lengkap'),
            ),

            TextField(
              controller: _nimController,
              decoration: const InputDecoration(labelText: 'NIM'),
            ),

            TextField(
              controller: _prodiController,
              decoration: const InputDecoration(labelText: 'Program Studi'),
            ),

            TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Nomor WhatsApp'),
            ),
          ],
        ),
      ),

      actions: [
        TextButton(
          onPressed: () {
            Navigator.pop(context);
          },
          child: const Text('Batal'),
        ),

        FilledButton(
          onPressed: () {
            Navigator.pop(context, {
              'name': _nameController.text.trim(),
              'nim': _nimController.text.trim(),
              'prodi': _prodiController.text.trim(),
              'phone': _phoneController.text.trim(),
            });
          },
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
