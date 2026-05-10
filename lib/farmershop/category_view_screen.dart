import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

// 📍 IMPORT YOUR SCREENS
import 'my_orders_screen.dart';
import 'chat_screen.dart';
import 'tools_screen.dart';
import 'my_cart_screen.dart';
import 'product_detail_screen.dart';

class CategoryViewScreen extends StatefulWidget {
  final String categoryName;

  const CategoryViewScreen({super.key, required this.categoryName});

  @override
  State<CategoryViewScreen> createState() => _CategoryViewScreenState();
}

class _CategoryViewScreenState extends State<CategoryViewScreen> {
  String _selectedFilter = 'All';
  final List<String> _filters = ['All', 'Fertilizer', 'Liquid', 'Other'];
  final Set<String> _selectedCompareIds = {};
  final Map<String, Map<String, dynamic>> _visibleProducts = {};
  bool _isCompareMode = false;

  // 📍 Logic to decode Base64 images captured by Store Owner
  Widget _displayProductImage(String? base64String) {
    if (base64String == null || base64String.isEmpty) {
      return const Icon(Icons.eco, color: Color(0xFF4A6D41), size: 40);
    }
    try {
      Uint8List bytes = base64Decode(base64String);
      return Image.memory(bytes, fit: BoxFit.cover, width: double.infinity);
    } catch (e) {
      return const Icon(Icons.broken_image, color: Colors.grey);
    }
  }

