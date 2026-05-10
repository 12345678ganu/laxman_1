import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

import '../notification_request_service.dart';
import '../transaction_sync_service.dart';

class OrderScreen extends StatefulWidget {
  const OrderScreen({super.key});

  @override
  State<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends State<OrderScreen> {
  final String? storeEmail = FirebaseAuth.instance.currentUser?.email;
  // 📍 THEME COLOR
  final Color themeColor = Colors.blue.shade700;

  Widget _displayProductImage(String? base64String) {
    if (base64String == null || base64String.isEmpty) {
      return Container(
        width: 50,
        height: 50,
        decoration: BoxDecoration(
          color: Colors.blue.shade50,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(Icons.inventory_2, color: themeColor),
      );
    }
    try {
      Uint8List bytes = base64Decode(base64String);
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.memory(bytes, width: 50, height: 50, fit: BoxFit.cover),
      );
    } catch (e) {
      return Icon(Icons.broken_image, color: Colors.grey.shade400);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F7FA),
        appBar: AppBar(
          title: const Text(
            "Manage Orders",
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          backgroundColor: themeColor,
          foregroundColor: Colors.white,
          bottom: const TabBar(
            indicatorColor: Colors.white,
            indicatorWeight: 3,
            labelStyle: TextStyle(fontWeight: FontWeight.bold),
            tabs: [
              Tab(text: "ACTIVE"),
              Tab(text: "READY"),
              Tab(text: "HISTORY"),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildOrderList(['Pending'], "active"),
            _buildOrderList(['Ready to Pickup', 'Accepted'], "ready"),
            _buildOrderList(['Completed', 'Rejected'], "history"),
          ],
        ),
      ),
    );
  }

  Widget _buildOrderList(List<String> statuses, String emptyLabel) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('orders')
          .where('storeEmail', isEqualTo: storeEmail)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final orders =
            (snapshot.data?.docs ?? []).where((doc) {
              final data = doc.data() as Map<String, dynamic>;
              return statuses.contains(data['status'] ?? 'Pending');
            }).toList()..sort((a, b) {
              final aData = a.data() as Map<String, dynamic>;
              final bData = b.data() as Map<String, dynamic>;
              final aTime = aData['timestamp'] as Timestamp?;
              final bTime = bData['timestamp'] as Timestamp?;
              return (bTime?.millisecondsSinceEpoch ?? 0).compareTo(
                aTime?.millisecondsSinceEpoch ?? 0,
              );
            });

        if (orders.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.assignment_late_outlined,
                  size: 60,
                  color: Colors.grey.shade300,
                ),
                const SizedBox(height: 10),
                Text(
                  "No $emptyLabel orders",
                  style: TextStyle(color: Colors.grey.shade500),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: orders.length,
          itemBuilder: (context, index) => _orderCard(orders[index]),
        );
      },
    );
  }

  Widget _orderCard(DocumentSnapshot doc) {
    var data = doc.data() as Map<String, dynamic>;
    final timestamp = data['timestamp'] as Timestamp?;
    final date = timestamp?.toDate();

    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        contentPadding: const EdgeInsets.all(12),
        onTap: () => _showOrderDetails(doc),
        leading: _displayProductImage(data['productImage']),
        title: Text(
          data['productName'] ?? "Product",
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            "Farmer: ${data['buyerName'] ?? data['buyerEmail'] ?? 'Farmer'}\nStatus: ${data['status'] ?? 'Pending'}\nDate: ${date == null ? 'Just now' : DateFormat('dd MMM, yyyy').format(date)}",
          ),
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              "₹${data['totalPrice']}",
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: themeColor,
                fontSize: 16,
              ),
            ),
            const Icon(Icons.chevron_right, color: Colors.grey),
          ],
        ),
      ),
    );
  }

  void _showOrderDetails(DocumentSnapshot doc) {
    var data = doc.data() as Map<String, dynamic>;
    String status = data['status'] ?? 'Pending';
    final timestamp = data['timestamp'] as Timestamp?;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              "Order Summary",
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: themeColor,
              ),
            ),
            const Divider(height: 30),
            _detailRow("Farmer Name", data['buyerName']),
            _detailRow("Product", data['productName']),
            _detailRow("Total Cost", "₹${data['totalPrice']}"),
            _detailRow("Fulfillment", data['fulfillmentType'] ?? "Self-Pickup"),
            _detailRow(
              "Date",
              timestamp == null
                  ? "Just now"
                  : DateFormat(
                      'dd MMM yyyy, hh:mm a',
                    ).format(timestamp.toDate()),
            ),
            _detailRow("Address", data['address'] ?? "Not provided"),
            if (data['rejectionReason'] != null)
              _detailRow(
                "Reason for Rejection",
                data['rejectionReason'],
                color: Colors.red,
              ),
            if (data['pickedBy'] != null)
              _detailRow("Picked up by", data['pickedBy'], color: Colors.green),

            const SizedBox(height: 30),

            if (status == 'Pending') ...[
              Row(
                children: [
                  Expanded(
                    child: _actionBtn(
                      "Reject Order",
                      Colors.red.shade400,
                      () => _handleRejection(doc),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _actionBtn(
                      "Accept Order",
                      themeColor,
                      () => _handleAcceptance(doc),
                    ),
                  ),
                ],
              ),
            ] else if (status == 'Ready to Pickup' || status == 'Accepted') ...[
              _actionBtn(
                "Complete Order",
                Colors.green.shade600,
                () => _handleCompletion(doc, data['fulfillmentType']),
              ),
            ] else if (status == 'Completed') ...[
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    /* Generate PDF Logic */
                  },
                  icon: const Icon(Icons.picture_as_pdf),
                  label: const Text("Download Invoice"),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: themeColor,
                    side: BorderSide(color: themeColor),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  void _handleAcceptance(DocumentSnapshot doc) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Confermation"),
        content: const Text("Are you sure you want to accept this order?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: themeColor),
            onPressed: () {
              Navigator.pop(context);
              _acceptOrder(doc);
            },
            child: const Text("Yes, Accept"),
          ),
        ],
      ),
    );
  }

  void _handleRejection(DocumentSnapshot doc) {
    final reasonController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Reject Order"),
        content: TextField(
          controller: reasonController,
          decoration: const InputDecoration(
            hintText: "Type reason for rejection...",
            border: OutlineInputBorder(),
          ),
          maxLines: 2,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              if (reasonController.text.isEmpty) return;
              final data = doc.data() as Map<String, dynamic>;
              await doc.reference.update({
                'status': 'Rejected',
                'rejectionReason': reasonController.text,
                'rejectReason': reasonController.text,
                'rejectedAt': FieldValue.serverTimestamp(),
              });
              await NotificationRequestService.notifyFarmerStoreOrderStatus(
                farmerEmail: data['buyerEmail']?.toString(),
                orderId: doc.id,
                status: 'Rejected',
                productName: data['productName']?.toString(),
                reason: reasonController.text,
              );
              if (!context.mounted) return;
              Navigator.pop(context);
              Navigator.pop(context);
            },
            child: const Text("Reject"),
          ),
        ],
      ),
    );
  }

  void _handleCompletion(DocumentSnapshot doc, String? type) {
    final nameController = TextEditingController();
    bool isDelivery = type == "Delivery";

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isDelivery ? "Dispatching Order" : "Finalize Pickup"),
        content: TextField(
          controller: nameController,
          decoration: InputDecoration(
            hintText: isDelivery
                ? "Enter Courier Name"
                : "Enter person's name who picked up",
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Back"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            onPressed: () async {
              if (nameController.text.isEmpty) return;
              await doc.reference.update({
                'status': 'Completed',
                'pickedBy': nameController.text,
                'completedAt': FieldValue.serverTimestamp(),
              });
              final data = doc.data() as Map<String, dynamic>;
              await TransactionSyncService.safelyRecordStorePurchaseExpense(
                orderId: doc.id,
                order: {...data, 'status': 'Completed'},
              );
              await NotificationRequestService.notifyFarmerStoreOrderStatus(
                farmerEmail: data['buyerEmail']?.toString(),
                orderId: doc.id,
                status: 'Completed',
                productName: data['productName']?.toString(),
              );
              if (!context.mounted) return;
              Navigator.pop(context);
              Navigator.pop(context);
            },
            child: const Text("Done"),
          ),
        ],
      ),
    );
  }

  Future<void> _acceptOrder(DocumentSnapshot doc) async {
    final data = doc.data() as Map<String, dynamic>;
    final productId = data['productId']?.toString() ?? '';
    final quantity = _toInt(data['quantity'], fallback: 1);

    try {
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        if (productId.isNotEmpty) {
          final productRef = FirebaseFirestore.instance
              .collection('products')
              .doc(productId);
          final productSnap = await transaction.get(productRef);
          if (!productSnap.exists) {
            throw Exception("Product does not exist in inventory.");
          }

          final productData = productSnap.data() as Map<String, dynamic>;
          final currentStock = _toInt(productData['stock']);
          if (currentStock < quantity) {
            throw Exception("Insufficient stock. Available: $currentStock");
          }
          transaction.update(productRef, {'stock': currentStock - quantity});
        }

        transaction.update(doc.reference, {
          'status': 'Ready to Pickup',
          'acceptedAt': FieldValue.serverTimestamp(),
          'confirmedAt': FieldValue.serverTimestamp(),
        });
      });

      await TransactionSyncService.safelyRecordStorePurchaseExpense(
        orderId: doc.id,
        order: {...data, 'status': 'Ready to Pickup'},
      );
      await NotificationRequestService.notifyFarmerStoreOrderStatus(
        farmerEmail: data['buyerEmail']?.toString(),
        orderId: doc.id,
        status: 'Ready to Pickup',
        productName: data['productName']?.toString(),
      );

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Order accepted and marked Ready to Pickup."),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
      );
    }
  }

  int _toInt(dynamic value, {int fallback = 0}) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  Widget _detailRow(
    String label,
    String? value, {
    Color color = Colors.black87,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(color: Colors.grey, fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              value ?? "N/A",
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: color,
                fontSize: 14,
              ),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionBtn(String label, Color color, VoidCallback onTap) {
    return SizedBox(
      height: 50,
      width: double.infinity,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        onPressed: onTap,
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
