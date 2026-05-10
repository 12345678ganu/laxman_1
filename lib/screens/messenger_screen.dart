import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'chat_detail_screen.dart'; // Ensure this filename is correct in your project

class MessengerScreen extends StatefulWidget {
  final String userRole; // Pass "Farmer", "Customer", or "StoreOwner"

  const MessengerScreen({super.key, required this.userRole});

  @override
  State<MessengerScreen> createState() => _MessengerScreenState();
}

class _MessengerScreenState extends State<MessengerScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final User? _auth = FirebaseAuth.instance.currentUser;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F8F5),
      appBar: AppBar(
        title: const Text('Messenger'),
        backgroundColor: const Color(0xFF4A6D41),
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          tabs: const [
            Tab(text: 'PERSONAL'),
            Tab(text: 'GROUPS'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildPersonalChats(),
          _buildGroupChats(),
        ],
      ),
    );
  }

  // --- TAB 1: PERSONAL CHATS (1-on-1) ---
  Widget _buildPersonalChats() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('chats')
          .where('participants', arrayContains: _auth?.uid)
          .orderBy('lastUpdatedAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

        final docs = snapshot.data!.docs;
        if (docs.isEmpty) return _buildEmptyState("No messages yet");

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final data = docs[index].data() as Map<String, dynamic>;
            final chatId = docs[index].id;
            
            // Determine display name (the person you are NOT)
            final otherName = data['participantNames'][0] == _auth?.displayName 
                ? data['participantNames'][1] 
                : data['participantNames'][0];

            return _buildChatTile(
              title: otherName,
              subtitle: data['lastMessage'] ?? '',
              time: 'Just now', // You can format data['lastUpdatedAt'] here
              chatId: chatId,
              isGroup: false,
              isMuted: data['isMuted'] ?? false,
            );
          },
        );
      },
    );
  }

  // --- TAB 2: GROUP CHATS (Auto-Joined) ---
  Widget _buildGroupChats() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('groups')
          .where('allowedRoles', arrayContains: widget.userRole)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

        final docs = snapshot.data!.docs;
        if (docs.isEmpty) return _buildEmptyState("No groups found");

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final data = docs[index].data() as Map<String, dynamic>;
            return _buildChatTile(
              title: data['groupName'] ?? 'Community',
              subtitle: data['lastMessage'] ?? 'Welcome to the group!',
              time: '',
              chatId: docs[index].id,
              isGroup: true,
              isMuted: false,
            );
          },
        );
      },
    );
  }

  // --- UI COMPONENTS ---

  Widget _buildChatTile({
    required String title,
    required String subtitle,
    required String time,
    required String chatId,
    required bool isGroup,
    required bool isMuted,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 10)],
      ),
      child: ListTile(
        onLongPress: () => _showWhatsAppMenu(chatId, isMuted),
        leading: CircleAvatar(
          backgroundColor: const Color(0xFFEAF4EB),
          child: Icon(isGroup ? Icons.groups : Icons.person, color: const Color(0xFF4A6D41)),
        ),
        title: Row(
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
            if (isMuted) const Padding(
              padding: EdgeInsets.only(left: 5),
              child: Icon(Icons.volume_off, size: 14, color: Colors.grey),
            ),
          ],
        ),
        subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: Text(time, style: const TextStyle(fontSize: 12, color: Colors.grey)),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ChatDetailScreen(userName: title, chatId: chatId),
            ),
          );
        },
      ),
    );
  }

  void _showWhatsAppMenu(String chatId, bool currentMuteStatus) {
    showModalBottomSheet(
      context: context,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: Icon(currentMuteStatus ? Icons.volume_up : Icons.volume_off),
            title: Text(currentMuteStatus ? 'Unmute' : 'Mute Notifications'),
            onTap: () {
              FirebaseFirestore.instance.collection('chats').doc(chatId).update({'isMuted': !currentMuteStatus});
              Navigator.pop(context);
            },
          ),
          ListTile(
            leading: const Icon(Icons.delete, color: Colors.red),
            title: const Text('Delete Chat', style: TextStyle(color: Colors.red)),
            onTap: () {
              Navigator.pop(context);
              _confirmClear(chatId);
            },
          ),
        ],
      ),
    );
  }

  void _confirmClear(String chatId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Clear Chat?"),
        content: const Text("Are you sure you want to delete all messages?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
          TextButton(
            onPressed: () {
              // Logic to clear subcollection messages would go here
              Navigator.pop(context);
            }, 
            child: const Text("Clear", style: TextStyle(color: Colors.red))
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(String text) {
    return Center(child: Text(text, style: const TextStyle(color: Colors.grey)));
  }
}