import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:io';
import 'dart:convert';
import '../translations.dart';

class RegistrationScreen extends StatefulWidget {
  final String role;
  const RegistrationScreen({super.key, required this.role});

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final _formKey = GlobalKey<FormState>();

  // 📍 Image variables
  File? _image;
  String? _base64Image; // Profile Photo

  File? _storeImage;
  String? _base64StoreImage; // Store Photo (New)

  bool _isLoading = false;
  bool _obscurePassword = true;

  final _nameController = TextEditingController();
  final _storeNameController = TextEditingController(); // 📍 Added Store Name Controller
  final _mobileController = TextEditingController();
  final _emailController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _addressController = TextEditingController();
  final _otherFarmTypeController = TextEditingController();

  String _selectedFarmType = 'Pure Organic';
  bool _showOtherField = false;
  double? _latitude;
  double? _longitude;
  bool _isFetchingLocation = false;

  // 📍 Updated to handle both Profile and Store images
  Future<void> _pickImage({required bool isStoreImage}) async {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library, color: Colors.blue),
              title: const Text('Gallery'),
              onTap: () => _processImage(ImageSource.gallery, isStoreImage),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt, color: Colors.green),
              title: const Text('Camera'),
              onTap: () => _processImage(ImageSource.camera, isStoreImage),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _processImage(ImageSource source, bool isStoreImage) async {
    Navigator.pop(context);
    final pickedFile = await ImagePicker().pickImage(
      source: source,
      imageQuality: 20,
      maxWidth: 400,
    );

    if (pickedFile != null) {
      final bytes = await pickedFile.readAsBytes();
      setState(() {
        if (isStoreImage) {
          _storeImage = File(pickedFile.path);
          _base64StoreImage = base64Encode(bytes);
        } else {
          _image = File(pickedFile.path);
          _base64Image = base64Encode(bytes);
        }
      });
    }
  }

  Future<void> _getLiveLocation() async {
    setState(() => _isFetchingLocation = true);
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) throw Exception("Location services are disabled.");

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);

      setState(() {
        _latitude = position.latitude;
        _longitude = position.longitude;
        _isFetchingLocation = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Location Captured!")));
    } catch (e) {
      setState(() => _isFetchingLocation = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
    }
  }

  Future<void> _handleRegister() async {
    if (!_formKey.currentState!.validate()) return;

    // Validate Profile Photo
    if (_base64Image == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppTranslations.translate(context, 'photo_required'))));
      return;
    }

    // Validate Store Photo for Stores
    if (widget.role == 'store' && _base64StoreImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Store Photo is Required")));
      return;
    }

    setState(() => _isLoading = true);
    try {
      String email = _emailController.text.trim().isEmpty
          ? "${_usernameController.text.trim()}@krishimarket.com"
          : _emailController.text.trim();
      String password = _passwordController.text.trim();

      UserCredential userCredential = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(email: email, password: password);

      String uid = userCredential.user!.uid;

      Map<String, dynamic> userData = {
        'uid': uid,
        'name': _nameController.text.trim(),
        'phone': _mobileController.text.trim(),
        'email': email,
        'username': _usernameController.text.trim(),
        'role': widget.role,
        'address': _addressController.text.trim(),
        'imageUrl': _base64Image, // Profile Photo
        'latitude': _latitude,
        'longitude': _longitude,
        'createdAt': FieldValue.serverTimestamp(),
      };

      // 📍 Logic for Store Specific Data
      if (widget.role == 'store') {
        userData['storeName'] = _storeNameController.text.trim();
        userData['storeImageUrl'] = _base64StoreImage;
      }

      if (widget.role == 'farmer') {
        userData['farmType'] = _showOtherField ? _otherFarmTypeController.text.trim() : _selectedFarmType;
      }

      await FirebaseFirestore.instance.collection('users').doc(email).set(userData);

      // 📍 AUTO JOIN GROUPS LOGIC
      // Mapping your local role string to the logic requirement
      String roleForGroups = 'Customer';
      if(widget.role == 'farmer') roleForGroups = 'Farmer';
      if(widget.role == 'store') roleForGroups = 'StoreOwner';

      await autoJoinGroups(uid, roleForGroups);

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('saved_email', email);
      await prefs.setString('saved_password', password);

      if (!mounted) return;

      Navigator.pushNamedAndRemoveUntil(
        context,
        '/login',
            (route) => false,
        arguments: widget.role,
      );

    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const Color primaryGreen = Color(0xFF4A6D41);
    final Color themeColor = widget.role == 'farmer' ? primaryGreen
        : widget.role == 'store' ? Colors.blue.shade800 : Colors.orange.shade800;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text("${AppTranslations.translate(context, 'register')} (${AppTranslations.translate(context, widget.role)})",
            style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.transparent, elevation: 0,
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 25),
            child: Form(
              key: _formKey,
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  // PROFILE PHOTO PICKER
                  GestureDetector(
                    onTap: () => _pickImage(isStoreImage: false),
                    child: CircleAvatar(
                      radius: 55, backgroundColor: Colors.grey.shade200,
                      backgroundImage: _image != null ? FileImage(_image!) : null,
                      child: _image == null ? Icon(Icons.camera_alt, color: themeColor, size: 35) : null,
                    ),
                  ),
                  const Text("Profile Photo", style: TextStyle(fontSize: 12, color: Colors.grey)),
                  const SizedBox(height: 30),

                  // 📍 STORE NAME FIELD (Conditional)
                  if (widget.role == 'store')
                    _buildField(_storeNameController, "Store Name", Icons.storefront, themeColor),

                  _buildField(_nameController, AppTranslations.translate(context, 'full name'), Icons.person, themeColor),

                  _buildField(_mobileController, AppTranslations.translate(context, 'mobile number'), Icons.phone, themeColor,
                    isNumber: true,
                    limit: 10,
                    validator: (val) => (val == null || val.length != 10) ? "Enter exactly 10 digits" : null,
                  ),

                  _buildField(_emailController, AppTranslations.translate(context, 'email'), Icons.email, themeColor, isRequired: false),

                  if (widget.role == 'farmer') ...[
                    _buildFarmTypeDropdown(themeColor),
                    if (_showOtherField)
                      _buildField(_otherFarmTypeController, "Specify Farm Type", Icons.edit_note, themeColor),
                  ],

                  _buildField(_passwordController, AppTranslations.translate(context, 'password'), Icons.lock, themeColor, isPassword: true),
                  _buildField(_addressController, AppTranslations.translate(context, 'address'), Icons.location_on, themeColor),

                  _buildLocationTile(themeColor),

                  // 📍 STORE PHOTO PICKER (Conditional)
                  if (widget.role == 'store') ...[
                    const SizedBox(height: 10),
                    GestureDetector(
                      onTap: () => _pickImage(isStoreImage: true),
                      child: Container(
                        height: 150,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey.shade300),
                          image: _storeImage != null ? DecorationImage(image: FileImage(_storeImage!), fit: BoxFit.cover) : null,
                        ),
                        child: _storeImage == null
                            ? Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.add_a_photo, color: themeColor, size: 40),
                            const SizedBox(height: 10),
                            const Text("Upload Store Front Photo", style: TextStyle(fontWeight: FontWeight.bold)),
                          ],
                        )
                            : null,
                      ),
                    ),
                  ],

                  const SizedBox(height: 30),
                  ElevatedButton(
                    onPressed: _isLoading ? null : _handleRegister,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: themeColor, minimumSize: const Size(double.infinity, 60),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: _isLoading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text("REGISTER", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ),
                  const SizedBox(height: 30),
                ],
              ),
            ),
          ),
          if (_isLoading)
            Container(
              color: Colors.black.withOpacity(0.5),
              child: const Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }

  Widget _buildField(TextEditingController controller, String hint, IconData icon, Color color,
      {bool isPassword = false, bool isRequired = true, bool isNumber = false, int? limit, String? Function(String?)? validator}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: TextFormField(
        controller: controller,
        obscureText: (isPassword && _obscurePassword),
        keyboardType: isNumber ? TextInputType.number : TextInputType.text,
        inputFormatters: limit != null ? [LengthLimitingTextInputFormatter(limit), FilteringTextInputFormatter.digitsOnly] : [],
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        validator: validator ?? (value) => (isRequired && (value == null || value.isEmpty)) ? "Required" : null,
        decoration: InputDecoration(
          hintText: hint, prefixIcon: Icon(icon, color: color),
          filled: true, fillColor: const Color(0xFFF8F8F8),
          suffixIcon: isPassword ? IconButton(icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility), onPressed: () => setState(() => _obscurePassword = !_obscurePassword)) : null,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade300)),
        ),
      ),
    );
  }

  Widget _buildFarmTypeDropdown(Color themeColor) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: DropdownButtonFormField<String>(
        value: _selectedFarmType,
        decoration: InputDecoration(prefixIcon: Icon(Icons.agriculture, color: themeColor), filled: true, fillColor: const Color(0xFFF8F8F8), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
        items: ['Pure Organic', 'Fertilizer Based', 'Other'].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
        onChanged: (v) => setState(() { _selectedFarmType = v!; _showOtherField = (v == 'Other'); }),
      ),
    );
  }

  Widget _buildLocationTile(Color themeColor) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Container(
        decoration: BoxDecoration(color: const Color(0xFFF8F8F8), borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.grey.shade300)),
        child: ListTile(
          leading: Icon(Icons.gps_fixed, color: themeColor),
          title: Text(widget.role == 'farmer' ? "Capture Farm Location" : "Capture Live Location",
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
          subtitle: Text(_latitude == null ? "Not Captured" : "Successful: ${_latitude!.toStringAsFixed(2)}, ${_longitude!.toStringAsFixed(2)}"),
          trailing: _isFetchingLocation ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)) : IconButton(icon: const Icon(Icons.add_location_alt), onPressed: _getLiveLocation),
        ),
      ),
    );
  }
}

// 📍 GLOBAL AUTO-JOIN FUNCTION
Future<void> autoJoinGroups(String uid, String role) async {
  final batch = FirebaseFirestore.instance.batch();

  // Define which groups each role belongs to
  List<String> groupsToJoin = ['global_all']; // Everyone joins global

  if (role == 'Customer') {
    groupsToJoin.add('community_customers');
  } else if (role == 'Farmer') {
    groupsToJoin.add('pro_farmers');
    groupsToJoin.add('market_farmers_customers');
    groupsToJoin.add('supply_farmers_stores');
  } else if (role == 'StoreOwner') {
    groupsToJoin.add('trade_store_owners');
    groupsToJoin.add('ecosystem_farmers_stores');
  }

  // Add the user to the 'members' array of each relevant group
  for (String groupId in groupsToJoin) {
    DocumentReference groupRef = FirebaseFirestore.instance.collection('groups').doc(groupId);
    batch.set(groupRef, {
      'members': FieldValue.arrayUnion([uid])
    }, SetOptions(merge: true));
  }

  await batch.commit();
}