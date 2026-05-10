import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class StoreSalesScreen extends StatefulWidget {
  const StoreSalesScreen({super.key});

  @override
  State<StoreSalesScreen> createState() => _StoreSalesScreenState();
}

class _StoreSalesScreenState extends State<StoreSalesScreen> {
  final String? storeEmail = FirebaseAuth.instance.currentUser?.email;
  final Set<String> _revenueStatuses = {
    'Ready to Pickup',
    'Accepted',
    'Completed',
    'Delivered',
  };

  Widget _displayProductImage(String? image) {
    if (image == null || image.isEmpty) {
      return const Icon(Icons.inventory_2, color: Color(0xFF1B3A4B));
    }

    if (image.startsWith('http://') || image.startsWith('https://')) {
      return Image.network(
        image,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) =>
            const Icon(Icons.broken_image, color: Colors.grey),
      );
    }

    try {
      final Uint8List bytes = base64Decode(image);
      return Image.memory(bytes, fit: BoxFit.cover);
    } catch (_) {
      return const Icon(Icons.broken_image, color: Colors.grey);
    }
  }

  double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0.0;
  }

  @override
  Widget build(BuildContext context) {
    const Color storeTheme = Color(0xFF1B3A4B);

    return Scaffold(
      backgroundColor: const Color(0xFFF6F8F5),
      appBar: AppBar(
        title: const Text("Sales Revenue"),
        backgroundColor: storeTheme,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('orders')
            .where('storeEmail', isEqualTo: storeEmail)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final confirmedOrders =
              (snapshot.data?.docs ?? []).where((doc) {
                final data = doc.data() as Map<String, dynamic>;
                return _revenueStatuses.contains(data['status'] ?? '');
              }).toList()..sort((a, b) {
                final aData = a.data() as Map<String, dynamic>;
                final bData = b.data() as Map<String, dynamic>;
                final aTime =
                    (aData['confirmedAt'] ?? aData['timestamp']) as Timestamp?;
                final bTime =
                    (bData['confirmedAt'] ?? bData['timestamp']) as Timestamp?;
                return (bTime?.millisecondsSinceEpoch ?? 0).compareTo(
                  aTime?.millisecondsSinceEpoch ?? 0,
                );
              });

          final totalRevenue = confirmedOrders.fold<double>(0, (total, doc) {
            final data = doc.data() as Map<String, dynamic>;
            return total + _toDouble(data['totalPrice']);
          });
          final readyCount = confirmedOrders.where((doc) {
            final status = (doc.data() as Map<String, dynamic>)['status']
                ?.toString();
            return status == 'Ready to Pickup' || status == 'Accepted';
          }).length;
          final completedCount = confirmedOrders.where((doc) {
            final status = (doc.data() as Map<String, dynamic>)['status']
                ?.toString();
            return status == 'Completed' || status == 'Delivered';
          }).length;

          if (confirmedOrders.isEmpty) {
            return ListView(
              padding: const EdgeInsets.all(18),
              children: [
                _summaryHeader(totalRevenue, readyCount, completedCount),
                const SizedBox(height: 80),
                Icon(Icons.receipt_long, size: 80, color: Colors.grey.shade300),
                const SizedBox(height: 12),
                const Center(
                  child: Text(
                    "No confirmed sales yet.",
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
              ],
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(15),
            itemCount: confirmedOrders.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 15),
                  child: _summaryHeader(
                    totalRevenue,
                    readyCount,
                    completedCount,
                  ),
                );
              }

              final doc = confirmedOrders[index - 1];
              final order = doc.data() as Map<String, dynamic>;
              return _salesCard(doc.id, order);
            },
          );
        },
      ),
    );
  }

  Widget _summaryHeader(
    double totalRevenue,
    int readyCount,
    int completedCount,
  ) {
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF1B3A4B),
            borderRadius: BorderRadius.circular(15),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Confirmed Revenue",
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
              const SizedBox(height: 6),
              Text(
                "Rs ${totalRevenue.toStringAsFixed(2)}",
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _metricTile("Ready", readyCount, Colors.blue)),
            const SizedBox(width: 12),
            Expanded(
              child: _metricTile("Completed", completedCount, Colors.green),
            ),
          ],
        ),
      ],
    );
  }

  Widget _metricTile(String label, int value, Color color) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(color: color, fontSize: 12)),
          const SizedBox(height: 4),
          Text(
            "$value",
            style: TextStyle(
              color: color,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _salesCard(String orderId, Map<String, dynamic> order) {
    final timestamp =
        (order['confirmedAt'] ?? order['timestamp']) as Timestamp?;
    final date = timestamp == null
        ? "Just now"
        : DateFormat('dd MMM yyyy, hh:mm a').format(timestamp.toDate());

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Container(
                width: 58,
                height: 58,
                color: Colors.grey.shade100,
                child: _displayProductImage(order['productImage']),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    order['productName'] ?? "Product",
                    style: const TextStyle(fontWeight: FontWeight.bold),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "Order #${orderId.substring(0, 6).toUpperCase()}",
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                  Text(
                    date,
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                  const SizedBox(height: 5),
                  _buildStatusBadge(order['status'] ?? "Confirmed"),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              "Rs ${_toDouble(order['totalPrice']).toStringAsFixed(2)}",
              style: const TextStyle(
                color: Color(0xFF1B3A4B),
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color color;
    switch (status) {
      case 'Ready to Pickup':
      case 'Accepted':
        color = Colors.blue;
        break;
      case 'Completed':
      case 'Delivered':
        color = Colors.green;
        break;
      default:
        color = Colors.grey;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        status,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.bold,
          fontSize: 11,
        ),
      ),
    );
  }
}
