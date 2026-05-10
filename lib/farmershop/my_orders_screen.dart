import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class MyOrdersScreen extends StatelessWidget {
  const MyOrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAF7),
      appBar: AppBar(
        title: const Text("My Orders"),
        backgroundColor: const Color(0xFF4A6D41), // Agri Green
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('orders')
            .where('buyerEmail', isEqualTo: user?.email)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.shopping_basket_outlined,
                    size: 80,
                    color: Colors.grey.withValues(alpha: 0.3),
                  ),
                  const SizedBox(height: 15),
                  const Text(
                    "You haven't placed any orders yet.",
                    style: TextStyle(color: Colors.grey),
                  ),
                ],
              ),
            );
          }

          final docs = snapshot.data!.docs.toList()
            ..sort((a, b) {
              final aData = a.data() as Map<String, dynamic>;
              final bData = b.data() as Map<String, dynamic>;
              final aTime =
                  (aData['timestamp'] ?? aData['orderDate']) as Timestamp?;
              final bTime =
                  (bData['timestamp'] ?? bData['orderDate']) as Timestamp?;
              return (bTime?.millisecondsSinceEpoch ?? 0).compareTo(
                aTime?.millisecondsSinceEpoch ?? 0,
              );
            });

          return ListView.builder(
            padding: const EdgeInsets.all(15),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              var order = docs[index].data() as Map<String, dynamic>;
              String status = order['status'] ?? 'Pending';

              // Define status colors
              Color statusColor = Colors.orange;
              if (status == 'Rejected') statusColor = Colors.red;
              if (status == 'Ready to Pickup' || status == 'Accepted') {
                statusColor = Colors.blue;
              }
              if (status == 'Delivered' || status == 'Completed') {
                statusColor = Colors.green;
              }

              return Card(
                margin: const EdgeInsets.only(bottom: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(15),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            "Order #${docs[index].id.substring(0, 8).toUpperCase()}",
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              status,
                              style: TextStyle(
                                color: statusColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const Divider(height: 25),
                      Row(
                        children: [
                          Container(
                            height: 60,
                            width: 60,
                            decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.inventory_2_outlined,
                              color: Color(0xFF4A6D41),
                            ),
                          ),
                          const SizedBox(width: 15),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  order['productName'] ?? "Fertilizer Product",
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text(
                                  "Quantity: ${order['quantity']} ${order['unit'] ?? ''}",
                                  style: const TextStyle(
                                    color: Colors.grey,
                                    fontSize: 13,
                                  ),
                                ),
                                Text(
                                  "Store: ${order['storeName'] ?? order['storeEmail'] ?? 'Store'}",
                                  style: const TextStyle(
                                    color: Colors.grey,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            "₹${order['totalPrice']}",
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF4A6D41),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 15),
                      ElevatedButton(
                        onPressed: () {
                          _showOrderStatus(context, order);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF4A6D41),
                          side: const BorderSide(color: Color(0xFF4A6D41)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          minimumSize: const Size(double.infinity, 40),
                        ),
                        child: const Text("Track Order"),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _showOrderStatus(BuildContext context, Map<String, dynamic> order) {
    final status = order['status'] ?? 'Pending';
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Order Status"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Product: ${order['productName'] ?? 'Product'}"),
            const SizedBox(height: 8),
            Text(
              "Status: $status",
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            if (status == 'Pending')
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  "The store has received your order and will accept or reject it soon.",
                ),
              ),
            if (status == 'Ready to Pickup' || status == 'Accepted')
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  "Your order is confirmed and ready to pick up from the store.",
                ),
              ),
            if (status == 'Rejected')
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  "Reason: ${order['rejectionReason'] ?? order['rejectReason'] ?? 'Not provided'}",
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("OK"),
          ),
        ],
      ),
    );
  }
}
