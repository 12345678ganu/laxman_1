import 'package:flutter/material.dart';

class ToolsScreen extends StatelessWidget {
  const ToolsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAF7),
      appBar: AppBar(
        title: const Text("Farming Tools"),
        backgroundColor: const Color(0xFF4A6D41), // Agri Green
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Smart Assistance",
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const Text(
              "Tools to help you manage your farm better",
              style: TextStyle(color: Colors.grey, fontSize: 14),
            ),
            const SizedBox(height: 25),

            // 📍 TOOLS GRID
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              crossAxisSpacing: 15,
              mainAxisSpacing: 15,
              childAspectRatio: 0.9,
              children: [
                _buildToolCard(
                  context,
                  Icons.calculate_outlined,
                  "Fertilizer\nCalculator",
                  "Calculate NPK needs",
                  Colors.green.shade100,
                      () {
                    // Logic for calculator
                  },
                ),
                _buildToolCard(
                  context,
                  Icons.wb_sunny_outlined,
                  "Weather\nForecast",
                  "Real-time updates",
                  Colors.orange.shade100,
                      () {
                    // Logic for weather
                  },
                ),
                _buildToolCard(
                  context,
                  Icons.camera_alt_outlined,
                  "Disease\nDetection",
                  "Scan your crops",
                  Colors.blue.shade100,
                      () {
                    // Logic for AI Scanner
                  },
                ),
                _buildToolCard(
                  context,
                  Icons.calendar_month_outlined,
                  "Crop\nCalendar",
                  "Sowing & Harvest",
                  Colors.purple.shade100,
                      () {
                    // Logic for calendar
                  },
                ),
                _buildToolCard(
                  context,
                  Icons.analytics_outlined,
                  "Market\nPrices",
                  "Live Mandi rates",
                  Colors.yellow.shade100,
                      () {
                    // Logic for price tracking
                  },
                ),
                _buildToolCard(
                  context,
                  Icons.help_outline,
                  "Agri\nExpert",
                  "Talk to specialists",
                  Colors.teal.shade100,
                      () {
                    // Logic for consultation
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // 📍 TOOL CARD COMPONENT
  Widget _buildToolCard(BuildContext context, IconData icon, String title, String sub, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, 5),
            )
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: Colors.black87, size: 28),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, height: 1.2),
            ),
            const SizedBox(height: 4),
            Text(
              sub,
              style: const TextStyle(fontSize: 11, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}