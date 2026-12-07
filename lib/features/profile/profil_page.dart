import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/auth_service.dart';
import '../../core/profile_avatar.dart';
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

  Future<void> _refreshProfile() async {
    final future = _profilService.getCurrentUserProfile();
    setState(() => _profilFuture = future);
    await future;
  }

  Future<void> _editProfile(Map<String, dynamic> data) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (_) => EditProfilDialog(data: data),
    );

    if (!mounted || result == null) return;

    try {
      await _profilService.updateCurrentUserProfile(
        name: result['name'] as String,
        nim: result['nim'] as String,
        prodi: result['prodi'] as String,
        phone: result['phone'] as String,
        photoBase64: result['photoBase64'] as String,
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

  Future<void> _logout() async {
    try {
      await _authService.logout();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal logout: $e')),
      );
    }
  }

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

        final data = snapshot.data ?? <String, dynamic>{};
        final name = data['name']?.toString() ?? 'Mahasiswa';
        final nim = data['nim']?.toString() ?? '-';
        final prodi = data['prodi']?.toString() ?? '-';
        final phone = data['phone']?.toString() ?? '-';
        final email = data['email']?.toString() ?? '-';
        final photoBase64 = data['photoBase64']?.toString() ?? '';

        return RefreshIndicator(
          onRefresh: _refreshProfile,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const SizedBox(height: 15),
              Center(
                child: ProfileAvatar(
                  photoBase64: photoBase64,
                  radius: 48,
                ),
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
              DriverRatingSection(ratingsStream: _ratingsStream),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: () => _editProfile(data),
                icon: const Icon(Icons.edit),
                label: const Text('Edit Profil'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _logout,
                icon: const Icon(Icons.logout),
                label: const Text('Keluar dari Akun'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _profileItem(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.grey, fontSize: 12),
          ),
          const SizedBox(height: 4),
          Text(
            value.isEmpty ? '-' : value,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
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
// DIALOG EDIT PROFIL RESPONSIF + FOTO PROFIL
// ==========================================

class EditProfilDialog extends StatefulWidget {
  final Map<String, dynamic> data;

  const EditProfilDialog({super.key, required this.data});

  @override
  State<EditProfilDialog> createState() => _EditProfilDialogState();
}

class _EditProfilDialogState extends State<EditProfilDialog> {
  final _formKey = GlobalKey<FormState>();
  final ImagePicker _imagePicker = ImagePicker();

  late final TextEditingController _nameController;
  late final TextEditingController _nimController;
  late final TextEditingController _prodiController;
  late final TextEditingController _phoneController;

  late String _photoBase64;
  bool _isPickingPhoto = false;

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
    _photoBase64 = widget.data['photoBase64']?.toString() ?? '';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nimController.dispose();
    _prodiController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _choosePhoto() async {
    if (_isPickingPhoto) return;

    setState(() => _isPickingPhoto = true);
    try {
      final pickedFile = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 55,
        maxWidth: 512,
        maxHeight: 512,
      );

      if (pickedFile == null) return;

      final bytes = await pickedFile.readAsBytes();

      // Batas ini menjaga dokumen profil tetap di bawah batas ukuran
      // maksimum dokumen Firestore 1 MiB setelah diubah menjadi Base64.
      if (bytes.length > 500 * 1024) {
        throw Exception(
          'Ukuran foto masih terlalu besar. Pilih foto lain yang lebih kecil.',
        );
      }

      if (!mounted) return;
      setState(() => _photoBase64 = base64Encode(bytes));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _isPickingPhoto = false);
    }
  }

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, size: 20),
      filled: true,
      fillColor: const Color(0xFFF6F8FB),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 15,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: Color(0xFFE0E6EF)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: Color(0xFFE0E6EF)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(
          color: Color(0xFF0A4EA2),
          width: 1.5,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final maxDialogHeight = MediaQuery.of(context).size.height * 0.84;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 24,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 440,
          maxHeight: maxDialogHeight,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Edit Profil',
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tutup',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Flexible(
                child: SingleChildScrollView(
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Column(
                            children: [
                              ProfileAvatar(
                                photoBase64: _photoBase64,
                                radius: 43,
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 8,
                                children: [
                                  TextButton.icon(
                                    onPressed: _isPickingPhoto
                                        ? null
                                        : _choosePhoto,
                                    icon: _isPickingPhoto
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Icon(Icons.photo_library_outlined),
                                    label: const Text('Pilih Foto'),
                                  ),
                                  if (_photoBase64.isNotEmpty)
                                    TextButton(
                                      onPressed: () {
                                        setState(() => _photoBase64 = '');
                                      },
                                      child: const Text(
                                        'Hapus',
                                        style: TextStyle(color: Colors.red),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: _nameController,
                          textCapitalization: TextCapitalization.words,
                          decoration: _inputDecoration(
                            'Nama Lengkap',
                            Icons.person_outline,
                          ),
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                              ? 'Nama lengkap wajib diisi'
                              : null,
                        ),
                        const SizedBox(height: 13),
                        TextFormField(
                          controller: _nimController,
                          keyboardType: TextInputType.number,
                          decoration: _inputDecoration(
                            'NIM',
                            Icons.badge_outlined,
                          ),
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                              ? 'NIM wajib diisi'
                              : null,
                        ),
                        const SizedBox(height: 13),
                        TextFormField(
                          controller: _prodiController,
                          textCapitalization: TextCapitalization.words,
                          decoration: _inputDecoration(
                            'Program Studi',
                            Icons.school_outlined,
                          ),
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                              ? 'Program studi wajib diisi'
                              : null,
                        ),
                        const SizedBox(height: 13),
                        TextFormField(
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          decoration: _inputDecoration(
                            'Nomor WhatsApp',
                            Icons.phone_android_outlined,
                          ),
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                              ? 'Nomor WhatsApp wajib diisi'
                              : null,
                        ),
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Batal'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: () {
                      if (!_formKey.currentState!.validate()) return;
                      Navigator.pop(context, <String, dynamic>{
                        'name': _nameController.text.trim(),
                        'nim': _nimController.text.trim(),
                        'prodi': _prodiController.text.trim(),
                        'phone': _phoneController.text.trim(),
                        'photoBase64': _photoBase64,
                      });
                    },
                    icon: const Icon(Icons.save_outlined, size: 18),
                    label: const Text('Simpan'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
