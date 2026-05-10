import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../notification_request_service.dart';

class MyCartScreen extends StatelessWidget {
  const MyCartScreen({super.key});

  // 📍 Helper to display images
  Widget _displayCartImage(String? base64String) {
    if (base64String == null || base64String.isEmpty) {
      return const Icon(Icons.eco, color: Color(0xFF4A6D41), size: 30);
    }
    try {
      Uint8List bytes = base64Decode(base64String);
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.memory(bytes, fit: BoxFit.cover, width: 70, height: 70),
      );
    } catch (e) {
      return const Icon(Icons.broken_image, color: Colors.grey);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAF7),
      appBar: AppBar(
        title: const Text("My Cart"),
        backgroundColor: const Color(0xFF4A6D41),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('cart')
            .where('buyerEmail', isEqualTo: user?.email)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return _buildEmptyCart();
          }

          // 📍 Logic to check if all items are from the same store
          List<QueryDocumentSnapshot> docs = snapshot.data!.docs;
          String? firstStore =
              (docs.first.data() as Map<String, dynamic>)['storeEmail'];
          bool hasMissingStore = firstStore == null || firstStore.isEmpty;
          bool multipleStores =
              hasMissingStore ||
              docs.any(
                (doc) =>
                    (doc.data() as Map<String, dynamic>)['storeEmail'] !=
                    firstStore,
              );

          double subtotal = 0;
          for (var doc in docs) {
            var data = doc.data() as Map<String, dynamic>;
            subtotal += (data['price'] ?? 0) * (data['quantity'] ?? 1);
          }

