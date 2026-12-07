import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../firebase_options.dart';

/// Handler untuk pesan FCM yang diterima ketika aplikasi berada di background.
///
/// Catatan: handler ini hanya berjalan jika memang ada pesan FCM yang dikirim
/// oleh Firebase/server. Listener Firestore di bawah bukan pengirim FCM.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  debugPrint('FCM background diterima: ${message.messageId}');
}

class PushNotificationService {
  PushNotificationService._();

  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  static const String _channelId = 'campuscarpool_bookings';
  static const String _channelName = 'Notifikasi CampusCarpool';
  static const String _channelDescription =
      'Pemberitahuan booking, perjalanan, dan chat CampusCarpool';

  static const AndroidNotificationChannel _androidChannel =
      AndroidNotificationChannel(
    _channelId,
    _channelName,
    description: _channelDescription,
    importance: Importance.max,
  );

  static StreamSubscription<User?>? _authSubscription;
  static StreamSubscription<String>? _tokenSubscription;
  static StreamSubscription<RemoteMessage>? _messageSubscription;
  static StreamSubscription<RemoteMessage>? _openedSubscription;
  static StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
      _driverBookingsSubscription;
  static StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
      _passengerBookingsSubscription;
  static StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
      _chatSubscription;

  static final Map<String, String> _driverBookingStatuses = {};
  static final Map<String, String> _passengerBookingStatuses = {};
  static final Map<String, int> _chatUnreadCounts = {};

  static String? _lastUserId;
  static String? _currentFcmToken;
  static bool _initialized = false;

