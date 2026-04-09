import 'package:flutter/material.dart';

// 📍 1. DATA MODELS (Moved here to fix "Undefined name" errors)
class FertilizerProduct {
  final String id;
  final String name;
  final String description;
  final double price;
  final String image;
  final String category;
  final String npkRatio;

  FertilizerProduct({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    required this.image,
    required this.category,
    required this.npkRatio,
  });
}
class FertilizerStoreScreen extends StatefulWidget { // NOT StatelessWidget
  const FertilizerStoreScreen({super.key});
  @override
  State<FertilizerStoreScreen> createState() => _FertilizerStoreScreenState();
}
class FertilizerStore {
  static List<FertilizerProduct> products = [
    FertilizerProduct(
      id: '1',
      name: 'Premium NPK 19-19-19',
      description: 'Balanced fertilizer for all crop stages.',
      price: 1250.0,
      npkRatio: '19:19:19',
      category: 'Chemical',
      image: 'https://images.unsplash.com/photo-1628352081506-83c43123ed6d?q=80&w=400',
    ),
    FertilizerProduct(
      id: '2',
      name: 'Organic Bone Meal',
      description: 'Rich in phosphorus for root development.',
      price: 850.0,
      npkRatio: '3:15:0',
      category: 'Organic',
      image: 'https://images.unsplash.com/photo-1585314062340-f1a5a7c9328d?q=80&w=400',
    ),
    FertilizerProduct(
      id: '3',
      name: 'Liquid Seaweed Extract',
      description: 'Growth booster with micronutrients.',
      price: 450.0,
      npkRatio: '0:0:1',
      category: 'Liquid',
      image: 'https://images.unsplash.com/photo-1592982537447-7440770cbfc9?q=80&w=400',
    ),
  ];
}

// 📍 2. FERTILIZER STORE UI


  @override
  State<FertilizerStoreScreen> createState() => _FertilizerStoreScreenState();


class _FertilizerStoreScreenState extends State<FertilizerStoreScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAF7),
      body: Column(
        children: [
          // 📍 TOP GREEN SECTION (Matches "My Store" Image)
          Container(
            padding: const EdgeInsets.only(top: 60, left: 20, right: 20, bottom: 30),
            decoration: const BoxDecoration(
              color: Color(0xFF4A6D41), // Deep Agri Green
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(35),
                bottomRight: Radius.circular(35),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Icon(Icons.menu, color: Colors.white),
                    const Text(
                      "My Store",
                      style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                    Stack(
                      children: [
                        const Icon(Icons.shopping_bag_outlined, color: Colors.white, size: 28),
                        Positioned(
                          right: 0,
                          child: CircleAvatar(
                            radius: 7,
                            backgroundColor: Colors.orange.shade700,
                            child: const Text("3", style: TextStyle(color: Colors.white, fontSize: 8)),
                          ),
                        )
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 25),
                const Text("Grow Your Farm",
                    style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
                const Text("Premium Fertilizers for your farm",
                    style: TextStyle(color: Colors.white70, fontSize: 14)),
                const SizedBox(height: 20),

                // 📍 SEARCH BAR
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 15),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(15),
                    boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10)],
                  ),
                  child: TextField(
                    controller: _searchController,
                    decoration: const InputDecoration(
                      hintText: "Search NPK, Organic...",
                      border: InputBorder.none,
                      icon: Icon(Icons.search, color: Color(0xFF4A6D41)),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 📍 QUICK ACTIONS SECTION (Matching Image Grid)
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text("Quick Actions",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 15),

                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 2,
                  crossAxisSpacing: 15,
                  mainAxisSpacing: 15,
                  children: [
                    _actionCard(Icons.add_box_outlined, "Organic", Colors.orange),
                    _actionCard(Icons.list_alt_rounded, "chemical", Colors.blue),
                    _actionCard(Icons.people_outline, "Liquid", Colors.purple),
                    _actionCard(Icons.campaign_outlined, "tools", Colors.green),
                  ],
                ),

                const SizedBox(height: 30),
                const Text("Product Catalog",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 15),

                // 📍 LIST OF FERTILIZER PRODUCTS
                ...FertilizerStore.products.map((p) => _buildProductCard(p)).toList(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionCard(IconData icon, String title, Color color) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10)],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 30, color: color),
          const SizedBox(height: 10),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _buildProductCard(FertilizerProduct product) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.network(product.image, width: 60, height: 60, fit: BoxFit.cover),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(product.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                Text("NPK: ${product.npkRatio}", style: TextStyle(color: Colors.orange.shade800, fontSize: 12, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text("₹${product.price}", style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF4A6D41))),
              const Icon(Icons.add_circle, color: Color(0xFF4A6D41)),
            ],
          )
        ],
      ),
    );
  }
}