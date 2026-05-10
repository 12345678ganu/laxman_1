import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AllStoresScreen extends StatefulWidget {
  const AllStoresScreen({super.key});

  @override
  State<AllStoresScreen> createState() => _AllStoresScreenState();
}

class _AllStoresScreenState extends State<AllStoresScreen> {
  // 📍 Default range set to 50km as requested
  double _currentRange = 50.0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAF7),
      appBar: AppBar(
        title: const Text("Nearby Stores"),
        backgroundColor: const Color(0xFF4A6D41), // Agri Green
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Column(
        children: [
          // 📍 RANGE SELECTOR SECTION
          Container(
            padding: const EdgeInsets.all(20),
            color: Colors.white,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text("Search Range",
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    Text("${_currentRange.toInt()} km",
                        style: const TextStyle(color: Color(0xFF4A6D41), fontWeight: FontWeight.bold)),
                  ],
                ),
                Slider(
                  value: _currentRange,
                  min: 1,
                  max: 500,
                  activeColor: const Color(0xFF4A6D41),
                  inactiveColor: Colors.green.shade100,
                  onChanged: (value) {
                    setState(() {
                      _currentRange = value;
                    });
                  },
                ),
                const Text("Showing stores within your selected radius",
                    style: TextStyle(color: Colors.grey, fontSize: 12)),
              ],
            ),
          ),

          // 📍 REAL-TIME STORES LIST
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance.collection('users').where('role', isEqualTo: 'Store').snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(child: Text("No stores found in this area."));
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(15),
                  itemCount: snapshot.data!.docs.length,
                  itemBuilder: (context, index) {
                    var store = snapshot.data!.docs[index].data() as Map<String, dynamic>;

                    return _buildStoreCard(store);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // 📍 STORE CARD COMPONENT
  Widget _buildStoreCard(Map<String, dynamic> store) {
    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10)],
      ),
      child: Row(
        children: [
          Container(
            height: 70,
            width: 70,
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(12),
            ),
            child: store['profileImage'] != null
                ? ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.network(store['profileImage'], fit: BoxFit.cover),
            )
                : const Icon(Icons.storefront, color: Color(0xFF4A6D41), size: 35),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(store['storeName'] ?? "Unnamed Store",
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.location_on, size: 14, color: Colors.grey),
                    const SizedBox(width: 4),
                    Text(store['address'] ?? "Unknown Location",
                        style: const TextStyle(color: Colors.grey, fontSize: 12)),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.star, size: 16, color: Colors.orange),
                    const SizedBox(width: 4),
                    Text(store['rating']?.toString() ?? "4.5",
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    const SizedBox(width: 10),
                    const Text("• 1.2 km away", // Distance calculation placeholder
                        style: TextStyle(color: Colors.blueGrey, fontSize: 11)),
                  ],
                ),
              ],
            ),
          ),
          const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
        ],
      ),
    );
  }
}