  void _showActionMenu() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                "Quick Actions",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 20),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Colors.blue,
                  child: Icon(Icons.compare_arrows, color: Colors.white),
                ),
                title: const Text("Compare Products"),
                subtitle: const Text("Select products from this list"),
                onTap: () {
                  Navigator.pop(context);
                  _enterCompareMode();
                },
              ),
              const Divider(),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Colors.orange,
                  child: Icon(Icons.sort, color: Colors.white),
                ),
                title: const Text("Sort By"),
                onTap: () => Navigator.pop(context),
              ),
            ],
          ),
        );
      },
    );
  }

  void _enterCompareMode() {
    setState(() {
      _isCompareMode = true;
      _selectedCompareIds.clear();
    });
  }

  void _exitCompareMode() {
    setState(() {
      _isCompareMode = false;
      _selectedCompareIds.clear();
    });
  }

  void _toggleCompareSelection(String docId, Map<String, dynamic> product) {
    setState(() {
      if (_selectedCompareIds.contains(docId)) {
        _selectedCompareIds.remove(docId);
      } else {
        if (_selectedCompareIds.length >= 4) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("You can compare up to 4 products.")),
          );
          return;
        }
        _visibleProducts[docId] = product;
        _selectedCompareIds.add(docId);
      }
    });
  }

  Future<Map<String, double>> _fetchAverageRatings(
    List<String> productIds,
  ) async {
    final ratings = <String, double>{};

    for (final productId in productIds) {
      final reviewSnap = await FirebaseFirestore.instance
          .collection('products')
          .doc(productId)
          .collection('reviews')
          .get();

      if (reviewSnap.docs.isEmpty) {
        ratings[productId] = 0;
        continue;
      }

      double total = 0;
      for (final doc in reviewSnap.docs) {
        final data = doc.data();
        total += _toDouble(data['rating']);
      }
      ratings[productId] = total / reviewSnap.docs.length;
    }

    return ratings;
  }

  Future<GeoPoint?> _fetchFarmerLocation() async {
    final email = FirebaseAuth.instance.currentUser?.email;
    if (email == null) return null;

    final userDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(email)
        .get();
    final data = userDoc.data();
    final lat = _toDouble(data?['latitude']);
    final lng = _toDouble(data?['longitude']);
    if (lat == 0 || lng == 0) return null;
    return GeoPoint(lat, lng);
  }

  Future<_CompareData> _loadCompareData(List<String> productIds) async {
    final results = await Future.wait([
      _fetchAverageRatings(productIds),
      _fetchFarmerLocation(),
    ]);

    return _CompareData(
      ratings: results[0] as Map<String, double>,
      farmerLocation: results[1] as GeoPoint?,
    );
  }

  double _toDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0.0;
  }

  int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  String _formatDistance(
    Map<String, dynamic> product,
    GeoPoint? farmerLocation,
  ) {
    final storeLocation = product['storeLocation'];
    if (farmerLocation == null || storeLocation is! GeoPoint) return "N/A";

    final distanceKm = _distanceInKm(
      farmerLocation.latitude,
      farmerLocation.longitude,
      storeLocation.latitude,
      storeLocation.longitude,
    );
    return "${distanceKm.toStringAsFixed(1)} km";
  }

  double _distanceInKm(
    double startLat,
    double startLng,
    double endLat,
    double endLng,
  ) {
    const earthRadiusKm = 6371.0;
    final dLat = _degreesToRadians(endLat - startLat);
    final dLng = _degreesToRadians(endLng - startLng);
    final lat1 = _degreesToRadians(startLat);
    final lat2 = _degreesToRadians(endLat);

    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.sin(dLng / 2) *
            math.sin(dLng / 2) *
            math.cos(lat1) *
            math.cos(lat2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusKm * c;
  }

  double _degreesToRadians(double degrees) => degrees * math.pi / 180;

  void _showCompareSheet() {
    if (_selectedCompareIds.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Select at least 2 products to compare.")),
      );
      return;
    }

    final selectedProducts = _selectedCompareIds
        .where((id) => _visibleProducts[id] != null)
        .map((id) => MapEntry(id, _visibleProducts[id]!))
        .toList();

    if (selectedProducts.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Select at least 2 visible products.")),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.82,
          minChildSize: 0.45,
          maxChildSize: 0.95,
          builder: (context, scrollController) {
            return FutureBuilder<_CompareData>(
              future: _loadCompareData(
                selectedProducts.map((e) => e.key).toList(),
              ),
              builder: (context, snapshot) {
                final data = snapshot.data;
                return ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(18),
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            "Product Comparison",
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (snapshot.connectionState == ConnectionState.waiting)
                      const LinearProgressIndicator(),
                    const SizedBox(height: 12),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: _buildCompareTable(selectedProducts, data),
                    ),
                    const SizedBox(height: 18),
                    OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        _exitCompareMode();
                      },
                      icon: const Icon(Icons.exit_to_app),
                      label: const Text("Exit compare mode"),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF4A6D41),
                        side: const BorderSide(color: Color(0xFF4A6D41)),
                        minimumSize: const Size(double.infinity, 48),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildCompareTable(
    List<MapEntry<String, Map<String, dynamic>>> selectedProducts,
    _CompareData? compareData,
  ) {
    final rows = [
      _CompareRow(
        "Distance",
        (id, product) => _formatDistance(product, compareData?.farmerLocation),
      ),
      _CompareRow(
        "Price",
        (id, product) =>
            "₹${_toDouble(product['price']).toStringAsFixed(0)} / ${product['unit'] ?? 'unit'}",
      ),
      _CompareRow("Product rate", (id, product) {
        final rating = compareData?.ratings[id] ?? 0;
        return rating <= 0 ? "No rating" : "${rating.toStringAsFixed(1)} / 5";
      }),
      _CompareRow(
        "Delivery",
        (id, product) => product['isDeliveryAvailable'] == true
            ? "Available"
            : "Not available",
      ),
      _CompareRow(
        "Delivery charge",
        (id, product) => product['isDeliveryAvailable'] == true
            ? "₹${_toDouble(product['deliveryPrice']).toStringAsFixed(0)}"
            : "-",
      ),
      _CompareRow(
        "Quantity",
        (id, product) =>
            "${_toInt(product['stock'] ?? product['quantity'])} ${product['unit'] ?? ''}",
      ),
      _CompareRow(
        "Category",
        (id, product) => "${product['category'] ?? product['type'] ?? 'N/A'}",
      ),
    ];

    return Table(
      defaultColumnWidth: const FixedColumnWidth(145),
      border: TableBorder.all(color: Colors.grey.shade300),
      children: [
        TableRow(
          decoration: const BoxDecoration(color: Color(0xFF4A6D41)),
          children: [
            _compareCell("Compare", isHeader: true),
            for (final entry in selectedProducts)
              _compareCell(
                entry.value['name']?.toString() ?? "Product",
                isHeader: true,
              ),
          ],
        ),
        for (final row in rows)
          TableRow(
            children: [
              _compareCell(row.label, isLabel: true),
              for (final entry in selectedProducts)
                _compareCell(row.valueFor(entry.key, entry.value)),
            ],
          ),
      ],
    );
  }

  Widget _compareCell(
    String text, {
    bool isHeader = false,
    bool isLabel = false,
  }) {
    return Container(
      constraints: const BoxConstraints(minHeight: 54),
      padding: const EdgeInsets.all(10),
      alignment: Alignment.centerLeft,
      color: isLabel ? const Color(0xFFF3F7F1) : null,
      child: Text(
        text,
        style: TextStyle(
          color: isHeader ? Colors.white : Colors.black87,
          fontWeight: isHeader || isLabel ? FontWeight.bold : FontWeight.w500,
          fontSize: 12,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAF7),
      appBar: AppBar(
        title: Text("${widget.categoryName} Products"),
        backgroundColor: const Color(0xFF4A6D41),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      floatingActionButton: _isCompareMode
          ? null
          : FloatingActionButton(
              onPressed: _showActionMenu,
              backgroundColor: Colors.white,
              elevation: 4,
              child: const Icon(Icons.add, color: Color(0xFF4A6D41), size: 30),
            ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: _isCompareMode
          ? _buildCompareBottomBar()
          : _buildStickyBottomNav(),
      body: Column(
        children: [
          _buildFilterBar(),
          if (_isCompareMode) _buildCompareModeBar(),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _buildFilteredQuery(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(child: Text("No products found."));
                }
                _visibleProducts.clear();
                for (final doc in snapshot.data!.docs) {
                  _visibleProducts[doc.id] = doc.data() as Map<String, dynamic>;
                }
                return GridView.builder(
                  padding: const EdgeInsets.all(15),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 0.78,
                  ),
                  itemCount: snapshot.data!.docs.length,
                  itemBuilder: (context, index) {
                    var doc = snapshot.data!.docs[index];
                    var product = doc.data() as Map<String, dynamic>;
                    return _buildProductCard(context, product, doc.id);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterBar() {
    return Container(
      height: 60,
      color: Colors.white,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
        itemCount: _filters.length,
        itemBuilder: (context, index) {
          bool isSelected = _selectedFilter == _filters[index];
          return GestureDetector(
            onTap: () => setState(() => _selectedFilter = _filters[index]),
            child: Container(
              margin: const EdgeInsets.only(right: 10),
              padding: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(
                color: isSelected
                    ? const Color(0xFF4A6D41)
                    : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Center(
                child: Text(
                  _filters[index],
                  style: TextStyle(
                    color: isSelected ? Colors.white : Colors.black87,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildProductCard(
    BuildContext context,
    Map<String, dynamic> product,
    String docId,
  ) {
    final isSelected = _selectedCompareIds.contains(docId);

    return GestureDetector(
      onTap: () {
        if (_isCompareMode) {
          _toggleCompareSelection(docId, product);
          return;
        }
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) =>
                ProductDetailScreen(product: product, productId: docId),
          ),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: isSelected ? const Color(0xFF4A6D41) : Colors.transparent,
            width: 2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
            ),
          ],
        ),
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(15),
                    ),
                    child: Container(
                      width: double.infinity,
                      color: Colors.grey.shade50,
                      // 📍 UPDATED: Now uses the base64 decoder to show real images
                      child: _displayProductImage(product['image']),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product['name'] ?? "Product",
                        style: const TextStyle(fontWeight: FontWeight.bold),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 5),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            "₹${product['price']}",
                            style: const TextStyle(
                              color: Color(0xFF4A6D41),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Icon(
                            _isCompareMode
                                ? Icons.compare_arrows
                                : Icons.add_shopping_cart,
                            color: const Color(0xFF4A6D41),
                            size: 18,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (_isCompareMode)
              Positioned(
                top: 8,
                right: 8,
                child: CircleAvatar(
                  radius: 16,
                  backgroundColor: isSelected
                      ? const Color(0xFF4A6D41)
                      : Colors.white,
                  child: Icon(
                    isSelected ? Icons.check : Icons.add,
                    color: isSelected ? Colors.white : const Color(0xFF4A6D41),
                    size: 18,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompareModeBar() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
      color: const Color(0xFFEAF2E7),
      child: Row(
        children: [
          Expanded(
            child: Text(
              "Select 2 to 4 products. Selected: ${_selectedCompareIds.length}",
              style: const TextStyle(
                color: Color(0xFF4A6D41),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          TextButton.icon(
            onPressed: _exitCompareMode,
            icon: const Icon(Icons.close),
            label: const Text("Exit"),
          ),
        ],
      ),
    );
  }

  Widget _buildCompareBottomBar() {
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: const BoxDecoration(
          color: Colors.white,
          boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10)],
        ),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _exitCompareMode,
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF4A6D41),
                  minimumSize: const Size(double.infinity, 50),
                ),
                child: const Text("Exit mode"),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: ElevatedButton.icon(
                onPressed: _selectedCompareIds.length >= 2
                    ? _showCompareSheet
                    : null,
                icon: const Icon(Icons.compare_arrows, color: Colors.white),
                label: const Text(
                  "Compare",
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF4A6D41),
                  disabledBackgroundColor: Colors.grey.shade300,
                  minimumSize: const Size(double.infinity, 50),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStickyBottomNav() {
    return BottomAppBar(
      shape: const CircularNotchedRectangle(),
      notchMargin: 8.0,
      color: const Color(0xFF4A6D41),
      child: SizedBox(
        height: 60,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _navItem(Icons.assignment_outlined, "Orders", () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const MyOrdersScreen()),
              );
            }),
            _navItem(Icons.chat_bubble_outline_rounded, "Chat", () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const ChatScreen()),
              );
            }),
            const SizedBox(width: 40),
            _navItem(Icons.build_outlined, "Tools", () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const ToolsScreen()),
              );
            }),
            _navItem(Icons.shopping_cart_outlined, "Cart", () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const MyCartScreen()),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _navItem(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: Colors.white, size: 22),
          Text(
            label,
            style: const TextStyle(color: Colors.white, fontSize: 10),
          ),
        ],
      ),
    );
  }

  Stream<QuerySnapshot> _buildFilteredQuery() {
    Query query = FirebaseFirestore.instance.collection('products');
    if (widget.categoryName != 'All') {
      query = query.where('type', isEqualTo: widget.categoryName);
    }
    if (_selectedFilter != 'All') {
      query = query.where('category', isEqualTo: _selectedFilter);
    }
    return query.snapshots();
  }
}

class _CompareData {
  final Map<String, double> ratings;
  final GeoPoint? farmerLocation;

  const _CompareData({required this.ratings, required this.farmerLocation});
}

class _CompareRow {
  final String label;
  final String Function(String id, Map<String, dynamic> product) valueFor;

  const _CompareRow(this.label, this.valueFor);
}
