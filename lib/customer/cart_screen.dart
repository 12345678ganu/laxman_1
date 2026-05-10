import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../notification_request_service.dart';

// Global cart list
List<Map<String, dynamic>> globalCart = [];

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  bool _isProcessing = false;

  double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '0') ?? 0.0;
  }

  int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '0') ?? 0;
  }

  String _toText(dynamic value, {String fallback = ''}) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? fallback : text;
  }

  String _sellerNameFrom(Map<String, dynamic> item) {
    return _toText(
      item['farmerName'] ?? item['sellerName'],
      fallback: _toText(
        item['farmerEmail'],
        fallback: 'Farmer',
      ).split('@').first,
    );
  }

  List<Map<String, dynamic>> _groupItems(List<Map<String, dynamic>> items) {
    final grouped = <String, Map<String, dynamic>>{};

    for (final item in items) {
      final farmerEmail = _toText(
        item['farmerEmail'],
        fallback: 'unknown-farmer',
      );
      final group = grouped.putIfAbsent(farmerEmail, () {
        return {
          'farmerEmail': farmerEmail,
          'farmerName': _sellerNameFrom(item),
          'farmerPhone': _toText(item['farmerPhone'] ?? item['phone']),
          'farmerAddress': _toText(item['farmerAddress'] ?? item['address']),
          'deliveryCharge': _toDouble(item['deliveryCharge']),
          'isDeliveryAvailable': item['isDeliveryAvailable'] ?? false,
          'items': <Map<String, dynamic>>[],
        };
      });

      (group['items'] as List<Map<String, dynamic>>).add(item);

      if (_toText(group['farmerPhone']).isEmpty) {
        group['farmerPhone'] = _toText(item['farmerPhone'] ?? item['phone']);
      }
      if (_toText(group['farmerAddress']).isEmpty) {
        group['farmerAddress'] = _toText(
          item['farmerAddress'] ?? item['address'],
        );
      }
      if (_toText(group['farmerName']).isEmpty ||
          group['farmerName'] == 'Farmer') {
        group['farmerName'] = _sellerNameFrom(item);
      }
    }

    return grouped.values.toList();
  }

  double get subtotal {
    return globalCart.fold<double>(
      0,
      (total, item) =>
          total + (_toDouble(item['price']) * _toInt(item['cartQty'])),
    );
  }

  double get totalDeliveryCharge {
    double totalCharge = 0;
    final processedFarmers = <String>{};

    for (final item in globalCart) {
      final farmerEmail = _toText(item['farmerEmail']);
      final isDelivery = item['isDeliveryAvailable'] ?? false;
      final charge = _toDouble(item['deliveryCharge']);

      if (isDelivery && !processedFarmers.contains(farmerEmail)) {
        totalCharge += charge;
        processedFarmers.add(farmerEmail);
      }
    }
    return totalCharge;
  }

  double get grandTotal => subtotal + totalDeliveryCharge;

  List<Map<String, dynamic>> get sellerGroups => _groupItems(globalCart);

  void _updateQuantity(int index, bool isIncrement) {
    if (index < 0 || index >= globalCart.length) return;

    setState(() {
      if (isIncrement) {
        globalCart[index]['cartQty'] = _toInt(globalCart[index]['cartQty']) + 1;
      } else if (_toInt(globalCart[index]['cartQty']) > 1) {
        globalCart[index]['cartQty'] = _toInt(globalCart[index]['cartQty']) - 1;
      }
    });
  }

  void _removeItem(int index) {
    if (index < 0 || index >= globalCart.length) return;
    setState(() => globalCart.removeAt(index));
  }

  Future<void> _processRequestToSell() async {
    if (globalCart.isEmpty) return;

    setState(() => _isProcessing = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw Exception("Please login to place a request");

      final userEmail = user.email;
      final customerSnap = userEmail == null
          ? null
          : await FirebaseFirestore.instance
                .collection('users')
                .doc(userEmail)
                .get();
      final customerData = customerSnap?.data() ?? <String, dynamic>{};

      final customerName = _toText(
        customerData['name'] ?? user.displayName,
        fallback: 'Customer',
      );
      final customerPhone = _toText(customerData['phone'], fallback: 'N/A');
      final customerAddress = _toText(customerData['address'], fallback: 'N/A');

      final farmerEmails = globalCart
          .map((item) => _toText(item['farmerEmail']))
          .where((email) => email.isNotEmpty)
          .toSet()
          .toList();

      final farmerDocs = await Future.wait(
        farmerEmails.map(
          (email) =>
              FirebaseFirestore.instance.collection('users').doc(email).get(),
        ),
      );

      final farmerProfiles = <String, Map<String, dynamic>>{
        for (final doc in farmerDocs) doc.id: doc.data() ?? <String, dynamic>{},
      };

      final appliedDeliveryFarmers = <String>{};
      final enrichedItems = <Map<String, dynamic>>[];

      for (final rawItem in globalCart) {
        final item = Map<String, dynamic>.from(rawItem);
        final farmerEmail = _toText(item['farmerEmail']);
        final farmerProfile =
            farmerProfiles[farmerEmail] ?? <String, dynamic>{};
        final isDeliveryAvailable = item['isDeliveryAvailable'] ?? false;
        final deliveryCharge = _toDouble(item['deliveryCharge']);
        final chargeApplied =
            isDeliveryAvailable &&
            !appliedDeliveryFarmers.contains(farmerEmail);

        if (chargeApplied) {
          appliedDeliveryFarmers.add(farmerEmail);
        }

        enrichedItems.add({
          ...item,
          'price': _toDouble(item['price']),
          'cartQty': _toInt(item['cartQty']),
          'farmerEmail': farmerEmail,
          'farmerName': _toText(
            farmerProfile['name'] ?? item['farmerName'],
            fallback: _sellerNameFrom(item),
          ),
          'farmerPhone': _toText(
            farmerProfile['phone'] ?? item['farmerPhone'] ?? item['phone'],
            fallback: 'N/A',
          ),
          'farmerAddress': _toText(
            farmerProfile['address'] ??
                item['farmerAddress'] ??
                item['address'],
            fallback: 'N/A',
          ),
          'deliveryCharge': deliveryCharge,
          'deliveryChargeApplied': chargeApplied ? deliveryCharge : 0.0,
          'isDeliveryAvailable': isDeliveryAvailable,
        });
      }

      final sellers = _groupItems(enrichedItems).map((group) {
        final groupItems = group['items'] as List<Map<String, dynamic>>;
        final itemCount = groupItems.fold<int>(
          0,
          (total, item) => total + _toInt(item['cartQty']),
        );

        return {
          'farmerEmail': group['farmerEmail'],
          'farmerName': _toText(group['farmerName'], fallback: 'Farmer'),
          'farmerPhone': _toText(group['farmerPhone'], fallback: 'N/A'),
          'farmerAddress': _toText(group['farmerAddress'], fallback: 'N/A'),
          'deliveryCharge': _toDouble(group['deliveryCharge']),
          'isDeliveryAvailable': group['isDeliveryAvailable'] ?? false,
          'itemCount': itemCount,
          'items': groupItems
              .map((item) => _toText(item['name'], fallback: 'Item'))
              .toList(),
        };
      }).toList();

      final batch = FirebaseFirestore.instance.batch();
      final orderId = FirebaseFirestore.instance.collection('orders').doc().id;

      final orderData = {
        'orderId': orderId,
        'customerId': user.uid,
        'customerEmail': userEmail,
        'customerName': customerName,
        'customerPhone': customerPhone,
        'customerAddress': customerAddress,
        'deliveryAddress': customerAddress,
        'items': enrichedItems,
        'sellers': sellers,
        'sellerCount': sellers.length,
        'subtotal': subtotal,
        'deliveryCharges': totalDeliveryCharge,
        'totalAmount': grandTotal,
        'status': 'Requested',
        'timestamp': FieldValue.serverTimestamp(),
      };

      final orderRef = FirebaseFirestore.instance
          .collection('orders')
          .doc(orderId);
      batch.set(orderRef, orderData);

      for (final item in enrichedItems) {
        final farmerOrderRef = FirebaseFirestore.instance
            .collection('farmer_orders')
            .doc();
        batch.set(farmerOrderRef, {
          'mainOrderId': orderId,
          'farmerEmail': item['farmerEmail'],
          'farmerName': item['farmerName'],
          'farmerPhone': item['farmerPhone'],
          'productName': item['name'],
          'qty': item['cartQty'],
          'unit': item['unit'],
          'price': item['price'],
          'deliveryCharge': item['deliveryChargeApplied'],
          'customerEmail': userEmail,
          'customerName': customerName,
          'customerPhone': customerPhone,
          'customerAddress': customerAddress,
          'status': 'New Order',
          'timestamp': FieldValue.serverTimestamp(),
        });

        final productRef = FirebaseFirestore.instance
            .collection('products')
            .doc(item['id']);
        batch.update(productRef, {
          'quantity': FieldValue.increment(-_toInt(item['cartQty'])),
        });
      }

      await batch.commit();

      for (final item in enrichedItems) {
        await NotificationRequestService.notifyFarmerNewCustomerOrder(
          farmerEmail: item['farmerEmail']?.toString(),
          orderId: orderId,
          productName: _toText(item['name'], fallback: 'your crop'),
          customerName: customerName,
        );
      }

      if (!mounted) return;

      setState(() {
        globalCart.clear();
        _isProcessing = false;
      });

      _showSuccessDialog();
    } catch (e) {
      setState(() => _isProcessing = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Request Error: $e"),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Icon(
          Icons.task_alt_rounded,
          color: Color(0xFF4A6D41),
          size: 60,
        ),
        content: const Text(
          "Request Sent!\n\nSeller and customer details were saved with your order. You can track everything from My Orders.",
          textAlign: TextAlign.center,
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
            child: const Text(
              "OK",
              style: TextStyle(
                color: Color(0xFF4A6D41),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _softTag(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFFF4F7F3),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: Color(0xFF526057),
        ),
      ),
    );
  }

  Widget _qtyButton({
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: color, size: 18),
      ),
    );
  }

  Widget _buildCartItemCard(Map<String, dynamic> item, int index) {
    final images = (item['images'] as List?) ?? [];
    final base64Image = images.isNotEmpty ? images.first.toString() : '';
    final price = _toDouble(item['price']);
    final qty = _toInt(item['cartQty']);
    final lineTotal = price * qty;

    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE7ECE8)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: base64Image.isNotEmpty
                ? Image.memory(
                    base64Decode(base64Image),
                    width: 82,
                    height: 82,
                    fit: BoxFit.cover,
                  )
                : Container(
                    width: 82,
                    height: 82,
                    color: const Color(0xFFF1F4EF),
                    child: const Icon(
                      Icons.eco_outlined,
                      color: Color(0xFF4A6D41),
                      size: 34,
                    ),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        _toText(item['name'], fallback: 'Product'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: Color(0xFF1E2A22),
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      icon: const Icon(
                        Icons.delete_outline,
                        color: Colors.redAccent,
                      ),
                      onPressed: () => _removeItem(index),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _softTag(
                      "₹${price.toStringAsFixed(0)} / ${_toText(item['unit'], fallback: 'unit')}",
                    ),
                    _softTag("Line total ₹${lineTotal.toStringAsFixed(0)}"),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _qtyButton(
                      icon: Icons.remove,
                      color: Colors.redAccent,
                      onTap: () => _updateQuantity(index, false),
                    ),
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF7F9F6),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        qty.toString(),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    _qtyButton(
                      icon: Icons.add,
                      color: const Color(0xFF2E7D32),
                      onTap: () => _updateQuantity(index, true),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSellerSection(Map<String, dynamic> group) {
    final items = group['items'] as List<Map<String, dynamic>>;
    final isDelivery = group['isDeliveryAvailable'] ?? false;
    final deliveryCharge = _toDouble(group['deliveryCharge']);

    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFFEDF5EE),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.storefront_outlined,
                  color: Color(0xFF4A6D41),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _toText(group['farmerName'], fallback: 'Farmer'),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                        color: Color(0xFF1E2A22),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _toText(
                        group['farmerAddress'],
                        fallback: _toText(
                          group['farmerEmail'],
                          fallback: 'Seller details available after checkout',
                        ),
                      ),
                      style: const TextStyle(
                        color: Color(0xFF6A746D),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              _softTag("${items.length} item${items.length > 1 ? 's' : ''}"),
            ],
          ),
          for (final item in items)
            _buildCartItemCard(
              item,
              globalCart.indexWhere((cartItem) => cartItem['id'] == item['id']),
            ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDelivery
                  ? const Color(0xFFF1F8F1)
                  : const Color(0xFFFFF7E8),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  isDelivery
                      ? Icons.local_shipping_outlined
                      : Icons.store_mall_directory_outlined,
                  color: isDelivery
                      ? const Color(0xFF2E7D32)
                      : const Color(0xFFE69500),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isDelivery
                        ? "Delivery charge ₹${deliveryCharge.toStringAsFixed(2)} will be added once for this seller."
                        : "Pickup order for this seller. No extra delivery charge will be added.",
                    style: TextStyle(
                      color: isDelivery
                          ? const Color(0xFF2E7D32)
                          : const Color(0xFF9A6B00),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderStrip() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF264D32), Color(0xFF4A6D41)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Ready to place your order",
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            "${globalCart.length} products from ${sellerGroups.length} seller${sellerGroups.length > 1 ? 's' : ''}",
            style: const TextStyle(color: Colors.white70),
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(
    String label,
    double amount, {
    bool isBold = false,
    Color? valueColor,
  }) {
    final style = TextStyle(
      fontSize: isBold ? 18 : 15,
      fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
      color: isBold ? const Color(0xFF1E2A22) : const Color(0xFF617065),
    );

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: style),
        Text(
          "₹${amount.toStringAsFixed(2)}",
          style: style.copyWith(color: valueColor ?? const Color(0xFF1E2A22)),
        ),
      ],
    );
  }

  Widget _buildBottomSummary() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            _summaryRow("Subtotal", subtotal),
            const SizedBox(height: 8),
            _summaryRow(
              "Delivery Charges",
              totalDeliveryCharge,
              valueColor: const Color(0xFF2E7D32),
            ),
            const Divider(height: 24),
            _summaryRow("Total Amount", grandTotal, isBold: true),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _processRequestToSell,
                icon: const Icon(
                  Icons.shopping_bag_outlined,
                  color: Colors.white,
                ),
                label: const Text(
                  "Place Order Request",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF4A6D41),
                  minimumSize: const Size(double.infinity, 56),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F2),
      appBar: AppBar(
        title: const Text("My Cart"),
        backgroundColor: const Color(0xFF4A6D41),
        foregroundColor: Colors.white,
      ),
      body: _isProcessing
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF4A6D41)),
            )
          : globalCart.isEmpty
          ? const Center(child: Text("Your cart is empty"))
          : Column(
              children: [
                _buildHeaderStrip(),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    physics: const BouncingScrollPhysics(),
                    children: sellerGroups
                        .map((group) => _buildSellerSection(group))
                        .toList(),
                  ),
                ),
                _buildBottomSummary(),
              ],
            ),
    );
  }
}
