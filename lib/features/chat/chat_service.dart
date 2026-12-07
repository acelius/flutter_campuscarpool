import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ChatService {
  ChatService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _chats =>
      _firestore.collection('chats');

  User get _requireUser {
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception('Silakan login terlebih dahulu.');
    }
    return user;
  }

  DateTime _dateOf(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  bool _isChatAllowedStatus(String status) {
    return status == 'accepted' || status == 'in_progress';
  }

  String _unreadFieldForUser(Map<String, dynamic> chat, String userId) {
    final driverId = chat['driverId']?.toString() ?? '';
    final passengerId = chat['passengerId']?.toString() ?? '';

    if (userId == driverId) return 'unreadCountDriver';
    if (userId == passengerId) return 'unreadCountPassenger';
    throw Exception('Kamu tidak memiliki akses ke chat ini.');
  }

  int unreadCountForUser(Map<String, dynamic> chat, String userId) {
    try {
      final field = _unreadFieldForUser(chat, userId);
      final value = chat[field];
      if (value is int) return value;
      if (value is num) return value.toInt();
      return 0;
    } catch (_) {
      return 0;
    }
  }

  /// Membuat metadata chat secara otomatis saat salah satu pihak membuka chat.
  /// ID chat menggunakan ID booking agar satu booking hanya memiliki satu chat.
  Future<Map<String, dynamic>> ensureChatForBooking(String bookingId) async {
    final user = _requireUser;
    final bookingRef = _firestore.collection('bookings').doc(bookingId);
    final bookingSnapshot = await bookingRef.get();

    if (!bookingSnapshot.exists) {
      throw Exception('Booking tidak ditemukan.');
    }

    final booking = bookingSnapshot.data()!;
    final driverId = booking['driverId']?.toString() ?? '';
    final passengerId = booking['passengerId']?.toString() ?? '';
    final status = booking['status']?.toString() ?? '';

    if (user.uid != driverId && user.uid != passengerId) {
      throw Exception('Kamu bukan bagian dari percakapan booking ini.');
    }

    final rideId = booking['rideId']?.toString() ?? '';
    if (rideId.isEmpty) {
      throw Exception('Informasi perjalanan tidak ditemukan.');
    }

    final rideSnapshot = await _firestore.collection('rides').doc(rideId).get();
    if (!rideSnapshot.exists) {
      throw Exception('Data perjalanan tidak ditemukan.');
    }

    final ride = rideSnapshot.data()!;
    final passengerName =
        booking['passengerName']?.toString().trim().isNotEmpty == true
        ? booking['passengerName'].toString().trim()
        : 'Passenger';
    final driverName =
        ride['driverName']?.toString().trim().isNotEmpty == true
        ? ride['driverName'].toString().trim()
        : 'Driver';

    final chatRef = _chats.doc(bookingId);
    final existingChat = await chatRef.get();

    if (!existingChat.exists) {
      if (!_isChatAllowedStatus(status)) {
        throw Exception(
          'Chat hanya bisa dibuat setelah Driver menerima booking dan sebelum perjalanan selesai.',
        );
      }

      await chatRef.set({
        'bookingId': bookingId,
        'rideId': rideId,
        'driverId': driverId,
        'passengerId': passengerId,
        'participantIds': [driverId, passengerId],
        'participantNames': {
          driverId: driverName,
          passengerId: passengerName,
        },
        'driverPhotoBase64': ride['driverPhotoBase64']?.toString() ?? '',
        'origin': booking['origin']?.toString() ?? '-',
        'destination': booking['destination']?.toString() ?? '-',
        'lastMessage': '',
        'lastSenderId': '',
        'lastMessageAt': null,
        'unreadCountDriver': 0,
        'unreadCountPassenger': 0,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } else {
      final existingData = existingChat.data()!;
      final participants = List<String>.from(
        existingData['participantIds'] ?? const <String>[],
      );
      if (!participants.contains(user.uid)) {
        throw Exception('Kamu tidak memiliki akses ke chat ini.');
      }

      final patch = <String, dynamic>{};
      if (existingData['unreadCountDriver'] == null) {
        patch['unreadCountDriver'] = 0;
      }
      if (existingData['unreadCountPassenger'] == null) {
        patch['unreadCountPassenger'] = 0;
      }
      if (existingData['lastSenderId'] == null) {
        patch['lastSenderId'] = '';
      }
      if (patch.isNotEmpty) {
        await chatRef.set(patch, SetOptions(merge: true));
      }
    }

    final savedChat = await chatRef.get();
    final savedData = savedChat.data() ?? <String, dynamic>{};
    return {'id': savedChat.id, ...savedData};
  }

  Stream<List<Map<String, dynamic>>> watchMyChats() {
    final user = _auth.currentUser;
    if (user == null) return Stream.value([]);

    return _chats
        .where('participantIds', arrayContains: user.uid)
        .snapshots()
        .map((snapshot) {
          final chats = snapshot.docs
              .map((doc) => <String, dynamic>{'id': doc.id, ...doc.data()})
              .toList();
          chats.sort(
            (a, b) => _dateOf(b['updatedAt']).compareTo(_dateOf(a['updatedAt'])),
          );
          return chats;
        });
  }

  Stream<int> watchTotalUnreadCount() {
    final user = _auth.currentUser;
    if (user == null) return Stream.value(0);

    return _chats
        .where('participantIds', arrayContains: user.uid)
        .snapshots()
        .map((snapshot) {
          var total = 0;
          for (final doc in snapshot.docs) {
            total += unreadCountForUser(doc.data(), user.uid);
          }
          return total;
        });
  }

  Stream<String> watchBookingStatus(String bookingId) {
    return _firestore.collection('bookings').doc(bookingId).snapshots().map((doc) {
      return doc.data()?['status']?.toString() ?? '';
    });
  }

  Stream<List<Map<String, dynamic>>> watchMessages(String bookingId) {
    return _chats
        .doc(bookingId)
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => <String, dynamic>{'id': doc.id, ...doc.data()})
              .toList(),
        );
  }

  Future<void> markChatAsRead(String bookingId) async {
    final user = _requireUser;
    final chatRef = _chats.doc(bookingId);
    final chatSnapshot = await chatRef.get();

    if (!chatSnapshot.exists) return;

    final chat = chatSnapshot.data()!;
    final field = _unreadFieldForUser(chat, user.uid);
    final currentUnread = unreadCountForUser(chat, user.uid);

    if (currentUnread <= 0) return;

    await chatRef.set({field: 0}, SetOptions(merge: true));
  }

  Future<void> sendMessage({
    required String bookingId,
    required String message,
  }) async {
    final user = _requireUser;
    final cleanMessage = message.trim();

    if (cleanMessage.isEmpty) return;
    if (cleanMessage.length > 2000) {
      throw Exception('Pesan maksimal 2.000 karakter.');
    }

    final profileSnapshot = await _firestore.collection('users').doc(user.uid).get();
    final senderName =
        profileSnapshot.data()?['name']?.toString().trim().isNotEmpty == true
        ? profileSnapshot.data()!['name'].toString().trim()
        : (user.displayName ?? 'Pengguna');

    final chatRef = _chats.doc(bookingId);
    final bookingRef = _firestore.collection('bookings').doc(bookingId);

    await _firestore.runTransaction((transaction) async {
      final bookingSnapshot = await transaction.get(bookingRef);
      if (!bookingSnapshot.exists) {
        throw Exception('Booking tidak ditemukan.');
      }

      final booking = bookingSnapshot.data()!;
      final status = booking['status']?.toString() ?? '';
      if (!_isChatAllowedStatus(status)) {
        throw Exception('Chat sudah ditutup karena perjalanan telah selesai.');
      }

      final chatSnapshot = await transaction.get(chatRef);
      if (!chatSnapshot.exists) {
        throw Exception('Percakapan belum tersedia. Buka ulang halaman chat.');
      }

      final chat = chatSnapshot.data()!;
      final participants = List<String>.from(
        chat['participantIds'] ?? const <String>[],
      );
      if (!participants.contains(user.uid)) {
        throw Exception('Kamu tidak memiliki akses ke chat ini.');
      }

      final driverId = chat['driverId']?.toString() ?? '';
      final passengerId = chat['passengerId']?.toString() ?? '';
      if (user.uid != driverId && user.uid != passengerId) {
        throw Exception('Kamu tidak memiliki akses ke chat ini.');
      }

      final receiverUnreadField = user.uid == driverId
          ? 'unreadCountPassenger'
          : 'unreadCountDriver';
      final senderUnreadField = user.uid == driverId
          ? 'unreadCountDriver'
          : 'unreadCountPassenger';

      final receiverUnread = chat[receiverUnreadField] is num
          ? (chat[receiverUnreadField] as num).toInt()
          : 0;

      final messageRef = chatRef.collection('messages').doc();

      transaction.set(messageRef, {
        'senderId': user.uid,
        'senderName': senderName,
        'text': cleanMessage,
        'createdAt': FieldValue.serverTimestamp(),
      });

      transaction.update(chatRef, {
        'lastMessage': cleanMessage,
        'lastSenderId': user.uid,
        'lastMessageAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        receiverUnreadField: receiverUnread + 1,
        senderUnreadField: 0,
      });
    });
  }
}
