import 'dart:convert' show json;
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';

// 📍 Standard Project Imports
import 'package:laxman_1/farmershop/fertilizer_store.dart';
import 'package:laxman_1/screens/messenger_screen.dart';
import '../main.dart';
import '../translations.dart';
import 'add_crop_screen.dart';
import 'inventory_screen.dart';
import 'login_screen.dart';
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
// 1. Add this variable at the top of your _HomeScreenState to store events
// 📍 REAL-TIME 2026 HINDU FESTIVAL DATABASE
final Map<String, List<Map<String, String>>> _hinduPanchang2026 = {
  // --- JANUARY ---
  "2026-01-03": [{"title": "Pausha Purnima", "time": "Full Day", "type": "Purnima"}],
  "2026-01-14": [{"title": "Makar Sankranti", "time": "All Day", "type": "Festival"}, {"title": "Shattila Ekadashi", "time": "Upwas", "type": "Ekadashi"}],

  // --- MARCH (Gudi Padwa) ---
  "2026-03-04": [{"title": "Holi (Dhulivandan)", "time": "All Day", "type": "Festival"}],
  "2026-03-19": [{"title": "Gudi Padwa", "time": "Pratipada", "type": "New Year"}, {"title": "Chaitra Navratri", "time": "Day 1", "type": "Festival"}],
  "2026-03-26": [{"title": "Ram Navami", "time": "Madhyahna", "type": "Festival"}],

  // --- APRIL ---
  "2026-04-02": [{"title": "Hanuman Jayanti", "time": "Purnima", "type": "Festival"}],
  "2026-04-13": [{"title": "Varuthini Ekadashi", "time": "Upwas", "type": "Ekadashi"}],
  "2026-04-19": [{"title": "Akshaya Tritiya", "time": "Shubh Muhurat", "type": "Festival"}],

  // --- SEPTEMBER (Ganesh Chaturthi) ---
  "2026-09-14": [{"title": "Ganesh Chaturthi", "time": "Sthapana", "type": "Festival"}],
  "2026-09-25": [{"title": "Anant Chaturdashi", "time": "Visarjan", "type": "Festival"}],

  // --- NOVEMBER (Diwali) ---
  "2026-11-06": [{"title": "Dhanteras", "time": "Shubh", "type": "Diwali"}],
  "2026-11-08": [{"title": "Laxmi Pujan", "time": "Evening", "type": "Diwali"}],
  "2026-11-10": [{"title": "Bali Pratipada (Padwa)", "time": "Morning", "type": "Diwali"}],
  "2026-11-11": [{"title": "Bhai Dooj", "time": "All Day", "type": "Diwali"}],
};

