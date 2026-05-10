import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

class TransactionSyncService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static Future<void> recordCropSaleIncome({
    required String farmerEmail,
    required String orderId,
    required Map<String, dynamic> order,
  }) async {
    if (farmerEmail.trim().isEmpty || orderId.trim().isEmpty) return;

    final productName = _toText(order['productName'], fallback: 'Crop');
    final qty = _toInt(order['qty'] ?? order['quantity'], fallback: 1);
    final unit = _toText(order['unit'], fallback: 'unit');
    final price = _toDouble(order['price']);
    final deliveryCharge = _toDouble(order['deliveryCharge']);
    final totalAmount = (price * qty) + deliveryCharge;
    if (totalAmount <= 0) return;

    final customer = _toText(
      order['customerName'] ?? order['customerEmail'],
      fallback: 'Customer',
    );
    final transactionId = 'crop_sale_$orderId';

    await _firestore
        .collection('users')
        .doc(farmerEmail)
        .collection('transactions')
        .doc(transactionId)
        .set({
          'title':
              'Sold $productName to $customer - Qty: $qty $unit, Total: Rs ${totalAmount.toStringAsFixed(2)}',
          'amount': totalAmount,
          'category': 'crop_sale',
          'isIncome': true,
          'isDeleted': false,
          'timestamp': Timestamp.now(),
          'source': 'crop_order',
          'sourceOrderId': orderId,
          'productName': productName,
          'quantity': qty,
          'unit': unit,
          'customerEmail': order['customerEmail'],
          'autoCreated': true,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
  }

  static Future<void> recordStorePurchaseExpense({
    required String orderId,
    required Map<String, dynamic> order,
  }) async {
    final farmerEmail = _toText(order['buyerEmail']);
    if (farmerEmail.isEmpty || orderId.trim().isEmpty) return;

    final productName = _toText(order['productName'], fallback: 'Store item');
    final qty = _toInt(order['quantity'], fallback: 1);
    final unit = _toText(order['unit'], fallback: 'unit');
    final totalAmount = _toDouble(order['totalPrice']);
    if (totalAmount <= 0) return;

    final storeName = _toText(
      order['storeName'] ?? order['storeEmail'],
      fallback: 'Fertilizer Store',
    );
    final category = _expenseCategoryFor(order);
    final transactionId = 'store_purchase_$orderId';

    await _firestore
        .collection('users')
        .doc(farmerEmail)
        .collection('transactions')
        .doc(transactionId)
        .set({
          'title':
              'Bought $productName from $storeName - Qty: $qty $unit, Total: Rs ${totalAmount.toStringAsFixed(2)}',
          'amount': totalAmount,
          'category': category,
          'isIncome': false,
          'isDeleted': false,
          'timestamp': Timestamp.now(),
          'source': 'store_purchase',
          'sourceOrderId': orderId,
          'productName': productName,
          'quantity': qty,
          'unit': unit,
          'storeEmail': order['storeEmail'],
          'autoCreated': true,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
  }

  static Future<void> safelyRecordCropSaleIncome({
    required String farmerEmail,
    required String orderId,
    required Map<String, dynamic> order,
  }) async {
    try {
      await recordCropSaleIncome(
        farmerEmail: farmerEmail,
        orderId: orderId,
        order: order,
      );
    } catch (e) {
      debugPrint('Crop sale transaction sync failed: $e');
    }
  }

  static Future<void> safelyRecordStorePurchaseExpense({
    required String orderId,
    required Map<String, dynamic> order,
  }) async {
    try {
      await recordStorePurchaseExpense(orderId: orderId, order: order);
    } catch (e) {
      debugPrint('Store purchase transaction sync failed: $e');
    }
  }

  static String _expenseCategoryFor(Map<String, dynamic> order) {
    final raw =
        [
              order['productCategory'],
              order['category'],
              order['productType'],
              order['type'],
              order['productName'],
            ]
            .whereType<Object>()
            .map((value) => value.toString().toLowerCase())
            .join(' ');

    if (raw.contains('seed')) return 'seeds';
    if (raw.contains('pesticide')) return 'pesticides';
    if (raw.contains('tool') ||
        raw.contains('machinery') ||
        raw.contains('machine')) {
      return 'machinery';
    }
    if (raw.contains('fertilizer') ||
        raw.contains('fertiliser') ||
        raw.contains('organic') ||
        raw.contains('chemical') ||
        raw.contains('liquid') ||
        raw.contains('liquide')) {
      return 'fertilizer';
    }
    return 'other';
  }

  static double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0.0;
  }

  static int _toInt(dynamic value, {int fallback = 0}) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  static String _toText(dynamic value, {String fallback = ''}) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? fallback : text;
  }
}
