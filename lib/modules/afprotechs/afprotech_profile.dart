import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'afprotech_settings.dart';
import 'controllers/products_controller.dart';
import 'service/afprotech_api_service.dart';
import '../../services/user_session.dart';
import '../../config/api_config.dart';
import '../../services/api_service.dart';

class AfprotechProfileScreen extends StatefulWidget {
  final bool showHeader;

  const AfprotechProfileScreen({super.key, this.showHeader = true});

  @override
  State<AfprotechProfileScreen> createState() => _AfprotechProfileScreenState();
}

class _AfprotechProfileScreenState extends State<AfprotechProfileScreen> {
  final Color navyBlue = const Color(0xFF000080);
  bool isDarkMode = false;
  bool _showPassword = false;

  @override
  void initState() {
    super.initState();
    // Initialize user session controller
    try {
      Get.find<UserSessionController>();
    } catch (e) {
      Get.put(UserSessionController(), permanent: true);
    }
    
    // Load orders when profile screen opens
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        final controller = Get.find<ProductsController>();
        controller.loadUserOrders();
      } catch (e) {
        final controller = Get.put(ProductsController(), permanent: true);
        controller.loadUserOrders();
      }
      
      // Update user session data
      try {
        final userController = Get.find<UserSessionController>();
        userController.updateFromUserSession();
        _maybeFetchUserProfile(userController);
      } catch (e) {
        // Controller doesn't exist yet, create it
        final userController = Get.put(UserSessionController(), permanent: true);
        userController.updateFromUserSession();
        _maybeFetchUserProfile(userController);
      }
    });
  }

  Future<void> _maybeFetchUserProfile(UserSessionController userController) async {
    // If we already have a name, skip
    final hasName = userController.firstName.value.isNotEmpty ||
        userController.middleName.value.isNotEmpty ||
        userController.lastName.value.isNotEmpty ||
        userController.fullName.value.isNotEmpty;
    final sid = userController.studentId.value.trim();
    if (hasName || sid.isEmpty) return;

    try {
      final api = ApiService(baseUrl: apiBaseUrl);
      final res = await api.getUser(studentId: sid);
      if (res['success'] == true) {
        UserSession.setFromResponse(res);
      }
    } catch (_) {
      // Ignore errors to keep UI responsive
    }
  }

  @override
  Widget build(BuildContext context) {
    Color scaffoldBg = isDarkMode ? Colors.black : Colors.white;
    Color mainColor = isDarkMode ? Colors.white : navyBlue;
    Color textColor = isDarkMode ? Colors.white : Colors.black;

    Widget content = widget.showHeader
        ? SafeArea(
            child: Column(
              children: [
                // HEADER AREA
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Back Button (arrow)
                      InkWell(
                        onTap: () => Navigator.pop(context),
                        child: CircleAvatar(
                          backgroundColor: Colors.white,
                          child: Icon(Icons.arrow_back, color: navyBlue),
                        ),
                      ),
                      const SizedBox(width: 10),

                      // Logo & Title
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            "ASSOCIATION OF FOOD PROCESSING",
                            style: TextStyle(
                              color: navyBlue,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            "AND TECHNOLOGY STUDENTS",
                            style: TextStyle(
                              color: navyBlue,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // MAIN CONTENT SCROLL
                Expanded(child: _buildContent(textColor, mainColor)),
              ],
            ),
          )
        : _buildContent(textColor, mainColor);

    return Scaffold(backgroundColor: scaffoldBg, body: content);
  }

  Widget _buildContent(Color textColor, Color mainColor) {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 20),
            _buildProfileCard(textColor, mainColor),
            const SizedBox(height: 20),
            _buildFavoritesContainer(textColor, mainColor),
            const SizedBox(height: 16),
            _buildOrdersContainer(textColor, mainColor),
            const SizedBox(height: 16),
            _buildSettingsContainer(textColor, mainColor),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileCard(Color textColor, Color mainColor) {
    // Get the controller to access favorites
    final ProductsController controller = Get.put(ProductsController(), permanent: true);
    
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDarkMode ? Colors.grey[900] : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDarkMode ? Colors.grey[700]! : Colors.grey[300]!,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // Profile Section
          Row(
            children: [
              // User Initials Avatar (first letter of first_name and last_name)
              GetBuilder<UserSessionController>(
                builder: (userController) {
                  final firstName = userController.firstName.value.trim();
                  final initials = firstName.isNotEmpty 
                      ? firstName[0].toUpperCase() 
                      : '';

                  return Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: mainColor.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                    child: Center(
                      child: Text(
                        initials.isNotEmpty ? initials : '?',
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                  color: mainColor,
                ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(width: 16),
              
              // Name and ID
              Expanded(
                child: GetBuilder<UserSessionController>(
                  builder: (userController) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Name from first/middle/last with fallbacks
                      Obx(() {
                        final firstName = userController.firstName.value.trim();
                        final middleName = userController.middleName.value.trim();
                        final lastName = userController.lastName.value.trim();
                        final displayName = [firstName, middleName, lastName]
                            .where((name) => name.isNotEmpty).join(' ');

                        final fallbackFull = userController.fullName.value.trim();
                        final safeName = displayName.isNotEmpty
                            ? displayName
                            : (fallbackFull.isNotEmpty ? fallbackFull : 'No Name');

                        return Text(
                          safeName,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: textColor,
                          ),
                        );
                      }),
                      const SizedBox(height: 4),

                      Obx(() => Text(
                        'ID: ${userController.studentId.value.isNotEmpty ? userController.studentId.value : 'N/A'}',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey[500],
                        ),
                      )),
                      const SizedBox(height: 2),
                      Obx(() => Text(
                        'Course: ${userController.course.value.isNotEmpty ? userController.course.value : 'N/A'}',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey[500],
                        ),
                      )),
                      const SizedBox(height: 2),
                      Obx(() {
                        final year = userController.yearLevel.value.trim();
                        final section = userController.section.value.replaceAll(' ', '');
                        final yearSection = (year.isNotEmpty || section.isNotEmpty)
                            ? '$year$section'
                            : 'N/A';
                        return Text(
                          'Section: $yearSection',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.grey[500],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),
              
              // Edit Button (moved to right)
              OutlinedButton(
                onPressed: () {
                  _showEditProfileDialog(textColor, mainColor);
                },
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: mainColor),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                ),
                child: Text(
                  "Edit",
                  style: TextStyle(
                    color: mainColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          
          const SizedBox(height: 24),
          
          // Stats Section
          Row(
            children: [
              // Favorites - Show actual count from controller
              Expanded(
                child: Obx(() => Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      Text(
                        "${controller.favoriteItems.length}",
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        "Favorites",
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                )),
              ),
              
              const SizedBox(width: 12),
              
              // Orders - Show actual count from controller
              Expanded(
                child: Obx(() => Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      Text(
                        "${controller.userOrders.length}",
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        "Orders",
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                )),
              ),
            ],
          ),
        ],
      ),
    );
  }



  Widget _buildFavoritesContainer(Color textColor, Color mainColor) {
    final ProductsController controller = Get.put(ProductsController(), permanent: true);
    
    return Container(
      decoration: BoxDecoration(
        color: isDarkMode ? Colors.grey[900] : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDarkMode ? Colors.grey[700]! : Colors.grey[300]!,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Obx(() => ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        leading: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: Colors.red.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.favorite,
            color: Colors.red,
            size: 24,
          ),
        ),
        title: Text(
          "Favorites",
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: textColor,
          ),
        ),
        subtitle: Text(
          controller.favoriteItems.isEmpty 
              ? "No favorites yet" 
              : "${controller.favoriteItems.length} item${controller.favoriteItems.length == 1 ? '' : 's'}",
          style: TextStyle(
            fontSize: 14,
            color: Colors.grey[600],
          ),
        ),
        trailing: Icon(
          Icons.arrow_forward_ios,
          color: Colors.grey[400],
          size: 16,
        ),
        onTap: () {
          _showFavoritesModal(textColor, mainColor, controller);
        },
      )),
    );
  }
  
  void _showFavoritesModal(Color textColor, Color mainColor, ProductsController controller) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.75,
        decoration: BoxDecoration(
          color: isDarkMode ? Colors.grey[900] : Colors.white,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
        ),
        child: Column(
          children: [
            // Handle bar
            Container(
              margin: const EdgeInsets.only(top: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            // Header
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.favorite, color: Colors.red, size: 24),
                      const SizedBox(width: 12),
                      Text(
                        'My Favorites',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            // Content
            Expanded(
              child: Obx(() {
                if (controller.favoriteItems.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.favorite_border,
                          size: 80,
                          color: Colors.grey[400],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No Favorites Yet',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey[600],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Tap the heart icon on products to add them here',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey[500],
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  );
                }
                
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: controller.favoriteItems.length,
                  itemBuilder: (context, index) {
                    final item = controller.favoriteItems[index];
                    return _buildFavoriteItem(item, index, controller, textColor, mainColor);
                  },
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildFavoriteItem(Map<String, dynamic> item, int index, ProductsController controller, Color textColor, Color mainColor) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDarkMode ? Colors.grey[800] : Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[300]!),
      ),
      child: Row(
        children: [
          // Product Image
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 60,
              height: 60,
              child: item['product_image'] != null && item['product_image'].toString().isNotEmpty
                  ? Image.network(
                      AfprotechApiService.getImageUrls(item['product_image']).first,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          color: Colors.grey[200],
                          child: Icon(Icons.fastfood, color: Colors.grey[400], size: 30),
                        );
                      },
                    )
                  : Container(
                      color: Colors.grey[200],
                      child: Icon(Icons.fastfood, color: Colors.grey[400], size: 30),
                    ),
            ),
          ),
          const SizedBox(width: 12),
          // Product Name only
          Expanded(
            child: Text(
              item['product_name'] ?? 'Unknown Product',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          // Remove Button
          IconButton(
            onPressed: () {
              controller.favoriteItems.removeAt(index);
              controller.saveFavorites(); // Save changes to persistent storage
              Get.snackbar(
                'Removed',
                '${item['product_name']} removed from favorites',
                snackPosition: SnackPosition.BOTTOM,
                backgroundColor: Colors.grey,
                colorText: Colors.white,
                duration: const Duration(seconds: 2),
              );
            },
            icon: const Icon(Icons.favorite, color: Colors.red, size: 24),
          ),
        ],
      ),
    );
  }
  
  void _showOrdersModal(Color textColor, Color mainColor, ProductsController controller) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.75,
        decoration: BoxDecoration(
          color: isDarkMode ? Colors.grey[900] : Colors.white,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
        ),
        child: Column(
          children: [
            // Handle bar
            Container(
              margin: const EdgeInsets.only(top: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            // Header
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.receipt_long, color: Color(0xFF000080), size: 24),
                      const SizedBox(width: 12),
                      Text(
                        'My Orders',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            // Content
            Expanded(
              child: Obx(() {
                if (controller.isLoadingOrders.value) {
                  return const Center(
                    child: CircularProgressIndicator(color: Color(0xFF000080)),
                  );
                }
                
                if (controller.userOrders.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.receipt_long_outlined,
                          size: 80,
                          color: Colors.grey[400],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No Orders Yet',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey[600],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Your order history will appear here',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey[500],
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  );
                }
                
                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: controller.userOrders.length,
                  itemBuilder: (context, index) {
                    final order = controller.userOrders[index];
                    return _buildOrderItem(order, index, textColor, mainColor);
                  },
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildOrderItem(Map<String, dynamic> order, int index, Color textColor, Color mainColor) {
    final orderStatus = order['order_status'] ?? 'pending';
    final statusColor = _getStatusColor(orderStatus);
    final statusText = _getStatusText(orderStatus);
    
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDarkMode ? Colors.grey[800] : Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[300]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Order header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Order #${order['order_number'] ?? order['order_id']}',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: textColor,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: statusColor),
                ),
                child: Text(
                  statusText,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          
          // Product info with enhanced fallback
          Text(
            () {
              String productName = order['product_name']?.toString() ?? '';
              if (productName.isEmpty || productName == 'null' || productName == 'Unknown Product') {
                return 'Product #${order['product_id'] ?? 'Unknown'}';
              }
              return productName;
            }(),
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
          const SizedBox(height: 4),
          
          // Quantity and price
          Row(
            children: [
              Text(
                'Qty: ${order['quantity'] ?? 1}',
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey[600],
                ),
              ),
              const SizedBox(width: 16),
              Text(
                'Total: ₱${_formatPrice(order['total_price'])}',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: mainColor,
                ),
              ),
            ],
          ),
          
          // Location
          if (order['delivery_location'] != null && order['delivery_location'].toString().isNotEmpty) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.location_on, size: 14, color: Colors.grey[600]),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    order['delivery_location'],
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey[600],
                    ),
                  ),
                ),
              ],
            ),
          ],
          
          // Order date
          if (order['created_at'] != null) ...[
            const SizedBox(height: 4),
            Text(
              'Ordered: ${_formatDate(order['created_at'])}',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[500],
              ),
            ),
          ],
          
          // Cancel button (only show for pending orders)
          if (orderStatus == 'pending') ...[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => _showCancelOrderDialog(order, textColor, mainColor),
                icon: const Icon(Icons.cancel_outlined, size: 16),
                label: const Text('Cancel Order'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red,
                  side: const BorderSide(color: Colors.red),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
  
  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return Colors.orange;
      case 'confirmed':
        return Colors.blue;
      case 'preparing':
        return Colors.purple;
      case 'ready':
        return Colors.green;
      case 'delivered':
        return Colors.teal;
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
  
  String _getStatusText(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return 'Pending';
      case 'confirmed':
        return 'Confirmed';
      case 'preparing':
        return 'Preparing';
      case 'ready':
        return 'Ready';
      case 'delivered':
        return 'Delivered';
      case 'cancelled':
        return 'Cancelled';
      default:
        return 'Unknown';
    }
  }
  
  String _formatDate(String dateStr) {
    try {
      final date = DateTime.parse(dateStr);
      
      // Convert to Philippine timezone (UTC+8)
      final phDate = date.toUtc().add(const Duration(hours: 8));
      
      // Format to 12-hour format with AM/PM
      final hour12 = phDate.hour == 0 ? 12 : (phDate.hour > 12 ? phDate.hour - 12 : phDate.hour);
      final amPm = phDate.hour >= 12 ? 'PM' : 'AM';
      final minute = phDate.minute.toString().padLeft(2, '0');
      
      return '${phDate.month.toString().padLeft(2, '0')}/${phDate.day.toString().padLeft(2, '0')}/${phDate.year} $hour12:$minute $amPm';
    } catch (e) {
      return dateStr;
    }
  }
  
  String _formatPrice(dynamic price) {
    try {
      if (price == null) return '0.00';
      
      double priceValue;
      if (price is String) {
        priceValue = double.tryParse(price) ?? 0.0;
      } else if (price is int) {
        priceValue = price.toDouble();
      } else if (price is double) {
        priceValue = price;
      } else {
        priceValue = 0.0;
      }
      
      return priceValue.toStringAsFixed(2);
    } catch (e) {
      return '0.00';
    }
  }
  
  void _showCancelOrderDialog(Map<String, dynamic> order, Color textColor, Color mainColor) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 24),
            const SizedBox(width: 8),
            Text(
              'Cancel Order',
              style: TextStyle(
                color: textColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Are you sure you want to cancel this order?',
              style: TextStyle(color: textColor),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Order #${order['order_number'] ?? order['order_id']}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    () {
                      String productName = order['product_name']?.toString() ?? '';
                      if (productName.isEmpty || productName == 'null' || productName == 'Unknown Product') {
                        return 'Product #${order['product_id'] ?? 'Unknown'}';
                      }
                      return productName;
                    }(),
                    style: const TextStyle(fontSize: 13),
                  ),
                  Text(
                    'Total: ₱${_formatPrice(order['total_price'])}',
                    style: TextStyle(
                      fontSize: 13,
                      color: mainColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'This action cannot be undone.',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[600],
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'Keep Order',
              style: TextStyle(color: Colors.grey[600]),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.of(context).pop();
              await _cancelOrder(order);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Cancel Order'),
          ),
        ],
      ),
    );
  }
  
  Future<void> _cancelOrder(Map<String, dynamic> order) async {
    ProductsController controller;
    try {
      controller = Get.find<ProductsController>();
    } catch (e) {
      controller = Get.put(ProductsController(), permanent: true);
    }
    
    // Show loading
    Get.dialog(
      const Center(
        child: CircularProgressIndicator(color: Color(0xFF000080)),
      ),
      barrierDismissible: false,
    );
    
    try {
      final orderId = order['order_id'];
      final success = await controller.cancelOrder(orderId);
      
      // Close loading dialog
      Get.back();
      
      if (success) {
        Get.snackbar(
          'Order Cancelled',
          'Your order has been cancelled successfully',
          snackPosition: SnackPosition.TOP,
          backgroundColor: Colors.green,
          colorText: Colors.white,
          icon: const Icon(Icons.check_circle, color: Colors.white),
          duration: const Duration(seconds: 3),
        );
      } else {
        Get.snackbar(
          'Cancellation Failed',
          'Could not cancel the order. Please try again.',
          snackPosition: SnackPosition.TOP,
          backgroundColor: Colors.red,
          colorText: Colors.white,
          icon: const Icon(Icons.error, color: Colors.white),
          duration: const Duration(seconds: 3),
        );
      }
    } catch (e) {
      // Close loading dialog
      Get.back();
      
      Get.snackbar(
        'Error',
        'An error occurred while cancelling the order',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red,
        colorText: Colors.white,
        icon: const Icon(Icons.error, color: Colors.white),
        duration: const Duration(seconds: 3),
      );
    }
  }
  
  Widget _buildOrdersContainer(Color textColor, Color mainColor) {
    final ProductsController controller = Get.put(ProductsController(), permanent: true);
    
    return Container(
      decoration: BoxDecoration(
        color: isDarkMode ? Colors.grey[900] : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDarkMode ? Colors.grey[700]! : Colors.grey[300]!,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Obx(() => ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        leading: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: const Color(0xFF000080).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(
            Icons.receipt_long,
            color: Color(0xFF000080),
            size: 24,
          ),
        ),
        title: Text(
          "My Orders",
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: textColor,
          ),
        ),
        subtitle: Text(
          controller.userOrders.isEmpty 
              ? "No orders yet" 
              : "${controller.userOrders.length} order${controller.userOrders.length == 1 ? '' : 's'}",
          style: TextStyle(
            fontSize: 14,
            color: Colors.grey[600],
          ),
        ),
        trailing: Icon(
          Icons.arrow_forward_ios,
          color: Colors.grey[400],
          size: 16,
        ),
        onTap: () {
          _showOrdersModal(textColor, mainColor, controller);
        },
      )),
    );
  }

  
  Widget _buildSettingsContainer(Color textColor, Color mainColor) {
    return Container(
      decoration: BoxDecoration(
        color: isDarkMode ? Colors.grey[900] : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDarkMode ? Colors.grey[700]! : Colors.grey[300]!,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        leading: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: mainColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            Icons.settings,
            color: mainColor,
            size: 24,
          ),
        ),
        title: Text(
          "Settings",
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: textColor,
          ),
        ),
        subtitle: Text(
          "App Preferences",
          style: TextStyle(
            fontSize: 14,
            color: Colors.grey[600],
          ),
        ),
        trailing: Icon(
          Icons.arrow_forward_ios,
          color: Colors.grey[400],
          size: 16,
        ),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => const AfprotechSettingsScreen(),
            ),
          );
        },
      ),
    );
  }

  void _showEditProfileDialog(Color textColor, Color mainColor) {
    final userController = Get.find<UserSessionController>();
    
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: isDarkMode ? Colors.grey[900] : Colors.white,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Handle bar
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              // Header
              Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.person, color: mainColor, size: 24),
                        const SizedBox(width: 12),
                        Text(
                          'Profile Details',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: textColor,
                          ),
                        ),
                      ],
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              // Content with Profile Picture
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 30),
                child: Obx(() {
                  final firstName = userController.firstName.value.trim();
                  final middleName = userController.middleName.value.trim();
                  final lastName = userController.lastName.value.trim();
                  final fullName = [firstName, middleName, lastName]
                      .where((n) => n.isNotEmpty).join(' ');
                  final studentId = userController.studentId.value;
                  final course = userController.course.value;
                  final year = userController.yearLevel.value.trim();
                  final section = userController.section.value.replaceAll(' ', '');
                  final yearSection = (year.isNotEmpty || section.isNotEmpty)
                      ? '$year$section'
                      : 'N/A';

                  final email = userController.email.value.trim();
                  final phone = userController.phoneNumber.value.trim();
                  
                  // Get initials from first name only
                  final initials = firstName.isNotEmpty ? firstName[0].toUpperCase() : '';

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Profile Picture with Initials and Camera Icon
                      Center(
                        child: Stack(
                          children: [
                            Container(
                              width: 100,
                              height: 100,
                              decoration: BoxDecoration(
                                color: mainColor.withOpacity(0.1),
                                shape: BoxShape.circle,
                                border: Border.all(color: mainColor, width: 2),
                              ),
                              child: Center(
                                child: initials.isNotEmpty
                                    ? Text(
                                        initials,
                                        style: TextStyle(
                                          fontSize: 36,
                                          fontWeight: FontWeight.bold,
                                          color: mainColor,
                                        ),
                                      )
                                    : Icon(
                                        Icons.person,
                                        size: 50,
                                        color: mainColor,
                                      ),
                              ),
                            ),
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: GestureDetector(
                                onTap: () {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Profile picture upload coming soon!')),
                                  );
                                },
                                child: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: mainColor,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Colors.white, width: 2),
                                  ),
                                  child: const Icon(
                                    Icons.camera_alt,
                                    size: 16,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      _buildProfileDetailRowWithIcon(Icons.person, 'Name', fullName.isNotEmpty ? fullName : 'N/A', textColor),
                      const SizedBox(height: 12),
                      _buildProfileDetailRowWithIcon(Icons.badge, 'ID', studentId.isNotEmpty ? studentId : 'N/A', textColor),
                      const SizedBox(height: 12),
                      _buildProfileDetailRowWithIcon(Icons.school, 'Course', course.isNotEmpty ? course : 'N/A', textColor),
                      const SizedBox(height: 12),
                      _buildProfileDetailRowWithIcon(Icons.class_, 'Section', yearSection, textColor),
                      const SizedBox(height: 12),
                      _buildEditableProfileRow(Icons.email, 'Email', email, textColor, mainColor, () {
                        _showEditFieldDialog('Email', email, TextInputType.emailAddress, (newValue) async {
                          await _updateUserContact(email: newValue);
                        });
                      }),
                      const SizedBox(height: 12),
                      _buildEditableProfileRow(Icons.phone, 'Phone', phone, textColor, mainColor, () {
                        _showEditFieldDialog('Phone', phone, TextInputType.phone, (newValue) async {
                          await _updateUserContact(phone: newValue);
                        });
                      }),
                      const SizedBox(height: 12),
                      _buildPasswordRow(textColor, mainColor),
                    ],
                  );
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEditableProfileRow(IconData icon, String label, String value, Color textColor, Color mainColor, VoidCallback onEdit) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: navyBlue),
          const SizedBox(width: 12),
          Text(
            '$label: ',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          Expanded(
            child: Text(
              value.isNotEmpty ? value : 'Not set',
              style: TextStyle(
                fontSize: 14,
                color: value.isNotEmpty ? textColor : Colors.grey,
              ),
            ),
          ),
          GestureDetector(
            onTap: onEdit,
            child: Icon(Icons.edit, size: 18, color: mainColor),
          ),
        ],
      ),
    );
  }

  Widget _buildEditableProfileRowWithIcon(IconData icon, String label, String value, Color textColor, Color mainColor, VoidCallback onEdit) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: navyBlue),
          const SizedBox(width: 12),
          Text(
            '$label: ',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          Expanded(
            child: Text(
              value.isNotEmpty ? value : 'Not set',
              style: TextStyle(
                fontSize: 14,
                color: value.isNotEmpty ? textColor : Colors.grey,
              ),
            ),
          ),
          GestureDetector(
            onTap: onEdit,
            child: Icon(Icons.edit, size: 18, color: mainColor),
          ),
        ],
      ),
    );
  }

  void _showEditFieldDialog(String fieldName, String currentValue, TextInputType keyboardType, Function(String) onSave) {
    final controller = TextEditingController(text: currentValue);
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Edit $fieldName'),
        content: TextField(
          controller: controller,
          keyboardType: keyboardType,
          decoration: InputDecoration(
            hintText: 'Enter $fieldName',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              onSave(controller.text.trim());
            },
            style: ElevatedButton.styleFrom(backgroundColor: navyBlue),
            child: const Text('Save', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _updateUserContact({String? email, String? phone}) async {
    final studentId = UserSession.studentId;
    if (studentId == null || studentId.isEmpty) return;

    try {
      final api = ApiService(baseUrl: apiBaseUrl);
      final res = await api.updateUserContact(
        studentId: studentId,
        email: email,
        phone: phone,
      );
      
      if (res['success'] == true) {
        // Update local session
        if (email != null) {
          UserSession.email = email;
          Get.find<UserSessionController>().email.value = email;
        }
        if (phone != null) {
          UserSession.phoneNumber = phone;
          Get.find<UserSessionController>().phoneNumber.value = phone;
        }
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Updated successfully!'), backgroundColor: Colors.green),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(res['message'] ?? 'Update failed'), backgroundColor: Colors.red),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Network error'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Widget _buildProfileDetailRow(String label, String value, Color textColor) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Text(
            '$label: ',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 14,
                color: textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileDetailRowWithIcon(IconData icon, String label, String value, Color textColor) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: navyBlue),
          const SizedBox(width: 12),
          Text(
            '$label: ',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 14,
                color: textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPasswordRow(Color textColor, Color mainColor) {
    return StatefulBuilder(
      builder: (context, setPasswordState) {
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.grey[100],
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Icon(Icons.lock, size: 20, color: navyBlue),
              const SizedBox(width: 12),
              Text(
                'Password: ',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: textColor,
                ),
              ),
              Expanded(
                child: Obx(() {
                  final studentId = Get.find<UserSessionController>().studentId.value;
                  return Text(
                    _showPassword ? studentId : '••••••••',
                    style: TextStyle(
                      fontSize: 14,
                      color: textColor,
                    ),
                  );
                }),
              ),
              GestureDetector(
                onTap: () {
                  setPasswordState(() {
                    _showPassword = !_showPassword;
                  });
                },
                child: Icon(
                  _showPassword ? Icons.visibility : Icons.visibility_off,
                  size: 20,
                  color: Colors.grey,
                ),
              ),
              const SizedBox(width: 12),
              GestureDetector(
                onTap: () {
                  _showChangePasswordDialog(textColor, mainColor);
                },
                child: Icon(
                  Icons.edit,
                  size: 20,
                  color: mainColor,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showChangePasswordDialog(Color textColor, Color mainColor) {
    final currentPasswordController = TextEditingController();
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    bool showCurrentPassword = false;
    bool showNewPassword = false;
    bool showConfirmPassword = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              Icon(Icons.lock, color: mainColor, size: 24),
              const SizedBox(width: 8),
              Text(
                'Change Password',
                style: TextStyle(
                  color: textColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: currentPasswordController,
                  obscureText: !showCurrentPassword,
                  decoration: InputDecoration(
                    labelText: 'Current Password',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    suffixIcon: IconButton(
                      icon: Icon(showCurrentPassword ? Icons.visibility : Icons.visibility_off),
                      onPressed: () {
                        setDialogState(() {
                          showCurrentPassword = !showCurrentPassword;
                        });
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: newPasswordController,
                  obscureText: !showNewPassword,
                  decoration: InputDecoration(
                    labelText: 'New Password',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    suffixIcon: IconButton(
                      icon: Icon(showNewPassword ? Icons.visibility : Icons.visibility_off),
                      onPressed: () {
                        setDialogState(() {
                          showNewPassword = !showNewPassword;
                        });
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: confirmPasswordController,
                  obscureText: !showConfirmPassword,
                  decoration: InputDecoration(
                    labelText: 'Confirm New Password',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    suffixIcon: IconButton(
                      icon: Icon(showConfirmPassword ? Icons.visibility : Icons.visibility_off),
                      onPressed: () {
                        setDialogState(() {
                          showConfirmPassword = !showConfirmPassword;
                        });
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                'Cancel',
                style: TextStyle(color: Colors.grey[600]),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                if (newPasswordController.text != confirmPasswordController.text) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Passwords do not match')),
                  );
                  return;
                }
                if (newPasswordController.text.length < 6) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Password must be at least 6 characters')),
                  );
                  return;
                }
                Navigator.of(context).pop();
                await _changePassword(
                  currentPasswordController.text,
                  newPasswordController.text,
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: mainColor,
                foregroundColor: Colors.white,
              ),
              child: const Text('Change'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _changePassword(String currentPassword, String newPassword) async {
    try {
      final studentId = UserSession.studentId ?? '';
      if (studentId.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('User not logged in')),
        );
        return;
      }

      final api = ApiService(baseUrl: apiBaseUrl);
      final response = await api.changePassword(
        studentId: studentId,
        currentPassword: currentPassword,
        newPassword: newPassword,
      );

      if (response['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Password changed successfully'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(response['message'] ?? 'Failed to change password'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Error changing password'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
}