          return Column(
            children: [
              if (multipleStores)
                Container(
                  color: Colors.orange.shade100,
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  child: Text(
                    hasMissingStore
                        ? "Some cart items are missing store details. Please remove and add them again."
                        : "⚠️ Please order from one store at a time. Remove items from other stores to proceed.",
                    style: TextStyle(
                      color: Colors.orange,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.all(15),
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    var cartItem = docs[index].data() as Map<String, dynamic>;
                    String docId = docs[index].id;
                    return _buildCartItem(context, cartItem, docId);
                  },
                ),
              ),
              _buildCheckoutSection(context, subtotal, docs, multipleStores),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCartItem(
    BuildContext context,
    Map<String, dynamic> item,
    String id,
  ) {
    return Card(
      margin: const EdgeInsets.only(bottom: 15),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              height: 70,
              width: 70,
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: _displayCartImage(item['storeImage']),
            ),
            const SizedBox(width: 15),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item['name'] ?? "Product",
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  Text(
                    "₹${item['price']} / ${item['unit']}",
                    style: const TextStyle(color: Colors.grey, fontSize: 13),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _quantityBtn(
                        Icons.remove,
                        () => _updateQty(id, item['quantity'] - 1),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          "${item['quantity']}",
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      _quantityBtn(
                        Icons.add,
                        () => _updateQty(id, item['quantity'] + 1),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              onPressed: () => FirebaseFirestore.instance
                  .collection('cart')
                  .doc(id)
                  .delete(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCheckoutSection(
    BuildContext context,
    double subtotal,
    List<QueryDocumentSnapshot> cartDocs,
    bool disabled,
  ) {
    double deliveryCharge = subtotal > 500 ? 0 : 40; // Free delivery over ₹500
    double grandTotal = subtotal + deliveryCharge;

    return Container(
      padding: const EdgeInsets.all(25),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10)],
      ),
      child: Column(
        children: [
          _priceRow("Subtotal", "₹${subtotal.toStringAsFixed(2)}"),
          _priceRow(
            "Delivery Charges",
            deliveryCharge == 0
                ? "FREE"
                : "₹${deliveryCharge.toStringAsFixed(2)}",
          ),
          const Divider(),
          _priceRow(
            "Grand Total",
            "₹${grandTotal.toStringAsFixed(2)}",
            isBold: true,
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 55,
            child: ElevatedButton(
              onPressed: disabled
                  ? null
                  : () => _showConfirmation(
                      context,
                      cartDocs,
                      subtotal,
                      deliveryCharge,
                      grandTotal,
                    ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4A6D41),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
              child: const Text(
                "Place Order",
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showConfirmation(
    BuildContext context,
    List<QueryDocumentSnapshot> items,
    double sub,
    double delivery,
    double total,
  ) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Confirm Order"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text("Are you sure you want to place this order?"),
            const SizedBox(height: 15),
            _priceRow("Total Payble:", "₹$total", isBold: true),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _handleCheckout(context, items, sub, delivery, total);
            },
            child: const Text("Confirm"),
          ),
        ],
      ),
    );
  }

  void _handleCheckout(
    BuildContext context,
    List<QueryDocumentSnapshot> items,
    double sub,
    double delivery,
    double total,
  ) async {
    final user = FirebaseAuth.instance.currentUser;
    WriteBatch batch = FirebaseFirestore.instance.batch();

    final String orderGroupId = FirebaseFirestore.instance
        .collection('orders')
        .doc()
        .id;

    for (int index = 0; index < items.length; index++) {
      final doc = items[index];
      var data = doc.data() as Map<String, dynamic>;
      DocumentReference orderRef = FirebaseFirestore.instance
          .collection('orders')
          .doc();
      final price = (data['price'] is num)
          ? data['price'] as num
          : num.tryParse('${data['price']}') ?? 0;
      final quantity = (data['quantity'] is num)
          ? data['quantity'] as num
          : num.tryParse('${data['quantity']}') ?? 1;
      final itemSubtotal = price * quantity;
      final itemDeliveryCharge = index == 0 ? delivery : 0.0;
      final itemTotal = itemSubtotal + itemDeliveryCharge;

      batch.set(orderRef, {
        'orderGroupId': orderGroupId,
        'productId': data['productId'],
        'productName': data['name'],
        'productImage': data['storeImage'],
        'price': price,
        'quantity': quantity.toInt(),
        'unit': data['unit'],
        'subtotal': itemSubtotal,
        'cartSubtotal': sub,
        'deliveryCharge': itemDeliveryCharge,
        'totalPrice': itemTotal,
        'orderTotal': total,
        'buyerEmail': user?.email,
        'buyerName':
            data['buyerName'] ?? user?.displayName ?? user?.email ?? "Farmer",
        'storeEmail': data['storeEmail'],
        'storeName': data['storeName'] ?? "AgriMarket Store",
        'productCategory': data['productCategory'],
        'productType': data['productType'],
        'fulfillmentType': data['fulfillmentType'] ?? "Self-Pickup",
        'status': 'Pending',
        'orderDate': FieldValue.serverTimestamp(),
        'timestamp': FieldValue.serverTimestamp(),
      });

      batch.delete(doc.reference);
    }

    await batch.commit();

    for (var doc in items) {
      final data = doc.data() as Map<String, dynamic>;
      await NotificationRequestService.notifyStoreNewFarmerOrder(
        storeEmail: data['storeEmail']?.toString(),
        orderId: orderGroupId,
        productName: data['name']?.toString() ?? 'a store product',
        farmerName:
            data['buyerName']?.toString() ?? user?.displayName ?? 'Farmer',
      );
    }

    // 📍 Success Message
    if (!context.mounted) return;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.check_circle, color: Colors.green, size: 60),
        title: const Text("Order Placed!"),
        content: const Text(
          "Your order has been sent to the store. You can track it in the 'My Orders' section.",
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("OK"),
          ),
        ],
      ),
    );
  }

  Widget _priceRow(String label, String value, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: isBold ? 16 : 14,
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: isBold ? 18 : 14,
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
              color: isBold ? const Color(0xFF4A6D41) : Colors.black,
            ),
          ),
        ],
      ),
    );
  }

  Widget _quantityBtn(IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade300),
          borderRadius: BorderRadius.circular(5),
        ),
        child: Icon(icon, size: 16, color: Colors.black87),
      ),
    );
  }

  void _updateQty(String id, int newQty) {
    if (newQty < 1) return;
    FirebaseFirestore.instance.collection('cart').doc(id).update({
      'quantity': newQty,
    });
  }

  Widget _buildEmptyCart() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.shopping_cart_outlined,
            size: 100,
            color: Colors.grey.withValues(alpha: 0.3),
          ),
          const SizedBox(height: 15),
          const Text(
            "Your cart is empty",
            style: TextStyle(color: Colors.grey, fontSize: 18),
          ),
        ],
      ),
    );
  }
}