class _HomeScreenState extends State<HomeScreen> {
  Widget _menuItem(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF4A6D41).withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: const Color(0xFF4A6D41), size: 28),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: Colors.black87,
            ),
          ),
        ],
      ),
    );
  }
  bool isDarkMode = false;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _searchController = TextEditingController();
  Timer? _timer;

  // Weather State Variables
  String _temp = "--";
  String _condition = "Loading...";
  String _windSpeed = "0";
  String _rainProb = "0";

  String _location = "Detecting...";
  bool _isDay = true;
  bool _isLoadingWeather = false;
  List<Map<String, dynamic>> _weeklyForecast = [];

  final List<String> _allSuggestions = [
    'Sales', 'Orders', 'Expenses', 'Live Crops', 'Inventory', 'Market Prices', 'Add Crop'
  ];

  @override
  void initState() {
    super.initState();
    _loadThemeSettings();
    _loadCachedWeather();
    _fetchWeather();

    // Refresh the visible clock periodically without rebuilding the whole
    // screen every second.
    _timer = Timer.periodic(const Duration(seconds: 30), (timer) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<bool> _handleLocationPermission() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Location services are disabled.')));
      }
      return false;
    }
    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return false;
      }
    }
    if (permission == LocationPermission.deniedForever) {
      return false;
    }
    return true;
  }

  Future<void> _loadCachedWeather() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _temp = prefs.getString('last_temp') ?? "--";
      _condition = prefs.getString('last_condition') ?? "Syncing...";
      _windSpeed = prefs.getString('last_wind') ?? "0";
      _rainProb = prefs.getString('last_rain') ?? "0";
      _location = prefs.getString('last_loc') ?? "My Farm";
    });
  }

  Future<void> _fetchWeather([String? currentlocation]) async {
    if (_isLoadingWeather) return;

    // 1. Permission Check
    bool hasPermission = await _handleLocationPermission();
    if (!hasPermission) {
      if (!mounted) return;
      setState(() {
        _condition = "Permission Denied";
        _isLoadingWeather = false;
      });
      return;
    }

    setState(() => _isLoadingWeather = true);

    try {
      // 2. Get Position with a Timeout (prevents infinite loading)
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 10), // 📍 If it takes >10s, it triggers catch block
      );
      List<Placemark> placemarks = await placemarkFromCoordinates(
          position.latitude,
          position.longitude
      );

      String areaName = "";
      if (placemarks.isNotEmpty) {
        Placemark place = placemarks[0];
        // subLocality is your local area/neighborhood, locality is the city
        String subLocality = place.subLocality ?? "";
        String locality = place.locality ?? "";

        areaName = subLocality.isNotEmpty ? "$subLocality, $locality" : locality;
      }

      final url = 'https://api.open-meteo.com/v1/forecast'
          '?latitude=${position.latitude}'
          '&longitude=${position.longitude}'
          '&current=temperature_2m,weather_code,is_day,wind_speed_10m,relative_humidity_2m,apparent_temperature'
          '&hourly=temperature_2m,apparent_temperature,relative_humidity_2m,precipitation_probability,precipitation,wind_speed_10m,wind_direction_10m,uv_index,cloud_cover,weather_code'
          '&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,precipitation_sum,uv_index_max'
          '&forecast_days=7'
          '&timezone=auto';

      final response = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final current = data['current'];
        final hourly = data['hourly'];
        final daily = data['daily'];
        final List<dynamic> hourlyTimes = (hourly['time'] as List<dynamic>? ?? []);
        final List<dynamic> hourlyRain = (hourly['precipitation_probability'] as List<dynamic>? ?? []);
        final List<dynamic> dailyTimes = (daily['time'] as List<dynamic>? ?? []);
        final List<dynamic> dailyMaxTemps =
            (daily['temperature_2m_max'] as List<dynamic>? ?? []);
        final List<dynamic> dailyMinTemps =
            (daily['temperature_2m_min'] as List<dynamic>? ?? []);
        final List<dynamic> dailyRainProbabilities =
            (daily['precipitation_probability_max'] as List<dynamic>? ?? []);
        final List<dynamic> dailyCodes =
            (daily['weather_code'] as List<dynamic>? ?? []);
        final List<dynamic> dailyRainAmounts =
            (daily['precipitation_sum'] as List<dynamic>? ?? []);
        final List<dynamic> dailyUvIndexes =
            (daily['uv_index_max'] as List<dynamic>? ?? []);
        final String currentTime = current['time']?.toString() ?? '';
        final int currentHourIndex = hourlyTimes.indexOf(currentTime);
        final dynamic currentRainValue = currentHourIndex >= 0 && currentHourIndex < hourlyRain.length
            ? hourlyRain[currentHourIndex]
            : hourlyRain.isNotEmpty
                ? hourlyRain.first
                : 0;

        // 4. Save to SharedPreferences for Offline usage
        final prefs = await SharedPreferences.getInstance();
        final String currentTemp = _formatTemperature(current['temperature_2m']);
        final String currentCondition = _getWeatherCondition((current['weather_code'] as num?)?.toInt() ?? 0);
        final String currentWind = _formatWholeNumber(current['wind_speed_10m']);
        final String currentRain = _formatWholeNumber(currentRainValue);

        prefs.setString('last_temp', currentTemp);
        prefs.setString('last_condition', currentCondition);
        prefs.setString('last_wind', currentWind);
        prefs.setString('last_rain', currentRain);
        prefs.setString('last_loc', currentlocation ?? "Unknown Location");

        final int forecastCount = [
          dailyTimes.length,
          dailyMaxTemps.length,
          dailyMinTemps.length,
          dailyRainProbabilities.length,
          dailyCodes.length,
          dailyRainAmounts.length,
          dailyUvIndexes.length,
        ].reduce(math.min);

        if (!mounted) return;
        setState(() {
          _temp = currentTemp;
          _windSpeed = currentWind;
          _rainProb = currentRain;
          _isDay = current['is_day'] == 1;
          _condition = currentCondition;
          _location = areaName.isNotEmpty ? areaName : "Unknown Location";

          // 5. Safe Forecast Generation
          _weeklyForecast = List.generate(forecastCount, (i) {
            final String dayKey = dailyTimes[i].toString();
            final int weatherCode = (dailyCodes[i] as num?)?.toInt() ?? 0;
            return {
              'day': dayKey,
              'max': dailyMaxTemps[i],
              'min': dailyMinTemps[i],
              'rain': dailyRainProbabilities[i],
              'rainAmount': dailyRainAmounts[i],
              'uvIndexMax': dailyUvIndexes[i],
              'code': weatherCode,
              'condition': _getWeatherCondition(weatherCode),
              'hours': _buildHourlyForecastForDay(dayKey, hourly),
            };
          });
          _isLoadingWeather = false;
        });
      } else {
        throw Exception("Server Error");
      }
    } catch (e) {
      debugPrint("WEATHER ERROR: $e");

      // 6. FALLBACK: Load last saved data if API or GPS fails
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _temp = prefs.getString('last_temp') ?? "--";
        _condition = prefs.getString('last_condition') ?? "Check Internet";
        _windSpeed = prefs.getString('last_wind') ?? "0";
        _rainProb = prefs.getString('last_rain') ?? "0";
        _location = prefs.getString('last_loc') ?? "My Farm";
        _isLoadingWeather = false;
      });
    }
  }

  String _formatTemperature(dynamic value) {
    if (value is num) return value.toStringAsFixed(1);

    final parsed = num.tryParse(value?.toString() ?? '');
    return parsed?.toStringAsFixed(1) ?? "--";
  }

  String _formatWholeNumber(dynamic value) {
    if (value is num) return value.round().toString();

    final parsed = num.tryParse(value?.toString() ?? '');
    return parsed?.round().toString() ?? "0";
  }

  String _formatWindDirection(dynamic value) {
    final double? degrees = value is num
        ? value.toDouble()
        : double.tryParse(value?.toString() ?? '');
    if (degrees == null) return "--";

    const directions = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];
    final int index = (((degrees % 360) / 45).round()) % directions.length;
    return directions[index];
  }

  List<Map<String, dynamic>> _buildHourlyForecastForDay(
    String dayKey,
    Map<String, dynamic> hourly,
  ) {
    final List<dynamic> times = (hourly['time'] as List<dynamic>? ?? []);
    final List<dynamic> temperatures =
        (hourly['temperature_2m'] as List<dynamic>? ?? []);
    final List<dynamic> feelsLike =
        (hourly['apparent_temperature'] as List<dynamic>? ?? []);
    final List<dynamic> humidity =
        (hourly['relative_humidity_2m'] as List<dynamic>? ?? []);
    final List<dynamic> rainChance =
        (hourly['precipitation_probability'] as List<dynamic>? ?? []);
    final List<dynamic> rainAmount =
        (hourly['precipitation'] as List<dynamic>? ?? []);
    final List<dynamic> windSpeed =
        (hourly['wind_speed_10m'] as List<dynamic>? ?? []);
    final List<dynamic> windDirection =
        (hourly['wind_direction_10m'] as List<dynamic>? ?? []);
    final List<dynamic> uvIndex = (hourly['uv_index'] as List<dynamic>? ?? []);
    final List<dynamic> cloudCover =
        (hourly['cloud_cover'] as List<dynamic>? ?? []);
    final List<dynamic> weatherCodes =
        (hourly['weather_code'] as List<dynamic>? ?? []);

    final List<Map<String, dynamic>> hourlyForecast = [];

    for (int index = 0; index < times.length; index++) {
      final String timestamp = times[index].toString();
      if (!timestamp.startsWith(dayKey)) continue;

      final int weatherCode = (index < weatherCodes.length
              ? weatherCodes[index] as num?
              : null)
              ?.toInt() ??
          0;

      hourlyForecast.add({
        'time': timestamp,
        'temperature': index < temperatures.length ? temperatures[index] : null,
        'apparentTemperature':
            index < feelsLike.length ? feelsLike[index] : null,
        'humidity': index < humidity.length ? humidity[index] : null,
        'rainProbability':
            index < rainChance.length ? rainChance[index] : null,
        'rainAmount': index < rainAmount.length ? rainAmount[index] : null,
        'windSpeed': index < windSpeed.length ? windSpeed[index] : null,
        'windDirection':
            index < windDirection.length ? _formatWindDirection(windDirection[index]) : "--",
        'uvIndex': index < uvIndex.length ? uvIndex[index] : null,
        'cloudCover': index < cloudCover.length ? cloudCover[index] : null,
        'code': weatherCode,
        'condition': _getWeatherCondition(weatherCode),
      });
    }

    return hourlyForecast;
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
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => screen),
    );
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

  Future<void> _showLogoutDialog() async {
    return showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(AppTranslations.translate(context, 'logout')),
        content: Text(AppTranslations.translate(context, 'logout_account_confirm')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(AppTranslations.translate(context, 'cancel'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
              if (mounted) {
                Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (c) => const LoginSelectionScreen()), (route) => false);
              }
            },
            child: Text(AppTranslations.translate(context, 'logout')),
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
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.push(context, MaterialPageRoute(builder: (context) => const AddProductScreen()));
        },
        backgroundColor: const Color(0xFF2196F3),
        shape: const CircleBorder(),
        child: const Icon(Icons.add, color: Colors.white, size: 30),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,

      bottomNavigationBar: _buildFarmerBottomNav(),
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
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: _isDay ? [const Color(0xFF56CCF2), const Color(0xFF2F80ED)] : [const Color(0xFF141E30), const Color(0xFF243B55)]),
        borderRadius: BorderRadius.circular(25),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 15)],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_location ?? "Detecting...", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
                    Text(DateFormat('EEEE, dd MMM • hh:mm a').format(DateTime.now()), style: const TextStyle(color: Colors.white70, fontSize: 10)),
                  ],
                ),
              ),
              IconButton(icon: Icon(_isLoadingWeather ? Icons.sync : Icons.refresh, color: Colors.white, size: 20), onPressed: _fetchWeather),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text("$_temp°C", style: const TextStyle(fontSize: 34, fontWeight: FontWeight.bold, color: Colors.white)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _condition,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                ),
              ),
              const SizedBox(width: 8),
              Icon(_isDay ? Icons.wb_sunny : Icons.nightlight_round, color: Colors.orange, size: 30),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _weatherMetric(Icons.air, "Wind", "$_windSpeed km/h")),
              const SizedBox(width: 10),
              Expanded(child: _weatherMetric(Icons.umbrella, "Rain", "$_rainProb%")),
            ],
          ),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _weeklyForecast.isEmpty
                  ? [const Text("Fetching forecast...", style: TextStyle(color: Colors.white60, fontSize: 10))]
                  : _weeklyForecast.map(_buildForecastDayChip).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildForecastDayChip(Map<String, dynamic> day) {
    final DateTime? forecastDate = DateTime.tryParse(day['day']?.toString() ?? '');
    final int weatherCode = (day['code'] as num?)?.toInt() ?? 0;

    return GestureDetector(
      onTap: () => _showWeatherDetails(day),
      child: Container(
        width: 80,
        margin: const EdgeInsets.only(right: 12),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.12),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withOpacity(0.08)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              forecastDate == null ? '--' : DateFormat('E').format(forecastDate),
              style: const TextStyle(color: Colors.white, fontSize: 11),
            ),
            const SizedBox(height: 6),
            Icon(_weatherIconForCode(weatherCode), color: Colors.white, size: 18),
            const SizedBox(height: 6),
            Text(
              "${_formatWholeNumber(day['max'])}° / ${_formatWholeNumber(day['min'])}°",
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showWeatherDetails(Map<String, dynamic> dayData) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _WeatherDetailsSheet(dayData: dayData),
    );
  }

  Widget _weatherMetric(IconData icon, String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, color: Colors.white, size: 16),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: Colors.white70, fontSize: 10)),
              Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
            ],
          ),
        ],
      ),
    );
  }

  // 📍 Add this to your Home Screen Widget List
  Widget _buildBigStoreTile() {
    return GestureDetector(
      // 📍 This line handles the jump to fertilizer_store.dart
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const FertilizerStoreScreen()),
        );
      },

      child: Container(
        height: 180,
        width: double.infinity,
        margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          image: const DecorationImage(
              image: NetworkImage("https://img.freepik.com/premium-photo/gardener-chooses-liquid-fertilizer-shop_926199-2283914.jpg"),
              fit: BoxFit.cover
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 10,
              offset: const Offset(0, 5),
            )
          ],
        ),
        child: Container(
          decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(30),
              gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [
                    Colors.black.withOpacity(0.8),
                    Colors.black.withOpacity(0.1)
                  ]
              )
          ),
          padding: const EdgeInsets.all(20),
          child: const Column(
            mainAxisAlignment: MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                  "FERTILIZER STORE",
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.1
                  )
              ),
              Text(
                  "Mixed NPK, Organic & Liquid Supplies",
                  style: TextStyle(color: Colors.white70, fontSize: 14)
              ),
            ],
          ),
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
    // Helper function defined inside to fix "undefined" errors
    Widget navItem(IconData icon, String label, VoidCallback onTap) {
      return InkWell(
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Colors.white, size: 24),
            Text(label, style: const TextStyle(color: Colors.white, fontSize: 10)),
          ],
        ),
      );
    }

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
            navItem(Icons.pie_chart_outline_rounded, "Expenses", () {
              Navigator.push(context, MaterialPageRoute(builder: (context) => const ExpenseTrackerScreen()));
            }),
            navItem(Icons.chat_bubble_outline_rounded, "Chat", () {
              Navigator.push(context, MaterialPageRoute(builder: (context) => const MessengerScreen(userRole: 'farmer',)));
            }),
            const SizedBox(width: 40), // Space for Floating Button
            navItem(Icons.build_outlined, "Tools", () {
              _showFeatureMenu();
            }),
            navItem(Icons.assignment_outlined, "Orders", () {
              Navigator.push(context, MaterialPageRoute(builder: (context) => const FarmerOrdersScreen()));
            }),
          ],
        ),
      ),
    );
  }

