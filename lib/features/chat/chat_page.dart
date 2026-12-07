import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'chat_service.dart';

class ChatPage extends StatefulWidget {
  const ChatPage({super.key, required this.bookingId});

  final String bookingId;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final ChatService _chatService = ChatService();
  final TextEditingController _messageController = TextEditingController();

  late Future<Map<String, dynamic>> _chatFuture;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _chatFuture = _chatService.ensureChatForBooking(widget.bookingId);
    _chatFuture.then((_) {
      _chatService.markChatAsRead(widget.bookingId);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  bool _canSendOnStatus(String status) {
    return status == 'accepted' || status == 'in_progress';
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _sending) return;

    setState(() => _sending = true);
    _messageController.clear();

    try {
      await _chatService.sendMessage(
        bookingId: widget.bookingId,
        message: text,
      );
    } catch (e) {
      if (!mounted) return;
      _messageController.text = text;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.toString().replaceFirst('Exception: ', ''),
          ),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  String _formatTime(dynamic value) {
    DateTime? date;
    if (value is Timestamp) date = value.toDate();
    if (value is DateTime) date = value;
    if (date == null) return '';
    return '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _chatFuture,
      builder: (context, chatSnapshot) {
        final chat = chatSnapshot.data ?? <String, dynamic>{};
        final userId = FirebaseAuth.instance.currentUser?.uid ?? '';
        final participantNames =
            chat['participantNames'] as Map<String, dynamic>? ??
            <String, dynamic>{};
        final participantIds =
            List<String>.from(chat['participantIds'] ?? const <String>[]);
        final otherId = participantIds.firstWhere(
          (id) => id != userId,
          orElse: () => '',
        );
        final title = participantNames[otherId]?.toString() ?? 'Percakapan';

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Text(
                  'Chat booking',
                  style: TextStyle(fontSize: 11, color: Colors.black54),
                ),
              ],
            ),
          ),
          body: chatSnapshot.connectionState == ConnectionState.waiting
              ? const Center(child: CircularProgressIndicator())
              : chatSnapshot.hasError
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Chat tidak dapat dibuka.\n${chatSnapshot.error}',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : StreamBuilder<String>(
                  stream: _chatService.watchBookingStatus(widget.bookingId),
                  builder: (context, statusSnapshot) {
                    final bookingStatus = statusSnapshot.data ?? '';
                    final canSend = _canSendOnStatus(bookingStatus);

                    return Column(
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          color: const Color(0xFFEAF3FF),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${chat['origin'] ?? '-'}  →  ${chat['destination'] ?? '-'}',
                                style: const TextStyle(
                                  color: Color(0xFF0A4EA2),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (!canSend) ...[
                                const SizedBox(height: 6),
                                const Text(
                                  'Chat ditutup karena perjalanan sudah selesai.',
                                  style: TextStyle(
                                    color: Colors.redAccent,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        Expanded(
                          child: StreamBuilder<List<Map<String, dynamic>>>(
                            stream: _chatService.watchMessages(widget.bookingId),
                            builder: (context, messageSnapshot) {
                              if (messageSnapshot.hasData) {
                                WidgetsBinding.instance.addPostFrameCallback((_) {
                                  _chatService.markChatAsRead(widget.bookingId);
                                });
                              }

                              if (messageSnapshot.connectionState ==
                                      ConnectionState.waiting &&
                                  !messageSnapshot.hasData) {
                                return const Center(
                                  child: CircularProgressIndicator(),
                                );
                              }

                              if (messageSnapshot.hasError) {
                                return Center(
                                  child: Text(
                                    'Gagal memuat pesan: ${messageSnapshot.error}',
                                    textAlign: TextAlign.center,
                                  ),
                                );
                              }

                              final messages = messageSnapshot.data ?? [];
                              if (messages.isEmpty) {
                                return const Center(
                                  child: Padding(
                                    padding: EdgeInsets.all(24),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.chat_bubble_outline,
                                          size: 48,
                                          color: Colors.grey,
                                        ),
                                        SizedBox(height: 10),
                                        Text(
                                          'Belum ada pesan',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        SizedBox(height: 4),
                                        Text(
                                          'Mulai percakapan dengan mengirim pesan.',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(color: Colors.grey),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }

                              return ListView.builder(
                                reverse: true,
                                padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
                                itemCount: messages.length,
                                itemBuilder: (context, index) {
                                  final message = messages[index];
                                  final isMine = message['senderId'] == userId;
                                  return Align(
                                    alignment: isMine
                                        ? Alignment.centerRight
                                        : Alignment.centerLeft,
                                    child: Container(
                                      constraints: BoxConstraints(
                                        maxWidth:
                                            MediaQuery.of(context).size.width * 0.78,
                                      ),
                                      margin: const EdgeInsets.only(bottom: 10),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 13,
                                        vertical: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isMine
                                            ? const Color(0xFF0A4EA2)
                                            : Colors.white,
                                        borderRadius: BorderRadius.only(
                                          topLeft: const Radius.circular(16),
                                          topRight: const Radius.circular(16),
                                          bottomLeft: Radius.circular(
                                            isMine ? 16 : 4,
                                          ),
                                          bottomRight: Radius.circular(
                                            isMine ? 4 : 16,
                                          ),
                                        ),
                                        boxShadow: const [
                                          BoxShadow(
                                            color: Color(0x10000000),
                                            blurRadius: 5,
                                            offset: Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          if (!isMine)
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                bottom: 4,
                                              ),
                                              child: Text(
                                                message['senderName']?.toString() ??
                                                    'Pengguna',
                                                style: const TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.bold,
                                                  color: Color(0xFF0A4EA2),
                                                ),
                                              ),
                                            ),
                                          Text(
                                            message['text']?.toString() ?? '',
                                            style: TextStyle(
                                              color: isMine
                                                  ? Colors.white
                                                  : Colors.black87,
                                              fontSize: 14,
                                              height: 1.35,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Align(
                                            alignment: Alignment.bottomRight,
                                            child: Text(
                                              _formatTime(message['createdAt']),
                                              style: TextStyle(
                                                color: isMine
                                                    ? Colors.white70
                                                    : Colors.black45,
                                                fontSize: 10,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                        ),
                        SafeArea(
                          top: false,
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              border: Border(
                                top: BorderSide(color: Color(0xFFE5EAF0)),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _messageController,
                                    enabled: canSend && !_sending,
                                    minLines: 1,
                                    maxLines: 4,
                                    textCapitalization:
                                        TextCapitalization.sentences,
                                    onSubmitted: (_) {
                                      if (canSend) {
                                        _sendMessage();
                                      }
                                    },
                                    decoration: InputDecoration(
                                      hintText: canSend
                                          ? 'Tulis pesan...'
                                          : 'Chat sudah ditutup',
                                      filled: true,
                                      fillColor: const Color(0xFFF3F6FA),
                                      contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 12,
                                      ),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(24),
                                        borderSide: BorderSide.none,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                IconButton.filled(
                                  onPressed: !_sending && canSend ? _sendMessage : null,
                                  icon: _sending
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Icon(Icons.send_rounded),
                                  tooltip: 'Kirim pesan',
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
        );
      },
    );
  }
}
