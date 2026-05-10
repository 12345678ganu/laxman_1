import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../screens/chat_detail_screen.dart'; // We link to the shared detail screen here

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final currentUser = FirebaseAuth.instance.currentUser;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F8F5),
      appBar: AppBar(
        title: const Text("Store Messenger"),
        backgroundColor: const Color(0xFF1B3A4B), // Store theme color
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          tabs: const [
            Tab(text: "CUSTOMERS"),
            Tab(text: "GROUPS"),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildCustomerList(),
          _buildStoreGroups(),
        ],
      ),
    );
  }

  // --- TAB 1: CUSTOMER LIST (1-on-1 Chats) ---
  Widget _buildCustomerList() {
    return StreamBuilder<QuerySnapshot>(
      // Fetches everyone in the users collection
      stream: FirebaseFirestore.instance.collection('users').snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Center(child: Text("No customers found."));
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: snapshot.data!.docs.length,
          itemBuilder: (context, index) {
            var userData = snapshot.data!.docs[index].data() as Map<String, dynamic>;
            String userId = snapshot.data!.docs[index].id;

            // Don't show the logged-in Store Owner in their own list
            if (userId == currentUser?.uid || userId == currentUser?.email) {
              return const SizedBox.shrink();
            }

            // Generate the same ChatRoomID logic you used before
            List<String> ids = [currentUser!.uid, userId];
            ids.sort();
            String chatRoomId = ids.join("_");

            return _buildMessengerCard(
              title: userData['name'] ?? "Unknown User",
              subtitle: "Tap to discuss orders",
              id: chatRoomId,
              isGroup: false,
            );
          },
        );
      },
    );
  }

  // --- TAB 2: TRADE GROUPS (Ecosystem) ---
  Widget _buildStoreGroups() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('groups')
          .where('allowedRoles', arrayContains: 'StoreOwner')
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

        final docs = snapshot.data!.docs;
        if (docs.isEmpty) return const Center(child: Text("No groups assigned."));

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            var groupData = docs[index].data() as Map<String, dynamic>;
            return _buildMessengerCard(
              title: groupData['groupName'] ?? "Trade Group",
              subtitle: groupData['lastMessage'] ?? "Join the discussion",
              id: docs[index].id,
              isGroup: true,
            );
          },
        );
      },
    );
  }

  // --- UI CARD COMPONENT ---
  Widget _buildMessengerCard({
    required String title,
    required String subtitle,
    required String id,
    required bool isGroup,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          radius: 26,
          backgroundColor: isGroup ? const Color(0xFFE1F5FE) : const Color(0xFFF1F4F0),
          child: Icon(
            isGroup ? Icons.business_center_rounded : Icons.person_outline_rounded,
            color: isGroup ? Colors.blue : const Color(0xFF1B3A4B),
          ),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: const Icon(Icons.chevron_right, size: 20, color: Colors.grey),
        onTap: () {
          // Navigating to the SHARED ChatDetailScreen
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ChatDetailScreen(
                userName: title,
                chatId: id,
                isGroup: isGroup,
              ),
            ),
          );
        },
      ),
    );
  }
}