// Helper for the nav items to keep the code clean
  Widget _navItem(IconData icon, String label, int index, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 24),
          Text(label, style: const TextStyle(color: Colors.white, fontSize: 10)),
        ],
      ),
    );
  }



  // 1. Add this variable at the top of your _HomeScreenState class
  Map<String, List<Map<String, String>>> _farmEvents = {
    "2026-04-14": [{"title": "Harvest Festival", "time": "09:00 AM", "type": "Festival"}],
  };

  Widget _buildProfessionalSidebar() {
    final user = FirebaseAuth.instance.currentUser;

    return Drawer(
      backgroundColor: const Color(0xFFF8FAF7),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.horizontal(left: Radius.circular(35))),
      child: Column(
        children: [
          // --- 1. DYNAMIC PROFILE HEADER ---
          StreamBuilder<DocumentSnapshot>(
            stream: FirebaseFirestore.instance.collection('users').doc(user?.uid).snapshots(),
            builder: (context, snapshot) {
              String name = "Active Farmer";
              String? photoUrl;
              if (snapshot.hasData && snapshot.data!.exists) {
                var data = snapshot.data!.data() as Map<String, dynamic>;
                name = data['name'] ?? "Active Farmer";
                photoUrl = data['profilePhoto'];
              }

              return GestureDetector(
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
                      CircleAvatar(
                        radius: 30,
                        backgroundColor: Colors.white,
                        backgroundImage: photoUrl != null ? NetworkImage(photoUrl) : null,
                        child: photoUrl == null
                            ? const Icon(Icons.person, size: 35, color: Color(0xFF4A6D41))
                            : null,
                      ),
                      const SizedBox(width: 15),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
                            Text(user?.email ?? "farmer@agri.com", style: const TextStyle(color: Colors.white70, fontSize: 12), overflow: TextOverflow.ellipsis),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),

          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 15),
              children: [
                _sidebarItem(Icons.edit_note_rounded, AppTranslations.translate(context, 'edit_profile'), onTap: () {
                  Navigator.pop(context);
                  _smoothNavigate(const EditProfileScreen(role: 'farmer'));
                }),

                _sidebarItem(Icons.calendar_month_rounded, AppTranslations.translate(context, 'farm_calendar_events'), onTap: () {
                  Navigator.pop(context);
                  _showMahalaxmiCalendar();
                }),

                _sidebarItem(
                  Icons.translate_rounded,
                  AppTranslations.translate(context, 'change_language'),
                  onTap: () => _showLanguagePicker(),
                ),

                _sidebarItem(Icons.notifications_active_outlined, AppTranslations.translate(context, 'notifications'), onTap: () => _showNotificationSettings()),

                _sidebarItem(Icons.chat_bubble_outline_rounded, AppTranslations.translate(context, 'messenger'), onTap: () {
                  Navigator.pop(context); // Close the drawer first
                  _smoothNavigate(const MessengerScreen(userRole: 'farmer')); // Opens the new screen
                  }),

                _sidebarItem(Icons.settings_suggest_outlined, AppTranslations.translate(context, 'settings'), onTap: () => _showGeneralSettings()),

                const Divider(height: 30, thickness: 1, indent: 10, endIndent: 10),

                _sidebarItem(Icons.dark_mode_outlined, AppTranslations.translate(context, 'dark_mode'),
                    trailing: Switch(value: isDarkMode, activeColor: const Color(0xFF4A6D41), onChanged: (v) => _toggleTheme())),

                Container(
                  margin: const EdgeInsets.symmetric(vertical: 5),
                  decoration: BoxDecoration(color: Colors.orange.withOpacity(0.1), borderRadius: BorderRadius.circular(15)),
                  child: _sidebarItem(Icons.storefront_rounded, AppTranslations.translate(context, 'my_store'), color: Colors.orange, onTap: () {
                    Navigator.pushReplacement(context, MaterialPageRoute(builder: (c) => const CustomerMarketScreen()));
                  }),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(20),
            child: ListTile(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
              tileColor: Colors.red.withOpacity(0.1),
              leading: const Icon(Icons.logout, color: Colors.red),
              title: Text(AppTranslations.translate(context, 'logout'), style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
              onTap: _showLogoutDialog,
            ),
          ),
        ],
      ),
    );
  }

// --- 📍 FIXED MISSING METHODS ---

  void _showGeneralSettings() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
      builder: (context) => Container(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(AppTranslations.translate(context, 'app_settings'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 15),
            ListTile(leading: const Icon(Icons.person_outline), title: Text(AppTranslations.translate(context, 'account_settings')), onTap: () {}),
            ListTile(leading: const Icon(Icons.security), title: Text(AppTranslations.translate(context, 'privacy_security')), onTap: () {}),
            ListTile(leading: const Icon(Icons.help_outline), title: Text(AppTranslations.translate(context, 'help_support')), onTap: () {}),
          ],
        ),
      ),
    );
  }

  void _showNotificationSettings() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          padding: const EdgeInsets.all(25),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(AppTranslations.translate(context, 'notification_preferences'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 15),
              _notifToggle(AppTranslations.translate(context, 'new_orders'), true, setModalState),
              _notifToggle(AppTranslations.translate(context, 'messenger'), true, setModalState),
              _notifToggle(AppTranslations.translate(context, 'inventory_alerts'), true, setModalState),
              _notifToggle(AppTranslations.translate(context, 'expenses'), false, setModalState),
            ],
          ),
        ),
      ),
    );
  }

  Widget _notifToggle(String title, bool val, StateSetter setState) {
    return SwitchListTile(
      title: Text(title),
      value: val,
      activeColor: const Color(0xFF4A6D41),
      onChanged: (v) {
        setState(() => val = v);
      },
    );
  }