  /// Panggil satu kali dari main.dart setelah Firebase.initializeApp().
  static Future<void> initialize() async {
    if (_initialized) return;

    try {
      await _initializeLocalNotifications();

      final settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
        provisional: false,
      );

      debugPrint('Izin notifikasi FCM: ${settings.authorizationStatus}');

      // FCM yang masuk ketika aplikasi terbuka ditampilkan sebagai notifikasi
      // lokal agar terlihat di notification tray Android.
      _messageSubscription = FirebaseMessaging.onMessage.listen(
        (message) async {
          final title =
              message.notification?.title ??
              message.data['title']?.toString() ??
              'CampusCarpool';
          final body =
              message.notification?.body ??
              message.data['body']?.toString() ??
              'Ada pemberitahuan baru.';

          await _showLocalNotification(
            title: title,
            body: body,
            payload: message.data['bookingId']?.toString(),
          );
        },
        onError: (error) {
          debugPrint('Listener FCM foreground gagal: $error');
        },
      );

      _openedSubscription = FirebaseMessaging.onMessageOpenedApp.listen(
        (message) {
          debugPrint('Notifikasi FCM dibuka: ${message.data}');
        },
      );

      // Menangani token dan memulai listener Firestore sesuai akun yang login.
      _authSubscription = _auth.authStateChanges().listen(
        (user) async {
          try {
            final previousUid = _lastUserId;

            if (previousUid != null && previousUid != user?.uid) {
              await _stopBookingListeners();
              await _stopChatListener();
              await _removeToken(previousUid);
            }

            _lastUserId = user?.uid;

            if (user == null) {
              await _stopBookingListeners();
              await _stopChatListener();
              return;
            }

            // getToken masih dipakai agar token tetap kompatibel dengan
            // pengujian 'Send test message' dari Firebase Console.
            final token = await _messaging.getToken();
            _currentFcmToken = token;
            if (token != null) {
              await _saveToken(user.uid, token);
            }

            _startBookingListeners(user.uid);
            _startChatListener(user.uid);
          } catch (error) {
            debugPrint('Gagal mengelola sesi notifikasi: $error');
          }
        },
        onError: (error) {
          debugPrint('Auth listener notifikasi gagal: $error');
        },
      );

      // Menyimpan token baru jika FCM melakukan rotasi token.
      _tokenSubscription = _messaging.onTokenRefresh.listen(
        (token) async {
          try {
            final user = _auth.currentUser;
            _currentFcmToken = token;
            if (user != null) {
              await _saveToken(user.uid, token);
            }
          } catch (error) {
            debugPrint('Gagal memperbarui FCM token: $error');
          }
        },
      );

      final initialMessage = await _messaging.getInitialMessage();
      if (initialMessage != null) {
        debugPrint('Aplikasi dibuka melalui FCM: ${initialMessage.data}');
      }

      _initialized = true;
    } catch (error) {
      _initialized = false;
      debugPrint('Inisialisasi notifikasi gagal: $error');
    }
  }

  /// Hentikan semua subscription jika service memang perlu dimatikan.
  /// Aplikasi normal tidak perlu memanggil method ini selama berjalan.
  static Future<void> dispose() async {
    await _authSubscription?.cancel();
    await _tokenSubscription?.cancel();
    await _messageSubscription?.cancel();
    await _openedSubscription?.cancel();

    _authSubscription = null;
    _tokenSubscription = null;
    _messageSubscription = null;
    _openedSubscription = null;

    await _stopBookingListeners();
    await _stopChatListener();

    _lastUserId = null;
    _currentFcmToken = null;
    _initialized = false;
  }

  static Future<void> _initializeLocalNotifications() async {
    const initializationSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
    );

    await _localNotifications.initialize(
      settings: initializationSettings,
      onDidReceiveNotificationResponse: (response) {
        debugPrint('Notifikasi lokal ditekan: ${response.payload}');
      },
    );

    await _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(_androidChannel);
  }

  static Future<void> _showLocalNotification({
    required String title,
    required String body,
    String? payload,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: Importance.max,
      priority: Priority.high,
      playSound: true,
    );

    const notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: DarwinNotificationDetails(),
    );

    final notificationId =
        DateTime.now().millisecondsSinceEpoch.remainder(2147483647);

    await _localNotifications.show(
      id: notificationId,
      title: title,
      body: body,
      notificationDetails: notificationDetails,
      payload: payload,
    );
  }

  // ============================================================
  // LISTENER FIRESTORE UNTUK MODE GRATIS FIREBASE SPARK
  // ============================================================

  static void _startBookingListeners(String uid) {
    if (_driverBookingsSubscription != null ||
        _passengerBookingsSubscription != null) {
      return;
    }

    _listenAsDriver(uid);
    _listenAsPassenger(uid);
  }

  static void _listenAsDriver(String uid) {
    var isFirstSnapshot = true;

    _driverBookingsSubscription = _firestore
        .collection('bookings')
        .where('driverId', isEqualTo: uid)
        .snapshots()
        .listen(
      (snapshot) async {
        if (isFirstSnapshot) {
          for (final document in snapshot.docs) {
            _driverBookingStatuses[document.id] =
                document.data()['status']?.toString() ?? '';
          }
          isFirstSnapshot = false;
          return;
        }

        for (final change in snapshot.docChanges) {
          if (change.type == DocumentChangeType.removed) {
            _driverBookingStatuses.remove(change.doc.id);
            continue;
          }

          final data = change.doc.data();
          if (data == null) continue;

          final status = data['status']?.toString() ?? '';

          if (change.type == DocumentChangeType.added) {
            _driverBookingStatuses[change.doc.id] = status;

            if (status == 'pending') {
              final passengerName =
                  data['passengerName']?.toString() ?? 'Passenger';
              final route = _routeText(data);

              await _showLocalNotification(
                title: 'Booking baru masuk',
                body: '$passengerName mengajukan tumpangan: $route',
                payload: change.doc.id,
              );
            }
          } else if (change.type == DocumentChangeType.modified) {
            final previousStatus = _driverBookingStatuses[change.doc.id];
            _driverBookingStatuses[change.doc.id] = status;

            if (previousStatus != status && status == 'completed') {
              await _showLocalNotification(
                title: 'Passenger mengonfirmasi kedatangan',
                body: 'Perjalanan ${_routeText(data)} telah dikonfirmasi.',
                payload: change.doc.id,
              );
            }
          }
        }
      },
      onError: (error) {
        debugPrint('Listener booking driver gagal: $error');
      },
    );
  }

  static void _listenAsPassenger(String uid) {
    var isFirstSnapshot = true;

    _passengerBookingsSubscription = _firestore
        .collection('bookings')
        .where('passengerId', isEqualTo: uid)
        .snapshots()
        .listen(
      (snapshot) async {
        if (isFirstSnapshot) {
          for (final document in snapshot.docs) {
            _passengerBookingStatuses[document.id] =
                document.data()['status']?.toString() ?? '';
          }
          isFirstSnapshot = false;
          return;
        }

        for (final change in snapshot.docChanges) {
          if (change.type == DocumentChangeType.removed) {
            _passengerBookingStatuses.remove(change.doc.id);
            continue;
          }

          final data = change.doc.data();
          if (data == null) continue;

          final status = data['status']?.toString() ?? '';

          if (change.type == DocumentChangeType.added) {
            _passengerBookingStatuses[change.doc.id] = status;
          } else if (change.type == DocumentChangeType.modified) {
            final previousStatus = _passengerBookingStatuses[change.doc.id];
            _passengerBookingStatuses[change.doc.id] = status;

            if (previousStatus == status) continue;

            final route = _routeText(data);
            switch (status) {
              case 'accepted':
                await _showLocalNotification(
                  title: 'Booking diterima',
                  body: 'Driver menerima booking perjalanan $route.',
                  payload: change.doc.id,
                );
                break;
              case 'rejected':
                await _showLocalNotification(
                  title: 'Booking ditolak',
                  body: 'Driver menolak booking perjalanan $route.',
                  payload: change.doc.id,
                );
                break;
              case 'in_progress':
                await _showLocalNotification(
                  title: 'Perjalanan dimulai',
                  body: 'Driver telah memulai perjalanan $route.',
                  payload: change.doc.id,
                );
                break;
              case 'completed':
                await _showLocalNotification(
                  title: 'Perjalanan selesai',
                  body:
                      'Perjalanan $route selesai. Kamu dapat memberikan rating.',
                  payload: change.doc.id,
                );
                break;
            }
          }
        }
      },
      onError: (error) {
        debugPrint('Listener booking passenger gagal: $error');
      },
    );
  }

  static void _startChatListener(String uid) {
    if (_chatSubscription != null) return;

    var isFirstSnapshot = true;

    _chatSubscription = _firestore
        .collection('chats')
        .where('participantIds', arrayContains: uid)
        .snapshots()
        .listen(
      (snapshot) async {
        if (isFirstSnapshot) {
          for (final document in snapshot.docs) {
            _chatUnreadCounts[document.id] = _unreadCountForUser(
              uid,
              document.data(),
            );
          }
          isFirstSnapshot = false;
          return;
        }

        for (final change in snapshot.docChanges) {
          if (change.type == DocumentChangeType.removed) {
            _chatUnreadCounts.remove(change.doc.id);
            continue;
          }

          final data = change.doc.data();
          if (data == null) continue;

          final unreadCount = _unreadCountForUser(uid, data);
          final previousUnread = _chatUnreadCounts[change.doc.id] ?? 0;
          _chatUnreadCounts[change.doc.id] = unreadCount;

          if (unreadCount <= previousUnread) continue;

          final lastSenderId = data['lastSenderId']?.toString() ?? '';
          if (lastSenderId.isEmpty || lastSenderId == uid) continue;

          final participantNames = data['participantNames'] is Map
              ? Map<String, dynamic>.from(data['participantNames'] as Map)
              : <String, dynamic>{};

          final senderName =
              participantNames[lastSenderId]?.toString() ?? 'Pengguna';
          final message = data['lastMessage']?.toString().trim() ?? '';

          await _showLocalNotification(
            title: 'Pesan baru dari $senderName',
            body: message.isEmpty ? 'Buka chat untuk melihat pesan baru.' : message,
            payload: change.doc.id,
          );
        }
      },
      onError: (error) {
        debugPrint('Listener chat gagal: $error');
      },
    );
  }

  static int _unreadCountForUser(String uid, Map<String, dynamic> data) {
    final driverId = data['driverId']?.toString() ?? '';
    final passengerId = data['passengerId']?.toString() ?? '';

    final field = uid == driverId
        ? 'unreadCountDriver'
        : uid == passengerId
        ? 'unreadCountPassenger'
        : null;

    if (field == null) return 0;
    final value = data[field];
    if (value is int) return value;
    if (value is num) return value.toInt();
    return 0;
  }

  static String _routeText(Map<String, dynamic> data) {
    final origin = data['origin']?.toString() ?? 'Asal';
    final destination = data['destination']?.toString() ?? 'Tujuan';
    return '$origin ke $destination';
  }

  static Future<void> _stopBookingListeners() async {
    await _driverBookingsSubscription?.cancel();
    await _passengerBookingsSubscription?.cancel();

    _driverBookingsSubscription = null;
    _passengerBookingsSubscription = null;

    _driverBookingStatuses.clear();
    _passengerBookingStatuses.clear();
  }

  static Future<void> _stopChatListener() async {
    await _chatSubscription?.cancel();
    _chatSubscription = null;
    _chatUnreadCounts.clear();
  }

  // ============================================================
  // PENYIMPANAN TOKEN FCM
  // ============================================================

  static Future<void> _saveToken(String uid, String token) async {
    await _firestore.collection('users').doc(uid).set({
      'fcmTokens': FieldValue.arrayUnion([token]),
      'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    if (kDebugMode) {
      debugPrint('FCM TOKEN: $token');
    }

    debugPrint('Token FCM berhasil disimpan ke Firestore.');
  }

  static Future<void> _removeToken(String uid) async {
    final token = _currentFcmToken;
    if (token == null) return;

    await _firestore.collection('users').doc(uid).set({
      'fcmTokens': FieldValue.arrayRemove([token]),
    }, SetOptions(merge: true));

    _currentFcmToken = null;
    debugPrint('Token FCM akun sebelumnya berhasil dihapus.');
  }
}
