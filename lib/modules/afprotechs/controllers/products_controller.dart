import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../service/afprotech_api_service.dart';
import '../../../services/user_session.dart';

class ProductsController extends GetxController {
  // Unique identifier for debugging
  final String instanceId = DateTime.now().millisecondsSinceEpoch.toString();

  // Observable variables
  var allProducts = <Map<String, dynamic>>[].obs;
  var filteredProducts = <Map<String, dynamic>>[].obs;
  var isLoading = true.obs;
  var searchQuery = ''.obs;
  var selectedCategory = 'All'.obs;

  // Product details variables
  var selectedProduct = Rx<Map<String, dynamic>>({});
  var isFavorite = false.obs;
  var quantity = 1.obs;

  // Cart variables
  var cartItems = <Map<String, dynamic>>[].obs;

  // Favorites variables
  var favoriteItems = <Map<String, dynamic>>[].obs;

  // Orders variables
  var userOrders = <Map<String, dynamic>>[].obs;
  var isLoadingOrders = false.obs;

  @override
  void onInit() {
    super.onInit();
    // Ensure we start with 'All' category selected
    selectedCategory.value = 'All';
    loadFavorites();
    loadUserOrders();
  }

  @override
  void onReady() {
    super.onReady();
    loadProducts();
  }

  // Get the favorites key for the current user
  String get _favoritesKey => 'favorites_${UserSession.studentId ?? 'guest'}';

  // Load favorites from SharedPreferences
  Future<void> loadFavorites() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final favoritesJson = prefs.getString(_favoritesKey);

