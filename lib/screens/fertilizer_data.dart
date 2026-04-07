// 📍 lib/data/fertilizer_data.dart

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

class FertilizerStore {
  // 📍 UPDATE THIS LIST TO UPDATE YOUR STORE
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