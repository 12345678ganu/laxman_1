import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AddProductScreen extends StatefulWidget {
  const AddProductScreen({super.key});

  @override
  State<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends State<AddProductScreen> {
  final _formKey = GlobalKey<FormState>();
  static const int _maxExtraImages = 3;
  static const int _maxFirestoreImagePayloadBytes = 850 * 1024;

  // Controllers
  final _nameController = TextEditingController();
  final _priceController = TextEditingController();
  final _descController = TextEditingController();
  final _stockController = TextEditingController();

  // 📍 Delivery & Requirements Controllers
  final _rangeController = TextEditingController();
  final _deliveryChargeController = TextEditingController();
  bool _isDeliveryAvailable = false;

  // Selection Variables
  String _selectedCategory = 'Fertilizer';
  String _selectedType = 'Organic';
  String _selectedUnit = 'kg';

  // Image Variables
  File? _mainImage;
  String? _base64MainImage;
  final List<String> _base64ExtraImages = [];
  final ImagePicker _picker = ImagePicker();

  bool _isLoading = false;

  final List<String> _categories = ['Liquide', 'Fertilizer', 'other'];
  final List<String> _types = ['Organic', 'Chemical', 'Seeds', 'Tools'];
  final List<String> _units = ['kg', 'Quantity'];

  void _showSnackBar(String message, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message), backgroundColor: color));
  }

  int _currentImagePayloadBytes({
    String? mainImageOverride,
    List<String>? extraImagesOverride,
  }) {
    final mainImage = mainImageOverride ?? _base64MainImage ?? '';
    final extraImages = extraImagesOverride ?? _base64ExtraImages;
    return mainImage.length +
        extraImages.fold<int>(0, (total, image) => total + image.length);
  }

  bool _hasRoomForImage(String encodedImage) {
    return _currentImagePayloadBytes() + encodedImage.length <=
        _maxFirestoreImagePayloadBytes;
  }

  // 📸 1. Capture Main Photo
  Future<void> _captureMainImage() async {
    final XFile? photo = await _picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 25,
      maxWidth: 800,
      maxHeight: 800,
    );
    if (photo != null) {
      final bytes = await photo.readAsBytes();
      final encodedImage = base64Encode(bytes);
      final payloadBytes = _currentImagePayloadBytes(
        mainImageOverride: encodedImage,
      );

      if (payloadBytes > _maxFirestoreImagePayloadBytes) {
        _showSnackBar(
          "Photo is still too large. Please retake it from a little farther away.",
          Colors.red,
        );
        return;
      }

      setState(() {
        _mainImage = File(photo.path);
        _base64MainImage = encodedImage;
      });
    }
  }

  // 🖼️ 2. Pick Extra Photos
  Future<void> _pickGalleryImages() async {
    if (_base64ExtraImages.length >= _maxExtraImages) {
      _showSnackBar(
        "You can add up to $_maxExtraImages extra photos.",
        Colors.orange,
      );
      return;
    }

    final List<XFile> images = await _picker.pickMultiImage(
      imageQuality: 25,
      maxWidth: 800,
      maxHeight: 800,
    );
    if (images.isNotEmpty) {
      var addedCount = 0;
      for (var img in images) {
        if (_base64ExtraImages.length >= _maxExtraImages) break;

        final bytes = await img.readAsBytes();
        final encodedImage = base64Encode(bytes);
        if (!_hasRoomForImage(encodedImage)) {
          _showSnackBar(
            "Some photos were skipped because the product data became too large.",
            Colors.orange,
          );
          break;
        }

        _base64ExtraImages.add(encodedImage);
        addedCount++;
      }
      if (addedCount > 0) setState(() {});
    }
  }

  // 📍 3. Fetch Live Location
  Future<Position> _determinePosition() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return Future.error('Location services are disabled.');

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return Future.error('Location permissions denied');
      }
    }
    return await Geolocator.getCurrentPosition();
  }

  // 🚀 4. FIXED Save Logic
  void _saveProduct() async {
    final user = FirebaseAuth.instance.currentUser;

    if (_base64MainImage == null) {
      _showSnackBar("Please capture a product photo!", Colors.red);
      return;
    }

    if (_formKey.currentState!.validate()) {
      setState(() => _isLoading = true);

      try {
        if (_currentImagePayloadBytes() > _maxFirestoreImagePayloadBytes) {
          throw "Product photos are too large. Please remove extra photos and try again.";
        }

        Position position = await _determinePosition();

        // Safe conversion of inputs to numbers
        double price = double.tryParse(_priceController.text.trim()) ?? 0.0;
        int stock = int.tryParse(_stockController.text.trim()) ?? 0;
        double dCharge =
            double.tryParse(_deliveryChargeController.text.trim()) ?? 0.0;
        double dRange = double.tryParse(_rangeController.text.trim()) ?? 0.0;

        await FirebaseFirestore.instance.collection('products').add({
          'name': _nameController.text.trim(),
          'price': price,
          'description': _descController.text.trim(),
          'stock': stock,
          'unit': _selectedUnit,
          'type': _selectedType,
          'category': _selectedCategory,
          'storeEmail':
              user?.email ?? "Unknown Store", // Crucial for Cart logic
          'storeName': user?.displayName ?? "AgriMarket Partner",

          // 📍 Delivery Logic Fixed
          'isDeliveryAvailable': _isDeliveryAvailable,
          'deliveryPrice': _isDeliveryAvailable ? dCharge : 0.0,
          'deliveryRange': _isDeliveryAvailable ? dRange : 0.0,
          'fulfillmentType': _isDeliveryAvailable
              ? "Delivery & Pickup"
              : "Self-Pickup Only",

          'storeLocation': GeoPoint(position.latitude, position.longitude),
          'image': _base64MainImage,
          'images': _base64ExtraImages,
          'timestamp': FieldValue.serverTimestamp(),
          'status': 'In Stock',
        });

        if (mounted) {
          _showSnackBar("Product Added Successfully!", Colors.green);
          Navigator.pop(context);
        }
      } catch (e) {
        _showSnackBar("Error: ${e.toString()}", Colors.red);
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F7FF),
      appBar: AppBar(
        title: const Text(
          "Add New Product",
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.blue.shade700,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20.0),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Product Photos",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.blueGrey,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        GestureDetector(
                          onTap: _captureMainImage,
                          child: Container(
                            height: 85,
                            width: 85,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(
                                color: _mainImage == null
                                    ? Colors.blue.shade200
                                    : Colors.blue.shade700,
                                width: 2,
                              ),
                            ),
                            child: _mainImage == null
                                ? const Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.camera_alt,
                                        color: Colors.blue,
                                      ),
                                      Text(
                                        "Capture",
                                        style: TextStyle(fontSize: 10),
                                      ),
                                    ],
                                  )
                                : ClipRRect(
                                    borderRadius: BorderRadius.circular(13),
                                    child: Image.file(
                                      _mainImage!,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(width: 15),
                        GestureDetector(
                          onTap: _pickGalleryImages,
                          child: Container(
                            height: 85,
                            width: 85,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(color: Colors.blue.shade100),
                            ),
                            child: const Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.photo_library, color: Colors.blue),
                                Text(
                                  "Add More",
                                  style: TextStyle(fontSize: 10),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 25),
                    _buildTextField(
                      "Product Name",
                      _nameController,
                      Icons.inventory_2,
                    ),

                    const SizedBox(height: 15),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: _buildTextField(
                            "Stock Amount",
                            _stockController,
                            Icons.reorder,
                            isNumber: true,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 1,
                          child: _buildDropdown(
                            "Unit",
                            _selectedUnit,
                            _units,
                            (val) => setState(() => _selectedUnit = val!),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 15),
                    Row(
                      children: [
                        Expanded(
                          child: _buildTextField(
                            "Price (Rs)",
                            _priceController,
                            Icons.payments,
                            isNumber: true,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildDropdown(
                            "Type",
                            _selectedType,
                            _types,
                            (val) => setState(() => _selectedType = val!),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 15),
                    _buildDropdown(
                      "Choose Category",
                      _selectedCategory,
                      _categories,
                      (val) => setState(() => _selectedCategory = val!),
                    ),

                    const SizedBox(height: 15),
                    _buildTextField(
                      "Description",
                      _descController,
                      Icons.description,
                      maxLines: 3,
                    ),

                    const SizedBox(height: 25),
                    const Divider(),

                    // 📍 DELIVERY TOGGLE SECTION
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: SwitchListTile(
                        title: const Text(
                          "Is Delivery Available?",
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.blueGrey,
                          ),
                        ),
                        subtitle: Text(
                          _isDeliveryAvailable
                              ? "Home Delivery + Pickup"
                              : "Self-Pickup Only",
                          style: const TextStyle(fontSize: 12),
                        ),
                        value: _isDeliveryAvailable,
                        activeThumbColor: Colors.blue.shade700,
                        onChanged: (bool value) {
                          setState(() {
                            _isDeliveryAvailable = value;
                          });
                        },
                        secondary: Icon(
                          Icons.delivery_dining,
                          color: _isDeliveryAvailable
                              ? Colors.blue.shade700
                              : Colors.grey,
                        ),
                      ),
                    ),

                    // 📍 CONDITIONAL DELIVERY FIELDS
                    if (_isDeliveryAvailable) ...[
                      const SizedBox(height: 15),
                      Row(
                        children: [
                          Expanded(
                            child: _buildTextField(
                              "Delivery Fee (Rs)",
                              _deliveryChargeController,
                              Icons.add_shopping_cart,
                              isNumber: true,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _buildTextField(
                              "Max Range (km)",
                              _rangeController,
                              Icons.map,
                              isNumber: true,
                            ),
                          ),
                        ],
                      ),
                      const Padding(
                        padding: EdgeInsets.only(top: 8, left: 5),
                        child: Text(
                          "* Delivery will be calculated from your live store location.",
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.blue,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 40),
                    SizedBox(
                      width: double.infinity,
                      height: 60,
                      child: ElevatedButton(
                        onPressed: _saveProduct,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue.shade700,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                          ),
                          elevation: 5,
                        ),
                        child: const Text(
                          "SAVE PRODUCT",
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildTextField(
    String label,
    TextEditingController controller,
    IconData icon, {
    bool isNumber = false,
    int maxLines = 1,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.blueGrey,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 5),
        TextFormField(
          controller: controller,
          maxLines: maxLines,
          keyboardType: isNumber ? TextInputType.number : TextInputType.text,
          validator: (value) => value!.isEmpty ? "Required" : null,
          decoration: InputDecoration(
            prefixIcon: Icon(icon, color: Colors.blue.shade700, size: 20),
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(15),
              borderSide: BorderSide.none,
            ),
            contentPadding: const EdgeInsets.symmetric(
              vertical: 15,
              horizontal: 15,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDropdown(
    String label,
    String value,
    List<String> items,
    Function(String?) onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.blueGrey,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 5),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(15),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              isExpanded: true,
              items: items
                  .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                  .toList(),
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }
}