      if (favoritesJson != null) {
        final List<dynamic> favoritesList = json.decode(favoritesJson);
        favoriteItems.value = favoritesList.cast<Map<String, dynamic>>();
      }
    } catch (e) {
      // Error loading favorites - will use empty list
    }
  }

  // Save favorites to SharedPreferences
  Future<void> saveFavorites() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final favoritesJson = json.encode(favoriteItems.toList());
      await prefs.setString(_favoritesKey, favoritesJson);
    } catch (e) {
      // Error saving favorites
    }
  }

  // Clear favorites when user logs out
  Future<void> clearFavoritesForUser() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_favoritesKey);
      favoriteItems.clear();
    } catch (e) {
      // Error clearing favorites
    }
  }

  // Clear orders when user logs out
  void clearOrdersForUser() {
    userOrders.clear();
  }

  // Debug method to check product categories
  void debugProductCategories() {
    print('=== DEBUG: Product Categories ===');
    print('Total products: ${allProducts.length}');
    print('Filtered products: ${filteredProducts.length}');
    print('Selected category: ${selectedCategory.value}');

    for (var product in allProducts) {
      print(
        'Product: ${product['product_name']} - Category: ${product['product_category']}',
      );
    }

    final categories = ['Desserts', 'Beverages', 'Snacks'];
    for (var category in categories) {
      final count = getProductsByCategory(category).length;
      print('$category: $count products');
    }
    print('=== END DEBUG ===');
  }

  // Cancel an order
  Future<bool> cancelOrder(int orderId) async {
    try {
      final result = await AfprotechApiService.cancelOrder(orderId);

      if (result['success'] == true) {
        // Update the order status in local list
        final orderIndex = userOrders.indexWhere(
          (order) => order['order_id'] == orderId,
        );
        if (orderIndex != -1) {
          userOrders[orderIndex]['order_status'] = 'cancelled';
          userOrders.refresh(); // Trigger UI update
        }
        return true;
      } else {
        return false;
      }
    } catch (e) {
      return false;
    }
  }

  // Reload favorites for new user (call this after login)
  Future<void> reloadFavoritesForUser() async {
    favoriteItems.clear(); // Clear current favorites
    await loadFavorites(); // Load favorites for the new user
  }

  // Load orders for the current user
  Future<void> loadUserOrders() async {
    final studentId = UserSession.studentId;

    if (studentId == null || studentId.isEmpty) {
      return;
    }

    try {
      isLoadingOrders.value = true;
      // Load orders where the user is the buyer (their purchase history)
      final orders = await AfprotechApiService.getUserOrders(
        studentId,
        type: 'student_bought',
      );
      userOrders.value = orders;
    } catch (e) {
      userOrders.value = [];
    } finally {
      isLoadingOrders.value = false;
    }
  }

  // Add order to local storage after successful creation
  void addOrderToHistory(Map<String, dynamic> orderData) {
    userOrders.insert(
      0,
      orderData,
    ); // Add to beginning of list (most recent first)
    userOrders.refresh(); // Trigger UI update
  }

  // Get order count for profile stats
  int get orderCount => userOrders.length;

  // Force refresh orders from server (useful after order placement)
  Future<void> forceRefreshOrders() async {
    await loadUserOrders();
  }

  Future<void> loadProducts() async {
    try {
      isLoading.value = true;
      final products = await AfprotechApiService.getProducts();
      allProducts.value = products;

      // If no products from API, add some test products for development
      if (products.isEmpty) {
        _addTestProducts();
        Get.snackbar(
          'Test Mode',
          'Using test products. Add real products in admin panel.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.blue,
          colorText: Colors.white,
        );
      }

      // Apply initial filtering
      filterProducts();

      // Debug categories (remove in production)
      debugProductCategories();
    } catch (e) {
      _addTestProducts();
      // Apply initial filtering for test products too
      filterProducts();
      debugProductCategories();

      Get.snackbar(
        'Offline Mode',
        'Using test products. Check internet connection.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
    } finally {
      isLoading.value = false;
    }
  }

  void _addTestProducts() {
    final testProducts = [
      // Main dishes (moved from Popular to Snacks)
      {
        'product_id': 1,
        'product_name': 'Chicken Adobo Rice',
        'product_description':
            'Traditional Filipino chicken adobo served with steamed rice',
        'product_price': 85.0,
        'product_quantity': 20,
        'product_location': 'USTP MOBOD',
        'product_category': 'Snacks',
        'product_image': null,
      },
      {
        'product_id': 2,
        'product_name': 'Beef Tapa',
        'product_description': 'Marinated beef tapa with garlic rice and egg',
        'product_price': 95.0,
        'product_quantity': 15,
        'product_location': 'USTP MOBOD',
        'product_category': 'Snacks',
        'product_image': null,
      },
      // Desserts
      {
        'product_id': 3,
        'product_name': 'DONUTKUN',
        'product_description': 'Delicious glazed donut with sweet filling',
        'product_price': 50.0,
        'product_quantity': 10,
        'product_location': 'USTP MOBOD',
        'product_category': 'Desserts',
        'product_image': null,
      },
      {
        'product_id': 4,
        'product_name': 'Chocolate Cake',
        'product_description': 'Rich chocolate cake with creamy frosting',
        'product_price': 65.0,
        'product_quantity': 8,
        'product_location': 'USTP MOBOD',
        'product_category': 'Desserts',
        'product_image': null,
      },
      // Beverages
      {
        'product_id': 5,
        'product_name': 'Coffee Latte',
        'product_description': 'Rich and creamy coffee latte',
        'product_price': 75.0,
        'product_quantity': 25,
        'product_location': 'USTP MOBOD',
        'product_category': 'Beverages',
        'product_image': null,
      },
      {
        'product_id': 6,
        'product_name': 'Fresh Orange Juice',
        'product_description': 'Freshly squeezed orange juice',
        'product_price': 45.0,
        'product_quantity': 20,
        'product_location': 'USTP MOBOD',
        'product_category': 'Beverages',
        'product_image': null,
      },
      // Snacks
      {
        'product_id': 7,
        'product_name': 'Chicken Sandwich',
        'product_description': 'Grilled chicken sandwich with fresh vegetables',
        'product_price': 120.0,
        'product_quantity': 12,
        'product_location': 'USTP MOBOD',
        'product_category': 'Snacks',
        'product_image': null,
      },
      {
        'product_id': 8,
        'product_name': 'Fish Crackers',
        'product_description': 'Crispy fish crackers with spicy dip',
        'product_price': 35.0,
        'product_quantity': 30,
        'product_location': 'USTP MOBOD',
        'product_category': 'Snacks',
        'product_image': null,
      },
    ];

    allProducts.value = testProducts;
    filteredProducts.value = testProducts;
  }

  void filterProducts() {
    filteredProducts.value = allProducts.where((product) {
      final matchesSearch = product['product_name']
          .toString()
          .toLowerCase()
          .contains(searchQuery.value.toLowerCase());

      final productCategory =
          product['product_category']?.toString() ?? 'Snacks';
      final matchesCategory =
          selectedCategory.value == 'All' ||
          selectedCategory.value == 'All Products' ||
          productCategory.toLowerCase() == selectedCategory.value.toLowerCase();

      return matchesSearch && matchesCategory;
    }).toList();
  }

  List<Map<String, dynamic>> getProductsByCategory(String category) {
    if (category == "All Products" || category == "All") {
      return filteredProducts;
    } else {
      return filteredProducts.where((product) {
        final productCategory =
            product['product_category']?.toString() ?? 'Snacks';
        return productCategory.toLowerCase() == category.toLowerCase();
      }).toList();
    }
  }

  void updateSearchQuery(String query) {
    searchQuery.value = query;
    filterProducts();
  }

  void updateSelectedCategory(String category) {
    selectedCategory.value = category;
    filterProducts();
  }

  // Product details methods
  void selectProduct(Map<String, dynamic> product) {
    selectedProduct.value = product;
    // Check if product is already in favorites
    isFavorite.value = isProductFavorite(product['product_id']);
    quantity.value = 1; // Reset quantity
  }

  // Check if a product is in favorites
  bool isProductFavorite(dynamic productId) {
    return favoriteItems.any((item) => item['product_id'] == productId);
  }

  void toggleFavorite() {
    final product = selectedProduct.value;
    if (product.isEmpty) return;

    final productId = product['product_id'];

    if (isFavorite.value) {
      // Remove from favorites
      favoriteItems.removeWhere((item) => item['product_id'] == productId);
      isFavorite.value = false;
      saveFavorites(); // Save to persistent storage
      Get.snackbar(
        'Removed from Favorites',
        '${product['product_name']} removed from favorites',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.grey,
        colorText: Colors.white,
        duration: const Duration(seconds: 2),
      );
    } else {
      // Add to favorites
      final favoriteItem = Map<String, dynamic>.from(product);
      favoriteItems.add(favoriteItem);
      isFavorite.value = true;
      saveFavorites(); // Save to persistent storage
      Get.snackbar(
        'Added to Favorites',
        '${product['product_name']} added to favorites',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red,
        colorText: Colors.white,
        duration: const Duration(seconds: 2),
        icon: const Icon(Icons.favorite, color: Colors.white),
      );
    }
  }

  // Add to favorites from product grid
  void addToFavoritesFromGrid(Map<String, dynamic> product) {
    final productId = product['product_id'];

    if (isProductFavorite(productId)) {
      // Remove from favorites
      favoriteItems.removeWhere((item) => item['product_id'] == productId);
      saveFavorites(); // Save to persistent storage
      Get.snackbar(
        'Removed from Favorites',
        '${product['product_name']} removed from favorites',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.grey,
        colorText: Colors.white,
        duration: const Duration(seconds: 2),
      );
    } else {
      // Add to favorites
      final favoriteItem = Map<String, dynamic>.from(product);
      favoriteItems.add(favoriteItem);
      saveFavorites(); // Save to persistent storage
      Get.snackbar(
        'Added to Favorites',
        '${product['product_name']} added to favorites',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red,
        colorText: Colors.white,
        duration: const Duration(seconds: 2),
        icon: const Icon(Icons.favorite, color: Colors.white),
      );
    }
  }

  void incrementQuantity() {
    quantity.value++;
  }

  void decrementQuantity() {
    if (quantity.value > 1) {
      quantity.value--;
    }
  }

  double getTotalPrice() {
    final productData = selectedProduct.value;
    if (productData.isEmpty) return 0.0;

    final price = productData['product_price'];
    double priceValue;

    if (price is int) {
      priceValue = price.toDouble();
    } else if (price is double) {
      priceValue = price;
    } else if (price is String) {
      priceValue = double.tryParse(price) ?? 0.0;
    } else {
      priceValue = 0.0;
    }

    return priceValue * quantity.value;
  }

  void addToCart() {
    final productData = selectedProduct.value;
    if (productData.isNotEmpty) {
      Get.back();
      Get.snackbar(
        'Added to Cart',
        'Added ${quantity.value} x ${productData['product_name']} to cart!',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: const Color(0xFF000080),
        colorText: Get.theme.colorScheme.onPrimary,
      );
    }
  }

  // Get buy now items (temporary list for checkout without adding to cart)
  List<Map<String, dynamic>> getBuyNowItems() {
    final productData = selectedProduct.value;
    if (productData.isNotEmpty) {
      final buyNowItem = Map<String, dynamic>.from(productData);
      buyNowItem['cart_quantity'] = quantity.value;
      return [buyNowItem];
    }
    return [];
  }

  // Get buy now total
  double getBuyNowTotal() {
    final productData = selectedProduct.value;
    if (productData.isEmpty) return 0.0;

    final price = productData['product_price'];
    double priceValue;

    if (price is int) {
      priceValue = price.toDouble();
    } else if (price is double) {
      priceValue = price;
    } else if (price is String) {
      priceValue = double.tryParse(price) ?? 0.0;
    } else {
      priceValue = 0.0;
    }

    return priceValue * quantity.value;
  }

  // Cart functionality
  void addToCartFromGrid(Map<String, dynamic> product) {
    // Check if product already exists in cart
    final existingIndex = cartItems.indexWhere(
      (item) => item['product_id'] == product['product_id'],
    );

    if (existingIndex != -1) {
      // Update quantity if product exists
      cartItems[existingIndex]['cart_quantity'] =
          (cartItems[existingIndex]['cart_quantity'] ?? 1) + 1;
    } else {
      // Add new product to cart
      final cartItem = Map<String, dynamic>.from(product);
      cartItem['cart_quantity'] = 1;
      cartItems.add(cartItem);
    }
  }

  void removeFromCart(int index) {
    if (index >= 0 && index < cartItems.length) {
      cartItems.removeAt(index);
    }
  }

  void updateCartItemQuantity(int index, int newQuantity) {
    if (index >= 0 && index < cartItems.length) {
      if (newQuantity <= 0) {
        removeFromCart(index);
      } else {
        // Create a new map to trigger GetX reactivity
        final updatedItem = Map<String, dynamic>.from(cartItems[index]);
        updatedItem['cart_quantity'] = newQuantity;
        cartItems[index] = updatedItem;
        cartItems.refresh(); // Explicitly trigger update
      }
    }
  }

  double getCartTotal() {
    double total = 0.0;
    for (var item in cartItems) {
      final price = (item['product_price'] ?? 0).toDouble();
      final quantity = (item['cart_quantity'] ?? 1).toInt();
      total += price * quantity;
    }
    return total;
  }

  void clearCart() {
    cartItems.clear();
  }
}
