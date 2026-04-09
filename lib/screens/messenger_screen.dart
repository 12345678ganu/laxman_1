import 'package:flutter/material.dart';

import 'chat_detail_screen.dart';

class MessengerScreen extends StatelessWidget {
  const MessengerScreen({super.key});

  static const List<Map<String, String>> _conversations = [
    {
      'name': 'Organic Wheat Farmer',
      'message': 'Fresh stock is available for this week.',
      'time': '09:30 AM',
    },
    {
      'name': 'Tomato Grower',
      'message': 'Delivery can start tomorrow morning.',
      'time': 'Yesterday',
    },
    {
      'name': 'Village Agro Supplier',
      'message': 'Please confirm your fertilizer requirement.',
      'time': 'Mon',
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F8F5),
      appBar: AppBar(
        title: const Text('Messenger'),
        backgroundColor: const Color(0xFF4A6D41),
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF264D32), Color(0xFF4A6D41)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Farmer Conversations',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'Open a chat to discuss crops, delivery, and availability.',
                  style: TextStyle(color: Colors.white70),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          ..._conversations.map((chat) {
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                leading: const CircleAvatar(
                  radius: 26,
                  backgroundColor: Color(0xFFEAF4EB),
                  child: Icon(
                    Icons.chat_bubble_outline_rounded,
                    color: Color(0xFF4A6D41),
                  ),
                ),
                title: Text(
                  chat['name'] ?? 'Farmer',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    chat['message'] ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                trailing: Text(
                  chat['time'] ?? '',
                  style: const TextStyle(
                    color: Colors.grey,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ChatDetailScreen(
                        userName: chat['name'] ?? 'Farmer',
                      ),
                    ),
                  );
                },
              ),
            );
          }),
        ],
      ),
    );
  }
}
