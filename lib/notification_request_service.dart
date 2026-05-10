import 'package:cloud_firestore/cloud_firestore.dart';

class NotificationRequestService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static Future<void> send({
    required String? recipientEmail,
    required String title,
    required String body,
    required String type,
    String? recipientRole,
    String? orderId,
    Map<String, dynamic> data = const {},
  }) async {
    final email = recipientEmail?.trim();
    if (email == null || email.isEmpty) return;

    await _firestore.collection('notification_requests').add({
      'recipientEmail': email,
      if (recipientRole != null && recipientRole.trim().isNotEmpty)
        'recipientRole': recipientRole,
      'title': title,
      'body': body,
      'type': type,
      if (orderId != null && orderId.trim().isNotEmpty) 'orderId': orderId,
      'data': {
        ...data,
        if (orderId != null && orderId.trim().isNotEmpty) 'orderId': orderId,
        'type': type,
      },
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  static Future<void> notifyFarmerNewCustomerOrder({
    required String? farmerEmail,
    required String orderId,
    required String productName,
    required String customerName,
  }) {
    return send(
      recipientEmail: farmerEmail,
      recipientRole: 'farmer',
      title: 'You have a new order',
      body:
          '$customerName ordered $productName. Please proceed with the order.',
      type: 'customer_order_new',
      orderId: orderId,
    );
  }

  static Future<void> notifyCustomerOrderStatus({
    required String? customerEmail,
    required String orderId,
    required String status,
    String? productName,
    String? reason,
  }) {
    final isRejected = status.toLowerCase() == 'rejected';
    final item = productName == null || productName.trim().isEmpty
        ? 'your order'
        : productName;

    return send(
      recipientEmail: customerEmail,
      recipientRole: 'customer',
      title: isRejected ? 'Order rejected' : 'Order updated',
      body: isRejected
          ? '$item was rejected.${reason == null || reason.trim().isEmpty ? '' : ' Reason: $reason'}'
          : '$item is now $status.',
      type: isRejected ? 'customer_order_rejected' : 'customer_order_status',
      orderId: orderId,
      data: {'status': status},
    );
  }

  static Future<void> notifyStoreNewFarmerOrder({
    required String? storeEmail,
    required String orderId,
    required String productName,
    required String farmerName,
  }) {
    return send(
      recipientEmail: storeEmail,
      recipientRole: 'store',
      title: 'New farmer order',
      body: '$farmerName ordered $productName. Please accept or reject it.',
      type: 'store_order_new',
      orderId: orderId,
    );
  }

  static Future<void> notifyFarmerStoreOrderStatus({
    required String? farmerEmail,
    required String orderId,
    required String status,
    String? productName,
    String? reason,
  }) {
    final isRejected = status.toLowerCase() == 'rejected';
    final item = productName == null || productName.trim().isEmpty
        ? 'your store order'
        : productName;

    return send(
      recipientEmail: farmerEmail,
      recipientRole: 'farmer',
      title: isRejected ? 'Store order rejected' : 'Store order updated',
      body: isRejected
          ? '$item was rejected.${reason == null || reason.trim().isEmpty ? '' : ' Reason: $reason'}'
          : '$item is now $status.',
      type: isRejected ? 'store_order_rejected' : 'store_order_status',
      orderId: orderId,
      data: {'status': status},
    );
  }
}
