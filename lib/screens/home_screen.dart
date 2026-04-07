import 'dart:convert' show json;
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';

// 📍 Standard Project Imports
import '../main.dart';
import '../translations.dart';
import 'add_product_screen.dart';
import 'inventory_screen.dart';
import 'market_prices_screen.dart';
import 'profile_screen.dart';
import 'edit_profile_screen.dart';
import 'login_selection_screen.dart';
import 'sales_screen.dart';
import 'orders_screen.dart';
import 'expense_tracker_screen.dart';
import 'farmer_reviews_screen.dart';
import '../customer/customer_market_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool isDarkMode = false;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _searchController = TextEditingController();

  // Weather State Variables
  String _temp = "--";
  String _condition = "Loading...";
  String _windSpeed = "0";
  String _rainProb = "0";
  String? _location;
  bool _isDay = true;
  bool _isLoadingWeather = false;
  List<dynamic> _weeklyForecast = [];

  final List<String> _allSuggestions = [
    'Sales', 'Orders', 'Expenses', 'Live Crops', 'Inventory', 'Market Prices', 'Add Crop'
  ];

  @override
  void initState() {
    super.initState();
    _loadThemeSettings();
    _loadCachedWeather();
    _fetchWeather();
  }

  Future<void> _loadCachedWeather() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _temp = prefs.getString('last_temp') ?? "--";
      _condition = prefs.getString('last_condition') ?? "Syncing...";
      _location = prefs.getString('last_loc') ?? "My Farm";
    });
  }

  Future<void> _fetchWeather() async {
    if (_isLoadingWeather) return;
    setState(() => _isLoadingWeather = true);

    try {
      Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);

      final url = 'https://api.open-meteo.com/v1/forecast?latitude=${position.latitude}&longitude=${position.longitude}&current_weather=true&daily=weathercode,temperature_2m_max,temperature_2m_min,precipitation_probability_max&timezone=auto';

      final response = await http.get(Uri.parse(url));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final current = data['current_weather'];
        final daily = data['daily'];

        final prefs = await SharedPreferences.getInstance();
        prefs.setString('last_temp', current['temperature'].round().toString());
        prefs.setString('last_condition', _getWeatherCondition(current['weathercode']));

        setState(() {
          _temp = current['temperature'].round().toString();
          _windSpeed = current['windspeed'].toString();
          _isDay = current['is_day'] == 1;
          _condition = _getWeatherCondition(current['weathercode']);
          _location = "Agri Zone";
          _weeklyForecast = List.generate(7, (i) => {
            'day': daily['time'][i],
            'max': daily['temperature_2m_max'][i],
            'min': daily['temperature_2m_min'][i],
            'rain': daily['precipitation_probability_max'][i],
            'code': daily['weathercode'][i],
          });
          _isLoadingWeather = false;
        });
      }
    } catch (e) {
      setState(() => _isLoadingWeather = false);
    }
  }

  String _getWeatherCondition(int code) {
    if (code == 0) return "Clear Sky";
    if (code <= 3) return "Partly Cloudy";
    if (code <= 67) return "Rainy";
    if (code >= 80) return "Thunderstorm";
    return "Clear Sky";
  }

  Future<void> _handleRefresh() async {
    await _fetchWeather();
    setState(() {});
  }

  Future<void> _loadThemeSettings() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => isDarkMode = prefs.getBool('isDarkMode') ?? false);
  }

  Future<void> _toggleTheme() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      isDarkMode = !isDarkMode;
      prefs.setBool('isDarkMode', isDarkMode);
    });
  }

  void _smoothNavigate(Widget screen) {
    Navigator.push(context, PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 400),
      pageBuilder: (context, anim, secAnim) => screen,
      transitionsBuilder: (context, anim, secAnim, child) => FadeTransition(opacity: anim, child: child),
    ));
  }

  void _performGlobalSearch(String query) {
    if (query.isEmpty) return;
    _searchController.clear();
    String q = query.toLowerCase();
    if (q.contains('sale')) _smoothNavigate(const SalesScreen());
    else if (q.contains('order')) _smoothNavigate(const FarmerOrdersScreen());
    else if (q.contains('expense')) _smoothNavigate(const ExpenseTrackerScreen());
    else if (q.contains('crop')) _smoothNavigate(const InventoryScreen(products: []));
  }

  // 📍 FIX: Restored missing Logout Dialog logic
  Future<void> _showLogoutDialog() async {
    return showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(AppTranslations.translate(context, 'logout')),
        content: const Text("Are you sure you want to log out?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
              Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (c) => const LoginSelectionScreen()), (route) => false);
            },
            child: const Text("Logout"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: const Color(0xFFF8FAF7),
      resizeToAvoidBottomInset: false,
      endDrawer: _buildProfessionalSidebar(),
      body: RefreshIndicator(
        color: const Color(0xFF4A6D41),
        onRefresh: _handleRefresh,
        child: Stack(
          children: [
            Column(
              children: [
                _buildModernGreenHeader(),
                Expanded(
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    child: Column(
                      children: [
                        _buildEnhancedWeatherCard(),
                        const SizedBox(height: 10),
                        _buildBigStoreTile(),
                        const SizedBox(height: 20),
                        _buildBigCropsTile(),
                        const SizedBox(height: 140),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            _buildFarmerBottomNav(),
          ],
        ),
      ),
    );
  }

  Widget _buildModernGreenHeader() {
    return Container(
      padding: const EdgeInsets.only(top: 50, left: 20, right: 20, bottom: 25),
      decoration: const BoxDecoration(
        color: Color(0xFF4A6D41),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(35)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("Hello Farmers,", style: TextStyle(color: Colors.white70, fontSize: 14)),
                  Text("AgriMarket Dashboard", style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                ],
              ),
              GestureDetector(
                onTap: () => _scaffoldKey.currentState?.openEndDrawer(),
                child: const CircleAvatar(
                  radius: 20, backgroundColor: Colors.white,
                  child: Icon(Icons.menu_open_rounded, color: Color(0xFF4A6D41)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Autocomplete<String>(
            optionsBuilder: (val) => val.text.isEmpty ? const Iterable.empty() : _allSuggestions.where((opt) => opt.toLowerCase().contains(val.text.toLowerCase())),
            onSelected: _performGlobalSearch,
            fieldViewBuilder: (ctx, ctrl, focus, onSub) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 15),
              decoration: BoxDecoration(color: Colors.white.withOpacity(0.15), borderRadius: BorderRadius.circular(15)),
              child: TextField(
                controller: ctrl, focusNode: focus, onSubmitted: _performGlobalSearch,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(hintText: "Search tasks...", hintStyle: TextStyle(color: Colors.white60), border: InputBorder.none, icon: Icon(Icons.search, color: Colors.white70)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEnhancedWeatherCard() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
      padding: const EdgeInsets.all(18),
      height: 210,
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: _isDay ? [const Color(0xFF56CCF2), const Color(0xFF2F80ED)] : [const Color(0xFF141E30), const Color(0xFF243B55)]),
        borderRadius: BorderRadius.circular(25),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 15)],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_location ?? "Detecting...", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
                Text(DateFormat('EEEE, dd MMM').format(DateTime.now()), style: const TextStyle(color: Colors.white70, fontSize: 10)),
              ]),
              IconButton(icon: Icon(_isLoadingWeather ? Icons.sync : Icons.refresh, color: Colors.white, size: 20), onPressed: _fetchWeather),
            ],
          ),
          Row(
            children: [
              Text("$_temp°", style: const TextStyle(fontSize: 38, fontWeight: FontWeight.bold, color: Colors.white)),
              const SizedBox(width: 12),
              Text(_condition, style: const TextStyle(color: Colors.white, fontSize: 14)),
              const Spacer(),
              Icon(_isDay ? Icons.wb_sunny : Icons.nightlight_round, color: Colors.orange, size: 30),
            ],
          ),
          const Spacer(),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _weeklyForecast.isEmpty
                  ? [const Text("Fetching forecast...", style: TextStyle(color: Colors.white60, fontSize: 10))]
                  : _weeklyForecast.map((day) => GestureDetector(
                onTap: () => _showWeatherDetails(day),
                child: Container(
                  margin: const EdgeInsets.only(right: 15),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: Colors.white.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                  child: Column(children: [
                    Text(DateFormat('E').format(DateTime.parse(day['day'])), style: const TextStyle(color: Colors.white, fontSize: 9)),
                    const Icon(Icons.cloud_outlined, color: Colors.white, size: 14),
                    Text("${day['max'].round()}°", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 10)),
                  ]),
                ),
              )).toList(),
            ),
          )
        ],
      ),
    );
  }

  void _showWeatherDetails(dynamic dayData) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(25),
        decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(35))),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text("Forecast for ${DateFormat('dd MMMM').format(DateTime.parse(dayData['day']))}", style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _detailCol("High", "${dayData['max']}°", Icons.arrow_upward, Colors.red),
                _detailCol("Low", "${dayData['min']}°", Icons.arrow_downward, Colors.blue),
                _detailCol("Rain", "${dayData['rain']}%", Icons.umbrella, Colors.cyan),
              ],
            ),
            const SizedBox(height: 30),
            const Text("Agri-Tip: Best time for irrigation based on rain probability.", style: TextStyle(fontStyle: FontStyle.italic, color: Colors.grey, fontSize: 12)),
          ],
        ),
      ),
    );
  }

  Widget _detailCol(String lab, String val, IconData icon, Color col) {
    return Column(children: [
      Icon(icon, color: col),
      const SizedBox(height: 5),
      Text(lab, style: const TextStyle(color: Colors.grey, fontSize: 12)),
      Text(val, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
    ]);
  }

  Widget _buildBigStoreTile() {
    return GestureDetector(
      onTap: () => _smoothNavigate(const FertilizerStoreScreen()),
      child: Container(
        height: 180, width: double.infinity, margin: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(30), image: const DecorationImage(image: NetworkImage("https://images.unsplash.com/photo-1628352081506-83c43123ed6d?q=80&w=800"), fit: BoxFit.cover)),
        child: Container(
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(30), gradient: LinearGradient(begin: Alignment.bottomCenter, colors: [Colors.black.withOpacity(0.7), Colors.transparent])),
          padding: const EdgeInsets.all(20),
          child: const Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text("FERTILIZER STORE", style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
            Text("Mixed NPK, Organic & Liquid Supplies", style: TextStyle(color: Colors.white70, fontSize: 14)),
          ]),
        ),
      ),
    );
  }

  Widget _buildBigCropsTile() {
    final user = FirebaseAuth.instance.currentUser;
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('products').where('farmerId', isEqualTo: user?.uid).snapshots(),
      builder: (context, snapshot) {
        int low = snapshot.hasData ? snapshot.data!.docs.where((doc) => (double.tryParse(doc['quantity'].toString()) ?? 0) < 10).length : 0;
        return GestureDetector(
          onTap: () => _smoothNavigate(const InventoryScreen(products: [])),
          child: Container(
            height: 180, width: double.infinity, margin: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(30), image: const DecorationImage(image: NetworkImage("https://images.unsplash.com/photo-1610348725531-843dff563e2c?q=80&w=800"), fit: BoxFit.cover)),
            child: Container(
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(30), gradient: LinearGradient(begin: Alignment.bottomCenter, colors: [const Color(0xFF4A6D41).withOpacity(0.8), Colors.transparent])),
              padding: const EdgeInsets.all(20),
              child: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  const Text("LIVE CROPS", style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
                  if (low > 0) Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(10)), child: Text("$low LOW", style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold))),
                ]),
                const Text("Monitor fruits, veggies & growth", style: TextStyle(color: Colors.white70, fontSize: 14)),
              ]),
            ),
          ),
        );
      },
    );
  }

  Widget _buildFarmerBottomNav() {
    return Positioned(
      bottom: MediaQuery.of(context).viewInsets.bottom > 0 ? -100 : 0,
      left: 0, right: 0,
      child: Container(
        height: 110, padding: const EdgeInsets.only(bottom: 10),
        child: Stack(alignment: Alignment.bottomCenter, children: [
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 15, vertical: 20), height: 75,
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(40), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.12), blurRadius: 30)]),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              _navItem(Icons.account_balance_wallet_rounded, "EXPENSES", const ExpenseTrackerScreen()),
              _navItem(Icons.analytics_rounded, "SALES", const SalesScreen()),
              const SizedBox(width: 65),
              _navItem(Icons.add_box_rounded, "ADD CROP", const AddProductScreen()),
              _navItem(Icons.list_alt_rounded, "ORDERS", const FarmerOrdersScreen()),
            ]),
          ),
          Positioned(bottom: 45, child: GestureDetector(onTap: _showFeatureMenu, child: Container(height: 65, width: 65, decoration: BoxDecoration(color: const Color(0xFF4A6D41), shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 5), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.3), blurRadius: 12)]), child: const Icon(Icons.grid_view_rounded, color: Colors.white, size: 26)))),
        ]),
      ),
    );
  }

  Widget _navItem(IconData icon, String lab, Widget target) => InkWell(onTap: () => _smoothNavigate(target), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(icon, color: const Color(0xFF4A6D41), size: 24), const SizedBox(height: 4), Text(lab, style: const TextStyle(fontSize: 7, fontWeight: FontWeight.w900, color: Color(0xFF4A6D41)))]));

  Widget _buildProfessionalSidebar() {
    final user = FirebaseAuth.instance.currentUser;
    return Drawer(
      backgroundColor: const Color(0xFFF8FAF7),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.horizontal(left: Radius.circular(35))),
      child: Column(
        children: [
          // --- PROFILE HEADER SECTION ---
          GestureDetector(
            onTap: () {
              Navigator.pop(context);
              _smoothNavigate(const ProfileScreen(role: 'farmer'));
            },
            child: Container(
              padding: const EdgeInsets.only(top: 60, left: 20, right: 20, bottom: 30),
              decoration: const BoxDecoration(
                color: Color(0xFF4A6D41),
                borderRadius: BorderRadius.only(bottomLeft: Radius.circular(40)),
              ),
              child: Row(
                children: [
                  const CircleAvatar(
                      radius: 30,
                      backgroundColor: Colors.white,
                      child: Icon(Icons.person, size: 35, color: Color(0xFF4A6D41))),
                  const SizedBox(width: 15),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text("Active Farmer",
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 18)),
                        Text(user?.email ?? "farmer@agri.com",
                            style: const TextStyle(color: Colors.white70, fontSize: 12),
                            overflow: TextOverflow.ellipsis),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // --- MAIN SCROLLABLE CONTENT ---
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 15),
              children: [
                // 1. Edit Profile
                _sidebarItem(Icons.edit_note_rounded, "Edit Profile", onTap: () {
                  Navigator.pop(context);
                  _smoothNavigate(const EditProfileScreen(role: 'farmer',));
                }),

                // 2. Interactive Calendar
                _sidebarItem(Icons.calendar_month_rounded, "Farm Calendar", onTap: () async {
                  final DateTime? picked = await showDatePicker(
                    context: context,
                    initialDate: DateTime.now(),
                    firstDate: DateTime(2024),
                    lastDate: DateTime(2030),

                    builder: (context, child) {
                      return Theme(
                        data: Theme.of(context).copyWith(
                          colorScheme: const ColorScheme.light(primary: Color(0xFF4A6D41)),
                        ),
                        child: child!,
                      );
                    },
                  );
                  if (picked != null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text("Selected: ${DateFormat('dd MMM yyyy').format(picked)}")));
                  }
                }),

                // 3. Language Selection
                _sidebarItem(Icons.translate_rounded, "Change Language", onTap: () {
                  _showLanguagePicker();
                }),

                // 4. Notifications
                _sidebarItem(Icons.notifications_active_outlined, "Notifications", onTap: () {
                  // Link to your notification list screen
                }),

                // 5. Farmer Chat Section
                _sidebarItem(Icons.chat_bubble_outline_rounded, "Expert Chat", onTap: () {
                  // Link to Firebase Chat or Support
                }),

                // 6. Settings
                _sidebarItem(Icons.settings_suggest_outlined, "Settings", onTap: () {
                  // Link to General Settings
                }),

                const Divider(height: 30, thickness: 1, indent: 10, endIndent: 10),

                // 7. Dark Mode Toggle
                _sidebarItem(Icons.dark_mode_outlined, "Dark Mode",
                    trailing: Switch(
                        value: isDarkMode,
                        activeColor: const Color(0xFF4A6D41),
                        onChanged: (v) => _toggleTheme())),

                // --- RETAINED: ENTER STORE ---
                Container(
                  margin: const EdgeInsets.symmetric(vertical: 5),
                  decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(15)),
                  child: _sidebarItem(Icons.storefront_rounded, "ENTER STORE",
                      color: Colors.orange, onTap: () {
                        Navigator.pushReplacement(context,
                            MaterialPageRoute(builder: (c) => const CustomerMarketScreen()));
                      }),
                ),
              ],
            ),
          ),

          // --- RETAINED: LOGOUT ---
          Padding(
            padding: const EdgeInsets.all(20),
            child: ListTile(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              tileColor: Colors.red.withOpacity(0.1),
              leading: const Icon(Icons.logout, color: Colors.red),
              title: const Text("Logout",
                  style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
              onTap: _showLogoutDialog,
            ),
          ),
        ],
      ),
    );
  }