// --- 📍 MAHALAXMI CALENDAR IMPLEMENTATION ---

  void _showMahalaxmiCalendar() {
    DateTime selectedDate = DateTime.now();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          String dateKey = DateFormat('yyyy-MM-dd').format(selectedDate);

          // --- 📍 LOGIC: Merge Festivals + Personal Notes ---
          List<Map<String, String>> festivals = _hinduPanchang2026[dateKey] ?? [];
          List<Map<String, String>> myNotes = _farmEvents[dateKey] ?? [];
          List<Map<String, String>> allEvents = [...festivals, ...myNotes];

          return Container(
            height: MediaQuery.of(context).size.height * 0.9,
            decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(35))),
            child: Column(
              children: [
                const SizedBox(height: 15),
                Container(width: 50, height: 5, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(10))),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Text(AppTranslations.translate(context, 'farm_calendar_events'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF4A6D41))),
                ),

                // THE CALENDAR GRID
                Theme(
                  data: ThemeData(colorScheme: const ColorScheme.light(primary: Color(0xFF4A6D41))),
                  child: CalendarDatePicker(
                    initialDate: selectedDate,
                    firstDate: DateTime(2026, 1, 1),
                    lastDate: DateTime(2026, 12, 31),
                    onDateChanged: (date) => setModalState(() => selectedDate = date),
                  ),
                ),

                const Divider(),

                // EVENT LIST
                Expanded(
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(DateFormat('dd MMMM yyyy').format(selectedDate), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Color(0xFF4A6D41))),
                            IconButton(icon: const Icon(Icons.add_comment_rounded, color: Colors.orange), onPressed: () => _showAddNoteDialog(selectedDate, setModalState)),
                          ],
                        ),
                      ),
                      Expanded(
                        child: allEvents.isEmpty
                            ? Center(child: Text(AppTranslations.translate(context, 'no_festivals_notes'), style: const TextStyle(color: Colors.grey)))
                            : ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          itemCount: allEvents.length,
                          itemBuilder: (context, index) {
                            bool isFestival = festivals.contains(allEvents[index]);
                            return Card(
                              elevation: 0,
                              color: isFestival ? const Color(0xFFFFF8E1) : const Color(0xFFF1F8E9),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: isFestival ? Colors.orange.shade200 : Colors.green.shade100)),
                              child: ListTile(
                                leading: Icon(isFestival ? Icons.brightness_high_rounded : Icons.edit_note_rounded, color: isFestival ? Colors.orange : Colors.green),
                                title: Text(allEvents[index]['title']!, style: TextStyle(fontWeight: FontWeight.bold, color: isFestival ? Colors.brown : Colors.black87)),
                                subtitle: Text(allEvents[index]['time']!),
                                trailing: Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(color: isFestival ? Colors.orange : Colors.green, borderRadius: BorderRadius.circular(8)),
                                  child: Text(allEvents[index]['type']!, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showAddNoteDialog(DateTime date, StateSetter setModalState) {
    TextEditingController noteController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${AppTranslations.translate(context, 'add_note_for')} ${DateFormat('dd MMM').format(date)}'),
        content: TextField(controller: noteController, decoration: InputDecoration(hintText: AppTranslations.translate(context, 'enter_note_event'))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(AppTranslations.translate(context, 'cancel'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF4A6D41)),
            onPressed: () {
              String key = DateFormat('yyyy-MM-dd').format(date);
              setState(() {
                if (_farmEvents[key] == null) _farmEvents[key] = [];
                _farmEvents[key]!.add({"title": noteController.text, "time": "Just Now", "type": "Personal"});
              });
              setModalState(() {});
              Navigator.pop(context);
            },
            child: Text(AppTranslations.translate(context, 'save')),
          ),
        ],
      ),
    );
  }

  void _showLanguagePicker() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              AppTranslations.translate(context, 'select_language'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 15),
            _languageOptionTile("English", const Locale('en')),
            _languageOptionTile("Hindi (हिंदी)", const Locale('hi')),
            _languageOptionTile("Marathi (मराठी)", const Locale('mr')),
          ],
        ),
      ),
    );
  }

  Widget _languageOptionTile(String label, Locale locale) {
    final bool isSelected =
        languageNotifier.value.languageCode == locale.languageCode;

    return ListTile(
      leading: Icon(
        Icons.language,
        color: isSelected ? const Color(0xFF4A6D41) : Colors.grey,
      ),
      title: Text(
        label,
        style: TextStyle(
          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          color: isSelected ? const Color(0xFF4A6D41) : Colors.black87,
        ),
      ),
      trailing: isSelected
          ? const Icon(Icons.check_circle, color: Color(0xFF4A6D41))
          : null,
      onTap: () async {
        await updateAppLanguage(locale);
        if (!mounted) return;
        Navigator.pop(context);
        setState(() {});
      },
    );
  }

  Widget _sidebarItem(IconData icon, String lab, {Widget? trailing, Color color = const Color(0xFF4A6D41), VoidCallback? onTap}) => ListTile(leading: Icon(icon, color: color), title: Text(lab, style: TextStyle(color: color, fontWeight: FontWeight.w600)), trailing: trailing, onTap: onTap);

  void _showFeatureMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        ),
        padding: const EdgeInsets.all(20),
        child: GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          children: [
            _menuItem(Icons.trending_up, AppTranslations.translate(context, 'sales'), () => _smoothNavigate(const SalesScreen())),
            _menuItem(Icons.inventory_2_outlined, AppTranslations.translate(context, 'inventory'), () => _smoothNavigate(const InventoryScreen())),
            //_featureIcon(Icons.star_outline, 'Reviews', const FarmerReviewsScreen()),
            _menuItem(Icons.eco_outlined, AppTranslations.translate(context, 'market_prices'), () => _smoothNavigate(const MarketPricesScreen())),

            _menuItem(Icons.star_outline, "Reviews", () => _smoothNavigate(const FarmerReviewsScreen())),
          ],
        ),
      ),
    );
  }

  Widget _featureIcon(IconData icon, String lab, Widget target) => InkWell(onTap: () { Navigator.pop(context); _smoothNavigate(target); }, child: Column(children: [CircleAvatar(radius: 25, backgroundColor: const Color(0xFF4A6D41).withOpacity(0.1), child: Icon(icon, color: const Color(0xFF4A6D41))), const SizedBox(height: 8), Text(lab, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold))]));
}

