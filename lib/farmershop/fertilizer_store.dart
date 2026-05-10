import 'package:flutter/material.dart';

// 📍 IMPORT YOUR CREATED SCREENS
import 'category_view_screen.dart';
import 'my_orders_screen.dart';
import 'chat_screen.dart';
import 'tools_screen.dart';
import 'my_cart_screen.dart';
import 'all_stores_screen.dart'; // New Store Screen

class FertilizerStoreScreen extends StatefulWidget {
  const FertilizerStoreScreen({super.key});
  @override
  State<FertilizerStoreScreen> createState() => _FertilizerStoreScreenState();
}

class _FertilizerStoreScreenState extends State<FertilizerStoreScreen> {
  final TextEditingController _searchController = TextEditingController();

  // 📍 NAVIGATION HELPER
  Widget _navItem(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: Colors.white, size: 24),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 10)),
        ],
      ),
    );
  }

  // 📍 STICKY BOTTOM NAVIGATION BAR
  Widget _buildFarmerBottomNav() {
    return BottomAppBar(
      shape: const CircularNotchedRectangle(),
      notchMargin: 8.0,
      color: const Color(0xFF4A6D41),
      child: Container(
        height: 60,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _navItem(Icons.assignment_outlined, "Orders", () {
              Navigator.push(context, MaterialPageRoute(builder: (context) => const MyOrdersScreen()));
            }),
            _navItem(Icons.chat_bubble_outline_rounded, "Chat", () {
              Navigator.push(context, MaterialPageRoute(builder: (context) => const ChatScreen()));
            }),
            const SizedBox(width: 40), // Space for Floating Button (Not used on this screen)
            _navItem(Icons.build_outlined, "Tools", () {
              Navigator.push(context, MaterialPageRoute(builder: (context) => const ToolsScreen()));
            }),
            _navItem(Icons.shopping_cart_outlined, "My Cart", () {
              Navigator.push(context, MaterialPageRoute(builder: (context) => const MyCartScreen()));
            }),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAF7),
      drawer: const Drawer(),

      bottomNavigationBar: _buildFarmerBottomNav(),

      body: Column(
        children: [
          // 📍 TOP GREEN SECTION
          Container(
            padding: const EdgeInsets.only(top: 60, left: 20, right: 20, bottom: 25),
            decoration: const BoxDecoration(
              color: Color(0xFF4A6D41),
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(30),
                bottomRight: Radius.circular(30),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Builder(
                      builder: (context) => IconButton(
                        icon: const Icon(Icons.menu, color: Colors.white),
                        onPressed: () => Scaffold.of(context).openDrawer(),
                      ),
                    ),
                    const Text(
                      "My Agri Store",
                      style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                    IconButton(
                      icon: const Icon(Icons.shopping_bag_outlined, color: Colors.white, size: 28),
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const MyCartScreen())),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 15),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: TextField(
                    controller: _searchController,
                    decoration: const InputDecoration(
                      hintText: "Search stores, fertilizers, seeds...",
                      border: InputBorder.none,
                      icon: Icon(Icons.search, color: Color(0xFF4A6D41)),
                    ),
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                _buildAdBanner(),
                const SizedBox(height: 20),

                // 📍 CATEGORIES GRID
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text("Explore Categories",
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 10),
                      GridView.count(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisCount: 2,
                        crossAxisSpacing: 15,
                        mainAxisSpacing: 15,
                        childAspectRatio: 1.2,
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        children: [
                          // 📍 1. Organic with new Background
                          _actionCard("Organic", "https://images.unsplash.com/photo-1625246333195-78d9c38ad449?q=80&w=400"),
                          _actionCard("Chemical", "https://images.unsplash.com/photo-1628352081506-83c43123ed6d?q=80&w=400"),
                          _actionCard("Seeds", "https://images.unsplash.com/photo-1523348837708-15d4a09cfac2?q=80&w=400"),
                          _actionCard("Tools", "https://images.unsplash.com/photo-1592982537447-7440770cbfc9?q=80&w=400"),
                          _actionCard("All", "https://images.unsplash.com/photo-1464226184884-fa280b87c399?q=80&w=400"),

                          // 📍 2. NEW STORES CATEGORY
                          _actionCard("Stores", "https://images.unsplash.com/photo-1534452203293-494d7ddbf7e0?q=80&w=400"),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 100),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAdBanner() {
    return Container(
      height: 160,
      margin: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [Color(0xFF6B8E23), Color(0xFF4A6D41)],
        ),
      ),
      child: const Padding(
        padding: EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text("FREE DELIVERY", style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold, fontSize: 12)),
            Text("Within 50km", style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
            Text("On all orders above ₹999", style: TextStyle(color: Colors.white70)),
          ],
        ),
      ),
    );
  }

  // 📍 UPDATED ACTION CARD WITH STORE REDIRECTION LOGIC
  Widget _actionCard(String title, String imageUrl) {
    return GestureDetector(
      onTap: () {
        if (title == "Stores") {
          // Redirect to All Stores Screen
          Navigator.push(context, MaterialPageRoute(builder: (context) => const AllStoresScreen()));
        } else {
          // Redirect to Category View Screen
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => CategoryViewScreen(categoryName: title),
            ),
          );
        }
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10)],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            children: [
              Image.network(imageUrl, height: double.infinity, width: double.infinity, fit: BoxFit.cover),
              Container(color: Colors.black.withOpacity(0.35)),
              Center(
                child: Text(
                  title,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}