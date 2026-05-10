import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:url_launcher/url_launcher.dart';

// 📍 Import your Cart Screen
import 'my_cart_screen.dart';

class ProductDetailScreen extends StatefulWidget {
  final Map<String, dynamic> product;
  final String productId;

  const ProductDetailScreen({
    super.key,
    required this.product,
    required this.productId,
  });

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  int _quantity = 1;
  bool _isInCart = false;
  final user = FirebaseAuth.instance.currentUser;

  final TextEditingController _reviewController = TextEditingController();
  int _userRating = 5;
  bool _canReview = false;

  @override
  void initState() {
    super.initState();
    _checkEligibility();
    _checkIfInCart();
  }

  void _checkIfInCart() async {
    var query = await FirebaseFirestore.instance
        .collection('cart')
        .where('buyerEmail', isEqualTo: user?.email)
        .where('productId', isEqualTo: widget.productId)
        .get();

    if (query.docs.isNotEmpty && mounted) {
      setState(() => _isInCart = true);
    }
  }

  void _checkEligibility() async {
    var query = await FirebaseFirestore.instance
        .collection('orders')
        .where('buyerEmail', isEqualTo: user?.email)
        .where('productId', isEqualTo: widget.productId)
        .where('status', isEqualTo: 'Completed')
        .get();

    if (query.docs.isNotEmpty && mounted) {
      setState(() => _canReview = true);
    }
  }

