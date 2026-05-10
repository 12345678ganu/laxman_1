import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../notification_request_service.dart';
import '../translations.dart';

class MyOrdersScreen extends StatelessWidget {
  const MyOrdersScreen({super.key});

  // 📍 1. Fixed Call Logic (Using toString() to prevent type errors)
  void _makeCall(String? phoneNumber, BuildContext context) async {
    if (phoneNumber == null || phoneNumber.toString().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppTranslations.translate(context, 'phone_number_not_available'),
          ),
        ),
      );
      return;
    }
    final Uri launchUri = Uri(scheme: 'tel', path: phoneNumber.toString());
    try {
      if (await canLaunchUrl(launchUri)) {
        await launchUrl(launchUri, mode: LaunchMode.externalApplication);
      } else {
        throw 'Could not launch';
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppTranslations.translate(context, 'could_not_open_dialer'),
          ),
        ),
      );
    }
  }

  // 📍 2. Logout Confirmation Dialog
  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: Text(AppTranslations.translate(context, 'logout_confirmation')),
        content: Text(
          AppTranslations.translate(context, 'logout_account_confirm'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              AppTranslations.translate(context, 'cancel'),
              style: const TextStyle(color: Colors.grey),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
              if (context.mounted) {
                Navigator.of(context).popUntil((route) => route.isFirst);
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: Text(
              AppTranslations.translate(context, 'logout'),
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '0') ?? 0.0;
  }

  int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '0') ?? 0;
  }

  String _toText(dynamic value, {String fallback = 'N/A'}) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? fallback : text;
  }

  List<Map<String, dynamic>> _orderItems(Map<String, dynamic> order) {
    final rawItems = order['items'] as List? ?? [];
    return rawItems
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  List<Map<String, dynamic>> _sellerProfiles(Map<String, dynamic> order) {
    final rawSellers = order['sellers'] as List? ?? [];
    if (rawSellers.isNotEmpty) {
      return rawSellers
          .map((seller) => Map<String, dynamic>.from(seller as Map))
          .toList();
    }

    final sellers = <String, Map<String, dynamic>>{};
    for (final item in _orderItems(order)) {
      final sellerEmail = _toText(item['farmerEmail'], fallback: '');
      final sellerKey = sellerEmail.isEmpty
          ? _toText(item['farmerName'])
          : sellerEmail;
      sellers.putIfAbsent(sellerKey, () {
        return {
          'farmerEmail': sellerEmail,
          'farmerName': _toText(
            item['farmerName'],
            fallback: AppTranslations.translateForLocale('en', 'farmer_badge'),
          ),
          'farmerPhone': _toText(item['farmerPhone'], fallback: 'N/A'),
          'farmerAddress': _toText(item['farmerAddress'], fallback: 'N/A'),
          'deliveryCharge': _toDouble(item['deliveryCharge']),
          'isDeliveryAvailable': item['isDeliveryAvailable'] ?? false,
        };
      });
    }

    return sellers.values.toList();
  }

  Map<String, dynamic> _customerProfile(Map<String, dynamic> order) {
    return {
      'customerName': _toText(
        order['customerName'],
        fallback: AppTranslations.translateForLocale('en', 'customer'),
      ),
      'customerPhone': _toText(order['customerPhone'], fallback: 'N/A'),
      'customerAddress': _toText(
        order['deliveryAddress'] ?? order['customerAddress'],
        fallback: 'N/A',
      ),
    };
  }

  bool _isDeliveredStatus(String status) {
    final normalized = status.toLowerCase();
    return normalized == 'delivered' ||
        normalized == 'received' ||
        normalized == 'completed';
  }

  String _invoiceDeliveryText(
    Map<String, dynamic> order,
    Map<String, dynamic> item,
    Set<String> processedSellers,
  ) {
    final sellerKey = _toText(
      item['farmerEmail'],
      fallback: _toText(item['farmerName'], fallback: 'seller'),
    );
    final rawCharge = _toDouble(item['deliveryCharge']);
    final appliedCharge = item.containsKey('deliveryChargeApplied')
        ? _toDouble(item['deliveryChargeApplied'])
        : (!processedSellers.contains(sellerKey) ? rawCharge : 0.0);

    processedSellers.add(sellerKey);

    if (appliedCharge > 0) {
      return "Rs ${appliedCharge.toStringAsFixed(2)}";
    }
    if (rawCharge > 0) {
      return "Included";
    }
    if (_isDeliveredStatus(_toText(order['status'], fallback: ''))) {
      return "Delivered";
    }
    return "Pickup";
  }

  void _callSellerAction(BuildContext context, Map<String, dynamic> order) {
    final sellers = _sellerProfiles(order);
    if (sellers.length == 1) {
      _makeCall(sellers.first['farmerPhone']?.toString(), context);
      return;
    }
    _viewSellerProfile(context, order);
  }

  Future<void> _generateInvoice(
    BuildContext context,
    Map<String, dynamic> order,
    String docId,
  ) async {
    final pdf = pw.Document();
    final lang = Localizations.localeOf(context).languageCode;
    final date = order['timestamp'] != null
        ? (order['timestamp'] as Timestamp).toDate()
        : DateTime.now();
    final sellers = _sellerProfiles(order);
    final customer = _customerProfile(order);
    final items = _orderItems(order);
    final processedSellers = <String>{};

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (pw.Context context) => [
          pw.Center(
            child: pw.Text(
              AppTranslations.translateForLocale(lang, 'tax_invoice'),
              style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.SizedBox(height: 20),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      AppTranslations.translateForLocale(
                        lang,
                        'sold_by_seller',
                      ),
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                    ),
                    pw.SizedBox(height: 6),
                    ...sellers.map(
                      (seller) => pw.Padding(
                        padding: const pw.EdgeInsets.only(bottom: 10),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              _toText(
                                seller['farmerName'],
                                fallback: AppTranslations.translateForLocale(
                                  lang,
                                  'farmer_badge',
                                ),
                              ),
                              style: pw.TextStyle(
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                            pw.Text(
                              '${AppTranslations.translateForLocale(lang, 'phone')}: ${_toText(seller['farmerPhone'])}',
                            ),
                            pw.Text(
                              'Email: ${_toText(seller['farmerEmail'])}',
                              style: const pw.TextStyle(fontSize: 9),
                            ),
                            pw.Text(
                              '${AppTranslations.translateForLocale(lang, 'address_short')}: ${_toText(seller['farmerAddress'])}',
                              style: const pw.TextStyle(fontSize: 9),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(width: 24),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      AppTranslations.translateForLocale(
                        lang,
                        'bill_to_customer',
                      ),
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                    ),
                    pw.SizedBox(height: 6),
                    pw.Text(
                      _toText(
                        customer['customerName'],
                        fallback: AppTranslations.translateForLocale(
                          lang,
                          'customer',
                        ),
                      ),
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                    ),
                    pw.Text(
                      '${AppTranslations.translateForLocale(lang, 'phone')}: ${_toText(customer['customerPhone'])}',
                    ),
                    pw.Text(
                      'Email: ${_toText(order['customerEmail'])}',
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                    pw.Text(
                      '${AppTranslations.translateForLocale(lang, 'address_short')}: ${_toText(customer['customerAddress'])}',
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 12),
          pw.Divider(),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                '${AppTranslations.translateForLocale(lang, 'order_id')}: #$docId',
              ),
              pw.Text(
                '${AppTranslations.translateForLocale(lang, 'date_label')}: ${DateFormat('dd-MM-yyyy').format(date)}',
              ),
            ],
          ),
          pw.SizedBox(height: 15),
          pw.TableHelper.fromTextArray(
            headers: [
              AppTranslations.translateForLocale(lang, 'sr_no'),
              AppTranslations.translateForLocale(lang, 'product'),
              AppTranslations.translateForLocale(lang, 'farmer_label'),
              AppTranslations.translateForLocale(lang, 'price'),
              AppTranslations.translateForLocale(lang, 'delivery_label'),
              AppTranslations.translateForLocale(lang, 'qty'),
              AppTranslations.translateForLocale(lang, 'total_amount'),
            ],
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 10,
            ),
            cellStyle: const pw.TextStyle(fontSize: 9),
            data: List.generate(items.length, (index) {
              final item = items[index];
              final price = _toDouble(item['price']);
              final qty = _toInt(item['cartQty']);

              return [
                "${index + 1}",
                _toText(item['name']),
                _toText(item['farmerName']),
                "Rs ${price.toStringAsFixed(2)}",
                _invoiceDeliveryText(order, item, processedSellers),
                "$qty",
                "Rs ${(price * qty).toStringAsFixed(2)}",
              ];
            }),
          ),
          pw.SizedBox(height: 20),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text(
                  '${AppTranslations.translateForLocale(lang, 'subtotal_label')}: Rs ${_toDouble(order['subtotal']).toStringAsFixed(2)}',
                ),
                pw.Text(
                  '${AppTranslations.translateForLocale(lang, 'delivery_charges')}: Rs ${_toDouble(order['deliveryCharges']).toStringAsFixed(2)}',
                ),
                pw.Container(width: 100, child: pw.Divider()),
                pw.Text(
                  '${AppTranslations.translateForLocale(lang, 'total_amount')}: Rs ${_toDouble(order['totalAmount']).toStringAsFixed(2)}',
                  style: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
    );
  }

  void _viewSellerProfile(BuildContext context, Map<String, dynamic> order) {
    final sellers = _sellerProfiles(order);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: Text(AppTranslations.translate(context, 'seller_information')),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: sellers.map((seller) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7FAF7),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFDCE7DD)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const CircleAvatar(
                            radius: 24,
                            backgroundColor: Color(0xFF4A6D41),
                            child: Icon(
                              Icons.storefront,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _toText(
                                    seller['farmerName'],
                                    fallback: AppTranslations.translate(
                                      context,
                                      'farmer_name_not_found',
                                    ),
                                  ),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  AppTranslations.translate(
                                    context,
                                    'verified_agriculture_seller',
                                  ),
                                  style: const TextStyle(
                                    color: Colors.grey,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text("Phone: ${_toText(seller['farmerPhone'])}"),
                      Text("Email: ${_toText(seller['farmerEmail'])}"),
                      Text("Address: ${_toText(seller['farmerAddress'])}"),
                      if ((seller['items'] as List?)?.isNotEmpty == true) ...[
                        const SizedBox(height: 6),
                        Text(
                          "Items: ${(seller['items'] as List).join(', ')}",
                          style: const TextStyle(
                            color: Colors.black54,
                            fontSize: 12,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => _makeCall(
                            seller['farmerPhone']?.toString(),
                            context,
                          ),
                          icon: const Icon(
                            Icons.call,
                            color: Color(0xFF4A6D41),
                          ),
                          label: Text(
                            AppTranslations.translate(context, 'tap_to_call'),
                            style: const TextStyle(color: Color(0xFF4A6D41)),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(AppTranslations.translate(context, 'close')),
          ),
        ],
      ),
    );
  }

  // 📍 5. Report Issue Logic
  void _showReportIssueSheet(BuildContext context, String orderId) {
    final TextEditingController reasonController = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
          top: 20,
          left: 20,
          right: 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppTranslations.translate(context, 'report_an_issue'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: reasonController,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: AppTranslations.translate(
                  context,
                  'tell_order_issue',
                ),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () async {
                if (reasonController.text.isEmpty) return;
                await FirebaseFirestore.instance
                    .collection('order_issues')
                    .add({
                      'orderId': orderId,
                      'customerId': FirebaseAuth.instance.currentUser?.uid,
                      'issue': reasonController.text,
                      'timestamp': FieldValue.serverTimestamp(),
                      'status': 'Pending',
                    });
                if (!context.mounted) return;
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      AppTranslations.translate(
                        context,
                        'issue_reported_successfully',
                      ),
                    ),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                minimumSize: const Size(double.infinity, 45),
              ),
              child: Text(
                AppTranslations.translate(context, 'submit_report'),
                style: const TextStyle(color: Colors.white),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: Text(AppTranslations.translate(context, 'my_orders')),
        backgroundColor: const Color(0xFF4A6D41),
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => _showLogoutDialog(context),
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('orders')
            .where('customerId', isEqualTo: user?.uid)
            .orderBy('timestamp', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Color(0xFF4A6D41)),
            );
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(
              child: Text(
                AppTranslations.translate(context, 'no_orders_found'),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            cacheExtent: 1000, // Smooth scrolling optimization
            physics: const BouncingScrollPhysics(),
            itemCount: snapshot.data!.docs.length,
            itemBuilder: (context, index) {
              var orderData =
                  snapshot.data!.docs[index].data() as Map<String, dynamic>;
              String docId = snapshot.data!.docs[index].id;
              return _buildOrderCard(context, orderData, docId);
            },
          );
        },
      ),
    );
  }

  Widget _buildOrderCard(
    BuildContext context,
    Map<String, dynamic> order,
    String docId,
  ) {
    final status =
        order['status']?.toString() ??
        AppTranslations.translate(context, 'requested');
    final items = _orderItems(order);
    final sellers = _sellerProfiles(order);
    final sellerNames = sellers
        .map((seller) => _toText(seller['farmerName'], fallback: 'Seller'))
        .join(", ");
    final productNames = items.map((item) => _toText(item['name'])).join(", ");
    final farmerReason =
        order['rejectionReason']?.toString() ??
        order['rejectReason']?.toString() ??
        AppTranslations.translate(context, 'no_reason_provided');
    final isDelivered = _isDeliveredStatus(status);

    return Card(
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            title: Text(
              productNames,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Color(0xFF4A6D41),
              ),
            ),
            subtitle: Text(
              '${AppTranslations.translate(context, 'order_id')}: #${docId.substring(0, 8)} | ${order['timestamp'] != null ? DateFormat('dd MMM').format((order['timestamp'] as Timestamp).toDate()) : ''}\nSeller: $sellerNames',
            ),
            trailing: _statusChip(status),
          ),

          // 📍 Rejection Reason UI
          if (status == 'Rejected')
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              margin: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '${AppTranslations.translate(context, 'reason_label')}: $farmerReason',
                style: const TextStyle(
                  color: Colors.red,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),

          const Divider(height: 20),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _actionButton(
                  Icons.person_outline,
                  AppTranslations.translate(context, 'seller'),
                  () => _viewSellerProfile(context, order),
                ),
                // 📍 Hide invoice if rejected
                if (status != 'Rejected')
                  _actionButton(
                    Icons.receipt_long_outlined,
                    AppTranslations.translate(context, 'invoice'),
                    () => _generateInvoice(context, order, docId),
                  ),
                if (isDelivered)
                  _actionButton(
                    Icons.report_gmailerrorred_outlined,
                    AppTranslations.translate(context, 'issue'),
                    () => _showReportIssueSheet(context, docId),
                    color: Colors.red,
                  ),
              ],
            ),
          ),

          const SizedBox(height: 10),

          if (isDelivered) _RatingManager(order: order, orderId: docId),

          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                if (!isDelivered && status != 'Rejected')
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _callSellerAction(context, order),
                      icon: const Icon(
                        Icons.call,
                        size: 18,
                        color: Colors.white,
                      ),
                      label: Text(
                        AppTranslations.translate(context, 'call_farmer'),
                        style: const TextStyle(color: Colors.white),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF4A6D41),
                      ),
                    ),
                  ),
                if (status == 'Shipping') ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => _confirmReceived(order, docId),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                      ),
                      child: Text(
                        AppTranslations.translate(context, 'confirm_received'),
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmReceived(
    Map<String, dynamic> order,
    String docId,
  ) async {
    await FirebaseFirestore.instance.collection('orders').doc(docId).update({
      'status': 'Delivered',
    });

    final customerName = _toText(order['customerName'], fallback: 'Customer');
    for (final seller in _sellerProfiles(order)) {
      await NotificationRequestService.send(
        recipientEmail: seller['farmerEmail']?.toString(),
        recipientRole: 'farmer',
        title: 'Order delivered',
        body: '$customerName confirmed receiving the order.',
        type: 'customer_order_delivered',
        orderId: docId,
        data: {'status': 'Delivered'},
      );
    }
  }

  Widget _actionButton(
    IconData icon,
    String label,
    VoidCallback onTap, {
    Color color = Colors.black87,
  }) {
    return TextButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 18, color: color),
      label: Text(label, style: TextStyle(color: color, fontSize: 12)),
    );
  }

  Widget _statusChip(String status) {
    Color color = status == 'Delivered'
        ? Colors.green
        : (status == 'Rejected' ? Colors.red : Colors.blue);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        status,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

// 📍 Rating Section (Logic Preserved)
class _RatingManager extends StatelessWidget {
  final Map<String, dynamic> order;
  final String orderId;
  const _RatingManager({required this.order, required this.orderId});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('reviews')
          .where('orderId', isEqualTo: orderId)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
            child: InkWell(
              onTap: () {
                showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  builder: (context) =>
                      _RatingSheet(order: order, orderId: orderId),
                );
              },
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.orange),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.star_outline, color: Colors.orange),
                    const SizedBox(width: 10),
                    Text(
                      AppTranslations.translate(context, 'rate_products'),
                      style: const TextStyle(color: Colors.orange),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        var review = snapshot.data!.docs.first.data() as Map<String, dynamic>;
        int rating = int.tryParse(review['rating']?.toString() ?? '0') ?? 0;
        return Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppTranslations.translate(context, 'your_feedback'),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
              Row(
                children: List.generate(
                  5,
                  (i) => Icon(
                    i < rating ? Icons.star : Icons.star_border,
                    color: Colors.orange,
                    size: 16,
                  ),
                ),
              ),
              Text(
                "\"${review['review']?.toString() ?? ''}\"",
                style: const TextStyle(
                  fontStyle: FontStyle.italic,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _RatingSheet extends StatefulWidget {
  final Map<String, dynamic> order;
  final String orderId;
  const _RatingSheet({required this.order, required this.orderId});

  @override
  State<_RatingSheet> createState() => _RatingSheetState();
}

class _RatingSheetState extends State<_RatingSheet> {
  int _rating = 5;
  final _reviewController = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        top: 20,
        left: 20,
        right: 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            AppTranslations.translate(context, 'rate_your_purchase'),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              5,
              (i) => IconButton(
                icon: Icon(
                  i < _rating ? Icons.star : Icons.star_border,
                  color: Colors.orange,
                  size: 35,
                ),
                onPressed: () => setState(() => _rating = i + 1),
              ),
            ),
          ),
          TextField(
            controller: _reviewController,
            decoration: InputDecoration(
              hintText: AppTranslations.translate(context, 'excellent_quality'),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: () async {
              await FirebaseFirestore.instance.collection('reviews').add({
                'orderId': widget.orderId,
                'rating': _rating,
                'review': _reviewController.text,
                'customerName':
                    FirebaseAuth.instance.currentUser?.displayName ??
                    AppTranslations.translate(context, 'customer'),
                'timestamp': FieldValue.serverTimestamp(),
              });
              if (!context.mounted) return;
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF4A6D41),
              minimumSize: const Size(double.infinity, 45),
            ),
            child: Text(
              AppTranslations.translate(context, 'submit_review'),
              style: const TextStyle(color: Colors.white),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}