// 📍 Helper for Language Picker
  void _showLanguagePicker() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text("Select Language", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 15),
            ListTile(title: const Text("English"), leading: const Icon(Icons.language), onTap: () => Navigator.pop(context)),
            ListTile(title: const Text("Hindi (हिंदी)"), leading: const Icon(Icons.language), onTap: () => Navigator.pop(context)),
            ListTile(title: const Text("Marathi (मराठी)"), leading: const Icon(Icons.language), onTap: () => Navigator.pop(context)),
          ],
        ),
      ),
    );
  }

  Widget _sidebarItem(IconData icon, String lab, {Widget? trailing, Color color = const Color(0xFF4A6D41), VoidCallback? onTap}) => ListTile(leading: Icon(icon, color: color), title: Text(lab, style: TextStyle(color: color, fontWeight: FontWeight.w600)), trailing: trailing, onTap: onTap);

  void _showFeatureMenu() {
    showModalBottomSheet(context: context, backgroundColor: Colors.transparent, builder: (ctx) => Container(padding: const EdgeInsets.all(30), decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(35))), child: GridView.count(shrinkWrap: true, crossAxisCount: 3, children: [_featureIcon(Icons.inventory_2_outlined, 'Inventory', const InventoryScreen(products: [])), _featureIcon(Icons.currency_rupee, 'Market', const MarketPricesScreen()), _featureIcon(Icons.star_outline, 'Reviews', const FarmerReviewsScreen())])));
  }

  Widget _featureIcon(IconData icon, String lab, Widget target) => InkWell(onTap: () { Navigator.pop(context); _smoothNavigate(target); }, child: Column(children: [CircleAvatar(radius: 25, backgroundColor: const Color(0xFF4A6D41).withOpacity(0.1), child: Icon(icon, color: const Color(0xFF4A6D41))), const SizedBox(height: 8), Text(lab, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold))]));
}

class FertilizerStoreScreen extends StatelessWidget {
  const FertilizerStoreScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Agri Store"), backgroundColor: const Color(0xFF4A6D41)),
      body: ListView(padding: const EdgeInsets.all(20), children: const [
        Text("Shop by Category", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        SizedBox(height: 20),
        Card(child: ListTile(leading: Icon(Icons.science), title: Text("Chemical Fertilizers (NPK)"), trailing: Icon(Icons.chevron_right))),
        Card(child: ListTile(leading: Icon(Icons.eco), title: Text("Organic Compost"), trailing: Icon(Icons.chevron_right))),
      ]),
    );
  }
}