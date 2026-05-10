import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'edit_profile_screen.dart'; // Ensure this import exists

class StoreSettingsScreen extends StatefulWidget {
  const StoreSettingsScreen({super.key});

  @override
  State<StoreSettingsScreen> createState() => _StoreSettingsScreenState();
}

class _StoreSettingsScreenState extends State<StoreSettingsScreen> {
  final user = FirebaseAuth.instance.currentUser;

  // Function to update toggles in Firebase
  void _updateSetting(String field, bool value) {
    FirebaseFirestore.instance
        .collection('users')
        .doc(user?.email)
        .update({field: value});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F7FF),
      appBar: AppBar(
        title: const Text("Store Settings"),
        backgroundColor: Colors.lightBlue,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(onPressed: () {}, icon: const Icon(Icons.search)),
        ],
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(user?.email)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || !snapshot.data!.exists) {
            return const Center(child: Text("No Settings Found"));
          }

          var data = snapshot.data!.data() as Map<String, dynamic>;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                // 📍 STORE PROFILE CARD
                _buildSectionCard(
                  icon: Icons.store_mall_directory_outlined,
                  title: "Store Profile",
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(data['storeName'] ?? "Shinde Fertilizer Center",
                                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                                const SizedBox(height: 5),
                                _profileInfo(Icons.person, data['name'] ?? "Mahesh Shinde"),
                                _profileInfo(Icons.phone_android, data['phone'] ?? "+91 9876543210"),
                                _profileInfo(Icons.location_on, data['address'] ?? "Dharashiv, Maharashtra"),
                              ],
                            ),
                          ),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: data['profileImage'] != null
                                ? Image.network(data['profileImage'], height: 70, width: 70, fit: BoxFit.cover)
                                : Image.asset('assets/profile_placeholder.png', height: 70, width: 70),
                          ),
                        ],
                      ),
                      const Divider(),
                      TextButton.icon(
                        onPressed: () {
                          Navigator.push(context, MaterialPageRoute(builder: (context) => const EditProfileScreen()));
                        },
                        icon: const Icon(Icons.edit, size: 16),
                        label: const Text("Edit Profile"),
                      )
                    ],
                  ),
                ),

                // 📍 DELIVERY AREA
                _buildSectionCard(
                  icon: Icons.location_searching,
                  title: "Delivery Area",
                  showArrow: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Delivery Radius: ${data['deliveryRadius'] ?? '20'} km"),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        children: (data['deliveryLocations'] as List? ?? ['Lohara', 'Tuljapur', 'Wagholi', 'Jawla'])
                            .map((loc) => _buildChip(loc.toString()))
                            .toList(),
                      ),
                      _buildSwitchTile("Free Delivery within 10 km", data['freeDelivery'] ?? true, (val) => _updateSetting('freeDelivery', val)),
                    ],
                  ),
                ),

                // 📍 PAYMENT
                _buildSectionCard(
                  icon: Icons.payments_outlined,
                  title: "Payment",
                  showArrow: true,
                  child: Column(
                    children: [
                      _buildSwitchTile("Cash on Delivery", data['cod'] ?? true, (val) => _updateSetting('cod', val)),
                      _buildSwitchTile("UPI Payment", data['upi'] ?? true, (val) => _updateSetting('upi', val)),
                      _buildSwitchTile("Bank Transfer", data['bankTransfer'] ?? false, (val) => _updateSetting('bankTransfer', val)),
                    ],
                  ),
                ),

                // 📍 PRODUCT AVAILABILITY
                _buildSectionCard(
                  icon: Icons.inventory_2_outlined,
                  title: "Product Availability",
                  showArrow: true,
                  child: Column(
                    children: [
                      _buildSwitchTile("Auto-hide out-of-stock products", data['autoHide'] ?? true, (val) => _updateSetting('autoHide', val)),
                      _buildSwitchTile("Low stock alert", data['lowStockAlert'] ?? true, (val) => _updateSetting('lowStockAlert', val)),
                    ],
                  ),
                ),

                // 📍 NOTIFICATIONS
                _buildSectionCard(
                  icon: Icons.notifications_none,
                  title: "Notifications",
                  showArrow: true,
                  child: Column(
                    children: [
                      _buildSwitchTile("New Order Alerts", data['orderAlerts'] ?? true, (val) => _updateSetting('orderAlerts', val)),
                      _buildSwitchTile("Farmer Enquiry Alerts", data['enquiryAlerts'] ?? true, (val) => _updateSetting('enquiryAlerts', val)),
                    ],
                  ),
                ),
                const SizedBox(height: 80), // Space for FAB
              ],
            ),
          );
        },
      ),
    );
  }

  // --- UI COMPONENTS ---

  Widget _buildSectionCard({required IconData icon, required String title, required Widget child, bool showArrow = false}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 15),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 5)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: Colors.green, size: 20),
              const SizedBox(width: 8),
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const Spacer(),
              if (showArrow) const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey),
            ],
          ),
          const Divider(),
          child,
        ],
      ),
    );
  }

  Widget _profileInfo(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(icon, size: 14, color: Colors.blueGrey),
          const SizedBox(width: 5),
          Text(text, style: const TextStyle(color: Colors.black87, fontSize: 13)),
        ],
      ),
    );
  }

  Widget _buildChip(String label) {
    return Chip(
      label: Text(label, style: const TextStyle(fontSize: 12)),
      avatar: const Icon(Icons.check, size: 14, color: Colors.green),
      backgroundColor: Colors.green.withOpacity(0.1),
      side: BorderSide.none,
      visualDensity: VisualDensity.compact,
    );
  }

  Widget _buildSwitchTile(String title, bool value, Function(bool) onChanged) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title, style: const TextStyle(fontSize: 14, color: Colors.black54)),
        Switch(
          value: value,
          onChanged: onChanged,
          activeColor: Colors.green,
        ),
      ],
    );
  }
}