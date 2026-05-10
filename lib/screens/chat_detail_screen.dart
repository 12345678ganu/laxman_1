import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class ChatDetailScreen extends StatefulWidget {
  final String userName;
  final String chatId; // Pass the unique ID of the chat/group
  final bool isGroup;  // Tell the screen if this is a group or 1-on-1

  const ChatDetailScreen({
    super.key,
    required this.userName,
    required this.chatId,
    this.isGroup = false,
  });

  @override
  State<ChatDetailScreen> createState() => _ChatDetailScreenState();
}

class _ChatDetailScreenState extends State<ChatDetailScreen> {
  final TextEditingController _messageController = TextEditingController();
  final User? _currentUser = FirebaseAuth.instance.currentUser;

  // --- SEND MESSAGE LOGIC ---
  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _currentUser == null) return;

    _messageController.clear();

    // Determine if we are writing to 'chats' (personal) or 'groups'
    String collectionPath = widget.isGroup ? 'groups' : 'chats';

    // 1. Add the message to the sub-collection
    await FirebaseFirestore.instance
        .collection(collectionPath)
        .doc(widget.chatId)
        .collection('messages')
        .add({
      'senderId': _currentUser!.uid,
      'senderName': _currentUser!.displayName ?? "User",
      'text': text,
      'timestamp': FieldValue.serverTimestamp(),
    });

    // 2. Update the parent document for the Inbox preview
    await FirebaseFirestore.instance
        .collection(collectionPath)
        .doc(widget.chatId)
        .update({
      'lastMessage': text,
      'lastUpdatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF1F4F0), // Subtle light green background
      appBar: AppBar(
        backgroundColor: const Color(0xFF4A6D41),
        title: Text(widget.userName, style: const TextStyle(color: Colors.white, fontSize: 18)),
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 2,
      ),
      body: Column(
        children: [
          Expanded(child: _buildMessageStream()),
          _buildMessageInput(),
        ],
      ),
    );
  }

  // --- MESSAGES LIST (REAL-TIME) ---
  Widget _buildMessageStream() {
    String collectionPath = widget.isGroup ? 'groups' : 'chats';

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection(collectionPath)
          .doc(widget.chatId)
          .collection('messages')
          .orderBy('timestamp', descending: true) // Newest at the bottom (reverse: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: Color(0xFF4A6D41)));
        }

        final docs = snapshot.data?.docs ?? [];

        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 20),
          reverse: true, // This puts the list at the bottom
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final data = docs[index].data() as Map<String, dynamic>;
            final bool isMe = data['senderId'] == _currentUser?.uid;

            return _buildChatBubble(
              data['text'] ?? '',
              isMe,
              data['senderName'] ?? '',
              data['timestamp'] as Timestamp?,
            );
          },
        );
      },
    );
  }

  Widget _buildChatBubble(String text, bool isMe, String senderName, Timestamp? time) {
    String formattedTime = time != null ? DateFormat('hh:mm a').format(time.toDate()) : '';

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
        decoration: BoxDecoration(
          color: isMe ? const Color(0xFF4A6D41) : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isMe ? 16 : 0),
            bottomRight: Radius.circular(isMe ? 0 : 16),
          ),
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 5, offset: const Offset(0, 2)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.isGroup && !isMe)
              Text(senderName, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.orangeAccent)),
            Text(
              text,
              style: TextStyle(color: isMe ? Colors.white : Colors.black87, fontSize: 15),
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.bottomRight,
              child: Text(
                formattedTime,
                style: TextStyle(color: isMe ? Colors.white70 : Colors.grey, fontSize: 10),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageInput() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10)],
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _messageController,
              decoration: InputDecoration(
                hintText: "Type a message...",
                filled: true,
                fillColor: const Color(0xFFF5F5F5),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(25),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _sendMessage,
            child: const CircleAvatar(
              radius: 24,
              backgroundColor: Color(0xFF4A6D41),
              child: Icon(Icons.send_rounded, color: Colors.white, size: 20),
            ),
          ),
        ],
      ),
    );
  }
}