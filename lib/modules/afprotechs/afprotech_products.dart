import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'service/afprotech_api_service.dart';
import 'controllers/products_controller.dart';
import '../../services/user_session.dart';

// Helper function to build product image (handles both base64 and network URLs)
Widget buildProductImageWidget(
  String? imageString, {
  BoxFit fit = BoxFit.cover,
  double? width,
  double? height,
  IconData placeholderIcon = Icons.fastfood,
  double placeholderSize = 40,
  String? productName,
  String? productCategory,
}) {
  print(
    '🖼️ buildProductImageWidget called with: ${imageString?.substring(0, imageString.length > 50 ? 50 : imageString.length)}${imageString != null && imageString.length > 50 ? '...' : ''}',
  );

  if (imageString == null || imageString.isEmpty) {
    print('🖼️ No image data provided, showing enhanced placeholder for: ${productName ?? 'Unknown Product'}');
    
    // Choose icon based on product category or name
    IconData categoryIcon = placeholderIcon;
    Color categoryColor = Colors.grey[400]!;
    
    if (productCategory != null || productName != null) {
      final category = (productCategory ?? '').toLowerCase();
      final name = (productName ?? '').toLowerCase();
      
      if (category.contains('beverage') || name.contains('coffee') || name.contains('tea') || name.contains('juice')) {
        categoryIcon = Icons.local_cafe;
        categoryColor = Colors.brown[400]!;
      } else if (category.contains('dessert') || name.contains('cake') || name.contains('ice cream') || name.contains('sweet')) {
        categoryIcon = Icons.cake;
        categoryColor = Colors.pink[400]!;
      } else if (category.contains('snack') || name.contains('chip') || name.contains('cookie')) {
        categoryIcon = Icons.cookie;
        categoryColor = Colors.orange[400]!;
      } else if (category.contains('meal') || name.contains('rice') || name.contains('chicken') || name.contains('burger')) {
        categoryIcon = Icons.restaurant;
        categoryColor = Colors.green[400]!;
      } else {
        categoryIcon = Icons.fastfood;
        categoryColor = Colors.grey[400]!;
      }
    }
    
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            categoryColor.withOpacity(0.1),
            categoryColor.withOpacity(0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: categoryColor.withOpacity(0.3), width: 1),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            categoryIcon,
            size: placeholderSize,
            color: categoryColor,
          ),
          if (placeholderSize > 30 && productName != null) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                productName.length > 15 ? '${productName.substring(0, 15)}...' : productName,
                style: TextStyle(
                  color: categoryColor.withOpacity(0.8),
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ] else if (placeholderSize > 30) ...[
            const SizedBox(height: 8),
            Text(
              'No Image',
              style: TextStyle(
                color: categoryColor.withOpacity(0.7),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // Check if it's a base64 data URI
  if (imageString.startsWith('data:image')) {
    try {
      // Extract base64 string (remove data:image/xxx;base64, prefix)
      final base64String = imageString.contains(',')
          ? imageString.split(',').last
          : imageString;

      // Decode base64 to bytes
      final imageBytes = base64Decode(base64String);

      return Image.memory(
        imageBytes,
        fit: fit,
        width: width,
        height: height,
        errorBuilder: (context, error, stackTrace) {
          return Center(
            child: Icon(
              placeholderIcon,
              size: placeholderSize,
              color: Colors.grey[400],
            ),
          );
        },
      );
    } catch (e) {
      print('Error decoding base64 image: $e');
      return Center(
        child: Icon(
          placeholderIcon,
          size: placeholderSize,
          color: Colors.grey[400],
        ),
      );
    }
  }

  // Check if it's already a full HTTP/HTTPS URL
  if (imageString.startsWith('http://') || imageString.startsWith('https://')) {
    return Image.network(
      imageString,
      fit: fit,
      width: width,
      height: height,
      errorBuilder: (context, error, stackTrace) {
        return Center(
          child: Icon(
            placeholderIcon,
            size: placeholderSize,
            color: Colors.grey[400],
          ),
        );
      },
    );
  }

  // Otherwise, treat it as a file path and try multiple URLs
  final imageUrls = AfprotechApiService.getImageUrls(imageString);
  if (imageUrls.isEmpty) {
    return Center(
      child: Icon(
        placeholderIcon,
        size: placeholderSize,
        color: Colors.grey[400],
      ),
    );
  }

  // Try multiple URLs sequentially until one works
  return _MultiUrlImage(
    urls: imageUrls,
    fit: fit,
    width: width,
    height: height,
    placeholderIcon: placeholderIcon,
    placeholderSize: placeholderSize,
  );
}

// Multi-URL Image widget that tries URLs sequentially until one loads successfully
class _MultiUrlImage extends StatefulWidget {
  final List<String> urls;
  final BoxFit fit;
  final double? width;
  final double? height;
  final IconData placeholderIcon;
  final double placeholderSize;

  const _MultiUrlImage({
    required this.urls,
    required this.fit,
    required this.width,
    required this.height,
    required this.placeholderIcon,
    required this.placeholderSize,
  });

  @override
  State<_MultiUrlImage> createState() => _MultiUrlImageState();
}

class _MultiUrlImageState extends State<_MultiUrlImage> {
  int _currentUrlIndex = 0;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    if (widget.urls.isNotEmpty) {
      print('🖼️ Starting image load with ${widget.urls.length} URLs');
      print('🖼️ First URL: ${widget.urls[0]}');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_hasError || _currentUrlIndex >= widget.urls.length) {
      print('🖼️ All URLs failed or no URLs available');
      return Center(
        child: Icon(
          widget.placeholderIcon,
          size: widget.placeholderSize,
          color: Colors.grey[400],
        ),
      );
    }

    final currentUrl = widget.urls[_currentUrlIndex];
    print(
      '🖼️ Trying URL ${_currentUrlIndex + 1}/${widget.urls.length}: $currentUrl',
    );

    return Image.network(
      currentUrl,
      fit: widget.fit,
      width: widget.width,
      height: widget.height,
      errorBuilder: (context, error, stackTrace) {
        print('🖼️ Failed to load: $currentUrl - Error: $error');
        // Try next URL if available
        if (_currentUrlIndex < widget.urls.length - 1) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              setState(() {
                _currentUrlIndex++;
                _hasError = false;
              });
            }
          });
          // Return loading state while trying next URL
          return Center(
            child: Icon(
              widget.placeholderIcon,
              size: widget.placeholderSize,
              color: Colors.grey[300],
            ),
          );
        } else {
          // All URLs failed
          print('🖼️ All ${widget.urls.length} URLs failed for image');
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              setState(() {
                _hasError = true;
              });
            }
          });
          return Container(); // Will show error state on next build
        }
      },
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) {
          print('🖼️ ✅ Successfully loaded: $currentUrl');
          return child;
        }
        return Center(
          child: Icon(
            widget.placeholderIcon,
            size: widget.placeholderSize,
            color: Colors.grey[300],
          ),
        );
      },
    );
  }
}

// Helper function to show fly-to-cart animation
void showFlyToCartAnimation(
  BuildContext context,
  Offset startPosition,
  Color color,
) {
  final overlay = Overlay.of(context);

  // Calculate end position - cart icon is in header at top right
  // Header: SafeArea + Padding(vertical: 10) + Row with cart icon at end
  // Cart icon has padding of 8, so center is at: screenWidth - 16(padding) - 8(icon padding) - 12(icon center)
  final screenSize = MediaQuery.of(context).size;
  final statusBarHeight = MediaQuery.of(context).padding.top;
  final endPosition = Offset(
    screenSize.width -
        36, // Right side: 16(padding) + 8(icon padding) + 12(icon center)
    statusBarHeight +
        30, // SafeArea top + vertical padding(10) + half of icon height
  );

  late OverlayEntry overlayEntry;

  overlayEntry = OverlayEntry(
    builder: (context) => _FlyToCartAnimation(
      startPosition: startPosition,
      endPosition: endPosition,
      color: color,
      onComplete: () {
        overlayEntry.remove();
      },
    ),
  );

  overlay.insert(overlayEntry);
}

// Fly to cart animation widget
class _FlyToCartAnimation extends StatefulWidget {
  final Offset startPosition;
  final Offset endPosition;
  final Color color;
  final VoidCallback onComplete;

  const _FlyToCartAnimation({
    required this.startPosition,
    required this.endPosition,
    required this.color,
    required this.onComplete,
  });

  @override
  State<_FlyToCartAnimation> createState() => _FlyToCartAnimationState();
}