  // 📍 Improved Store Detail Modal with real data
  void _showStoreDetails() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Store Information",
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 15),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const CircleAvatar(
                backgroundColor: Color(0xFF4A6D41),
                child: Icon(Icons.store, color: Colors.white),
              ),
              title: Text(
                widget.product['storeName'] ?? "AgriMarket Store",
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: const Text("Verified Seller"),
            ),
            const Divider(),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.phone, color: Colors.green),
              title: Text(widget.product['sellerPhone'] ?? "Not Available"),
              subtitle: const Text("Contact Number"),
              onTap: () {
                if (widget.product['sellerPhone'] != null) {
                  launchUrl(Uri.parse("tel:${widget.product['sellerPhone']}"));
                }
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.location_on, color: Colors.red),
              title: Text(widget.product['address'] ?? "No address provided"),
              subtitle: const Text("Pickup Location"),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  void _submitReview() async {
    if (_reviewController.text.trim().isEmpty) return;
    try {
      await FirebaseFirestore.instance
          .collection('products')
          .doc(widget.productId)
          .collection('reviews')
          .add({
            'reviewerName': user?.displayName ?? "Farmer",
            'rating': _userRating,
            'comment': _reviewController.text.trim(),
            'timestamp': FieldValue.serverTimestamp(),
          });
      _reviewController.clear();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Review submitted!")));
    } catch (e) {
      debugPrint("Review error: $e");
    }
  }

  void _addToCart() async {
    if (_isInCart) {
      // 📍 FIXED: Redirect to Cart Screen
      Navigator.push(
        context,
        MaterialPageRoute(builder: (context) => const MyCartScreen()),
      );
      return;
    }

    try {
      await FirebaseFirestore.instance.collection('cart').add({
        'productId': widget.productId,
        'name': widget.product['name'],
        'price': widget.product['price'],
        'quantity': _quantity,
        'unit': widget.product['unit'],
        'buyerEmail': user?.email,
        'buyerName': user?.displayName ?? user?.email ?? "Farmer",
        'storeEmail':
            widget.product['storeEmail'] ?? widget.product['sellerEmail'],
        'storeName': widget.product['storeName'] ?? "AgriMarket Store",
        'productCategory': widget.product['category'],
        'productType': widget.product['type'],
        'fulfillmentType': widget.product['fulfillmentType'] ?? "Self-Pickup",
        'timestamp': FieldValue.serverTimestamp(),
        'storeImage': widget.product['image'], // Saving base64 image to cart
      });

      if (!mounted) return;
      setState(() => _isInCart = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Added to Cart!"),
          backgroundColor: Color(0xFF4A6D41),
        ),
      );
    } catch (e) {
      debugPrint("Add to cart error: $e");
    }
  }

  void _sendInquiry() async {
    try {
      await FirebaseFirestore.instance.collection('inquiries').add({
        'productId': widget.productId,
        'productName': widget.product['name'],
        'farmerEmail': user?.email,
        'storeEmail': widget.product['sellerEmail'] ?? "Store",
        'timestamp': FieldValue.serverTimestamp(),
        'status': 'New',
        'message': "I am interested in this product.",
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Inquiry sent!"),
          backgroundColor: Colors.blue,
        ),
      );
    } catch (e) {
      debugPrint("Inquiry error: $e");
    }
  }

  Future<void> _openMap() async {
    GeoPoint? pos = widget.product['storeLocation'];
    if (pos != null) {
      final url =
          'https://www.google.com/maps/search/?api=1&query=${pos.latitude},${pos.longitude}';
      if (await canLaunchUrl(Uri.parse(url))) {
        await launchUrl(Uri.parse(url));
      }
    }
  }

  Widget _displayImage(String? base64String) {
    if (base64String == null || base64String.isEmpty) {
      return Container(
        color: Colors.grey[200],
        child: const Icon(Icons.image, size: 50, color: Colors.grey),
      );
    }
    try {
      // 📍 Logic to handle potential base64 formatting issues
      String cleanString = base64String;
      if (base64String.contains(',')) {
        cleanString = base64String.split(',').last;
      }
      Uint8List bytes = base64Decode(cleanString.trim());
      return Image.memory(bytes, fit: BoxFit.cover, width: double.infinity);
    } catch (e) {
      return Container(
        color: Colors.grey[100],
        child: const Icon(Icons.broken_image, size: 50, color: Colors.grey),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    List<dynamic> allImages = [];
    if (widget.product['image'] != null) allImages.add(widget.product['image']);
    if (widget.product['images'] != null) {
      allImages.addAll(widget.product['images']);
    }

    return Scaffold(
      backgroundColor: Colors.white,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 350,
            pinned: true,
            backgroundColor: const Color(0xFF4A6D41),
            flexibleSpace: FlexibleSpaceBar(
              background: PageView.builder(
                itemCount: allImages.isEmpty ? 1 : allImages.length,
                itemBuilder: (context, index) =>
                    _displayImage(allImages.isEmpty ? null : allImages[index]),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        widget.product['type'] ?? "Category",
                        style: const TextStyle(
                          color: Color(0xFF4A6D41),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      _buildRatingSummary(),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    widget.product['name'] ?? "Product Name",
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "₹${widget.product['price']} / ${widget.product['unit']}",
                    style: const TextStyle(
                      fontSize: 20,
                      color: Color(0xFF4A6D41),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Divider(height: 30),

                  // 📍 LIVE STORE DETAILS BUTTON
                  InkWell(
                    onTap: _showStoreDetails,
                    child: Container(
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: Colors.blue.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(
                          color: Colors.blue.withValues(alpha: 0.1),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.store, color: Colors.blue),
                          const SizedBox(width: 15),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.product['storeName'] ??
                                      "AgriMarket Store",
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const Text(
                                  "Tap to view contact & location",
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.arrow_forward_ios,
                            size: 16,
                            color: Colors.blue,
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),
                  _buildMapAndInquiry(),
                  const Divider(height: 30),
                  const Text(
                    "Description",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    widget.product['description'] ??
                        "No description available.",
                    style: const TextStyle(color: Colors.black87, height: 1.5),
                  ),
                  const Divider(height: 30),

                  // 📍 QUANTITY SELECTOR
                  Row(
                    children: [
                      const Text(
                        "Quantity",
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Spacer(),
                      _qtyBtn(Icons.remove, () {
                        if (_quantity > 1) setState(() => _quantity--);
                      }),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Text(
                          "$_quantity",
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      _qtyBtn(Icons.add, () => setState(() => _quantity++)),
                    ],
                  ),

                  const Divider(height: 40),
                  const Text(
                    "Customer Reviews",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 15),
                  _buildReviewList(),
                  if (_canReview) _buildReviewInput(),
                  const SizedBox(height: 150),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomSheet: _buildBottomBar(),
    );
  }

  Widget _qtyBtn(IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade300),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, size: 20, color: const Color(0xFF4A6D41)),
      ),
    );
  }

  Widget _buildRatingSummary() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('products')
          .doc(widget.productId)
          .collection('reviews')
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Text(
            "No ratings",
            style: TextStyle(fontSize: 12, color: Colors.grey),
          );
        }
        double avg = 0;
        for (var doc in snapshot.data!.docs) {
          avg += doc['rating'];
        }
        avg /= snapshot.data!.docs.length;
        return Row(
          children: [
            const Icon(Icons.star, color: Colors.orange, size: 18),
            const SizedBox(width: 4),
            Text(
              avg.toStringAsFixed(1),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        );
      },
    );
  }

  Widget _buildReviewList() {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('products')
          .doc(widget.productId)
          .collection('reviews')
          .orderBy('timestamp', descending: true)
          .limit(5)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const SizedBox();
        if (snapshot.data!.docs.isEmpty) return const Text("No reviews yet.");
        return ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: snapshot.data!.docs.length,
          itemBuilder: (context, index) {
            var r = snapshot.data!.docs[index];
            return ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                r['reviewerName'],
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              subtitle: Text(r['comment']),
              trailing: Text("⭐ ${r['rating']}"),
            );
          },
        );
      },
    );
  }

  Widget _buildReviewInput() {
    return Container(
      padding: const EdgeInsets.all(15),
      margin: const EdgeInsets.only(top: 15),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Rate this product",
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          Row(
            children: List.generate(
              5,
              (index) => IconButton(
                icon: Icon(
                  Icons.star,
                  color: index < _userRating ? Colors.orange : Colors.grey,
                ),
                onPressed: () => setState(() => _userRating = index + 1),
              ),
            ),
          ),
          TextField(
            controller: _reviewController,
            decoration: const InputDecoration(
              hintText: "Write your experience...",
              border: InputBorder.none,
            ),
            maxLines: 2,
          ),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton(
              onPressed: _submitReview,
              child: const Text("Post Review"),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMapAndInquiry() {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: _openMap,
            icon: const Icon(Icons.map),
            label: const Text("Show Map"),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: _sendInquiry,
            icon: const Icon(Icons.chat),
            label: const Text("Inquiry"),
          ),
        ),
      ],
    );
  }

  Widget _buildBottomBar() {
    return Container(
      padding: const EdgeInsets.all(20),
      height: 100,
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10)],
      ),
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Total",
                style: TextStyle(color: Colors.grey, fontSize: 12),
              ),
              Text(
                "₹${(widget.product['price'] ?? 0) * _quantity}",
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF4A6D41),
                ),
              ),
            ],
          ),
          const SizedBox(width: 20),
          Expanded(
            child: ElevatedButton(
              onPressed: _addToCart,
              style: ElevatedButton.styleFrom(
                backgroundColor: _isInCart
                    ? Colors.orange
                    : const Color(0xFF4A6D41),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
                padding: const EdgeInsets.symmetric(vertical: 15),
              ),
              child: Text(
                _isInCart ? "GO TO CART" : "ADD TO CART",
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
