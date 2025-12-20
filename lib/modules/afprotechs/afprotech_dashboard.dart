import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'afprotech_services.dart';
import 'afprotech_products.dart';
import 'afprotech_announcements.dart';
import 'afprotech_events.dart';
import 'afprotech_profile.dart';
import 'afprotech_qr_attendance.dart';

import 'service/afprotech_api_service.dart';
import 'config/api_config.dart';
import 'controllers/products_controller.dart';
import '../../services/user_session.dart';
import '../../screens/societree/societree_dashboard.dart';
import '../../screens/login_screen.dart';

class DashboardScreen extends StatefulWidget {
  final String orgName;
  final String assetPath;

  const DashboardScreen({
    super.key,
    required this.orgName,
    required this.assetPath,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _selectedIndex = 0;
  bool isDarkMode = false;
  List<Map<String, dynamic>> events = [];
  List<Map<String, dynamic>> announcements = [];
  List<Map<String, dynamic>> products = [];
  bool isLoadingEvents = true;
  bool isLoadingAnnouncements = true;
  bool isLoadingProducts = true;
  bool notificationsViewed = false;

  // Countdown state variables (server synced)
  bool isLoadingCountdown = true;
  bool isCountdownActive = false;
  String countdownHours = "00";
  String countdownMinutes = "00";
  String countdownSeconds = "00";
  DateTime? countdownEndTime;
  Timer? countdownTimer;
  Timer? countdownRefreshTimer; // Periodic refresh timer

  final Color navyBlue = const Color(0xFF000080);

  @override
  void initState() {
    super.initState();
    _loadEvents();
    _loadAnnouncements();
    _loadProducts();
    _loadCountdown(showLoading: true);
    _startCountdownRefreshTimer();
  }

  @override
  void dispose() {
    countdownTimer?.cancel();
    countdownRefreshTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadEvents() async {
    try {
      final fetchedEvents = await AfprotechApiService.getEvents();
      if (mounted) {
        setState(() {
          events = fetchedEvents
              .take(1)
              .toList(); // Show only first event on dashboard
          isLoadingEvents = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          isLoadingEvents = false;
        });
      }
    }
  }

  Future<void> _loadAnnouncements() async {
    try {
      final fetchedAnnouncements = await AfprotechApiService.getAnnouncements();
      if (mounted) {
        setState(() {
          announcements = fetchedAnnouncements
              .take(1)
              .toList(); // Show only first announcement on dashboard
          isLoadingAnnouncements = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          isLoadingAnnouncements = false;
        });
      }
    }
  }

  Future<void> _loadProducts() async {
    try {
      print('📦 Loading products for dashboard...');
      final fetchedProducts = await AfprotechApiService.getProducts();
      print('📦 Fetched ${fetchedProducts.length} products');

      if (mounted) {
        setState(() {
          products = fetchedProducts
              .take(4)
              .toList(); // Show first 4 products on dashboard
          isLoadingProducts = false;
        });

        // Debug: Print image paths for first few products
        for (var i = 0; i < products.length && i < 2; i++) {
          print('📦 Product ${i + 1}: ${products[i]['product_name']}');
          print('   Image path: ${products[i]['product_image']}');
        }
      }
    } catch (e) {
      print('❌ Error loading products: $e');
      if (mounted) {
        setState(() {
          isLoadingProducts = false;
        });
      }
    }
  }

  Future<void> _loadCountdown({bool showLoading = true}) async {
    try {
      final urls = AfprotechApiConfig.getCountdownUrls();
      print(
        '🔄 Trying ${urls.length} countdown URLs: ${urls.take(3).toList()}...',
      );

      for (String url in urls) {
        try {
          print('🔄 Loading countdown from $url');
          final response = await http
              .get(
                Uri.parse(url),
                headers: {
                  'Content-Type': 'application/json',
                  'Accept': 'application/json',
                },
              )
              .timeout(const Duration(seconds: 5));

          if (response.statusCode == 200) {
            final data = json.decode(response.body);
            print(
              '🔄 Countdown response: success=${data['success']}, countdown=${data['countdown']}',
            );

            if (data['success'] && data['countdown'] != null) {
              final endTimeValue = data['countdown']['endTime'];
              final endTime = endTimeValue is int
                  ? DateTime.fromMillisecondsSinceEpoch(endTimeValue)
                  : DateTime.parse(endTimeValue.toString());
              countdownEndTime = endTime;
              print('🔄 Parsed endTime: $endTime');

              if (endTime.isAfter(DateTime.now())) {
                final timeRemaining = endTime.difference(DateTime.now());
                final hours = timeRemaining.inHours;
                final minutes = timeRemaining.inMinutes % 60;
                final seconds = timeRemaining.inSeconds % 60;

                if (mounted) {
                  setState(() {
                    countdownHours = hours.toString().padLeft(2, '0');
                    countdownMinutes = minutes.toString().padLeft(2, '0');
                    countdownSeconds = seconds.toString().padLeft(2, '0');
                    isCountdownActive = true;
                    if (showLoading) isLoadingCountdown = false;
                  });
                }
                print(
                  '✅ Countdown loaded successfully: $countdownHours:$countdownMinutes:$countdownSeconds',
                );
                _startCountdownTimer(); // Start the timer for active countdown
                return; // Success, exit the loop
              } else {
                // Countdown expired
                countdownEndTime = null;
                if (mounted) {
                  setState(() {
                    countdownHours = "00";
                    countdownMinutes = "00";
                    countdownSeconds = "00";
                    isCountdownActive = false;
                    isLoadingCountdown = false;
                  });
                }
                print('⏰ Countdown expired - showing 00:00:00');
                return;
              }
            } else {
              // No active countdown
              countdownEndTime = null;
              if (mounted) {
                setState(() {
                  countdownHours = "00";
                  countdownMinutes = "00";
                  countdownSeconds = "00";
                  isCountdownActive = false;
                  if (showLoading) isLoadingCountdown = false;
                });
              }
              print('📭 No active countdown from server');
              return;
            }
          }
        } catch (e) {
          print('❌ Error loading countdown from $url: $e');
          continue; // Try next URL
        }
      }

      // All servers failed - show inactive countdown
      print('❌ Error loading countdown: All servers failed');
      if (mounted) {
        setState(() {
          countdownHours = "00";
          countdownMinutes = "00";
          countdownSeconds = "00";
          isCountdownActive = false;
          if (showLoading) isLoadingCountdown = false;
        });
      }
    } catch (e) {
      print('❌ Error loading countdown: $e');
      if (mounted) {
        setState(() {
          countdownHours = "00";
          countdownMinutes = "00";
          countdownSeconds = "00";
          isCountdownActive = false;
          if (showLoading) isLoadingCountdown = false;
        });
      }
    }
  }

  void _startCountdownTimer() {
    // Cancel any existing timer
    countdownTimer?.cancel();

    // Update countdown display every second - server synced
    countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      _updateLocalCountdown();
    });
  }

  Future<void> _updateLocalCountdown() async {
    if (countdownEndTime != null && countdownEndTime!.isAfter(DateTime.now())) {
      final timeRemaining = countdownEndTime!.difference(DateTime.now());
      final hours = timeRemaining.inHours;
      final minutes = timeRemaining.inMinutes % 60;
      final seconds = timeRemaining.inSeconds % 60;

      if (mounted) {
        setState(() {
          countdownHours = hours.toString().padLeft(2, '0');
          countdownMinutes = minutes.toString().padLeft(2, '0');
          countdownSeconds = seconds.toString().padLeft(2, '0');
        });
      }
    } else {
      countdownEndTime = null;
      if (mounted) {
        setState(() {
          countdownHours = "00";
          countdownMinutes = "00";
          countdownSeconds = "00";
          isCountdownActive = false;
        });
      }
    }
  }

  void _startCountdownRefreshTimer() {
    // Cancel any existing refresh timer
    countdownRefreshTimer?.cancel();

    // Refresh countdown from server every 30 seconds to catch updates from web
    countdownRefreshTimer = Timer.periodic(const Duration(seconds: 30), (
      timer,
    ) {
      _loadCountdown(showLoading: false);
    });
  }

  Future<void> _refreshDashboard() async {
    // Don't set all loading states at once to avoid unnecessary rebuilds
    final futures = <Future<void>>[];

    if (!isLoadingEvents) {
      setState(() => isLoadingEvents = true);
      futures.add(_loadEvents());
    }

    if (!isLoadingAnnouncements) {
      setState(() => isLoadingAnnouncements = true);
      futures.add(_loadAnnouncements());
    }

    if (!isLoadingProducts) {
      setState(() => isLoadingProducts = true);
      futures.add(_loadProducts());
    }

    if (!isLoadingCountdown) {
      setState(() => isLoadingCountdown = true);
      futures.add(_loadCountdown(showLoading: true));
    }

    if (futures.isNotEmpty) {
      await Future.wait(futures);
    }
  }

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  bool get _hasNotifications {
    return (events.isNotEmpty ||
            announcements.isNotEmpty ||
            products.isNotEmpty) &&
        !notificationsViewed;
  }

  List<Widget> _buildNotificationsList() {
    List<Widget> notifications = [];

    // Add event notifications
    for (var event in events) {
      notifications.add(
        _buildNotificationItem(
          icon: Icons.event,
          iconColor: Colors.orange,
          title: 'New Event: ${event['event_title'] ?? 'Untitled Event'}',
          message: event['event_description'] ?? 'Check out this new event!',
          time: _getTimeAgo(event['start_date']),
          isUnread: true,
          onTap: () {
            Navigator.pop(context);
            setState(() {
              notificationsViewed = true;
              _selectedIndex = 1; // Navigate to Services (Events)
            });
          },
        ),
      );
    }

    // Add announcement notifications
    for (var announcement in announcements) {
      notifications.add(
        _buildNotificationItem(
          icon: Icons.campaign,
          iconColor: navyBlue,
          title:
              'New Announcement: ${announcement['announcement_title'] ?? 'Untitled'}',
          message:
              announcement['announcement_content'] ??
              'Check out this new announcement!',
          time: _getTimeAgo(announcement['announcement_datetime']),
          isUnread: true,
          onTap: () {
            Navigator.pop(context);
            setState(() {
              notificationsViewed = true;
              _selectedIndex = 2; // Navigate to Announcements
            });
          },
        ),
      );
    }

    // Add product notifications
    for (var product in products.take(3)) {
      // Show only first 3 products
      notifications.add(
        _buildNotificationItem(
          icon: Icons.shopping_bag,
          iconColor: Colors.green,
          title:
              'New Product: ${product['product_name'] ?? 'Untitled Product'}',
          message:
              'Available for ${_formatPriceWithSymbol(product['product_price'])}',
          time: _getTimeAgo(product['created_at']),
          isUnread: true,
          onTap: () {
            Navigator.pop(context);
            setState(() {
              notificationsViewed = true;
              _selectedIndex = 3; // Navigate to Products
            });
          },
        ),
      );
    }

    return notifications;
  }

  String _getTimeAgo(dynamic dateTime) {
    if (dateTime == null) return 'Recently';

    try {
      DateTime date;
      if (dateTime is String) {
        date = DateTime.parse(dateTime);
      } else {
        return 'Recently';
      }

      final now = DateTime.now();
      final difference = now.difference(date);

      if (difference.inDays > 0) {
        return '${difference.inDays} day${difference.inDays > 1 ? 's' : ''} ago';
      } else if (difference.inHours > 0) {
        return '${difference.inHours} hour${difference.inHours > 1 ? 's' : ''} ago';
      } else if (difference.inMinutes > 0) {
        return '${difference.inMinutes} minute${difference.inMinutes > 1 ? 's' : ''} ago';
      } else {
        return 'Just now';
      }
    } catch (e) {
      return 'Recently';
    }
  }

  Widget _buildNotificationItem({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String message,
    required String time,
    bool isUnread = false,
    VoidCallback? onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isUnread
            ? (isDarkMode ? Colors.grey[800] : navyBlue.withValues(alpha: 0.05))
            : (isDarkMode ? Colors.grey[850] : Colors.grey[50]),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isUnread
              ? navyBlue.withValues(alpha: 0.2)
              : Colors.grey.withValues(alpha: 0.2),
          width: 1,
        ),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: iconColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: iconColor, size: 24),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: isUnread ? FontWeight.bold : FontWeight.w600,
                  color: isDarkMode ? Colors.white : Colors.black87,
                ),
              ),
            ),
            if (isUnread)
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: Colors.red,
                  shape: BoxShape.circle,
                ),
              ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(
              message,
              style: TextStyle(
                fontSize: 13,
                color: isDarkMode ? Colors.grey[400] : Colors.grey[700],
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 6),
            Text(
              time,
              style: TextStyle(
                fontSize: 11,
                color: Colors.grey[500],
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        onTap: onTap,
      ),
    );
  }

  void _showNotificationsModal() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (context, scrollController) => Container(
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
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[400],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              // Header
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                child: Stack(
                  children: [
                    Center(
                      child: Text(
                        'Inbox',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: isDarkMode ? Colors.white : navyBlue,
                        ),
                      ),
                    ),
                    Positioned(
                      right: 0,
                      top: -8,
                      child: IconButton(
                        icon: Icon(
                          Icons.close,
                          color: isDarkMode ? Colors.white : Colors.grey[700],
                        ),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ),
                  ],
                ),
              ),
              // Notifications list
              Expanded(
                child: _hasNotifications
                    ? ListView(
                        controller: scrollController,
                        padding: const EdgeInsets.all(16),
                        children: _buildNotificationsList(),
                      )
                    : Center(
                        child: Padding(
                          padding: const EdgeInsets.all(40),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.notifications_none,
                                size: 64,
                                color: Colors.grey[400],
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'No Notifications',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey[600],
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'You\'re all caught up!',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey[500],
                                ),
                              ),
                            ],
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

  @override
  Widget build(BuildContext context) {
    Color scaffoldBg = isDarkMode ? Colors.black : Colors.white;
    Color mainColor = isDarkMode ? Colors.white : navyBlue;
    Color textColor = isDarkMode ? Colors.white : Colors.black;

    // List of widgets for each tab
    final List<Widget> pages = [
      // Home with pull-to-refresh
      RefreshIndicator(
        onRefresh: _refreshDashboard,
        color: navyBlue,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 20),
                _buildCountdownAttendanceContainer(textColor, mainColor),

                const SizedBox(height: 20),

                const SizedBox(height: 16),
                Text(
                  "Events",
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 16),
                _buildEventContainer(textColor, mainColor),
                const SizedBox(height: 20),
                Text(
                  "Announcements",
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 16),
                _buildAnnouncementContainer(textColor, mainColor),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      "Available Products",
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: textColor,
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        // Navigate to products page
                        setState(() {
                          _selectedIndex = 3; // Products tab index
                        });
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
                _buildPopularProductsGrid(textColor, mainColor),
              ],
            ),
          ),
        ),
      ),
      // Services: Only Events, Attendance, Records
      const AfprotechServicesScreen(),
      // Announcements
      const AfprotechAnnouncementsScreen(showHeader: false),
      // Products Page
      const AfprotechProductsScreen(showHeader: false),
      // Profile Page
      const AfprotechProfileScreen(showHeader: false),
    ];

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.white,
        elevation: 2,
        shadowColor: Colors.black.withValues(alpha: 0.1),
        titleSpacing: 0,
        title: Row(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            Container(
              margin: const EdgeInsets.only(left: 8, right: 8),
              child: Image.asset(
                widget.assetPath,
                height: 40,
                width: 40,
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                widget.orgName,
                style: TextStyle(
                  fontSize: 16,
                  fontFamily: 'Poppins',
                  fontWeight: FontWeight.bold,
                  color: navyBlue,
                  letterSpacing: 1.0,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          Stack(
            children: [
              IconButton(
                icon: Icon(
                  Icons.notifications_none_outlined,
                  color: navyBlue,
                  size: 22,
                ),
                onPressed: () => _showNotificationsModal(),
              ),
              if (_hasNotifications)
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1),
                    ),
                  ),
                ),
            ],
          ),
          PopupMenuButton<String>(
            icon: Icon(Icons.more_vert, color: navyBlue, size: 22),
            onSelected: (value) {
              if (value == 'logout') {
                _showLogoutDialog();
              } else if (value == 'societree') {
                // Navigate back to main SocieTree dashboard
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(
                    builder: (context) => const SocieTreeDashboard(),
                  ),
                  (route) => false, // Remove all previous routes
                );
              }
            },
            itemBuilder: (BuildContext context) => [
              PopupMenuItem<String>(
                value: 'societree',
                child: Row(
                  children: [
                    Icon(Icons.park, color: navyBlue, size: 18),
                    const SizedBox(width: 12),
                    const Text('SocieTree'),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout, color: navyBlue, size: 18),
                    const SizedBox(width: 12),
                    const Text('Logout'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: pages[_selectedIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        selectedItemColor: mainColor,
        unselectedItemColor: Colors.grey,
        backgroundColor: scaffoldBg,
        onTap: _onItemTapped,
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(
            icon: FaIcon(FontAwesomeIcons.house),
            label: "Home",
          ),
          BottomNavigationBarItem(
            icon: FaIcon(FontAwesomeIcons.wrench),
            label: "Services",
          ),
          BottomNavigationBarItem(
            icon: FaIcon(FontAwesomeIcons.bullhorn),
            label: "Announcements",
          ),
          BottomNavigationBarItem(
            icon: FaIcon(FontAwesomeIcons.cartShopping),
            label: "Product",
          ),
          BottomNavigationBarItem(
            icon: FaIcon(FontAwesomeIcons.user),
            label: "Profile",
          ),
        ],
      ),
    );
  }

  Widget _buildPopularProductsGrid(Color textColor, Color mainColor) {
    if (isLoadingProducts) {
      return SizedBox(
        height: 180,
        child: const Center(
          child: CircularProgressIndicator(color: Color(0xFF000080)),
        ),
      );
    }

    if (products.isEmpty) {
      return Container(
        height: 180,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.grey[100],
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey[300]!),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.shopping_bag_outlined,
                size: 40,
                color: Colors.grey[400],
              ),
              const SizedBox(height: 8),
              Text(
                'No Products Available',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[600],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Check back later for new products',
                style: TextStyle(fontSize: 12, color: Colors.grey[500]),
              ),
            ],
          ),
        ),
      );
    }

    return SizedBox(
      height: 180,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: products.length,
        cacheExtent: 300, // Cache nearby items
        addAutomaticKeepAlives: false, // Don't keep all items alive
        addRepaintBoundaries: false, // Reduce repaint boundaries
        itemBuilder: (context, index) {
          final product = products[index];
          return Padding(
            padding: EdgeInsets.only(
              left: index == 0 ? 0 : 12,
              right: index == products.length - 1 ? 0 : 0,
            ),
            child: SizedBox(
              width: 140,
              child: _buildProductCard(product, textColor, mainColor),
            ),
          );
        },
      ),
    );
  }

  Widget _buildProductCard(
    Map<String, dynamic> product,
    Color textColor,
    Color mainColor,
  ) {
    final isOutOfStock = (product['product_quantity'] ?? 0) == 0;
    final productName = product['product_name'] ?? 'Unknown Product';
    final productPrice = product['product_price'];
    final productQuantity = product['product_quantity'] ?? 0;
    final productImage = product['product_image'];
    final preparationTime = product['preparation_time'];
    final preparationUnit = product['preparation_unit'];

    return GestureDetector(
      onTap: () {
        // Navigate to products page and show this product
        setState(() {
          _selectedIndex = 3; // Products tab index
        });
      },
      child: RepaintBoundary(
        child: Stack(
          children: [
            Container(
              decoration: BoxDecoration(
                color: isDarkMode ? Colors.grey[900] : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isOutOfStock
                      ? Colors.red.withValues(alpha: 0.3)
                      : (isDarkMode ? Colors.grey[700]! : Colors.grey[300]!),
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Product Image
                  Expanded(
                    flex: 3,
                    child: Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(16),
                          topRight: Radius.circular(16),
                        ),
                      ),
                      child: productImage != null && productImage.isNotEmpty
                          ? ClipRRect(
                              borderRadius: const BorderRadius.only(
                                topLeft: Radius.circular(16),
                                topRight: Radius.circular(16),
                              ),
                              child: _buildProductImage(productImage),
                            )
                          : Center(
                              child: Icon(
                                Icons.fastfood,
                                size: 30,
                                color: Colors.grey[400],
                              ),
                            ),
                    ),
                  ),

                  // Product Info
                  Expanded(
                    flex: 2,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Product Name
                          Flexible(
                            child: Text(
                              productName,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: textColor,
                                height: 1.2,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),

                          const SizedBox(height: 4),

                          // Price and Status
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: Text(
                                  _formatPriceWithSymbol(productPrice),
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: isOutOfStock
                                        ? Colors.grey[600]
                                        : const Color(0xFF000080),
                                  ),
                                ),
                              ),
                              if (isOutOfStock)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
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

                          const SizedBox(height: 2),

                          // Stock Status and Preparation Time in one row
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Flexible(
                                child: Text(
                                  'Stock: $productQuantity',
                                  style: TextStyle(
                                    fontSize: 8,
                                    color: isOutOfStock
                                        ? Colors.red[600]
                                        : Colors.grey[600],
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              if (preparationTime != null)
                                Flexible(
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.access_time,
                                        size: 8,
                                        color: Colors.grey[600],
                                      ),
                                      const SizedBox(width: 2),
                                      Text(
                                        '$preparationTime${preparationUnit?.substring(0, 1) ?? 'm'}',
                                        style: TextStyle(
                                          fontSize: 8,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),

                          // Low stock warning (if needed)
                          if (!isOutOfStock && productQuantity <= 5)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 3,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.orange,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                                child: const Text(
                                  'LOW STOCK',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 7,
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
            ),

            // Sold Out Overlay
            if (isOutOfStock)
              Container(
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.block, color: Colors.white, size: 24),
                      SizedBox(height: 4),
                      Text(
                        'SOLD OUT',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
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
      // Handle string prices that might have currency symbols or formatting
      String cleanPrice = price.toString().replaceAll(RegExp(r'[^\d.]'), '');
      priceValue = double.tryParse(cleanPrice) ?? 0.0;
    } else {
      priceValue = 0.0;
    }

    // Ensure we don't show negative prices
    if (priceValue < 0) priceValue = 0.0;

    return priceValue.toStringAsFixed(2);
  }

  String _formatPriceWithSymbol(dynamic price) {
    return '\u20B1${_formatPrice(price)}';
  }

  Widget _buildProductImage(String imagePath) {
    // Handle empty or null image paths
    if (imagePath.isEmpty) {
      return Center(
        child: Icon(Icons.fastfood, size: 30, color: Colors.grey[400]),
      );
    }

    // Handle base64 images directly
    if (imagePath.startsWith('data:image/')) {
      try {
        final base64String = imagePath.split(',')[1];
        final bytes = base64Decode(base64String);
        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          cacheWidth: 200,
          cacheHeight: 200,
          errorBuilder: (context, error, stackTrace) {
            print('❌ Base64 image error: $error');
            return Center(
              child: Icon(Icons.fastfood, size: 30, color: Colors.grey[400]),
            );
          },
        );
      } catch (e) {
        print('❌ Base64 decode error: $e');
        return Center(
          child: Icon(Icons.fastfood, size: 30, color: Colors.grey[400]),
        );
      }
    }

    // Handle full URLs directly
    if (imagePath.startsWith('http://') || imagePath.startsWith('https://')) {
      print('🖼️ Using direct URL: $imagePath');
      return _ImageWithFallback(
        imageUrls: [imagePath],
        fallbackIcon: Icons.fastfood,
      );
    }

    // Handle relative paths with multiple URL fallbacks
    final imageUrls = AfprotechApiService.getImageUrls(imagePath);
    print(
      '🖼️ Trying image URLs for path "$imagePath": ${imageUrls.take(3).toList()}...',
    );

    return _ImageWithFallback(
      imageUrls: imageUrls,
      fallbackIcon: Icons.fastfood,
    );
  }

  Widget _buildAnnouncementContainer(Color textColor, Color mainColor) {
    return GestureDetector(
      onTap: () {
        // Navigate directly to Announcements page
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) =>
                const AfprotechAnnouncementsScreen(showHeader: true),
          ),
        );
      },
      child: Container(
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
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF000080).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const FaIcon(
                    FontAwesomeIcons.bullhorn,
                    color: Color(0xFF000080),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                const Text(
                  "ANNOUNCEMENT",
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF000080),
                    letterSpacing: 1.2,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Divider lines
            Container(
              height: 2,
              width: double.infinity,
              decoration: const BoxDecoration(color: Color(0xFF000080)),
            ),
            const SizedBox(height: 16),

            // Content based on loading state
            if (isLoadingAnnouncements)
              _buildAnnouncementLoadingState()
            else if (announcements.isEmpty)
              _buildNoAnnouncementsState(textColor)
            else
              _buildAnnouncementContent(announcements.first, textColor),
          ],
        ),
      ),
    );
  }

  Widget _buildAnnouncementLoadingState() {
    return const Column(
      children: [
        CircularProgressIndicator(color: Color(0xFF000080)),
        SizedBox(height: 12),
        Text(
          "Loading latest announcement...",
          style: TextStyle(fontSize: 14, color: Colors.grey),
        ),
      ],
    );
  }

  Widget _buildNoAnnouncementsState(Color textColor) {
    return Column(
      children: [
        Icon(Icons.campaign, size: 48, color: Colors.grey[400]),
        const SizedBox(height: 12),
        Text(
          "No Announcements",
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Colors.grey[600],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          "Check back later for updates",
          style: TextStyle(fontSize: 14, color: Colors.grey[500]),
        ),
      ],
    );
  }

  Widget _buildAnnouncementContent(
    Map<String, dynamic> announcement,
    Color textColor,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Title
        Text(
          announcement['announcement_title'] ?? 'Untitled Announcement',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: textColor,
            height: 1.3,
          ),
        ),
        const SizedBox(height: 12),

        // Description
        if (announcement['announcement_content'] != null &&
            announcement['announcement_content'].isNotEmpty)
          Text(
            announcement['announcement_content'],
            style: TextStyle(
              fontSize: 15,
              color: textColor.withValues(alpha: 0.8),
              height: 1.5,
              letterSpacing: 0.2,
            ),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
        const SizedBox(height: 16),

        // Date
        Text(
          "Posted: ${AfprotechApiService.formatEventDate(announcement['announcement_datetime'])}",
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey[600],
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildEventContainer(Color textColor, Color mainColor) {
    return GestureDetector(
      onTap: () {
        // Navigate directly to Events page
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => const EventsScreen(showHeader: true),
          ),
        );
      },
      child: Container(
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
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.orange.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const FaIcon(
                    FontAwesomeIcons.calendarDays,
                    color: Colors.orange,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                const Text(
                  "EVENT",
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Colors.orange,
                    letterSpacing: 1.2,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Divider lines
            Container(
              height: 2,
              width: double.infinity,
              decoration: const BoxDecoration(color: Colors.orange),
            ),
            const SizedBox(height: 16),

            // Content based on loading state
            if (isLoadingEvents)
              _buildEventLoadingState()
            else if (events.isEmpty)
              _buildNoEventsState(textColor)
            else
              _buildEventContent(events.first, textColor),
          ],
        ),
      ),
    );
  }

  Widget _buildEventLoadingState() {
    return const Column(
      children: [
        CircularProgressIndicator(color: Colors.orange),
        SizedBox(height: 12),
        Text(
          "Loading upcoming event...",
          style: TextStyle(fontSize: 14, color: Colors.grey),
        ),
      ],
    );
  }

  Widget _buildNoEventsState(Color textColor) {
    return Column(
      children: [
        Icon(Icons.event_note, size: 48, color: Colors.grey[400]),
        const SizedBox(height: 12),
        Text(
          "No Upcoming Events",
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Colors.grey[600],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          "Check back later for new events",
          style: TextStyle(fontSize: 14, color: Colors.grey[500]),
        ),
      ],
    );
  }

  Widget _buildEventContent(Map<String, dynamic> event, Color textColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Title
        Text(
          event['event_title'] ?? 'Untitled Event',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: textColor,
            height: 1.3,
          ),
        ),
        const SizedBox(height: 12),

        // Event Details
        Row(
          children: [
            const Icon(Icons.calendar_today, size: 14, color: Colors.orange),
            const SizedBox(width: 6),
            Text(
              AfprotechApiService.formatEventDate(event['start_date']),
              style: const TextStyle(
                fontSize: 13,
                color: Colors.orange,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (event['event_location'] != null &&
                event['event_location'].isNotEmpty) ...[
              const SizedBox(width: 16),
              const Icon(Icons.location_on, size: 14, color: Colors.orange),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  event['event_location'],
                  style: const TextStyle(
                    fontSize: 13,
                    color: Colors.orange,
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),

        // Description
        if (event['event_description'] != null &&
            event['event_description'].isNotEmpty)
          Text(
            event['event_description'],
            style: TextStyle(
              fontSize: 15,
              color: textColor.withValues(alpha: 0.8),
              height: 1.5,
              letterSpacing: 0.2,
            ),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
      ],
    );
  }

  void _showLogoutDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Logout',
          style: TextStyle(color: navyBlue, fontWeight: FontWeight.bold),
        ),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('Cancel', style: TextStyle(color: Colors.grey[600])),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.of(context).pop();

              // Clear user session, favorites, and orders
              try {
                final productsController = Get.find<ProductsController>();
                await productsController.clearFavoritesForUser();
                productsController.clearOrdersForUser();
              } catch (e) {
                // Controller might not be initialized, that's okay
                print('ProductsController not found during logout');
              }

              UserSession.clear();

              // Navigate to login screen and clear navigation stack
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (route) => false,
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: navyBlue,
              foregroundColor: Colors.white,
            ),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
  }

  Widget _buildCountdownAttendanceContainer(Color textColor, Color mainColor) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF000080),
            const Color(0xFF000080).withValues(alpha: 0.8),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const FaIcon(
                  FontAwesomeIcons.clock,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  "ATTENDANCE COUNTDOWN",
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Countdown Display
          isLoadingCountdown
              ? const SizedBox(
                  height: 60,
                  child: Center(
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  ),
                )
              : Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildCountdownItem(
                          countdownHours,
                          "Hours",
                          Colors.white,
                        ),
                        _buildCountdownItem(
                          countdownMinutes,
                          "Minutes",
                          Colors.white,
                        ),
                        _buildCountdownItem(
                          countdownSeconds,
                          "Seconds",
                          Colors.white,
                        ),
                      ],
                    ),
                    if (isCountdownActive) ...[
                      const SizedBox(height: 12),
                      // Subtitle text
                      Text(
                        "Attendance will close Soon!",
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.white.withValues(alpha: 0.8),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ] else ...[
                      const SizedBox(height: 12),
                      // Subtitle text when no countdown
                      Text(
                        "No active attendance session",
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.white.withValues(alpha: 0.8),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ],
                ),

          // Attend Now Button - positioned at the bottom inside the countdown container
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 45,
            child: ElevatedButton(
              onPressed: isCountdownActive
                  ? () {
                      // Navigate to QR Scanner for attendance
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const QrScannerPage(),
                        ),
                      );
                    }
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: isCountdownActive
                    ? const Color.fromARGB(255, 214, 152, 8)
                    : Colors.grey[500],
                elevation: isCountdownActive ? 3 : 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                isCountdownActive ? "Attend Now" : "Attendance Closed",
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: isCountdownActive ? Colors.white : Colors.grey[700],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCountdownItem(String value, String label, Color textColor) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.3),
              width: 1,
            ),
          ),
          child: Text(
            value,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: textColor.withValues(alpha: 0.8),
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _ImageWithFallback extends StatelessWidget {
  final List<String> imageUrls;
  final IconData fallbackIcon;

  const _ImageWithFallback({
    required this.imageUrls,
    required this.fallbackIcon,
  });

  @override
  Widget build(BuildContext context) {
    if (imageUrls.isEmpty) {
      return Center(
        child: Icon(fallbackIcon, size: 30, color: Colors.grey[400]),
      );
    }

    return _ImageWithFallbackInternal(
      imageUrls: imageUrls,
      fallbackIcon: fallbackIcon,
      currentIndex: 0,
    );
  }
}

class _ImageWithFallbackInternal extends StatelessWidget {
  final List<String> imageUrls;
  final IconData fallbackIcon;
  final int currentIndex;

  const _ImageWithFallbackInternal({
    required this.imageUrls,
    required this.fallbackIcon,
    required this.currentIndex,
  });

  @override
  Widget build(BuildContext context) {
    if (currentIndex >= imageUrls.length) {
      return Center(
        child: Icon(fallbackIcon, size: 30, color: Colors.grey[400]),
      );
    }

    return Image.network(
      imageUrls[currentIndex],
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      cacheWidth: 200,
      cacheHeight: 200,
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) {
          return child;
        }
        return Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Colors.grey[400],
              value: loadingProgress.expectedTotalBytes != null
                  ? loadingProgress.cumulativeBytesLoaded /
                        loadingProgress.expectedTotalBytes!
                  : null,
            ),
          ),
        );
      },
      errorBuilder: (context, error, stackTrace) {
        // Try next URL if available
        if (currentIndex < imageUrls.length - 1) {
          return _ImageWithFallbackInternal(
            imageUrls: imageUrls,
            fallbackIcon: fallbackIcon,
            currentIndex: currentIndex + 1,
          );
        } else {
          // All URLs failed, show fallback
          return Center(
            child: Icon(fallbackIcon, size: 30, color: Colors.grey[400]),
          );
        }
      },
    );
  }
}