class _FlyToCartAnimationState extends State<_FlyToCartAnimation>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );

    _animation = CurvedAnimation(parent: _controller, curve: Curves.easeInOut);

    _controller.forward().then((_) {
      widget.onComplete();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        // Calculate current position along a curved path
        final t = _animation.value;

        // Create a curved path (parabolic arc)
        final dx =
            widget.startPosition.dx +
            (widget.endPosition.dx - widget.startPosition.dx) * t;
        final dy =
            widget.startPosition.dy +
            (widget.endPosition.dy - widget.startPosition.dy) * t -
            sin(t * pi) * 100; // Arc height

        // Scale down as it moves
        final scale = 1.0 - (t * 0.5);

        // Fade out near the end
        final opacity = t > 0.8 ? (1.0 - t) * 5 : 1.0;

        return Positioned(
          left: dx - 15,
          top: dy - 15,
          child: Opacity(
            opacity: opacity.clamp(0.0, 1.0),
            child: Transform.scale(
              scale: scale,
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: widget.color,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: widget.color.withOpacity(0.5),
                      blurRadius: 8,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.shopping_cart,
                  color: Colors.white,
                  size: 16,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// Global checkout modal function
void showCheckoutModal(
  BuildContext context,
  ProductsController controller, {
  VoidCallback? onOrderPlaced,
}) {
  const Color navyBlue = Color(0xFF000080);
  final locationController = TextEditingController();
  final messageController = TextEditingController();
  bool isLoading = false;

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    isDismissible: true,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => Container(
        height: MediaQuery.of(context).size.height * 0.85,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
        ),
        child: isLoading
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const CircularProgressIndicator(color: navyBlue),
                    const SizedBox(height: 20),
                    const Text(
                      'Placing your order...',
                      style: TextStyle(fontSize: 16, color: navyBlue),
                    ),
                  ],
                ),
              )
            : Column(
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
                        const Text(
                          'Checkout',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: navyBlue,
                          ),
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
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Order Summary Section
                          const Text(
                            'Order Summary',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: navyBlue,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.grey[50],
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.grey[200]!),
                            ),
                            child: Obx(
                              () => Column(
                                children: [
                                  ...controller.cartItems.map(
                                    (item) => Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 12,
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Expanded(
                                            child: Text(
                                              '${item['product_name']} x${item['cart_quantity'] ?? 1}',
                                              style: const TextStyle(
                                                fontSize: 14,
                                              ),
                                            ),
                                          ),
                                          Text(
                                            '\u20B1${((item['product_price'] ?? 0).toDouble() * (item['cart_quantity'] ?? 1)).toStringAsFixed(2)}',
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const Divider(),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      const Text(
                                        'Total',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      Text(
                                        '\u20B1${controller.getCartTotal().toStringAsFixed(2)}',
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                          color: navyBlue,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),

                          const SizedBox(height: 24),

                          // Location Section
                          const Text(
                            'Pickup Location *',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: navyBlue,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.grey[300]!),
                            ),
                            child: TextField(
                              controller: locationController,
                              decoration: InputDecoration(
                                hintText:
                                    'Enter pickup location (e.g., USTP Canteen)',
                                hintStyle: TextStyle(color: Colors.grey[400]),
                                border: InputBorder.none,
                                contentPadding: const EdgeInsets.all(16),
                                prefixIcon: const Icon(
                                  Icons.location_on,
                                  color: navyBlue,
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 24),

                          // Message Section (Optional)
                          Row(
                            children: [
                              const Text(
                                'Message',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: navyBlue,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '(Optional)',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey[500],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.grey[300]!),
                            ),
                            child: TextField(
                              controller: messageController,
                              maxLines: 3,
                              decoration: InputDecoration(
                                hintText: 'Any Message ',
                                hintStyle: TextStyle(color: Colors.grey[400]),
                                border: InputBorder.none,
                                contentPadding: const EdgeInsets.all(16),
                                prefixIcon: Padding(
                                  padding: const EdgeInsets.only(bottom: 40),
                                  child: const Icon(
                                    Icons.message,
                                    color: navyBlue,
                                  ),
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 30),
                        ],
                      ),
                    ),
                  ),

                  // Place Order Button
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 10,
                          offset: const Offset(0, -5),
                        ),
                      ],
                    ),
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () async {
                          if (locationController.text.trim().isEmpty) {
                            Get.snackbar(
                              'Location Required',
                              'Please enter a pickup location',
                              snackPosition: SnackPosition.TOP,
                              backgroundColor: Colors.orange,
                              colorText: Colors.white,
                            );
                            return;
                          }

                          // Show loading inside modal
                          setState(() => isLoading = true);

                          try {
                            // Place order for each item in cart
                            final studentId = UserSession.studentId ?? 'guest';
                            final cartItemsCopy =
                                List<Map<String, dynamic>>.from(
                                  controller.cartItems,
                                );

                            for (var item in cartItemsCopy) {
                              final orderResult =
                                  await AfprotechApiService.createOrder(
                                    studentId: studentId,
                                    productId: item['product_id'] ?? 0,
                                    productName:
                                        item['product_name'] ?? 'Unknown',
                                    quantity: item['cart_quantity'] ?? 1,
                                    totalPrice:
                                        (item['product_price'] ?? 0)
                                            .toDouble() *
                                        (item['cart_quantity'] ?? 1),
                                    deliveryLocation: locationController.text
                                        .trim(),
                                    message: messageController.text.trim(),
                                  );

                              // Add order to history if successful
                              if (orderResult['success'] == true) {
                                // Use server response data if available, otherwise use local data
                                final serverOrderData = orderResult['data'];
                                final orderData = {
                                  'order_id':
                                      serverOrderData?['order_id'] ??
                                      orderResult['order_id'] ??
                                      DateTime.now().millisecondsSinceEpoch,
                                  'order_number':
                                      serverOrderData?['order_number'] ??
                                      orderResult['order_number'] ??
                                      'ORD${DateTime.now().millisecondsSinceEpoch}',
                                  'student_id':
                                      serverOrderData?['student_id'] ??
                                      studentId,
                                  'product_id':
                                      serverOrderData?['product_id'] ??
                                      item['product_id'] ??
                                      0,
                                  'product_name':
                                      serverOrderData?['product_name'] ??
                                      item['product_name'] ??
                                      'Unknown',
                                  'quantity':
                                      serverOrderData?['quantity'] ??
                                      item['cart_quantity'] ??
                                      1,
                                  'total_price':
                                      serverOrderData?['total_price'] ??
                                      (item['product_price'] ?? 0).toDouble() *
                                          (item['cart_quantity'] ?? 1),
                                  'delivery_location':
                                      serverOrderData?['delivery_location'] ??
                                      locationController.text.trim(),
                                  'message':
                                      serverOrderData?['message'] ??
                                      messageController.text.trim(),
                                  'order_status':
                                      serverOrderData?['order_status'] ??
                                      'pending',
                                  'order_date':
                                      serverOrderData?['order_date'] ??
                                      DateTime.now().toIso8601String(),
                                  'created_at':
                                      serverOrderData?['created_at'] ??
                                      DateTime.now().toIso8601String(),
                                };

                                // Add to local history immediately for instant UI update
                                controller.addOrderToHistory(orderData);
                              }
                            }

                            // Clear cart
                            controller.clearCart();

                            // Close modal
                            Navigator.pop(context);

                            // Show success popup dialog
                            _showOrderSuccessDialog(context, onOrderPlaced);
                          } catch (e) {
                            print('Order error: $e');
                            setState(() => isLoading = false);
                            Get.snackbar(
                              'Order Failed',
                              'Could not place order. Please try again.',
                              snackPosition: SnackPosition.TOP,
                              backgroundColor: Colors.red,
                              colorText: Colors.white,
                            );
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: navyBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Place Order',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    ),
  );
}

// Success dialog popup
void _showOrderSuccessDialog(
  BuildContext context,
  VoidCallback? onOrderPlaced,
) {
  const Color navyBlue = Color(0xFF000080);

  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (context) => Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_circle,
                color: Colors.green,
                size: 50,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Thank You!',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: navyBlue,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Your order has been placed successfully and added to My Orders.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () async {
                  Navigator.pop(context);

                  // Refresh orders from server to ensure sync
                  try {
                    final controller = Get.find<ProductsController>();
                    await controller.loadUserOrders();
                  } catch (e) {
                    // Handle error silently
                  }

                  if (onOrderPlaced != null) onOrderPlaced();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: navyBlue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'OK',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

// Buy Now checkout modal (for single product without adding to cart)
void showBuyNowCheckoutModal(
  BuildContext context,
  ProductsController controller, {
  VoidCallback? onOrderPlaced,
}) {
  const Color navyBlue = Color(0xFF000080);
  final locationController = TextEditingController();
  final messageController = TextEditingController();
  bool isLoading = false;

  // Get the buy now items (temporary, not added to cart)
  final buyNowItems = controller.getBuyNowItems();
  final buyNowTotal = controller.getBuyNowTotal();

  if (buyNowItems.isEmpty) {
    Get.snackbar(
      'Error',
      'No product selected',
      snackPosition: SnackPosition.TOP,
      backgroundColor: Colors.red,
      colorText: Colors.white,
    );
    return;
  }

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    isDismissible: true,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => Container(
        height: MediaQuery.of(context).size.height * 0.85,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
        ),
        child: isLoading
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const CircularProgressIndicator(color: navyBlue),
                    const SizedBox(height: 20),
                    const Text(
                      'Placing your order...',
                      style: TextStyle(fontSize: 16, color: navyBlue),
                    ),
                  ],
                ),
              )
            : Column(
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
                        const Text(
                          'Checkout',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: navyBlue,
                          ),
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
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Order Summary Section
                          const Text(
                            'Order Summary',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: navyBlue,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.grey[50],
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.grey[200]!),
                            ),
                            child: Column(
                              children: [
                                ...buyNowItems.map(
                                  (item) => Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            '${item['product_name']} x${item['cart_quantity'] ?? 1}',
                                            style: const TextStyle(
                                              fontSize: 14,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          '\u20B1${((item['product_price'] ?? 0).toDouble() * (item['cart_quantity'] ?? 1)).toStringAsFixed(2)}',
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const Divider(),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      'Total',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      '\u20B1${buyNowTotal.toStringAsFixed(2)}',
                                      style: const TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                        color: navyBlue,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 24),

                          // Location Section
                          const Text(
                            'Pickup Location *',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: navyBlue,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.grey[300]!),
                            ),
                            child: TextField(
                              controller: locationController,
                              decoration: InputDecoration(
                                hintText:
                                    'Enter pickup location (e.g., USTP Canteen)',
                                hintStyle: TextStyle(color: Colors.grey[400]),
                                border: InputBorder.none,
                                contentPadding: const EdgeInsets.all(16),
                                prefixIcon: const Icon(
                                  Icons.location_on,
                                  color: navyBlue,
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 24),

                          // Message Section (Optional)
                          Row(
                            children: [
                              const Text(
                                'Message',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: navyBlue,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '(Optional)',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey[500],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.grey[300]!),
                            ),
                            child: TextField(
                              controller: messageController,
                              maxLines: 3,
                              decoration: InputDecoration(
                                hintText: 'Add messages (Optionals)',
                                hintStyle: TextStyle(color: Colors.grey[400]),
                                border: InputBorder.none,
                                contentPadding: const EdgeInsets.all(16),
                                prefixIcon: const Padding(
                                  padding: EdgeInsets.only(bottom: 40),
                                  child: Icon(Icons.message, color: navyBlue),
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 30),
                        ],
                      ),
                    ),
                  ),

                  // Place Order Button
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 10,
                          offset: const Offset(0, -5),
                        ),
                      ],
                    ),
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () async {
                          if (locationController.text.trim().isEmpty) {
                            Get.snackbar(
                              'Location Required',
                              'Please enter a pickup location',
                              snackPosition: SnackPosition.TOP,
                              backgroundColor: Colors.orange,
                              colorText: Colors.white,
                            );
                            return;
                          }

                          // Show loading inside modal
                          setState(() => isLoading = true);

                          try {
                            // Place order for each item
                            final studentId = UserSession.studentId ?? 'guest';

                            for (var item in buyNowItems) {
                              final orderResult =
                                  await AfprotechApiService.createOrder(
                                    studentId: studentId,
                                    productId: item['product_id'] ?? 0,
                                    productName:
                                        item['product_name'] ?? 'Unknown',
                                    quantity: item['cart_quantity'] ?? 1,
                                    totalPrice:
                                        (item['product_price'] ?? 0)
                                            .toDouble() *
                                        (item['cart_quantity'] ?? 1),
                                    deliveryLocation: locationController.text
                                        .trim(),
                                    message: messageController.text.trim(),
                                  );

                              // Add order to history if successful
                              if (orderResult['success'] == true) {
                                // Use server response data if available, otherwise use local data
                                final serverOrderData = orderResult['data'];
                                final orderData = {
                                  'order_id':
                                      serverOrderData?['order_id'] ??
                                      orderResult['order_id'] ??
                                      DateTime.now().millisecondsSinceEpoch,
                                  'order_number':
                                      serverOrderData?['order_number'] ??
                                      orderResult['order_number'] ??
                                      'ORD${DateTime.now().millisecondsSinceEpoch}',
                                  'student_id':
                                      serverOrderData?['student_id'] ??
                                      studentId,
                                  'product_id':
                                      serverOrderData?['product_id'] ??
                                      item['product_id'] ??
                                      0,
                                  'product_name':
                                      serverOrderData?['product_name'] ??
                                      item['product_name'] ??
                                      'Unknown',
                                  'quantity':
                                      serverOrderData?['quantity'] ??
                                      item['cart_quantity'] ??
                                      1,
                                  'total_price':
                                      serverOrderData?['total_price'] ??
                                      (item['product_price'] ?? 0).toDouble() *
                                          (item['cart_quantity'] ?? 1),
                                  'delivery_location':
                                      serverOrderData?['delivery_location'] ??
                                      locationController.text.trim(),
                                  'message':
                                      serverOrderData?['message'] ??
                                      messageController.text.trim(),
                                  'order_status':
                                      serverOrderData?['order_status'] ??
                                      'pending',
                                  'order_date':
                                      serverOrderData?['order_date'] ??
                                      DateTime.now().toIso8601String(),
                                  'created_at':
                                      serverOrderData?['created_at'] ??
                                      DateTime.now().toIso8601String(),
                                };

                                // Add to local history immediately for instant UI update
                                controller.addOrderToHistory(orderData);
                              }
                            }

                            // Close modal
                            Navigator.pop(context);

                            // Show success popup dialog
                            _showOrderSuccessDialog(context, onOrderPlaced);
                          } catch (e) {
                            print('Order error: $e');
                            setState(() => isLoading = false);
                            Get.snackbar(
                              'Order Failed',
                              'Could not place order. Please try again.',
                              snackPosition: SnackPosition.TOP,
                              backgroundColor: Colors.red,
                              colorText: Colors.white,
                            );
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: navyBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Place Order',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    ),
  );
}

class AfprotechProductsScreen extends StatelessWidget {
  final bool showHeader;

  const AfprotechProductsScreen({super.key, this.showHeader = true});

  // Helper method for safe snackbar display
  void _showSafeSnackbar({
    required String title,
    required String message,
    SnackPosition position = SnackPosition.BOTTOM,
    Color backgroundColor = const Color(0xFF000080),
    Color textColor = Colors.white,
    Duration duration = const Duration(seconds: 2),
    Widget? icon,
  }) {
    // Safely close any existing snackbar first
    try {
      if (Get.isSnackbarOpen == true) {
        Get.closeCurrentSnackbar();
      }
    } catch (e) {
      // Ignore errors when closing snackbar
      print('Warning: Error closing snackbar: $e');
    }

    // Add a small delay to ensure previous snackbar is closed
    Future.delayed(const Duration(milliseconds: 150), () {
      try {
        Get.snackbar(
          title,
          message,
          snackPosition: position,
          backgroundColor: backgroundColor,
          colorText: textColor,
          duration: duration,
          isDismissible: true,
          dismissDirection: DismissDirection.horizontal,
          margin: const EdgeInsets.all(16),
          icon: icon,
        );
      } catch (e) {
        print('Error showing snackbar: $e');
      }
    });
  }

  // Helper method for consistent back navigation
  void _navigateBack(BuildContext context) {
    print('ðŸ”™ Navigating back from Products screen');
    try {
      // Safely close any active snackbars before navigation
      try {
        if (Get.isSnackbarOpen == true) {
          Get.closeCurrentSnackbar();
        }
      } catch (snackbarError) {
        print(
          'Warning: Error closing snackbar during navigation: $snackbarError',
        );
      }

      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
        print('ðŸ”™ Successfully navigated back using Navigator.pop()');
      } else {
        Get.back();
        print('ðŸ”™ Successfully navigated back using Get.back()');
      }
    } catch (e) {
      print('ðŸ”™ Navigation error: $e');
      // Force close the screen
      Navigator.of(context).maybePop();
    }
  }

  // Show slide-up modal for requesting a new product
  void _showAddProductRequestSheet(
    BuildContext context,
    Color mainColor,
    Color textColor,
  ) {
    final nameController = TextEditingController();
    final descriptionController = TextEditingController();
    final priceController = TextEditingController();
    final quantityController = TextEditingController(text: '0');
    final locationController = TextEditingController(text: 'Location');
    final teamController = TextEditingController();
    final prepTimeController = TextEditingController(text: '10');
    String prepUnit = 'Minutes';
    final ImagePicker picker = ImagePicker();
    XFile? selectedImage;
    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.9,
          maxChildSize: 0.95,
          minChildSize: 0.6,
          builder: (context, scrollController) {
            return StatefulBuilder(
              builder: (context, setSheetState) {
                // Local state for product category selection
                String selectedCategory = 'All Products';
                return Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(20),
                      topRight: Radius.circular(20),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 10,
                        offset: const Offset(0, -4),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: EdgeInsets.only(
                      left: 20,
                      right: 20,
                      top: 16,
                      bottom: MediaQuery.of(context).viewInsets.bottom + 20,
                    ),
                    child: SingleChildScrollView(
                      controller: scrollController,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Add New Product',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: mainColor,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.close),
                                onPressed: () => Navigator.of(context).pop(),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Fill in the product details below. After submitting, '
                            'please wait for the admin confirmation.',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey[700],
                            ),
                          ),
                          const SizedBox(height: 20),

                          // Product Name
                          Text(
                            'Product Name',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: nameController,
                            decoration: InputDecoration(
                              hintText: 'Enter product name',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Description
                          Text(
                            'Description',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: descriptionController,
                            maxLines: 3,
                            decoration: InputDecoration(
                              hintText: 'Enter product description',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Category
                          Text(
                            'Category',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.grey.shade400),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: selectedCategory,
                                items: const [
                                  DropdownMenuItem(
                                    value: 'All Products',
                                    child: Text('All Products'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'Popular',
                                    child: Text('Popular'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'Desserts',
                                    child: Text('Desserts'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'Beverages',
                                    child: Text('Beverages'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'Snacks',
                                    child: Text('Snacks'),
                                  ),
                                ],
                                onChanged: (value) {
                                  if (value == null) return;
                                  setSheetState(() {
                                    selectedCategory = value;
                                  });
                                },
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),

                          // Price & Quantity
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Price (\u20B1)',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: textColor,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    TextField(
                                      controller: priceController,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                            decimal: true,
                                          ),
                                      decoration: InputDecoration(
                                        hintText: '0.00',
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Quantity',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: textColor,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    TextField(
                                      controller: quantityController,
                                      keyboardType: TextInputType.number,
                                      decoration: InputDecoration(
                                        hintText: '0',
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // Location
                          Text(
                            'Location',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: locationController,
                            decoration: InputDecoration(
                              hintText: 'Enter location',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Preparation Time
                          Text(
                            'Preparation Time',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              // Time value
                              Expanded(
                                child: TextField(
                                  controller: prepTimeController,
                                  keyboardType: TextInputType.number,
                                  decoration: InputDecoration(
                                    hintText: '10',
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              // Unit dropdown
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: Colors.grey.shade400,
                                    ),
                                  ),
                                  child: DropdownButtonHideUnderline(
                                    child: DropdownButton<String>(
                                      value: prepUnit,
                                      items: const [
                                        DropdownMenuItem(
                                          value: 'Minutes',
                                          child: Text('Minutes'),
                                        ),
                                        DropdownMenuItem(
                                          value: 'Hours',
                                          child: Text('Hours'),
                                        ),
                                      ],
                                      onChanged: (value) {
                                        if (value == null) return;
                                        setSheetState(() {
                                          prepUnit = value;
                                        });
                                      },
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'How long does it take to prepare this product?',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey[600],
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Team (tag with @)
                          Text(
                            'Group Members',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: teamController,
                            decoration: InputDecoration(
                              hintText: 'Add team members with @',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onChanged: (value) {
                              if (value.endsWith('@')) {
                                _showTeamTagPicker(context, teamController);
                              }
                            },
                          ),
                          const SizedBox(height: 16),

                          // Product Image
                          Text(
                            'Product Image',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: Container(
                                  height: 140,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: Colors.grey.shade300,
                                    ),
                                    color: Colors.grey.shade50,
                                  ),
                                  child: selectedImage == null
                                      ? Center(
                                          child: Text(
                                            'No image selected',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey[600],
                                            ),
                                          ),
                                        )
                                      : ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          child: Image.file(
                                            File(selectedImage!.path),
                                            fit: BoxFit.cover,
                                            width: double.infinity,
                                          ),
                                        ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: mainColor,
                                  side: BorderSide(color: mainColor),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                ),
                                onPressed: () async {
                                  try {
                                    final img = await picker.pickImage(
                                      source: ImageSource.gallery,
                                      imageQuality: 85,
                                    );
                                    if (img != null) {
                                      setSheetState(() {
                                        selectedImage = img;
                                      });
                                    }
                                  } catch (_) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Unable to open gallery. Please try again.',
                                        ),
                                      ),
                                    );
                                  }
                                },
                                icon: const Icon(Icons.photo_library, size: 18),
                                label: const Text(
                                  'Choose Image',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 24),

                          // Submit button
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: mainColor,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              onPressed: isSubmitting
                                  ? null
                                  : () async {
                                      // Validate fields
                                      if (nameController.text.trim().isEmpty) {
                                        _showSafeSnackbar(
                                          title: 'Validation Error',
                                          message:
                                              'Please enter a product name',
                                          backgroundColor: Colors.orange,
                                        );
                                        return;
                                      }

                                      if (descriptionController.text
                                          .trim()
                                          .isEmpty) {
                                        _showSafeSnackbar(
                                          title: 'Validation Error',
                                          message:
                                              'Please enter a product description',
                                          backgroundColor: Colors.orange,
                                        );
                                        return;
                                      }

                                      final price = double.tryParse(
                                        priceController.text.trim(),
                                      );
                                      if (price == null || price <= 0) {
                                        _showSafeSnackbar(
                                          title: 'Validation Error',
                                          message:
                                              'Please enter a valid price greater than 0',
                                          backgroundColor: Colors.orange,
                                        );
                                        return;
                                      }

                                      final quantity = int.tryParse(
                                        quantityController.text.trim(),
                                      );
                                      if (quantity == null || quantity < 0) {
                                        _showSafeSnackbar(
                                          title: 'Validation Error',
                                          message:
                                              'Please enter a valid quantity (0 or greater)',
                                          backgroundColor: Colors.orange,
                                        );
                                        return;
                                      }

                                      final prepTime =
                                          int.tryParse(
                                            prepTimeController.text.trim(),
                                          ) ??
                                          10;

                                      // Get student ID
                                      final studentId = UserSession.studentId;
                                      if (studentId == null ||
                                          studentId.isEmpty) {
                                        _showSafeSnackbar(
                                          title: 'Authentication Error',
                                          message:
                                              'Please log in to submit a product',
                                          backgroundColor: Colors.red,
                                        );
                                        return;
                                      }

                                      // Parse team members from @mentions (remove duplicates)
                                      List<Map<String, dynamic>> teamMembers =
                                          [];
                                      final Set<String> seenNames =
                                          {}; // Track names to prevent duplicates
                                      final teamText = teamController.text
                                          .trim();
                                      if (teamText.isNotEmpty) {
                                        // Extract @mentions - format: @Name1 @Name2
                                        final mentions = RegExp(
                                          r'@([^@\s]+)',
                                        ).allMatches(teamText);
                                        for (var match in mentions) {
                                          final name = match.group(1)?.trim();
                                          if (name != null && name.isNotEmpty) {
                                            // Check for duplicates (case-insensitive)
                                            final nameLower = name
                                                .toLowerCase();
                                            if (!seenNames.contains(
                                              nameLower,
                                            )) {
                                              seenNames.add(nameLower);
                                              teamMembers.add({
                                                'name': name,
                                                'student_id':
                                                    '', // Will be resolved on backend if needed
                                              });
                                            }
                                          }
                                        }
                                      }

                                      // Convert image to base64 if selected
                                      String? imageBase64;
                                      if (selectedImage != null) {
                                        try {
                                          final imageBytes =
                                              await selectedImage!
                                                  .readAsBytes();

                                          // Compress the image to reduce size
                                          final compressedBytes =
                                              await FlutterImageCompress.compressWithList(
                                                imageBytes,
                                                minWidth: 1024,
                                                minHeight: 1024,
                                                quality: 70,
                                              );

                                          imageBase64 = base64Encode(
                                            compressedBytes,
                                          );
                                        } catch (e) {
                                          print('Error encoding image: $e');
                                          // Continue without image
                                        }
                                      }

                                      // Set loading state
                                      setSheetState(() {
                                        isSubmitting = true;
                                      });

                                      try {
                                        // Submit product request
                                        final result =
                                            await AfprotechApiService.submitStudentProduct(
                                              studentId: studentId,
                                              firstName:
                                                  UserSession.firstName ?? '',
                                              middleName:
                                                  UserSession.middleName,
                                              lastName:
                                                  UserSession.lastName ?? '',
                                              groupMembers: teamController.text
                                                  .trim(),
                                              productName: nameController.text
                                                  .trim(),
                                              productDescription:
                                                  descriptionController.text
                                                      .trim(),
                                              productPrice: price,
                                              productQuantity: quantity,
                                              productLocation:
                                                  locationController.text
                                                      .trim()
                                                      .isEmpty
                                                  ? 'USTP MOBOD'
                                                  : locationController.text
                                                        .trim(),
                                              preparationTime: prepTime,
                                              preparationUnit: prepUnit,
                                              productImage: imageBase64,
                                              productCategory: selectedCategory,
                                            );

                                        // Reset loading state
                                        setSheetState(() {
                                          isSubmitting = false;
                                        });

                                        // Show success or error message
                                        if (result['success'] == true) {
                                          final productName = nameController
                                              .text
                                              .trim();

                                          // Close modal first
                                          Navigator.of(context).pop();

                                          // Wait a bit then show success dialog using Get
                                          await Future.delayed(
                                            const Duration(milliseconds: 400),
                                          );

                                          // Show success dialog using Get.dialog (doesn't need context)
                                          Get.dialog(
                                            AlertDialog(
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(20),
                                              ),
                                              content: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.all(
                                                          16,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color:
                                                          Colors.green.shade50,
                                                      shape: BoxShape.circle,
                                                    ),
                                                    child: Icon(
                                                      Icons.check_circle,
                                                      color: Colors.green,
                                                      size: 64,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 24),
                                                  const Text(
                                                    'Success!',
                                                    style: TextStyle(
                                                      fontSize: 24,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: Colors.black87,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 16),
                                                  Text(
                                                    'Product "$productName" has been submitted.',
                                                    textAlign: TextAlign.center,
                                                    style: const TextStyle(
                                                      fontSize: 16,
                                                      color: Colors.black54,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 12),
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 16,
                                                          vertical: 12,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color:
                                                          Colors.orange.shade50,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            12,
                                                          ),
                                                      border: Border.all(
                                                        color: Colors
                                                            .orange
                                                            .shade200,
                                                        width: 1,
                                                      ),
                                                    ),
                                                    child: Row(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      children: [
                                                        Icon(
                                                          Icons.hourglass_empty,
                                                          color: Colors
                                                              .orange
                                                              .shade700,
                                                          size: 20,
                                                        ),
                                                        const SizedBox(
                                                          width: 8,
                                                        ),
                                                        Flexible(
                                                          child: Text(
                                                            'Waiting for Admin Approval',
                                                            style: TextStyle(
                                                              fontSize: 14,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
                                                              color: Colors
                                                                  .orange
                                                                  .shade700,
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  const SizedBox(height: 24),
                                                  SizedBox(
                                                    width: double.infinity,
                                                    child: ElevatedButton(
                                                      onPressed: () {
                                                        print(
                                                          'OK button pressed',
                                                        );
                                                        // Close the dialog using Get.back()
                                                        Get.back();
                                                      },
                                                      style: ElevatedButton.styleFrom(
                                                        backgroundColor:
                                                            Colors.green,
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              vertical: 14,
                                                            ),
                                                        shape: RoundedRectangleBorder(
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                12,
                                                              ),
                                                        ),
                                                        elevation: 2,
                                                      ),
                                                      child: const Text(
                                                        'OK',
                                                        style: TextStyle(
                                                          fontSize: 16,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color: Colors.white,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            barrierDismissible:
                                                true, // Allow tapping outside to dismiss
                                          );
                                        } else {
                                          // Close modal first
                                          Navigator.of(context).pop();
                                          await Future.delayed(
                                            const Duration(milliseconds: 300),
                                          );

                                          // Show error dialog
                                          Get.dialog(
                                            AlertDialog(
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(20),
                                              ),
                                              content: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.all(
                                                          16,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: Colors.red.shade50,
                                                      shape: BoxShape.circle,
                                                    ),
                                                    child: Icon(
                                                      Icons.error,
                                                      color: Colors.red,
                                                      size: 64,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 24),
                                                  const Text(
                                                    'Submission Failed',
                                                    style: TextStyle(
                                                      fontSize: 24,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      color: Colors.black87,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 16),
                                                  Text(
                                                    result['message'] ??
                                                        'Failed to submit product request',
                                                    textAlign: TextAlign.center,
                                                    style: const TextStyle(
                                                      fontSize: 16,
                                                      color: Colors.black54,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 24),
                                                  SizedBox(
                                                    width: double.infinity,
                                                    child: ElevatedButton(
                                                      onPressed: () {
                                                        // Close the dialog using Navigator instead of Get.back()
                                                        Navigator.of(
                                                          Get.context!,
                                                        ).pop();
                                                      },
                                                      style: ElevatedButton.styleFrom(
                                                        backgroundColor:
                                                            Colors.red,
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              vertical: 14,
                                                            ),
                                                        shape: RoundedRectangleBorder(
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                12,
                                                              ),
                                                        ),
                                                      ),
                                                      child: const Text(
                                                        'OK',
                                                        style: TextStyle(
                                                          fontSize: 16,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color: Colors.white,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            barrierDismissible: false,
                                          );
                                        }
                                      } catch (e) {
                                        print('Error submitting product: $e');

                                        // Reset loading state
                                        setSheetState(() {
                                          isSubmitting = false;
                                        });

                                        // Close the modal
                                        Navigator.of(context).pop();
                                        await Future.delayed(
                                          const Duration(milliseconds: 300),
                                        );

                                        // Show error dialog
                                        Get.dialog(
                                          AlertDialog(
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                            ),
                                            content: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Container(
                                                  padding: const EdgeInsets.all(
                                                    16,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: Colors.red.shade50,
                                                    shape: BoxShape.circle,
                                                  ),
                                                  child: Icon(
                                                    Icons.error,
                                                    color: Colors.red,
                                                    size: 64,
                                                  ),
                                                ),
                                                const SizedBox(height: 24),
                                                const Text(
                                                  'Submission Failed',
                                                  style: TextStyle(
                                                    fontSize: 24,
                                                    fontWeight: FontWeight.bold,
                                                    color: Colors.black87,
                                                  ),
                                                ),
                                                const SizedBox(height: 16),
                                                const Text(
                                                  'Failed to submit product request. Please try again.',
                                                  textAlign: TextAlign.center,
                                                  style: TextStyle(
                                                    fontSize: 16,
                                                    color: Colors.black54,
                                                  ),
                                                ),
                                                const SizedBox(height: 24),
                                                SizedBox(
                                                  width: double.infinity,
                                                  child: ElevatedButton(
                                                    onPressed: () {
                                                      // Close the dialog using Navigator instead of Get.back()
                                                      Navigator.of(
                                                        Get.context!,
                                                      ).pop();
                                                    },
                                                    style: ElevatedButton.styleFrom(
                                                      backgroundColor:
                                                          Colors.red,
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            vertical: 14,
                                                          ),
                                                      shape: RoundedRectangleBorder(
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              12,
                                                            ),
                                                      ),
                                                    ),
                                                    child: const Text(
                                                      'OK',
                                                      style: TextStyle(
                                                        fontSize: 16,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: Colors.white,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          barrierDismissible: false,
                                        );
                                      }
                                    },
                              child: isSubmitting
                                  ? const Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            color: Colors.white,
                                            strokeWidth: 2,
                                          ),
                                        ),
                                        SizedBox(width: 12),
                                        Text('Submitting...'),
                                      ],
                                    )
                                  : const Text(
                                      'Add Product',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 15,
                                      ),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  // Simple @-mention picker for team field
  void _showTeamTagPicker(
    BuildContext context,
    TextEditingController teamController,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _TeamTagPickerContent(teamController: teamController),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Get the existing ProductsController instance or create if not exists
    ProductsController controller;
    try {
      controller = Get.find<ProductsController>();
      print(
        'ðŸ” Products: Using existing controller with ${controller.userOrders.length} orders',
      );
    } catch (e) {
      print('ðŸ” Products: Creating new controller');
      controller = Get.put(ProductsController(), permanent: true);
    }
    final Color navyBlue = const Color(0xFF000080);

    Color scaffoldBg = Colors.white;
    Color mainColor = navyBlue;
    Color textColor = Colors.black;

    Widget content = showHeader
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
                        onTap: () => _navigateBack(context),
                        borderRadius: BorderRadius.circular(20),
                        child: CircleAvatar(
                          backgroundColor: Colors.white,
                          child: Icon(
                            Icons.arrow_back_ios,
                            color: navyBlue,
                            size: 20,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),

                      // Logo & Title
                      Expanded(
                        child: Column(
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
                      ),

                      // Cart Icon in Header
                      _buildCartIcon(Colors.black, navyBlue),
                    ],
                  ),
                ),

                // MAIN CONTENT SCROLL
                Expanded(
                  child: _buildContent(textColor, mainColor, controller),
                ),
              ],
            ),
          )
        : _buildContent(textColor, mainColor, controller);

    return Scaffold(
      backgroundColor: scaffoldBg,
      body: content,
      // Floating + button in bottom-right of product section
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: Container(
        margin: const EdgeInsets.only(bottom: 16, right: 8),
        child: FloatingActionButton(
          backgroundColor: const Color(0xFF000080),
          elevation: 6,
          onPressed: () {
            _showAddProductRequestSheet(context, mainColor, textColor);
          },
          child: const Icon(Icons.add, color: Colors.white),
        ),
      ),
    );
  }

  Widget _buildContent(
    Color textColor,
    Color mainColor,
    ProductsController controller,
  ) {
    return Obx(() {
      if (controller.isLoading.value) {
        return const Center(
          child: CircularProgressIndicator(color: Color(0xFF000080)),
        );
      }

      return RefreshIndicator(
        onRefresh: controller.loadProducts,
        color: const Color(0xFF000080),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 20),
                _buildSearchBar(textColor, mainColor, controller),
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerRight,
                  child: _buildCartIcon(textColor, mainColor),
                ),
                const SizedBox(height: 16),
                _buildCategoryFilter(textColor, mainColor, controller),
                const SizedBox(height: 20),

                if (controller.allProducts.isEmpty)
                  _buildEmptyState(textColor)
                else
                  Obx(() {
                    // Show filtered products when a specific category is selected
                    if (controller.selectedCategory.value != 'All') {
                      return _buildFilteredProductsGrid(
                        textColor,
                        mainColor,
                        controller,
                      );
                    }
                    // Show all sections when "All" is selected
                    return Column(
                      children: [
                        _buildCategorySection(
                          "All Products",
                          textColor,
                          mainColor,
                          controller,
                        ),
                        const SizedBox(height: 30),
                        _buildPopularSection(textColor, mainColor, controller),
                        const SizedBox(height: 30),
                        _buildCategorySection(
                          "Beverages",
                          textColor,
                          mainColor,
                          controller,
                        ),
                        const SizedBox(height: 30),
                        _buildCategorySection(
                          "Desserts",
                          textColor,
                          mainColor,
                          controller,
                        ),
                        const SizedBox(height: 30),
                        _buildCategorySection(
                          "Snacks",
                          textColor,
                          mainColor,
                          controller,
                        ),
                      ],
                    );
                  }),
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _buildSearchBar(
    Color textColor,
    Color mainColor,
    ProductsController controller,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.grey[300]!, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: RawAutocomplete<String>(
        optionsBuilder: (TextEditingValue textEditingValue) {
          final query = textEditingValue.text.toLowerCase().trim();
          if (query.isEmpty) {
            // Return first 5 product names when no query
            return controller.allProducts
                .map((product) => product['product_name'] as String? ?? '')
                .where((name) => name.isNotEmpty)
                .take(5)
                .toList();
          } else {
            // Return matching product names
            return controller.allProducts
                .map((product) => product['product_name'] as String? ?? '')
                .where(
                  (name) =>
                      name.isNotEmpty && name.toLowerCase().contains(query),
                )
                .take(5)
                .toList();
          }
        },
        onSelected: (String selection) {
          controller.updateSearchQuery(selection);
        },
        fieldViewBuilder:
            (
              BuildContext context,
              TextEditingController textEditingController,
              FocusNode focusNode,
              VoidCallback onFieldSubmitted,
            ) {
              return TextField(
                controller: textEditingController,
                focusNode: focusNode,
                style: TextStyle(color: textColor),
                decoration: InputDecoration(
                  hintText: "Search products...",
                  hintStyle: TextStyle(color: Colors.grey[600], fontSize: 16),
                  prefixIcon: Icon(Icons.search, color: mainColor, size: 22),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 16,
                  ),
                ),
                onChanged: (value) {
                  controller.updateSearchQuery(textEditingController.text);
                },
                onSubmitted: (value) {
                  onFieldSubmitted();
                },
              );
            },
        optionsViewBuilder:
            (
              BuildContext context,
              AutocompleteOnSelected<String> onSelected,
              Iterable<String> options,
            ) {
              return Align(
                alignment: Alignment.topCenter, // Center the dropdown
                child: Material(
                  elevation: 4.0,
                  borderRadius: BorderRadius.circular(
                    12,
                  ), // Increased border radius
                  child: Container(
                    constraints: BoxConstraints(
                      maxHeight:
                          options.length *
                          56.0, // Height based on number of items
                      maxWidth:
                          MediaQuery.of(context).size.width -
                          64, // Narrower width
                    ),
                    width:
                        MediaQuery.of(context).size.width -
                        64, // Match container width
                    child: ListView.builder(
                      padding: EdgeInsets.zero,
                      shrinkWrap: true,
                      itemCount: options.length,
                      itemBuilder: (BuildContext context, int index) {
                        final String option = options.elementAt(index);
                        return ListTile(
                          dense: true, // Make list tiles more compact
                          title: Text(
                            option,
                            style: TextStyle(color: textColor, fontSize: 14),
                          ),
                          onTap: () {
                            onSelected(option);
                          },
                        );
                      },
                    ),
                  ),
                ),
              );
            },
      ),
    );
  }

  Widget _buildCategoryFilter(
    Color textColor,
    Color mainColor,
    ProductsController controller,
  ) {
    final categories = ['All', 'Desserts', 'Snacks', 'Beverages'];

    return SizedBox(
      height: 40,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: categories.length,
        itemBuilder: (context, index) {
          final category = categories[index];

          return Obx(() {
            final isSelected = controller.selectedCategory.value == category;

            return Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilterChip(
                label: Text(category),
                selected: isSelected,
                onSelected: (selected) {
                  controller.updateSelectedCategory(category);
                },
                selectedColor: const Color(0xFF000080).withValues(alpha: 0.2),
                checkmarkColor: const Color(0xFF000080),
                labelStyle: TextStyle(
                  color: isSelected ? const Color(0xFF000080) : textColor,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            );
          });
        },
      ),
    );
  }

  Widget _buildEmptyState(Color textColor) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SizedBox(height: 60),
          Icon(Icons.shopping_bag_outlined, size: 80, color: Colors.grey[400]),
          const SizedBox(height: 16),
          Text(
            "No Products Available",
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            "Check back later for new products",
            style: TextStyle(fontSize: 16, color: Colors.grey[500]),
          ),
        ],
      ),
    );
  }

  Widget _buildFilteredProductsGrid(
    Color textColor,
    Color mainColor,
    ProductsController controller,
  ) {
    return Obx(() {
      final filteredProducts = controller.filteredProducts;

      if (filteredProducts.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 60),
              Icon(Icons.search_off, size: 80, color: Colors.grey[400]),
              const SizedBox(height: 16),
              Text(
                "No Products Found",
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey[600],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                "Try selecting a different category",
                style: TextStyle(fontSize: 14, color: Colors.grey[500]),
              ),
            ],
          ),
        );
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            controller.selectedCategory.value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          const SizedBox(height: 16),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 0.75,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
            ),
            itemCount: filteredProducts.length,
            itemBuilder: (context, index) {
              final product = filteredProducts[index];
              return _buildProductCard(
                context,
                product,
                textColor,
                mainColor,
                controller,
              );
            },
          ),
        ],
      );
    });
  }

  Widget _buildCategorySection(
    String category,
    Color textColor,
    Color mainColor,
    ProductsController controller,
  ) {
    return Obx(() {
      final categoryProducts = controller.getProductsByCategory(category);

      if (categoryProducts.isEmpty) {
        return const SizedBox.shrink();
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                category,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: textColor,
                ),
              ),
              if (categoryProducts.length > 6)
                TextButton(
                  onPressed: () {
                    controller.updateSelectedCategory(
                      category == "All Products" ? "All" : category,
                    );
                  },
                  child: Text(
                    "See More",
                    style: TextStyle(
                      color: mainColor,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          _buildProductGrid(
            categoryProducts.take(6).toList(),
            textColor,
            mainColor,
            controller,
          ),
        ],
      );
    });
  }

  Widget _buildPopularSection(
    Color textColor,
    Color mainColor,
    ProductsController controller,
  ) {
    return Obx(() {
      final popularProducts = controller.getProductsByCategory("Popular");

      if (popularProducts.isEmpty) {
        return const SizedBox.shrink();
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Text(
                    "Popular",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(Icons.trending_up, color: Colors.orange, size: 20),
                ],
              ),
              if (popularProducts.length > 6)
                TextButton(
                  onPressed: () {
                    controller.updateSelectedCategory("Popular");
                  },
                  child: Text(
                    "See More",
                    style: TextStyle(
                      color: mainColor,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          _buildProductGrid(
            popularProducts.take(6).toList(),
            textColor,
            mainColor,
            controller,
          ),
        ],
      );
    });
  }

  Widget _buildProductGrid(
    List<Map<String, dynamic>> products,
    Color textColor,
    Color mainColor,
    ProductsController controller,
  ) {
    if (products.isEmpty) {
      return const SizedBox.shrink();
    }

    return SizedBox(
      height: 200, // Reduced height to fix overflow
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: products.length,
        itemBuilder: (context, index) {
          final product = products[index];
          return Padding(
            padding: EdgeInsets.only(
              left: index == 0 ? 0 : 16,
              right: index == products.length - 1 ? 0 : 0,
            ),
            child: SizedBox(
              width: 180,
              child: _buildProductCard(
                context,
                product,
                textColor,
                mainColor,
                controller,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildProductCard(
    BuildContext context,
    Map<String, dynamic> product,
    Color textColor,
    Color mainColor,
    ProductsController controller,
  ) {
    final isOutOfStock = (product['product_quantity'] ?? 0) == 0;
    final currentStudentId = UserSession.studentId;
    final creatorId = product['creator_student_id']?.toString();
    final bool isOwner =
        currentStudentId != null &&
        currentStudentId.isNotEmpty &&
        creatorId != null &&
        creatorId.isNotEmpty &&
        currentStudentId == creatorId;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // Main Card Content
        InkWell(
          onTap: () {
            print('ðŸ”¥ Product card tapped: ${product['product_name']}');

            try {
              HapticFeedback.lightImpact();
              controller.selectProduct(product);

              try {
                Get.to(() => const ProductDetailsScreen());
              } catch (navError) {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => const ProductDetailsScreen(),
                  ),
                );
              }
            } catch (e) {
              print('âŒ Error in onTap: $e');
              _showSafeSnackbar(
                title: 'Navigation Error',
                message: 'Failed to open product details: $e',
                backgroundColor: Colors.red,
                duration: const Duration(seconds: 3),
              );
            }
          },
          borderRadius: BorderRadius.circular(16),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Product Image
                Expanded(
                  flex: 3,
                  child: SizedBox(
                    width: double.infinity,
                    child: ClipRRect(
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(16),
                        topRight: Radius.circular(16),
                      ),
                      child: buildProductImageWidget(
                        product['product_image'],
                        fit: BoxFit.cover,
                        productName: product['product_name'],
                        productCategory: product['product_category'],
                      ),
                    ),
                  ),
                ),

                // Product Info
                Expanded(
                  flex: 2,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Product Name
                        Text(
                          product['product_name'] ?? 'Unknown Product',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: textColor,
                            height: 1.2,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),

                        // Price
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '\u20B1${_formatPrice(product['product_price'])}',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF000080),
                              ),
                            ),
                            if (isOutOfStock)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.red,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const Text(
                                  'SOLD OUT',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 8,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        // Favorite Button (Top Right)
        Positioned(
          top: 8,
          right: 8,
          child: Obx(
            () => GestureDetector(
              onTap: () {
                HapticFeedback.lightImpact();
                controller.addToFavoritesFromGrid(product);
              },
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.9),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.1),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(
                  controller.isProductFavorite(product['product_id'])
                      ? Icons.favorite
                      : Icons.favorite_border,
                  size: 18,
                  color: controller.isProductFavorite(product['product_id'])
                      ? Colors.red
                      : Colors.grey[600],
                ),
              ),
            ),
          ),
        ),

        // Floating + Button (Bottom Right) - Using Builder to get button position
        if (!isOutOfStock && !isOwner)
          Positioned(
            right: 4,
            bottom: 4,
            child: Builder(
              builder: (buttonContext) {
                return SizedBox(
                  width: 40,
                  height: 40,
                  child: IconButton(
                    onPressed: () {
                      HapticFeedback.lightImpact();

                      // Get actual button position for animation
                      final RenderBox? box =
                          buttonContext.findRenderObject() as RenderBox?;
                      Offset startPosition;
                      if (box != null) {
                        final pos = box.localToGlobal(Offset.zero);
                        startPosition = Offset(
                          pos.dx + 18,
                          pos.dy + 18,
                        ); // Center of button
                      } else {
                        // Fallback position
                        startPosition = Offset(
                          MediaQuery.of(context).size.width - 50,
                          MediaQuery.of(context).size.height / 2,
                        );
                      }

                      // Trigger fly-to-cart animation
                      showFlyToCartAnimation(context, startPosition, mainColor);

                      // Add to cart
                      controller.addToCartFromGrid(product);
                    },
                    padding: EdgeInsets.zero,
                    icon: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: const Color(0xFF000080),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.2),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.add,
                        size: 22,
                        color: Colors.white,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  String _formatPrice(dynamic price) {
    if (price == null) return '0.00';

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

    return priceValue.toStringAsFixed(2);
  }

  Widget _buildCartIcon(Color textColor, Color mainColor) {
    // Use Get.put to ensure controller exists, with permanent: true
    final ProductsController controller = Get.put(
      ProductsController(),
      permanent: true,
    );

    return Obx(
      () => Stack(
        clipBehavior: Clip.none,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                // Navigate to cart screen
                Get.to(() => const CartScreen());
              },
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: FaIcon(
                  FontAwesomeIcons.cartShopping,
                  color: mainColor,
                  size: 30,
                ),
              ),
            ),
          ),
          // Cart badge
          if (controller.cartItems.isNotEmpty)
            Positioned(
              right: 0,
              top: 0,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.red,
                  borderRadius: BorderRadius.circular(10),
                ),
                constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                child: Text(
                  '${controller.cartItems.length}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// Team Tag Picker Content Widget
class _TeamTagPickerContent extends StatefulWidget {
  final TextEditingController teamController;

  const _TeamTagPickerContent({required this.teamController});

  @override
  State<_TeamTagPickerContent> createState() => _TeamTagPickerContentState();
}

class _TeamTagPickerContentState extends State<_TeamTagPickerContent> {
  final searchController = TextEditingController();
  List<Map<String, dynamic>> allStudents = [];
  List<Map<String, dynamic>> filteredResults = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadAllStudents();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Future<void> _loadAllStudents() async {
    setState(() => isLoading = true);
    try {
      print('ðŸ” Loading all students...');
      // Load all students (empty query returns all)
      final data = await AfprotechApiService.searchStudents('');
      print('âœ… Loaded ${data.length} students');
      if (mounted) {
        // Sort students alphabetically by full name
        data.sort((a, b) {
          final aFirstName = (a['first_name'] ?? '').toString();
          final aMiddleName = (a['middle_name'] ?? '').toString();
          final aLastName = (a['last_name'] ?? '').toString();
          final aFullName = [
            aFirstName,
            aMiddleName,
            aLastName,
          ].where((name) => name.trim().isNotEmpty).join(' ').trim();

          final bFirstName = (b['first_name'] ?? '').toString();
          final bMiddleName = (b['middle_name'] ?? '').toString();
          final bLastName = (b['last_name'] ?? '').toString();
          final bFullName = [
            bFirstName,
            bMiddleName,
            bLastName,
          ].where((name) => name.trim().isNotEmpty).join(' ').trim();

          return aFullName.toLowerCase().compareTo(bFullName.toLowerCase());
        });

        setState(() {
          allStudents = data;
          filteredResults = data;
          isLoading = false;
        });
      }
    } catch (e) {
      print('âŒ Error loading students: $e');
      if (mounted) {
        setState(() {
          allStudents = [];
          filteredResults = [];
          isLoading = false;
        });
      }
    }
  }

  void _filterStudents(String query) {
    if (query.trim().isEmpty) {
      setState(() {
        filteredResults = allStudents; // Already sorted from _loadAllStudents
      });
      return;
    }

    final queryLower = query.toLowerCase();
    final filtered = allStudents.where((student) {
      final firstName = (student['first_name'] ?? '').toString().toLowerCase();
      final middleName = (student['middle_name'] ?? '')
          .toString()
          .toLowerCase();
      final lastName = (student['last_name'] ?? '').toString().toLowerCase();
      final idNumber = (student['id_number'] ?? '').toString().toLowerCase();
      final fullName = '$firstName $middleName $lastName'.trim();

      return fullName.contains(queryLower) ||
          firstName.contains(queryLower) ||
          middleName.contains(queryLower) ||
          lastName.contains(queryLower) ||
          idNumber.contains(queryLower);
    }).toList();

    // Sort filtered results alphabetically by full name
    filtered.sort((a, b) {
      final aFirstName = (a['first_name'] ?? '').toString();
      final aMiddleName = (a['middle_name'] ?? '').toString();
      final aLastName = (a['last_name'] ?? '').toString();
      final aFullName = [
        aFirstName,
        aMiddleName,
        aLastName,
      ].where((name) => name.trim().isNotEmpty).join(' ').trim();

      final bFirstName = (b['first_name'] ?? '').toString();
      final bMiddleName = (b['middle_name'] ?? '').toString();
      final bLastName = (b['last_name'] ?? '').toString();
      final bFullName = [
        bFirstName,
        bMiddleName,
        bLastName,
      ].where((name) => name.trim().isNotEmpty).join(' ').trim();

      return aFullName.toLowerCase().compareTo(bFullName.toLowerCase());
    });

    setState(() {
      filteredResults = filtered;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.6,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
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
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: const [
                Text(
                  'Group Members',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF000080),
                  ),
                ),
                CloseButton(),
              ],
            ),
          ),
          // Search field
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: searchController,
              decoration: InputDecoration(
                hintText: 'Search students by name or ID...',
                prefixIcon: const Icon(Icons.search, color: Color(0xFF000080)),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey[300]!),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFF000080)),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
              onChanged: _filterStudents,
            ),
          ),
          const SizedBox(height: 12),
          // Results
          Expanded(
            child: isLoading
                ? const Center(
                    child: CircularProgressIndicator(color: Color(0xFF000080)),
                  )
                : filteredResults.isEmpty
                ? Center(
                    child: Text(
                      searchController.text.trim().isEmpty
                          ? 'Loading students...'
                          : 'No students found',
                      style: TextStyle(color: Colors.grey[600]),
                    ),
                  )
                : ListView.builder(
                    itemCount: filteredResults.length,
                    itemBuilder: (context, index) {
                      final s = filteredResults[index];
                      final firstName = s['first_name'] ?? '';
                      final middleName = s['middle_name'] ?? '';
                      final lastName = s['last_name'] ?? '';
                      final fullName = [
                        firstName,
                        middleName,
                        lastName,
                      ].where((p) => (p as String).trim().isNotEmpty).join(' ');
                      final id = s['id_number'] ?? '';
                      final initials = fullName.isNotEmpty
                          ? fullName.substring(0, 1).toUpperCase()
                          : (id.isNotEmpty ? id.substring(0, 1) : '?');

                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: const Color(
                            0xFF000080,
                          ).withOpacity(0.1),
                          child: Text(
                            initials,
                            style: const TextStyle(
                              color: Color(0xFF000080),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text(
                          fullName.isNotEmpty ? fullName : id.toString(),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: fullName.isNotEmpty ? Text('ID: $id') : null,
                        onTap: () {
                          final text = widget.teamController.text;
                          final atIndex = text.lastIndexOf('@');
                          final before = atIndex >= 0
                              ? text.substring(0, atIndex)
                              : text;

                          // Check if this name already exists in the text
                          final existingMentions = RegExp(
                            r'@([^@\s]+)',
                          ).allMatches(text);
                          bool isDuplicate = false;
                          for (var match in existingMentions) {
                            final existingName = match.group(1)?.trim();
                            if (existingName?.toLowerCase() ==
                                fullName.toLowerCase()) {
                              isDuplicate = true;
                              break;
                            }
                          }

                          if (!isDuplicate) {
                            final newText = '$before@$fullName ';
                            widget.teamController.text = newText;
                            widget.teamController.selection =
                                TextSelection.fromPosition(
                                  TextPosition(
                                    offset: widget.teamController.text.length,
                                  ),
                                );
                          } else {
                            // Show message that name is already added
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  '$fullName is already added to the team',
                                ),
                                duration: const Duration(seconds: 2),
                                backgroundColor: Colors.orange,
                              ),
                            );
                          }
                          Navigator.of(context).pop();
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// Product Details Screen
class ProductDetailsScreen extends StatefulWidget {
  const ProductDetailsScreen({super.key});

  @override
  State<ProductDetailsScreen> createState() => _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends State<ProductDetailsScreen> {
  double averageRating = 0.0;
  int totalReviews = 0;
  bool isLoadingReviews = false;
  Map<String, dynamic>? userReview;

  @override
  void initState() {
    super.initState();
    _loadReviewSummary();
  }

  Future<void> _loadReviewSummary() async {
    final ProductsController controller = Get.find<ProductsController>();
    final product = controller.selectedProduct.value;
    final productId = product['product_id'];

    if (productId != null) {
      setState(() {
        isLoadingReviews = true;
      });

      try {
        final response = await AfprotechApiService.getProductReviews(
          productId,
          currentStudentId: UserSession.studentId,
        );

        if (response['success'] == true) {
          setState(() {
            averageRating = (response['average_rating'] ?? 0.0).toDouble();
            totalReviews = response['total_reviews'] ?? 0;
            userReview = response['user_review'];
          });
        }
      } catch (e) {
        // Handle error silently
      } finally {
        setState(() {
          isLoadingReviews = false;
        });
      }
    } else {
      setState(() {
        isLoadingReviews = false;
      });
    }
  }

  // Show reviews modal
  void _showReviewsModal() {
    final ProductsController controller = Get.find<ProductsController>();
    final product = controller.selectedProduct.value;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _ReviewsModalContent(
        product: product,
        onReviewChanged: _loadReviewSummary,
        onShowFeedback: () {
          Navigator.pop(context); // Close reviews modal
          _showFeedbackModal(); // Show feedback modal
        },
      ),
    );
  }

  // Show feedback modal
  void _showFeedbackModal() {
    final ProductsController controller = Get.find<ProductsController>();
    final product = controller.selectedProduct.value;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _FeedbackModalContent(
        product: product,
        onFeedbackSubmitted: () {
          _loadReviewSummary();
          // Reload reviews in the main modal if it's open
        },
      ),
    );
  }

  // Helper method for consistent back navigation
  void _navigateBack() {
    print('ðŸ”™ Navigating back from Product Details screen');
    try {
      // Safely close any active snackbars before navigation
      try {
        if (Get.isSnackbarOpen == true) {
          Get.closeCurrentSnackbar();
        }
      } catch (snackbarError) {
        print(
          'Warning: Error closing snackbar during navigation: $snackbarError',
        );
      }

      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
        print('ðŸ”™ Successfully navigated back using Navigator.pop()');
      } else {
        Get.back();
        print('ðŸ”™ Successfully navigated back using Get.back()');
      }
    } catch (e) {
      print('ðŸ”™ Navigation error: $e');
      // Force close the screen
      Navigator.of(context).maybePop();
    }
  }

  // Build group member chips with initials
  List<Widget> _buildGroupMemberChips(String? groupMembers) {
    if (groupMembers == null || groupMembers.trim().isEmpty) return [];

    // Parse group members (comma or newline separated)
    final members = groupMembers
        .split(RegExp(r'[,\n]'))
        .map((m) => m.trim())
        .where((m) => m.isNotEmpty)
        .toList();

    return members.map((member) {
      // Remove any '@' at the start
      final cleanedName = member.replaceAll('@', '').trim();
      final nameParts = cleanedName
          .split(' ')
          .where((p) => p.isNotEmpty)
          .toList();
      String initials = '';

      if (nameParts.isNotEmpty) {
        // Only first letter of first name
        initials = nameParts.first[0].toUpperCase();
      }

      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFF000080).withOpacity(0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: const Color(0xFF000080).withOpacity(0.3),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: const BoxDecoration(
                color: Color(0xFF000080),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  initials,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              member,
              style: const TextStyle(
                color: Color(0xFF000080),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }).toList();
  }

  // Show description modal
  void _showDescriptionModal(String description) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.7,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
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
                  const Text(
                    'Product Description',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF000080),
                    ),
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
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  description,
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.grey[700],
                    height: 1.6,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ProductsController controller = Get.find<ProductsController>();
    final Color navyBlue = const Color(0xFF000080);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Product Details',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Color(0xFF000080),
          ),
        ),
        centerTitle: true,
        leading: IconButton(
          onPressed: _navigateBack,
          icon: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.grey[100],
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(Icons.arrow_back_ios, size: 18, color: navyBlue),
          ),
          tooltip: 'Back to Products',
        ),
        actions: [
          // Cart Icon with badge
          Obx(
            () => Stack(
              children: [
                IconButton(
                  onPressed: () {
                    // Navigate to cart screen
                    Get.to(() => const CartScreen());
                  },
                  icon: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.grey[100],
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.shopping_cart_outlined,
                      size: 22,
                      color: navyBlue,
                    ),
                  ),
                ),
                // Cart badge
                if (controller.cartItems.isNotEmpty)
                  Positioned(
                    right: 6,
                    top: 6,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: Colors.red,
                        shape: BoxShape.circle,
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 18,
                        minHeight: 18,
                      ),
                      child: Text(
                        '${controller.cartItems.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          // Favorite Icon
          Obx(
            () => IconButton(
              onPressed: () {
                HapticFeedback.lightImpact();
                controller.toggleFavorite();
              },
              icon: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: controller.isFavorite.value
                      ? Colors.red.withOpacity(0.1)
                      : Colors.grey[100],
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  controller.isFavorite.value
                      ? Icons.favorite
                      : Icons.favorite_border,
                  size: 22,
                  color: controller.isFavorite.value ? Colors.red : navyBlue,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Obx(() {
        final product = controller.selectedProduct.value;
        final isOutOfStock = (product['product_quantity'] ?? 0) == 0;
        final currentStudentId = UserSession.studentId;
        final creatorId = product['creator_student_id']?.toString();
        final bool isOwner =
            currentStudentId != null &&
            currentStudentId.isNotEmpty &&
            creatorId != null &&
            creatorId.isNotEmpty &&
            currentStudentId == creatorId;

        return Stack(
          children: [
            // Scrollable content
            SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Product Image Section
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          // Product Image
                          Container(
                            height: 250,
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: Colors.grey[100],
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: buildProductImageWidget(
                                product['product_image'],
                                fit: BoxFit.cover,
                                width: double.infinity,
                                height: 250,
                                placeholderIcon: Icons.fastfood,
                                placeholderSize: 80,
                                productName: product['product_name'],
                                productCategory: product['product_category'],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          // Product Name - Below image
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              product['product_name'] ?? 'Unknown Product',
                              style: const TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF000080),
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.left,
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Product Description - Click to view in modal
                          GestureDetector(
                            onTap: () => _showDescriptionModal(
                              product['product_description'] ??
                                  'No description available',
                            ),
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.grey[50],
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.grey[200]!),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Description',
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w600,
                                            color: Color(0xFF000080),
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          product['product_description'] ??
                                              'No description available',
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: Colors.grey[700],
                                            height: 1.4,
                                          ),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: const Color(
                                        0xFF000080,
                                      ).withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Icon(
                                      Icons.arrow_forward_ios,
                                      size: 16,
                                      color: Color(0xFF000080),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Content Section
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(height: 8),

                          // Location
                          if (product['product_location'] != null)
                            Row(
                              children: [
                                const Icon(
                                  Icons.location_on,
                                  size: 16,
                                  color: Color(0xFF000080),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Available at: ${product['product_location']}',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: Color(0xFF000080),
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ],
                            ),
                          const SizedBox(height: 16),

                          // Time
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.access_time,
                                color: Color(0xFF000080),
                                size: 16,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${product['preparation_time'] ?? 10} ${product['preparation_unit'] ?? 'minutes'}',
                                style: const TextStyle(
                                  color: Color(0xFF000080),
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),

                          // Group Members with Initials
                          if (product['group_members'] != null &&
                              product['group_members']
                                  .toString()
                                  .trim()
                                  .isNotEmpty) ...[
                            const SizedBox(height: 16),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.group,
                                      color: Color(0xFF000080),
                                      size: 16,
                                    ),
                                    const SizedBox(width: 4),
                                    const Text(
                                      'Group Members:',
                                      style: TextStyle(
                                        color: Color(0xFF000080),
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: _buildGroupMemberChips(
                                    product['group_members']?.toString(),
                                  ),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 20),
                        ],
                      ),
                    ),

                    // Reviews Section - Click to view in modal
                    GestureDetector(
                      onTap: _showReviewsModal,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.grey[50],
                          border: Border(
                            top: BorderSide(color: Colors.grey[200]!, width: 1),
                            bottom: BorderSide(
                              color: Colors.grey[200]!,
                              width: 1,
                            ),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                const Text(
                                  'Reviews',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.black87,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                const Icon(
                                  Icons.star,
                                  color: Colors.amber,
                                  size: 18,
                                ),
                                const SizedBox(width: 4),
                                isLoadingReviews
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Color(0xFF000080),
                                        ),
                                      )
                                    : Text(
                                        totalReviews > 0
                                            ? '${averageRating.toStringAsFixed(1)}/5.0 ($totalReviews review${totalReviews == 1 ? '' : 's'})'
                                            : 'No reviews yet',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.grey[700],
                                        ),
                                      ),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(0xFF000080).withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                Icons.arrow_forward_ios,
                                size: 16,
                                color: Color(0xFF000080),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Owner Display (Initials)
                    if (product['owner_name'] != null &&
                        (product['owner_name'] as String).trim().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 18,
                              backgroundColor: const Color(0xFF000080),
                              child: Text(
                                (product['owner_name'] as String)
                                    .trim()[0]
                                    .toUpperCase(),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isOwner ? 'You' : product['owner_name'],
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.black87,
                                  ),
                                ),
                                const Text(
                                  'Posted',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                    // Price, Quantity Controls and Buttons Section
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          // Quantity Controls (Left) and Price (Right) Row
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              // Quantity Controls (Left side)
                              if (!isOutOfStock && !isOwner)
                                Row(
                                  children: [
                                    GestureDetector(
                                      onTap: controller.decrementQuantity,
                                      child: Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          border: Border.all(
                                            color: const Color(0xFF000080),
                                            width: 1,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.remove,
                                          size: 20,
                                          color: Color(0xFF000080),
                                        ),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 20,
                                      ),
                                      child: Obx(
                                        () => Text(
                                          controller.quantity.value.toString(),
                                          style: const TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ),
                                    GestureDetector(
                                      onTap: controller.incrementQuantity,
                                      child: Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF000080),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.add,
                                          size: 20,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),

                              // Price (Right side)
                              Obx(
                                () => Text(
                                  '\u20B1${controller.getTotalPrice().toStringAsFixed(2)}',
                                  style: TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                    color: navyBlue,
                                  ),
                                ),
                              ),
                            ],
                          ),

                          if (!isOutOfStock && !isOwner)
                            const SizedBox(height: 16),

                          // Buttons Row
                          Row(
                            children: [
                              // Add to Cart Button
                              if (!isOwner)
                                Expanded(
                                  child: Builder(
                                    builder: (buttonContext) {
                                      return ElevatedButton.icon(
                                        onPressed: isOutOfStock
                                            ? null
                                            : () {
                                                HapticFeedback.lightImpact();

                                                // Get button position for animation
                                                final RenderBox? buttonBox =
                                                    buttonContext
                                                            .findRenderObject()
                                                        as RenderBox?;
                                                if (buttonBox != null) {
                                                  final buttonPosition =
                                                      buttonBox.localToGlobal(
                                                        Offset.zero,
                                                      );
                                                  final startPosition = Offset(
                                                    buttonPosition.dx +
                                                        buttonBox.size.width /
                                                            2,
                                                    buttonPosition.dy +
                                                        buttonBox.size.height /
                                                            2,
                                                  );

                                                  // Trigger fly-to-cart animation
                                                  showFlyToCartAnimation(
                                                    context,
                                                    startPosition,
                                                    navyBlue,
                                                  );
                                                }

                                                // Add to cart
                                                controller.addToCart();
                                              },
                                        icon: const Icon(
                                          Icons.shopping_cart,
                                          size: 18,
                                        ),
                                        label: Text(
                                          isOutOfStock
                                              ? 'SOLD OUT'
                                              : 'Add to Cart',
                                        ),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: isOutOfStock
                                              ? Colors.grey
                                              : const Color(0xFF000080),
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 14,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),

                              if (!isOutOfStock && !isOwner)
                                const SizedBox(width: 12),

                              // Buy Now Button
                              if (!isOutOfStock && !isOwner)
                                Expanded(
                                  child: ElevatedButton(
                                    onPressed: () {
                                      // Show checkout modal for this product only (without adding to cart)
                                      showBuyNowCheckoutModal(
                                        context,
                                        controller,
                                        onOrderPlaced: () {
                                          // Refresh orders after successful order placement
                                          controller.loadUserOrders();
                                          // Navigate back to products after order
                                          Get.back();
                                        },
                                      );
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.orange,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 14,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    child: const Text(
                                      'Buy Now',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      }),
    );
  }
}

// Reviews Modal Content Widget
class _ReviewsModalContent extends StatefulWidget {
  final Map<String, dynamic> product;
  final VoidCallback onReviewChanged;
  final VoidCallback? onShowFeedback;

  const _ReviewsModalContent({
    required this.product,
    required this.onReviewChanged,
    this.onShowFeedback,
  });

  @override
  State<_ReviewsModalContent> createState() => _ReviewsModalContentState();
}

class _ReviewsModalContentState extends State<_ReviewsModalContent> {
  int selectedRating = 0;
  final TextEditingController _reviewController = TextEditingController();
  bool isSubmitting = false;
  bool showAddReview = false;
  bool isLoadingReviews = true;
  List<Map<String, dynamic>> reviews = [];
  double averageRating = 0.0;
  int totalReviews = 0;
  Map<String, dynamic>? userReview;
  bool isEditingReview = false;

  @override
  void initState() {
    super.initState();
    _loadReviews();
  }

  @override
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  Future<void> _loadReviews() async {
    try {
      setState(() {
        isLoadingReviews = true;
      });

      final productId = widget.product['product_id'];

      if (productId != null) {
        final response = await AfprotechApiService.getProductReviews(
          productId,
          currentStudentId: UserSession.studentId,
        );

        if (response['success'] == true) {
          setState(() {
            reviews = List<Map<String, dynamic>>.from(response['data'] ?? []);
            averageRating = (response['average_rating'] ?? 0.0).toDouble();
            totalReviews = response['total_reviews'] ?? 0;
            userReview = response['user_review'];
          });
        }
      }
    } catch (e) {
      print('âŒ Error loading reviews in modal: $e');
    } finally {
      setState(() {
        isLoadingReviews = false;
      });
    }
  }

  void _submitReview() async {
    if (selectedRating == 0) {
      Get.snackbar(
        'Rating Required',
        'Please select a star rating',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    if (_reviewController.text.trim().isEmpty) {
      Get.snackbar(
        'Review Required',
        'Please share your experience',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    final studentId = UserSession.studentId;
    if (studentId == null || studentId.trim().isEmpty) {
      Get.snackbar(
        'Authentication Required',
        'Please log in to submit a review',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    setState(() {
      isSubmitting = true;
    });

    try {
      final productId = widget.product['product_id'];
      if (productId != null) {
        Map<String, dynamic> response;

        if (isEditingReview && userReview != null) {
          // Update existing review
          response = await AfprotechApiService.updateProductReview(
            feedbackId: userReview!['review_id'],
            studentId: studentId.trim(),
            rating: selectedRating,
            reviewText: _reviewController.text.trim(),
          );
        } else {
          // Create new review
          response = await AfprotechApiService.submitProductReview(
            productId: productId,
            studentId: studentId.trim(),
            rating: selectedRating,
            reviewText: _reviewController.text.trim(),
          );
        }

        if (response['success'] == true) {
          Get.snackbar(
            'Thank You!',
            isEditingReview
                ? 'Your review has been updated successfully'
                : 'Your review has been submitted successfully',
            snackPosition: SnackPosition.BOTTOM,
            backgroundColor: Colors.green,
            colorText: Colors.white,
            duration: const Duration(seconds: 3),
          );

          // Reset form
          setState(() {
            selectedRating = 0;
            showAddReview = false;
            isEditingReview = false;
          });
          _reviewController.clear();

          // Reload reviews to show the new/updated one
          await _loadReviews();
          widget.onReviewChanged();
        } else {
          Get.snackbar(
            'Error',
            response['message'] ?? 'Failed to submit review',
            snackPosition: SnackPosition.BOTTOM,
            backgroundColor: Colors.red,
            colorText: Colors.white,
          );
        }
      }
    } catch (e) {
      print('Error submitting review: $e');
      Get.snackbar(
        'Error',
        'Failed to submit review. Please try again.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    } finally {
      setState(() {
        isSubmitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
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
                    Text(
                      showAddReview
                          ? (isEditingReview ? 'Edit Review' : 'Add Review')
                          : 'Reviews',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF000080),
                      ),
                    ),
                    if (!showAddReview && totalReviews > 0) ...[
                      const SizedBox(width: 12),
                      const Icon(Icons.star, color: Colors.amber, size: 20),
                      const SizedBox(width: 4),
                      Text(
                        '${averageRating.toStringAsFixed(1)}/5.0 ($totalReviews review${totalReviews == 1 ? '' : 's'})',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey[700],
                        ),
                      ),
                    ],
                  ],
                ),
                Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Content
          Expanded(
            child: showAddReview
                ? _buildAddReviewForm()
                : isLoadingReviews
                ? const Center(
                    child: CircularProgressIndicator(color: Color(0xFF000080)),
                  )
                : _buildReviewsList(),
          ),
        ],
      ),
    );
  }

  Widget _buildReviewsList() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          // All reviews
          if (reviews.isNotEmpty) ...[
            ...reviews.map(
              (review) => Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: _buildReviewItem(review),
              ),
            ),
          ] else if (!isLoadingReviews) ...[
            // No reviews yet
            Container(
              padding: const EdgeInsets.all(32),
              child: Column(
                children: [
                  Icon(
                    Icons.rate_review_outlined,
                    size: 64,
                    color: Colors.grey[400],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No Reviews Yet',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Be the first to share your experience!',
                    style: TextStyle(fontSize: 14, color: Colors.grey[500]),
                  ),
                ],
              ),
            ),
          ],

          // Add Review Button (always show)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            margin: const EdgeInsets.only(bottom: 20),
            decoration: BoxDecoration(
              color: const Color(0xFF000080).withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFF000080).withOpacity(0.3),
              ),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.rate_review,
                  color: Color(0xFF000080),
                  size: 32,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Share Your Experience',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF000080),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Help others by sharing your thoughts about this product',
                  style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: widget.onShowFeedback,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF000080),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text('Write a Feedback'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddReviewForm() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Back button
          Row(
            children: [
              IconButton(
                onPressed: () {
                  setState(() {
                    showAddReview = false;
                    isEditingReview = false;
                    selectedRating = 0;
                    _reviewController.clear();
                  });
                },
                icon: const Icon(Icons.arrow_back, color: Color(0xFF000080)),
              ),
              Text(
                isEditingReview ? 'Back to Reviews' : 'Back to Reviews',
                style: const TextStyle(
                  color: Color(0xFF000080),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // Rating Section
          Text(
            isEditingReview ? 'Update your rating' : 'How was your experience?',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 16),

          // Star Rating
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(5, (index) {
              return GestureDetector(
                onTap: () {
                  setState(() {
                    selectedRating = index + 1;
                  });
                  HapticFeedback.lightImpact();
                },
                child: Container(
                  padding: const EdgeInsets.all(8),
                  child: Icon(
                    index < selectedRating ? Icons.star : Icons.star_border,
                    color: Colors.amber,
                    size: 40,
                  ),
                ),
              );
            }),
          ),

          if (selectedRating > 0)
            Center(
              child: Text(
                _getRatingText(selectedRating),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[700],
                ),
              ),
            ),

          const SizedBox(height: 30),

          // Student Info Display
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF000080).withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFF000080).withOpacity(0.3),
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.person, color: Color(0xFF000080)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isEditingReview ? 'Editing as:' : 'Reviewing as:',
                        style: const TextStyle(
                          fontSize: 14,
                          color: Colors.grey,
                        ),
                      ),
                      Text(
                        UserSession.studentId ?? 'Not logged in',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF000080),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Review Text
          Text(
            isEditingReview ? 'Update your thoughts' : 'Share your thoughts',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 12),

          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey[300]!),
            ),
            child: TextField(
              controller: _reviewController,
              maxLines: 5,
              decoration: const InputDecoration(
                hintText: 'Tell us about your experience with this product...',
                border: InputBorder.none,
                contentPadding: EdgeInsets.all(16),
                hintStyle: TextStyle(color: Colors.grey),
              ),
            ),
          ),

          const SizedBox(height: 30),

          // Submit Button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: isSubmitting ? null : _submitReview,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF000080),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: isSubmitting
                  ? const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        ),
                        SizedBox(width: 12),
                        Text('Submitting...'),
                      ],
                    )
                  : Text(
                      isEditingReview ? 'Update Review' : 'Submit Review',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReviewItem(Map<String, dynamic> reviewData) {
    final String name = reviewData['customer_name'] ?? 'Anonymous';
    final int rating = reviewData['rating'] ?? 0;
    final String review = reviewData['review_text'] ?? '';
    final String? createdAt = reviewData['created_at'];
    final bool canEdit = reviewData['can_edit'] == true;

    return GestureDetector(
      onLongPress: canEdit ? () => _showReviewOptionsModal(reviewData) : null,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.grey[50],
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey[200]!, width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: Colors.grey[600],
                  child: Text(
                    name.isNotEmpty ? name.substring(0, 1).toUpperCase() : '?',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: Colors.black87,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: List.generate(5, (index) {
                          return Icon(
                            index < rating ? Icons.star : Icons.star_border,
                            color: Colors.amber,
                            size: 16,
                          );
                        }),
                      ),
                      if (createdAt != null)
                        Text(
                          _formatReviewDate(createdAt),
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[500],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              review,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[700],
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showReviewOptionsModal(Map<String, dynamic> reviewData) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
        ),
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

            const SizedBox(height: 20),

            const Text(
              'Review Options',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF000080),
              ),
            ),

            const SizedBox(height: 20),

            ListTile(
              leading: const Icon(Icons.edit, color: Color(0xFF000080)),
              title: const Text('Edit Review'),
              onTap: () {
                Navigator.pop(context);
                _editReview(reviewData);
              },
            ),

            ListTile(
              leading: const Icon(Icons.delete, color: Colors.red),
              title: const Text('Delete Review'),
              onTap: () {
                Navigator.pop(context);
                _deleteReview(reviewData);
              },
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  void _editReview(Map<String, dynamic> reviewData) {
    // Close current modal and show edit modal
    Navigator.pop(context);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _EditReviewModalContent(
        product: widget.product,
        reviewData: reviewData,
        onReviewUpdated: () {
          _loadReviews();
          widget.onReviewChanged();
        },
      ),
    );
  }

  void _deleteReview(Map<String, dynamic> reviewData) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Review'),
        content: const Text(
          'Are you sure you want to delete this review? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      final response = await AfprotechApiService.deleteProductReview(
        feedbackId: reviewData['review_id'],
        studentId: UserSession.studentId!,
      );

      if (response['success'] == true) {
        Get.snackbar(
          'Success',
          'Review has been deleted',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.green,
          colorText: Colors.white,
        );

        await _loadReviews();
        widget.onReviewChanged();
      } else {
        Get.snackbar(
          'Error',
          response['message'] ?? 'Failed to delete review',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
      }
    } catch (e) {
      Get.snackbar(
        'Error',
        'Failed to delete review. Please try again.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    }
  }

  String _getRatingText(int rating) {
    switch (rating) {
      case 1:
        return 'Poor';
      case 2:
        return 'Fair';
      case 3:
        return 'Good';
      case 4:
        return 'Very Good';
      case 5:
        return 'Excellent';
      default:
        return '';
    }
  }

  String _formatReviewDate(String dateString) {
    try {
      // Handle different date formats that might come from MySQL
      DateTime date;
      if (dateString.contains('T')) {
        // ISO format: 2024-01-15T10:30:00.000Z
        date = DateTime.parse(dateString);
      } else if (dateString.contains(' ')) {
        // MySQL format: 2024-01-15 10:30:00 (treat as local time)
        date = DateTime.parse(dateString.replaceFirst(' ', 'T'));
      } else {
        // Fallback to standard parsing
        date = DateTime.parse(dateString);
      }

      final DateTime now = DateTime.now();
      final Duration difference = now.difference(date);

      // Handle negative differences (future dates) as "Just now"
      if (difference.isNegative) {
        return 'Just now';
      }

      if (difference.inDays > 0) {
        return '${difference.inDays} day${difference.inDays == 1 ? '' : 's'} ago';
      } else if (difference.inHours > 0) {
        return '${difference.inHours} hour${difference.inHours == 1 ? '' : 's'} ago';
      } else if (difference.inMinutes > 0) {
        return '${difference.inMinutes} minute${difference.inMinutes == 1 ? '' : 's'} ago';
      } else if (difference.inSeconds > 30) {
        return 'Less than a minute ago';
      } else {
        return 'Just now';
      }
    } catch (e) {
      return 'Recently';
    }
  }
}

// Edit Review Modal Content Widget
class _EditReviewModalContent extends StatefulWidget {
  final Map<String, dynamic> product;
  final Map<String, dynamic> reviewData;
  final VoidCallback onReviewUpdated;

  const _EditReviewModalContent({
    required this.product,
    required this.reviewData,
    required this.onReviewUpdated,
  });

  @override
  State<_EditReviewModalContent> createState() =>
      _EditReviewModalContentState();
}

class _EditReviewModalContentState extends State<_EditReviewModalContent> {
  int selectedRating = 0;
  final TextEditingController _reviewController = TextEditingController();
  bool isSubmitting = false;

  @override
  void initState() {
    super.initState();
    // Pre-fill with existing review data
    selectedRating = widget.reviewData['rating'] ?? 0;
    _reviewController.text = widget.reviewData['review_text'] ?? '';
  }

  @override
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  void _updateReview() async {
    if (selectedRating == 0) {
      Get.snackbar(
        'Rating Required',
        'Please select a star rating',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    if (_reviewController.text.trim().isEmpty) {
      Get.snackbar(
        'Review Required',
        'Please share your experience',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    final studentId = UserSession.studentId;
    if (studentId == null || studentId.trim().isEmpty) {
      Get.snackbar(
        'Authentication Required',
        'Please log in to update review',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    setState(() {
      isSubmitting = true;
    });

    try {
      final response = await AfprotechApiService.updateProductReview(
        feedbackId: widget.reviewData['review_id'],
        studentId: studentId.trim(),
        rating: selectedRating,
        reviewText: _reviewController.text.trim(),
      );

      if (response['success'] == true) {
        Get.snackbar(
          'Success!',
          'Your review has been updated successfully',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.green,
          colorText: Colors.white,
          duration: const Duration(seconds: 3),
        );

        // Close modal and refresh
        Navigator.pop(context);
        widget.onReviewUpdated();
      } else {
        Get.snackbar(
          'Error',
          response['message'] ?? 'Failed to update review',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
      }
    } catch (e) {
      Get.snackbar(
        'Error',
        'Failed to update review. Please try again.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    } finally {
      setState(() {
        isSubmitting = false;
      });
    }
  }

  String _getRatingText(int rating) {
    switch (rating) {
      case 1:
        return 'Poor';
      case 2:
        return 'Fair';
      case 3:
        return 'Good';
      case 4:
        return 'Very Good';
      case 5:
        return 'Excellent';
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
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
                const Text(
                  'Edit Review',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF000080),
                  ),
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
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Product Info
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.grey[50],
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey[200]!),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 50,
                          height: 50,
                          decoration: BoxDecoration(
                            color: Colors.grey[200],
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: buildProductImageWidget(
                              widget.product['product_image'],
                              fit: BoxFit.cover,
                              placeholderIcon: Icons.fastfood,
                              placeholderSize: 24,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.product['product_name'] ??
                                    'Unknown Product',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                '\u20B1${(double.tryParse(widget.product['product_price']?.toString() ?? '0') ?? 0.0).toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: Color(0xFF000080),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Rating Section
                  const Text(
                    'Update your rating',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Star Rating
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(5, (index) {
                      return GestureDetector(
                        onTap: () {
                          setState(() {
                            selectedRating = index + 1;
                          });
                          HapticFeedback.lightImpact();
                        },
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          child: Icon(
                            index < selectedRating
                                ? Icons.star
                                : Icons.star_border,
                            color: Colors.amber,
                            size: 40,
                          ),
                        ),
                      );
                    }),
                  ),

                  if (selectedRating > 0)
                    Center(
                      child: Text(
                        _getRatingText(selectedRating),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey[700],
                        ),
                      ),
                    ),

                  const SizedBox(height: 30),

                  // Review Text
                  const Text(
                    'Update your thoughts',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 12),

                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey[300]!),
                    ),
                    child: TextField(
                      controller: _reviewController,
                      maxLines: 5,
                      decoration: const InputDecoration(
                        hintText:
                            'Tell us about your experience with this product...',
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.all(16),
                        hintStyle: TextStyle(color: Colors.grey),
                      ),
                    ),
                  ),

                  const SizedBox(height: 30),

                  // Update Button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: isSubmitting ? null : _updateReview,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF000080),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: isSubmitting
                          ? const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                ),
                                SizedBox(width: 12),
                                Text('Updating...'),
                              ],
                            )
                          : const Text(
                              'Update Review',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Feedback Modal Content Widget
class _FeedbackModalContent extends StatefulWidget {
  final Map<String, dynamic> product;
  final VoidCallback onFeedbackSubmitted;

  const _FeedbackModalContent({
    required this.product,
    required this.onFeedbackSubmitted,
  });

  @override
  State<_FeedbackModalContent> createState() => _FeedbackModalContentState();
}

class _FeedbackModalContentState extends State<_FeedbackModalContent> {
  int selectedRating = 0;
  final TextEditingController _feedbackController = TextEditingController();
  bool isSubmitting = false;

  @override
  void dispose() {
    _feedbackController.dispose();
    super.dispose();
  }

  void _submitFeedback() async {
    if (selectedRating == 0) {
      Get.snackbar(
        'Rating Required',
        'Please select a star rating',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    if (_feedbackController.text.trim().isEmpty) {
      Get.snackbar(
        'Feedback Required',
        'Please share your experience',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    final studentId = UserSession.studentId;
    if (studentId == null || studentId.trim().isEmpty) {
      Get.snackbar(
        'Authentication Required',
        'Please log in to submit feedback',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.orange,
        colorText: Colors.white,
      );
      return;
    }

    setState(() {
      isSubmitting = true;
    });

    try {
      final productId = widget.product['product_id'];
      if (productId != null) {
        final response = await AfprotechApiService.submitProductReview(
          productId: productId,
          studentId: studentId.trim(),
          rating: selectedRating,
          reviewText: _feedbackController.text.trim(),
        );

        if (response['success'] == true) {
          Get.snackbar(
            'Thank You!',
            'Your feedback has been submitted successfully',
            snackPosition: SnackPosition.BOTTOM,
            backgroundColor: Colors.green,
            colorText: Colors.white,
            duration: const Duration(seconds: 3),
          );

          // Close modal and refresh
          Navigator.pop(context);
          widget.onFeedbackSubmitted();
        } else {
          Get.snackbar(
            'Error',
            response['message'] ?? 'Failed to submit feedback',
            snackPosition: SnackPosition.BOTTOM,
            backgroundColor: Colors.red,
            colorText: Colors.white,
          );
        }
      }
    } catch (e) {
      Get.snackbar(
        'Error',
        'Failed to submit feedback. Please try again.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    } finally {
      setState(() {
        isSubmitting = false;
      });
    }
  }

  String _getRatingText(int rating) {
    switch (rating) {
      case 1:
        return 'Poor';
      case 2:
        return 'Fair';
      case 3:
        return 'Good';
      case 4:
        return 'Very Good';
      case 5:
        return 'Excellent';
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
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
                const Text(
                  'Submit Feedback',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF000080),
                  ),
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
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Product Info
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.grey[50],
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey[200]!),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 50,
                          height: 50,
                          decoration: BoxDecoration(
                            color: Colors.grey[200],
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: buildProductImageWidget(
                              widget.product['product_image'],
                              fit: BoxFit.cover,
                              placeholderIcon: Icons.fastfood,
                              placeholderSize: 24,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.product['product_name'] ??
                                    'Unknown Product',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                '\u20B1${(double.tryParse(widget.product['product_price']?.toString() ?? '0') ?? 0.0).toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: Color(0xFF000080),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Rating Section
                  const Text(
                    'How was your experience?',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Star Rating
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(5, (index) {
                      return GestureDetector(
                        onTap: () {
                          setState(() {
                            selectedRating = index + 1;
                          });
                          HapticFeedback.lightImpact();
                        },
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          child: Icon(
                            index < selectedRating
                                ? Icons.star
                                : Icons.star_border,
                            color: Colors.amber,
                            size: 40,
                          ),
                        ),
                      );
                    }),
                  ),

                  if (selectedRating > 0)
                    Center(
                      child: Text(
                        _getRatingText(selectedRating),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey[700],
                        ),
                      ),
                    ),

                  const SizedBox(height: 30),

                  // Feedback Text
                  const Text(
                    'Share your thoughts',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 12),

                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey[300]!),
                    ),
                    child: TextField(
                      controller: _feedbackController,
                      maxLines: 5,
                      decoration: const InputDecoration(
                        hintText:
                            'Tell us about your experience with this product...',
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.all(16),
                        hintStyle: TextStyle(color: Colors.grey),
                      ),
                    ),
                  ),

                  const SizedBox(height: 30),

                  // Submit Button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: isSubmitting ? null : _submitFeedback,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF000080),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: isSubmitting
                          ? const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                ),
                                SizedBox(width: 12),
                                Text('Submitting...'),
                              ],
                            )
                          : const Text(
                              'Submit Feedback',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  String _formatPrice(dynamic price) {
    if (price == null) return '0.00';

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

    return priceValue.toStringAsFixed(2);
  }

  @override
  Widget build(BuildContext context) {
    final ProductsController controller = Get.find<ProductsController>();
    final Color navyBlue = const Color(0xFF000080);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Shopping Cart',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Color(0xFF000080),
          ),
        ),
        centerTitle: true,
        leading: IconButton(
          onPressed: () {
            print('ðŸ”™ Back button pressed in Cart screen');
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            } else {
              Get.back();
            }
          },
          icon: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.grey[100],
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(Icons.arrow_back_ios, size: 18, color: navyBlue),
          ),
          tooltip: 'Back to Products',
        ),
        actions: [
          Obx(
            () => controller.cartItems.isNotEmpty
                ? IconButton(
                    onPressed: () {
                      showDialog(
                        context: context,
                        barrierDismissible: true,
                        builder: (BuildContext dialogContext) {
                          return AlertDialog(
                            title: const Text('Clear Cart'),
                            content: const Text(
                              'Are you sure you want to remove all items from cart?',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () {
                                  print('ðŸ”„ Cancel button pressed');
                                  try {
                                    Navigator.of(dialogContext).pop();
                                    print('âœ… Dialog closed via Cancel');
                                  } catch (e) {
                                    print(
                                      'âŒ Error closing dialog via Cancel: $e',
                                    );
                                    // Fallback: try with root navigator
                                    Navigator.of(
                                      context,
                                      rootNavigator: true,
                                    ).pop();
                                  }
                                },
                                child: const Text('Cancel'),
                              ),
                              TextButton(
                                onPressed: () {
                                  print('ðŸ”„ Clear button pressed');
                                  try {
                                    controller.clearCart();
                                    Navigator.of(dialogContext).pop();
                                    print('âœ… Cart cleared and dialog closed');

                                    // Show confirmation
                                    Get.snackbar(
                                      'Cart Cleared',
                                      'All items have been removed from cart',
                                      snackPosition: SnackPosition.BOTTOM,
                                      backgroundColor: Colors.green,
                                      colorText: Colors.white,
                                      duration: const Duration(seconds: 2),
                                    );
                                  } catch (e) {
                                    print(
                                      'âŒ Error in clear cart process: $e',
                                    );
                                    // Fallback: try with root navigator
                                    controller.clearCart();
                                    Navigator.of(
                                      context,
                                      rootNavigator: true,
                                    ).pop();

                                    Get.snackbar(
                                      'Cart Cleared',
                                      'All items have been removed from cart',
                                      snackPosition: SnackPosition.BOTTOM,
                                      backgroundColor: Colors.green,
                                      colorText: Colors.white,
                                      duration: const Duration(seconds: 2),
                                    );
                                  }
                                },
                                child: const Text(
                                  'Clear',
                                  style: TextStyle(color: Colors.red),
                                ),
                              ),
                            ],
                          );
                        },
                      );
                    },
                    icon: const Icon(Icons.delete, color: Colors.red),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
      body: Obx(() {
        if (controller.cartItems.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.shopping_cart_outlined,
                  size: 80,
                  color: Colors.grey[400],
                ),
                const SizedBox(height: 16),
                Text(
                  'Your cart is empty',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey[600],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Add some products to get started',
                  style: TextStyle(fontSize: 16, color: Colors.grey[500]),
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: () => Get.back(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: navyBlue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 32,
                      vertical: 16,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Continue Shopping'),
                ),
              ],
            ),
          );
        }

        return Column(
          children: [
            // Cart Items List
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: controller.cartItems.length,
                itemBuilder: (context, index) {
                  final item = controller.cartItems[index];
                  return _buildCartItem(item, index, controller, navyBlue);
                },
              ),
            ),

            // Cart Summary
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                border: Border(top: BorderSide(color: Colors.grey[200]!)),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Total:',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '\u20B1${controller.getCartTotal().toStringAsFixed(2)}',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: navyBlue,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        showCheckoutModal(
                          context,
                          controller,
                          onOrderPlaced: () {
                            // Refresh orders after successful order placement
                            controller.loadUserOrders();
                            Get.back(); // Go back to products after order
                          },
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: navyBlue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Proceed to Checkout',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _buildCartItem(
    Map<String, dynamic> item,
    int index,
    ProductsController controller,
    Color navyBlue,
  ) {
    final price = (item['product_price'] ?? 0).toDouble();

    return Obx(() {
      final quantity = (controller.cartItems[index]['cart_quantity'] ?? 1)
          .toInt();

      return Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            // Product Image
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(8),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: buildProductImageWidget(
                  item['product_image'],
                  fit: BoxFit.cover,
                  placeholderIcon: Icons.fastfood,
                  placeholderSize: 24,
                ),
              ),
            ),
            const SizedBox(width: 12),

            // Product Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item['product_name'] ?? 'Unknown Product',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '\u20B1${_formatPrice(price)}',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: navyBlue,
                    ),
                  ),
                ],
              ),
            ),

            // Quantity Controls
            Row(
              children: [
                GestureDetector(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    print(
                      'ðŸ”„ Minus button tapped for item $index, current quantity: $quantity',
                    );
                    if (quantity > 1) {
                      controller.updateCartItemQuantity(index, quantity - 1);
                    } else {
                      controller.removeFromCart(index);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: const Color(0xFF000080),
                        width: 1,
                      ),
                    ),
                    child: const Icon(
                      Icons.remove,
                      size: 20,
                      color: Color(0xFF000080),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    quantity.toString(),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    print(
                      'ðŸ”„ Plus button tapped for item $index, current quantity: $quantity',
                    );
                    controller.updateCartItemQuantity(index, quantity + 1);
                  },
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: navyBlue,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.add, size: 20, color: Colors.white),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    });
  }
}