class _WeatherDetailsSheet extends StatelessWidget {
  const _WeatherDetailsSheet({required this.dayData});

  final Map<String, dynamic> dayData;

  @override
  Widget build(BuildContext context) {
    final List<Map<String, dynamic>> hourlyForecast =
        ((dayData['hours'] as List<dynamic>? ?? const <dynamic>[])
            .map((hour) => Map<String, dynamic>.from(hour as Map))
            .toList());

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.88,
      minChildSize: 0.62,
      maxChildSize: 0.96,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
          ),
          child: ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Hourly Weather',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                _formatWeatherDate(dayData['day']),
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Detailed forecast with hourly temperature, wind, humidity, UV, and rain.',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
              ),
              const SizedBox(height: 20),
              LayoutBuilder(
                builder: (context, constraints) {
                  final double cardWidth = constraints.maxWidth < 340
                      ? constraints.maxWidth
                      : (constraints.maxWidth - 12) / 2;

                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      _WeatherMetricTile(
                        width: cardWidth,
                        icon: Icons.arrow_upward_rounded,
                        label: 'High',
                        value: '${_formatWeatherNumber(dayData["max"])}°C',
                      ),
                      _WeatherMetricTile(
                        width: cardWidth,
                        icon: Icons.arrow_downward_rounded,
                        label: 'Low',
                        value: '${_formatWeatherNumber(dayData["min"])}°C',
                      ),
                      _WeatherMetricTile(
                        width: cardWidth,
                        icon: Icons.water_drop_outlined,
                        label: 'Rain Chance',
                        value: '${_formatWeatherNumber(dayData["rain"])}%',
                      ),
                      _WeatherMetricTile(
                        width: cardWidth,
                        icon: Icons.grain_outlined,
                        label: 'Rain Amount',
                        value: _formatRainAmount(dayData["rainAmount"]),
                      ),
                      _WeatherMetricTile(
                        width: cardWidth,
                        icon: Icons.wb_sunny_outlined,
                        label: 'Peak UV',
                        value:
                            '${_uvRiskLabel(dayData["uvIndexMax"])} (${_formatWeatherNumber(dayData["uvIndexMax"], fractionDigits: 1)})',
                      ),
                      _WeatherMetricTile(
                        width: cardWidth,
                        icon: _weatherIconForCode(
                          (dayData['code'] as num?)?.toInt() ?? 0,
                        ),
                        label: 'Condition',
                        value: dayData['condition']?.toString() ?? '--',
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 22),
              Text(
                'Hourly Breakdown',
                style: TextStyle(
                  color: Colors.grey.shade900,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              if (hourlyForecast.isEmpty)
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7F9FC),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Text(
                    'Hourly forecast is not available for this day yet.',
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                )
              else
                ...hourlyForecast
                    .map((hour) => _HourlyWeatherTile(hourData: hour))
                    .toList(),
            ],
          ),
        );
      },
    );
  }
}

