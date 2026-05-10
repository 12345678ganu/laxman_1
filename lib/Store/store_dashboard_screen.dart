import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

// 📍 STANDARDIZED IMPORTS
import '../main.dart';
import '../translations.dart';

// 📍 SPECIFIC STORE IMPORTS
import 'add_product_screen.dart';
import 'customer_enquiry_screen.dart';
import 'edit_profile_screen.dart';
import 'order_screen.dart';
import 'chat_screen.dart';
import 'sales_report_screen.dart';
import 'store_settings_screen.dart';
import 'tools_screen.dart';
import 'inventory_screen.dart';

class FertilizerShopScreen extends StatefulWidget {
  const FertilizerShopScreen({super.key});

  @override
  State<FertilizerShopScreen> createState() => _FertilizerShopScreenState();
}

class _FertilizerShopScreenState extends State<FertilizerShopScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final user = FirebaseAuth.instance.currentUser;

  void _confirmLogout() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(AppTranslations.translate(context, 'logout')),
          content: Text(AppTranslations.translate(context, 'logout_account_confirm')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: Text(AppTranslations.translate(context, 'cancel'))),
            TextButton(
              onPressed: () async {
                await FirebaseAuth.instance.signOut();
                if (mounted) {
                  Navigator.pushNamedAndRemoveUntil(context, '/login_selection', (route) => false);
                }
              },
              child: Text(AppTranslations.translate(context, 'logout'), style: const TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );
  }

  @override
  void _showLanguagePicker() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(AppTranslations.translate(context, 'select_language'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 15),
            ListTile(
              leading: const Icon(Icons.language),
              title: const Text('English'),
              onTap: () async {
                await updateAppLanguage(const Locale('en'));
                if (!mounted) return;
                Navigator.pop(context);
                setState(() {});
              },
            ),
            ListTile(
              leading: const Icon(Icons.language),
              title: const Text('Hindi (हिंदी)'),
              onTap: () async {
                await updateAppLanguage(const Locale('hi'));
                if (!mounted) return;
                Navigator.pop(context);
                setState(() {});
              },
            ),
            ListTile(
              leading: const Icon(Icons.language),
              title: const Text('Marathi (मराठी)'),
              onTap: () async {
                await updateAppLanguage(const Locale('mr'));
                if (!mounted) return;
                Navigator.pop(context);
                setState(() {});
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: const Color(0xFFF0F7FF),

      // 📍 SIDEBAR (DRAWER)
      drawer: Drawer(
        child: StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance.collection('users').doc(user?.email).snapshots(),
          builder: (context, snapshot) {
            String name = "Store Manager";
            String email = user?.email ?? "";
            String phone = "No Phone Provided";
            String profilePic = "";

            if (snapshot.hasData && snapshot.data!.exists) {
              var data = snapshot.data!.data() as Map<String, dynamic>;
              name = data['name'] ?? "Store Manager";
              phone = data['phone'] ?? "No Phone Provided";
              profilePic = data['profileImage'] ?? "";
            }

            return Column(
              children: [
                UserAccountsDrawerHeader(
                  decoration: const BoxDecoration(color: Colors.lightBlue),
                  currentAccountPicture: CircleAvatar(
                    backgroundColor: Colors.white,
                    backgroundImage: profilePic.isNotEmpty ? NetworkImage(profilePic) : null,
                    child: profilePic.isEmpty ? const Icon(Icons.person, color: Colors.lightBlue, size: 40) : null,
                  ),
                  accountName: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                  accountEmail: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(email),
                      Text(phone, style: const TextStyle(fontSize: 12, color: Colors.white70)),
                    ],
                  ),
                  onDetailsPressed: () {
                    Navigator.push(context, MaterialPageRoute(builder: (context) => const EditProfileScreen()));
                  },
                ),
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      _drawerItem(Icons.dashboard_outlined, AppTranslations.translate(context, 'dashboard'), () => Navigator.pop(context)),
                      _drawerItem(Icons.inventory_2_outlined, AppTranslations.translate(context, 'my_inventory'), () {
                        Navigator.push(context, MaterialPageRoute(builder: (context) => const InventoryScreen()));
                      }),
                      _drawerItem(Icons.edit_note_outlined, AppTranslations.translate(context, 'edit_profile'), () {
                        Navigator.push(context, MaterialPageRoute(builder: (context) => const EditProfileScreen()));
                      }),
                      _drawerItem(Icons.translate_rounded, AppTranslations.translate(context, 'change_language'), () => _showLanguagePicker()),
                    ],
                  ),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.logout, color: Colors.red),
                  title: Text(AppTranslations.translate(context, 'logout'), style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                  onTap: _confirmLogout,
                ),
                const SizedBox(height: 10),
              ],
            );
          },
        ),
      ),

      body: Column(
        children: [
          // 📍 CUSTOM HEADER
          Container(
            padding: const EdgeInsets.only(top: 50, left: 20, right: 20, bottom: 20),
            decoration: const BoxDecoration(
              color: Colors.lightBlue,
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(30),
                bottomRight: Radius.circular(30),
              ),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.menu, color: Colors.white, size: 30),
                      onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                    ),
                    Text(AppTranslations.translate(context, 'my_store'), style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                    const Icon(Icons.shopping_cart_outlined, color: Colors.white, size: 30),
                  ],
                ),
                const SizedBox(height: 20),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(AppTranslations.translate(context, 'grow_your_business'), style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                      Text(AppTranslations.translate(context, 'manage_stock_orders'), style: const TextStyle(color: Colors.white70, fontSize: 14)),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 15),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(30)),
                  child: TextField(
                    decoration: InputDecoration(
                      hintText: AppTranslations.translate(context, 'search_products_orders'),
                      border: InputBorder.none,
                      icon: const Icon(Icons.search, color: Colors.grey),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 📍 DASHBOARD BODY
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                Text(AppTranslations.translate(context, 'welcome_back'), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                const SizedBox(height: 20),

                  // ONLY PENDING ORDERS TILE (TOTAL SALES REMOVED)
                  _buildStatTile(AppTranslations.translate(context, 'pending_orders'), "12", Colors.orange),

                  const SizedBox(height: 30),
                  Text(AppTranslations.translate(context, 'quick_actions'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 15),

                  // 📍 BOX STRUCTURE GRID FOR ACTIONS
                  GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: 2,
                    crossAxisSpacing: 15,
                    mainAxisSpacing: 15,
                    childAspectRatio: 1.1,
                    children: [
                      // 1. My Inventory
                      _buildActionBox(Icons.inventory_2_outlined, AppTranslations.translate(context, 'my_inventory'), Colors.green.shade100, () {
                        Navigator.push(context, MaterialPageRoute(builder: (context) => const InventoryScreen()));
                      }),

                      // 2. Sales Analytics
                      _buildActionBox(Icons.analytics_outlined, AppTranslations.translate(context, 'sales_analytics'), Colors.purple.shade100, () {
                        Navigator.push(context, MaterialPageRoute(builder: (context) => const StoreSalesScreen()));
                      }),

                      // 3. Customer Enquiries
                      _buildActionBox(Icons.question_answer_outlined, AppTranslations.translate(context, 'customer_enquiries'), Colors.orange.shade100, () {
                        Navigator.push(context, MaterialPageRoute(builder: (context) => const CustomerEnquiryScreen()));
                      }),

                      // 4. Store Settings
                      _buildActionBox(Icons.settings_outlined, AppTranslations.translate(context, 'store_settings'), Colors.blue.shade100, () {
                        Navigator.push(context, MaterialPageRoute(builder: (context) => const StoreSettingsScreen()));
                      }),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),

      floatingActionButton: FloatingActionButton(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const AddProductScreen())),
        backgroundColor: Colors.lightBlue,
        shape: const CircleBorder(),
        child: const Icon(Icons.add, color: Colors.white, size: 30),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,

      bottomNavigationBar: BottomAppBar(
        shape: const CircularNotchedRectangle(),
        notchMargin: 8.0,
        color: Colors.lightBlue,
        child: Container(
          height: 60,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _navItem(Icons.assignment_outlined, AppTranslations.translate(context, 'orders'), () => Navigator.push(context, MaterialPageRoute(builder: (context) => const OrderScreen()))),
              _navItem(Icons.chat_bubble_outline_rounded, AppTranslations.translate(context, 'chat'), () => Navigator.push(context, MaterialPageRoute(builder: (context) => const ChatScreen()))),
              const SizedBox(width: 40),
              _navItem(Icons.analytics_outlined, AppTranslations.translate(context, 'sales'), () => Navigator.push(context, MaterialPageRoute(builder: (context) => const StoreSalesScreen()))),
              _navItem(Icons.settings_outlined, AppTranslations.translate(context, 'tools'), () => Navigator.push(context, MaterialPageRoute(builder: (context) => const ToolsScreen()))),
            ],
          ),
        ),
      ),
    );
  }

  // 📦 BOX STRUCTURE UI HELPER
  Widget _buildActionBox(IconData icon, String title, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 5))],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              child: Icon(icon, color: Colors.blueGrey, size: 28),
            ),
            const SizedBox(height: 12),
            Text(title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          ],
        ),
      ),
    );
  }

  Widget _buildStatTile(String label, String value, Color color) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 14, color: Colors.black54)),
              Text(value, style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: color)),
            ],
          ),
          Icon(Icons.trending_up, color: color, size: 30),
        ],
      ),
    );
  }

  Widget _drawerItem(IconData icon, String title, VoidCallback onTap) {
    return ListTile(leading: Icon(icon), title: Text(title), onTap: onTap);
  }

  Widget _navItem(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: Colors.white, size: 22),
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 10)),
        ],
      ),
    );
  }
}