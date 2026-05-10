import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'add_product_screen.dart';

class InventoryScreen extends StatelessWidget {
  const InventoryScreen({super.key});

  Widget _buildProductThumbnail(Map<String, dynamic> product) {
    String? image = product['image'] as String?;
    final images = product['images'];

    if ((image == null || image.isEmpty) &&
        images is List &&
        images.isNotEmpty) {
      image = images.first?.toString();
    }

    if (image == null || image.isEmpty) {
      return const Icon(Icons.image, color: Colors.lightBlue, size: 40);
    }

    final isNetworkImage =
        image.startsWith('http://') || image.startsWith('https://');
    Widget imageWidget;

    if (isNetworkImage) {
      imageWidget = Image.network(
        image,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) =>
            const Icon(Icons.broken_image, color: Colors.lightBlue, size: 40),
      );
    } else {
      try {
        imageWidget = Image.memory(
          base64Decode(image),
          fit: BoxFit.cover,
          gaplessPlayback: true,
        );
      } catch (_) {
        imageWidget = const Icon(
          Icons.broken_image,
          color: Colors.lightBlue,
          size: 40,
        );
      }
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(15),
      child: SizedBox.expand(child: imageWidget),
    );
  }

  // 📍 Function to handle product deletion
  void _deleteProduct(BuildContext context, String docId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Delete Product"),
        content: const Text(
          "Are you sure you want to remove this item from your inventory?",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () async {
              await FirebaseFirestore.instance
                  .collection('products')
                  .doc(docId)
                  .delete();
              if (!context.mounted) return;
              Navigator.pop(context);
            },
            child: const Text("Delete", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  // 📍 NEW: Function to handle product editing (Stock, Price, Delivery)
  void _editProduct(
    BuildContext context,
    String docId,
    Map<String, dynamic> data,
  ) {
    final stockController = TextEditingController(
      text: data['stock']?.toString(),
    );
    final priceController = TextEditingController(
      text: data['price']?.toString(),
    );
    final rangeController = TextEditingController(
      text: data['deliveryRange']?.toString(),
    );
    final instructionController = TextEditingController(
      text: data['deliveryInstructions']?.toString(),
    );

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("Edit ${data['name']}"),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: stockController,
                decoration: const InputDecoration(labelText: "Update Stock"),
                keyboardType: TextInputType.number,
              ),
              TextField(
                controller: priceController,
                decoration: const InputDecoration(
                  labelText: "Update Price (Rs)",
                ),
                keyboardType: TextInputType.number,
              ),
              TextField(
                controller: rangeController,
                decoration: const InputDecoration(
                  labelText: "Delivery Range (km)",
                ),
                keyboardType: TextInputType.number,
              ),
              TextField(
                controller: instructionController,
                decoration: const InputDecoration(
                  labelText: "Delivery Instructions",
                ),
                maxLines: 2,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () async {
              await FirebaseFirestore.instance
                  .collection('products')
                  .doc(docId)
                  .update({
                    'stock':
                        int.tryParse(stockController.text) ?? data['stock'],
                    'price':
                        double.tryParse(priceController.text) ?? data['price'],
                    'deliveryRange': rangeController.text,
                    'deliveryInstructions': instructionController.text,
                  });
              if (!context.mounted) return;
              Navigator.pop(context);
            },
            child: const Text("Update"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F7FF),
      appBar: AppBar(
        title: const Text("My Inventory"),
        backgroundColor: Colors.lightBlue,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('products').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text("No products found in inventory."));
          }

          var products = snapshot.data!.docs;
          products.sort((a, b) {
            int stockA = (a.data() as Map<String, dynamic>)['stock'] ?? 0;
            int stockB = (b.data() as Map<String, dynamic>)['stock'] ?? 0;
            return stockA.compareTo(stockB);
          });

          return ListView.builder(
            padding: const EdgeInsets.all(15),
            itemCount: products.length,
            itemBuilder: (context, index) {
              var product = products[index].data() as Map<String, dynamic>;
              String docId = products[index].id;
              int stock = product['stock'] ?? 0;
              bool isLowStock = stock < 5;

              return Card(
                margin: const EdgeInsets.only(bottom: 15),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(
                    color: isLowStock
                        ? Colors.red.shade300
                        : Colors.transparent,
                    width: isLowStock ? 2 : 0,
                  ),
                ),
                elevation: 4,
                child: Padding(
                  padding: const EdgeInsets.all(15.0),
                  child: Row(
                    children: [
                      // 📍 UPDATED: Real Photo Connection
                      Container(
                        height: 90,
                        width: 90,
                        decoration: BoxDecoration(
                          color: Colors.lightBlue.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: _buildProductThumbnail(product),
                      ),
                      const SizedBox(width: 15),

                      // Product Details
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              product['name'] ?? "Unknown Product",
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              "Category: ${product['category']}",
                              style: const TextStyle(
                                color: Colors.grey,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Row(
                              children: [
                                Text(
                                  "Stock: $stock ${product['unit'] ?? 'kg'}",
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: isLowStock
                                        ? Colors.red
                                        : Colors.green,
                                  ),
                                ),
                                if (isLowStock)
                                  const Padding(
                                    padding: EdgeInsets.only(left: 8.0),
                                    child: Icon(
                                      Icons.warning,
                                      color: Colors.red,
                                      size: 16,
                                    ),
                                  ),
                              ],
                            ),
                            Text(
                              "Price: Rs ${product['price']}",
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: Colors.lightBlue,
                              ),
                            ),
                            // 📍 Added Delivery Info Display
                            const SizedBox(height: 5),
                            if (product['deliveryRange'] != null)
                              Text(
                                "🚚 Delivery: ${product['deliveryRange']} km",
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Colors.blueGrey,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                          ],
                        ),
                      ),

                      // Action Buttons
                      Column(
                        children: [
                          IconButton(
                            icon: const Icon(
                              Icons.edit_outlined,
                              color: Colors.blue,
                            ),
                            onPressed: () =>
                                _editProduct(context, docId, product),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.red,
                            ),
                            onPressed: () => _deleteProduct(context, docId),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: Colors.lightBlue,
        child: const Icon(Icons.add, color: Colors.white),
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const AddProductScreen()),
        ),
      ),
    );
  }
}