class _HourlyWeatherTile extends StatelessWidget {
  const _HourlyWeatherTile({required this.hourData});

  final Map<String, dynamic> hourData;

  @override
  Widget build(BuildContext context) {
    final int weatherCode = (hourData['code'] as num?)?.toInt() ?? 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          collapsedShape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          leading: CircleAvatar(
            radius: 22,
            backgroundColor: const Color(0xFFEAF4FF),
            child: Icon(
              _weatherIconForCode(weatherCode),
              color: const Color(0xFF2F80ED),
            ),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _formatWeatherTime(hourData['time']),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    '${_formatWeatherNumber(hourData["temperature"])}°',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Icon(
                    Icons.water_drop,
                    color: Color(0xFF39A6FF),
                    size: 18,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${_formatWeatherNumber(hourData["rainProbability"])}%',
                    style: TextStyle(
                      color: Colors.grey.shade700,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                hourData['condition']?.toString() ?? '--',
                style: TextStyle(color: Colors.grey.shade700, fontSize: 14),
              ),
            ],
          ),
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final double cardWidth = constraints.maxWidth < 340
                    ? constraints.maxWidth
                    : (constraints.maxWidth - 12) / 2;

                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _WeatherMetricTile(
                      width: cardWidth,
                      icon: Icons.thermostat_rounded,
                      label: 'Feels Like',
                      value:
                          '${_formatWeatherNumber(hourData["apparentTemperature"])}°C',
                    ),
                    _WeatherMetricTile(
                      width: cardWidth,
                      icon: Icons.air_rounded,
                      label: 'Wind',
                      value:
                          '${hourData["windDirection"] ?? "--"} ${_formatWeatherNumber(hourData["windSpeed"])} km/h',
                    ),
                    _WeatherMetricTile(
                      width: cardWidth,
                      icon: Icons.opacity_rounded,
                      label: 'Humidity',
                      value: '${_formatWeatherNumber(hourData["humidity"])}%',
                    ),
                    _WeatherMetricTile(
                      width: cardWidth,
                      icon: Icons.wb_sunny_outlined,
                      label: 'UV Index',
                      value:
                          '${_uvRiskLabel(hourData["uvIndex"])} (${_formatWeatherNumber(hourData["uvIndex"], fractionDigits: 1)})',
                    ),
                    _WeatherMetricTile(
                      width: cardWidth,
                      icon: Icons.cloud_queue_rounded,
                      label: 'Cloud Cover',
                      value: '${_formatWeatherNumber(hourData["cloudCover"])}%',
                    ),
                    _WeatherMetricTile(
                      width: cardWidth,
                      icon: Icons.grain_outlined,
                      label: 'Rain Amount',
                      value: _formatRainAmount(hourData["rainAmount"]),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _WeatherMetricTile extends StatelessWidget {
  const _WeatherMetricTile({
    required this.width,
    required this.icon,
    required this.label,
    required this.value,
  });

  final double width;
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFF7F9FC),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: Colors.grey.shade500, size: 20),
            const SizedBox(height: 10),
            Text(
              label,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
            ),
            const SizedBox(height: 6),
            Text(
              value,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

IconData _weatherIconForCode(int code) {
  if (code == 0) return Icons.wb_sunny_rounded;
  if (code <= 3) return Icons.cloud_rounded;
  if (code <= 67) return Icons.umbrella_rounded;
  if (code >= 80) return Icons.thunderstorm_rounded;
  return Icons.cloud_queue_rounded;
}

String _formatWeatherDate(dynamic value) {
  final DateTime? date = DateTime.tryParse(value?.toString() ?? '');
  if (date == null) return '--';
  return DateFormat('EEEE, d MMMM').format(date);
}

String _formatWeatherTime(dynamic value) {
  final DateTime? date = DateTime.tryParse(value?.toString() ?? '');
  if (date == null) return '--';
  return DateFormat('h:mm a').format(date);
}
 
String _formatWeatherNumber(
  dynamic value, {
  int fractionDigits = 0,
  String fallback = '--',
}) {
  final num? parsed = value is num ? value : num.tryParse(value?.toString() ?? '');
  if (parsed == null) return fallback;
  return fractionDigits == 0
      ? parsed.round().toString()
      : parsed.toStringAsFixed(fractionDigits);
}

String _formatRainAmount(dynamic value) {
  final num? parsed = value is num ? value : num.tryParse(value?.toString() ?? '');
  if (parsed == null) return '--';
  if (parsed == parsed.roundToDouble()) return '${parsed.round()} mm';
  return '${parsed.toStringAsFixed(1)} mm';
}

String _uvRiskLabel(dynamic value) {
  final num? parsed = value is num ? value : num.tryParse(value?.toString() ?? '');
  if (parsed == null) return '--';
  if (parsed < 3) return 'Low';
  if (parsed < 6) return 'Moderate';
  if (parsed < 8) return 'High';
  if (parsed < 11) return 'Very High';
  return 'Extreme';
}

