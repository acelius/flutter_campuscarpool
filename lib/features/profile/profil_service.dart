import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ProfilService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Mengambil profil mahasiswa yang sedang login.
  Future<Map<String, dynamic>?> getCurrentUserProfile() async {
    final user = _auth.currentUser;
    if (user == null) return null;

    final document = await _firestore.collection('users').doc(user.uid).get();

    if (!document.exists) {
      return {
        'name': user.displayName ?? '',
        'nim': '',
        'prodi': '',
        'phone': '',
        'email': user.email ?? '',
        'photoBase64': '',
      };
    }

    final data = document.data() ?? <String, dynamic>{};
    return {
      ...data,
      'email': data['email']?.toString() ?? user.email ?? '',
      'photoBase64': data['photoBase64']?.toString() ?? '',
    };
  }

  // Memperbarui profil. Foto disimpan sebagai Base64 terkompresi di Firestore
  // agar tidak membutuhkan Firebase Storage atau paket berbayar.
  Future<void> updateCurrentUserProfile({
    required String name,
    required String nim,
    required String prodi,
    required String phone,
    String? photoBase64,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception('Pengguna belum login.');
    }

    final data = <String, dynamic>{
      'name': name.trim(),
      'nim': nim.trim(),
      'prodi': prodi.trim(),
      'phone': phone.trim(),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    if (photoBase64 != null) {
      data['photoBase64'] = photoBase64;
    }

    await _firestore
        .collection('users')
        .doc(user.uid)
        .set(data, SetOptions(merge: true));
  }
}
