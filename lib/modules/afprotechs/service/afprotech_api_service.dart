import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';

class AfprotechApiService {
  // Get all events from the web backend with fallback support
  static Future<List<Map<String, dynamic>>> getEvents() async {
    final urls = AfprotechApiConfig.getEventsUrls();
    String lastError = '';

    print('🔄 Trying ${urls.length} URLs for events...');
    for (int i = 0; i < urls.length; i++) {
      try {
        final url = urls[i];
        print('🔄 Attempting events from: $url');

        // Use very short timeout for local servers, reasonable for online servers
        final isOnlineServer = url.contains('103.125.219.236');
        final timeout = isOnlineServer
            ? 10
            : 1; // 1 second for local, 10 for online

        final response = await http
            .get(
              Uri.parse(url),
              headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Cache-Control': 'no-cache',
              },
            )
            .timeout(Duration(seconds: timeout));

        // Response received

        if (response.statusCode == 200) {
          final Map<String, dynamic> jsonResponse = json.decode(response.body);
          // Response data received

          if (jsonResponse['success'] == true) {
            // Successfully loaded events
            return List<Map<String, dynamic>>.from(jsonResponse['data']);
          }
        }
      } catch (e) {
        lastError = e.toString();
        // Failed to connect to URL

        // In production mode, skip local servers quickly if they fail
        final currentUrl = urls[i];
        if (AfprotechApiConfig.isProduction &&
            !currentUrl.contains('103.125.219.236')) {
          print('⚠️ Skipping local server in production mode: $currentUrl');
        }
        continue;
      }
    }

    throw Exception(
      'Unable to connect to any server. Last error: $lastError\nPlease check:\n1. WiFi connection\n2. XAMPP is running\n3. Server is accessible',
    );
  }

  // Get all announcements
  static Future<List<Map<String, dynamic>>> getAnnouncements() async {
    final urls = AfprotechApiConfig.getAnnouncementsUrls();

    for (int i = 0; i < urls.length; i++) {
      try {
        final url = urls[i];

        // Use very short timeout for local servers, reasonable for online servers
        final isOnlineServer = url.contains('103.125.219.236');
        final timeout = isOnlineServer
            ? 10
            : 1; // 1 second for local, 10 for online

        final response = await http
            .get(Uri.parse(url), headers: {'Content-Type': 'application/json'})
            .timeout(Duration(seconds: timeout));

        if (response.statusCode == 200) {
          final Map<String, dynamic> jsonResponse = json.decode(response.body);

          if (jsonResponse['success'] == true) {
            return List<Map<String, dynamic>>.from(jsonResponse['data']);
          }
        }
      } catch (e) {
        continue;
      }
    }

    throw Exception('Unable to connect to database server.');
  }

  // Get countdown
  static Future<Map<String, dynamic>?> getCountdown() async {
    final urls = AfprotechApiConfig.getCountdownUrls();

    for (int i = 0; i < urls.length; i++) {
      try {
        final url = urls[i];

        final response = await http
            .get(Uri.parse(url), headers: {'Content-Type': 'application/json'})
            .timeout(const Duration(seconds: 20));

        if (response.statusCode == 200) {
          final Map<String, dynamic> jsonResponse = json.decode(response.body);

          if (jsonResponse['success'] == true) {
            return jsonResponse['data'];
          }
        }
      } catch (e) {
        continue;
      }
    }

    return null;
  }

  // Set/Start countdown
  static Future<Map<String, dynamic>?> setCountdown({
    required int durationMinutes,
    String? title,
    String? description,
  }) async {
    final urls = AfprotechApiConfig.getSetCountdownUrls();

    for (int i = 0; i < urls.length; i++) {
      try {
        final url = urls[i];

        final response = await http
            .post(
              Uri.parse(url),
              headers: {'Content-Type': 'application/json'},
              body: json.encode({
                'duration_minutes': durationMinutes,
                'title': title ?? 'Attendance Countdown',
                'description':
                    description ?? 'Attendance will close after this countdown',
              }),
            )
            .timeout(const Duration(seconds: 20));

        if (response.statusCode == 200) {
          final Map<String, dynamic> jsonResponse = json.decode(response.body);

          if (jsonResponse['success'] == true) {
            return jsonResponse;
          }
        }
      } catch (e) {
        continue;
      }
    }

    return null;
  }

  // Stop countdown
  static Future<Map<String, dynamic>?> stopCountdown() async {
    final urls = AfprotechApiConfig.getStopCountdownUrls();

    for (int i = 0; i < urls.length; i++) {
      try {
        final url = urls[i];

        final response = await http
            .post(Uri.parse(url), headers: {'Content-Type': 'application/json'})
            .timeout(const Duration(seconds: 20));

        if (response.statusCode == 200) {
          final Map<String, dynamic> jsonResponse = json.decode(response.body);

          if (jsonResponse['success'] == true) {
            return jsonResponse;
          }
        }
      } catch (e) {
        continue;
      }
    }

    return null;
  }

  // Create a new event
  static Future<Map<String, dynamic>> createEvent({
    required String title,
    required String description,
    required String startDate,
    required String endDate,
    String? location,
  }) async {
    final urls = AfprotechApiConfig.getCreateEventUrls();

    for (int i = 0; i < urls.length; i++) {
      try {
        final url = urls[i];

        final response = await http
            .post(
              Uri.parse(url),
              headers: {'Content-Type': 'application/json'},
              body: json.encode({
                'event_title': title,
                'event_description': description,
                'start_date': startDate,
                'end_date': endDate,
                'event_location': location ?? '',
              }),
            )
            .timeout(const Duration(seconds: 15));

        if (response.statusCode == 200) {
          return json.decode(response.body);
        }
      } catch (e) {
        if (i == urls.length - 1) {
          throw Exception('Failed to create event: $e');
        }
        continue;
      }
    }

    throw Exception('No servers available');
  }

  // Update an existing event
  static Future<Map<String, dynamic>> updateEvent({
    required int eventId,
    String? title,
    String? description,
    String? startDate,
    String? endDate,
    String? location,
  }) async {
    final urls = AfprotechApiConfig.getUpdateEventUrls();

    for (int i = 0; i < urls.length; i++) {
      try {
        final url = urls[i];
        final Map<String, dynamic> updateData = {'event_id': eventId};

        if (title != null) updateData['event_title'] = title;
        if (description != null) updateData['event_description'] = description;
        if (startDate != null) updateData['start_date'] = startDate;
        if (endDate != null) updateData['end_date'] = endDate;
        if (location != null) updateData['event_location'] = location;

        final response = await http
            .put(
              Uri.parse(url),
              headers: {'Content-Type': 'application/json'},
              body: json.encode(updateData),
            )
            .timeout(const Duration(seconds: 15));

        if (response.statusCode == 200) {
          return json.decode(response.body);
        }
      } catch (e) {
        if (i == urls.length - 1) {
          throw Exception('Failed to update event: $e');
        }
        continue;
      }
    }

    throw Exception('No servers available');
  }

  // Delete an event
  static Future<Map<String, dynamic>> deleteEvent(int eventId) async {
    final urls = AfprotechApiConfig.getDeleteEventUrls();

    for (int i = 0; i < urls.length; i++) {
      try {
        final url = urls[i];

        final response = await http
            .delete(
              Uri.parse(url),
              headers: {'Content-Type': 'application/json'},
              body: json.encode({'event_id': eventId}),
            )
            .timeout(const Duration(seconds: 15));

        if (response.statusCode == 200) {
          return json.decode(response.body);
        }
      } catch (e) {
        if (i == urls.length - 1) {
          throw Exception('Failed to delete event: $e');
        }
        continue;
      }
    }

    throw Exception('No servers available');
  }

  // Search students for @-mentions in team field
  static Future<List<Map<String, dynamic>>> searchStudents(String query) async {
    final urls = AfprotechApiConfig.getSearchStudentsUrls();

    for (final url in urls) {
      try {
        // Build URI with query parameter (even if empty, to get all students)
        final uri = Uri.parse(url).replace(queryParameters: {'q': query});
        print('🔍 Searching students: $uri');

        final response = await http
            .get(
              uri,
              headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
              },
            )
            .timeout(const Duration(seconds: 8));

        print('🔍 Response status: ${response.statusCode}');
        print(
          '🔍 Response body: ${response.body.substring(0, response.body.length > 200 ? 200 : response.body.length)}',
        );

        if (response.statusCode == 200) {
          final data = json.decode(response.body) as Map<String, dynamic>;
          if (data['success'] == true) {
            final students = List<Map<String, dynamic>>.from(
              data['data'] ?? [],
            );
            print('✅ Found ${students.length} students');
            return students;
          } else {
            print('⚠️ API returned success=false: ${data['message']}');
          }
        }
      } catch (e) {
        print('❌ Error searching students from $url: $e');
        // Try next server
        continue;
      }
    }

    print('❌ All servers failed for student search');
    return [];
  }

  // Get all products from the web backend with fallback support
  static Future<List<Map<String, dynamic>>> getProducts() async {
    final urls = AfprotechApiConfig.getProductsUrls();
    String lastError = '';
    List<String> attemptedUrls = [];

    print('🛒 Starting product fetch from ${urls.length} servers...');

    for (int i = 0; i < urls.length; i++) {
      final url = urls[i];
      try {
        attemptedUrls.add(url);
        print('🔄 Attempting to load products from: $url');

        // Use very short timeout for local servers, reasonable for online servers
        final isOnlineServer = url.contains('103.125.219.236');
        final timeout = isOnlineServer
            ? 10
            : 1; // 1 second for local, 10 for online

        final response = await http
            .get(
              Uri.parse(url),
              headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Cache-Control': 'no-cache',
                'User-Agent': 'AfprotechApp/1.0',
              },
            )
            .timeout(Duration(seconds: timeout));

        print('📡 Response status: ${response.statusCode}');
        print(
          '📡 Response body preview: ${response.body.length > 100 ? '${response.body.substring(0, 100)}...' : response.body}',
        );

        if (response.statusCode == 200) {
          try {
            final Map<String, dynamic> jsonResponse = json.decode(
              response.body,
            );
            print('✅ JSON parsed successfully');

            if (jsonResponse['success'] == true) {
              final products = List<Map<String, dynamic>>.from(
                jsonResponse['data'] ?? [],
              );
              print(
                '🛒 Successfully loaded ${products.length} products from $url',
              );
              return products;
            } else {
              print(
                '⚠️ API returned success=false: ${jsonResponse['message'] ?? 'No message'}',
              );
              lastError =
                  'API Error: ${jsonResponse['message'] ?? 'Unknown error'}';
            }
          } catch (jsonError) {
            print('❌ JSON parsing error: $jsonError');
            lastError = 'Invalid JSON response: $jsonError';
          }
        } else {
          print('❌ HTTP Error: ${response.statusCode}');
          lastError = 'HTTP ${response.statusCode}: ${response.reasonPhrase}';
        }
      } catch (e) {
        print('❌ Network error for $url: $e');
        lastError = e.toString();
        continue;
      }
    }

    print('🚫 All servers failed. Attempted URLs: $attemptedUrls');
    throw Exception(
      'Unable to connect to any server for products.\n'
      'Last error: $lastError\n'
      'Attempted ${attemptedUrls.length} servers.\n'
      'Please check:\n'
      '1. WiFi/Internet connection\n'
      '2. Server availability\n'
      '3. Firewall settings',
    );
  }

  // Test server connectivity
  static Future<bool> testConnection() async {
    final urls = AfprotechApiConfig.getTestConnectionUrls();

    for (String url in urls) {
      try {
        final response = await http
            .get(Uri.parse(url), headers: {'Content-Type': 'application/json'})
            .timeout(const Duration(seconds: 10));

        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          if (data['success'] == true) {
            return true;
          }
        }
      } catch (e) {
        continue;
      }
    }

    return false;
  }

  // Network diagnostic - find working server
  static Future<Map<String, dynamic>> networkDiagnostic() async {
    final allUrls = AfprotechApiConfig.allServers;
    List<Map<String, dynamic>> results = [];

    for (String baseUrl in allUrls) {
      Map<String, dynamic> result = {
        'url': baseUrl,
        'status': 'failed',
        'response_time': 0,
        'error': null,
      };

      try {
        final stopwatch = Stopwatch()..start();
        final response = await http
            .get(
              Uri.parse('$baseUrl/network_diagnostic.php'),
              headers: {'Content-Type': 'application/json'},
            )
            .timeout(const Duration(seconds: 5));

        stopwatch.stop();
        result['response_time'] = stopwatch.elapsedMilliseconds;

        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          result['status'] = 'success';
          result['server_info'] = data['data'];
        } else {
          result['error'] = 'HTTP ${response.statusCode}';
        }
      } catch (e) {
        result['error'] = e.toString();
      }

      results.add(result);
    }

    return {
      'timestamp': DateTime.now().toIso8601String(),
      'total_servers_tested': results.length,
      'working_servers': results.where((r) => r['status'] == 'success').length,
      'results': results,
    };
  }

  // Format date for display
  static String formatEventDate(String? dateString) {
    if (dateString == null || dateString.isEmpty) return 'Date TBA';

    try {
      final DateTime date = DateTime.parse(dateString);
      final List<String> months = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ];

      return '${months[date.month - 1]} ${date.day}, ${date.year}';
    } catch (e) {
      return 'Invalid Date';
    }
  }

  // Get reviews for a product
  static Future<Map<String, dynamic>> getProductReviews(
    int productId, {
    String? currentStudentId,
  }) async {
    final urls = AfprotechApiConfig.getBaseUrls();
    String lastError = '';

    for (int i = 0; i < urls.length; i++) {
      try {
        String url =
            '${urls[i]}/backend/afprotechs_get_reviews.php?product_id=$productId';
        if (currentStudentId != null && currentStudentId.isNotEmpty) {
          url += '&current_student_id=$currentStudentId';
        }

        final response = await http
            .get(
              Uri.parse(url),
              headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Cache-Control': 'no-cache',
              },
            )
            .timeout(const Duration(seconds: 10));

        if (response.statusCode == 200) {
          final Map<String, dynamic> jsonResponse = json.decode(response.body);
          if (jsonResponse['success'] == true) {
            return jsonResponse;
          }
        }
      } catch (e) {
        lastError = e.toString();
        continue;
      }
    }

    throw Exception('Unable to load reviews: $lastError');
  }

  // Submit a product review
  static Future<Map<String, dynamic>> submitProductReview({
    required int productId,
    required String studentId,
    required int rating,
    required String reviewText,
  }) async {
    final urls = AfprotechApiConfig.getBaseUrls();
    String lastError = '';

    for (int i = 0; i < urls.length; i++) {
      try {
        final url =
            '${urls[i]}/backend/afprotechs_create_review.php';

        final response = await http
            .post(
              Uri.parse(url),
              headers: {'Content-Type': 'application/x-www-form-urlencoded'},
              body: {
                'product_id': productId.toString(),
                'student_id': studentId,
                'rating': rating.toString(),
                'review_text': reviewText,
              },
            )
            .timeout(const Duration(seconds: 15));

        if (response.statusCode == 200) {
          final Map<String, dynamic> jsonResponse = json.decode(response.body);
          return jsonResponse;
        }
      } catch (e) {
        lastError = e.toString();
        continue;
      }
    }

    throw Exception('Unable to submit review: $lastError');
  }

  // Update a product review
  static Future<Map<String, dynamic>> updateProductReview({
    required int feedbackId,
    required String studentId,
    required int rating,
    required String reviewText,
  }) async {
    final urls = AfprotechApiConfig.getBaseUrls();
    String lastError = '';

    for (int i = 0; i < urls.length; i++) {
      try {
        final url =
            '${urls[i]}/backend/afprotechs_update_review.php';

        final response = await http
            .post(
              Uri.parse(url),
              headers: {'Content-Type': 'application/x-www-form-urlencoded'},
              body: {
                'feedback_id': feedbackId.toString(),
                'student_id': studentId,
                'rating': rating.toString(),
                'review_text': reviewText,
              },
            )
            .timeout(const Duration(seconds: 15));

        if (response.statusCode == 200) {
          final Map<String, dynamic> jsonResponse = json.decode(response.body);
          return jsonResponse;
        }
      } catch (e) {
        lastError = e.toString();
        continue;
      }
    }

    throw Exception('Unable to update review: $lastError');
  }

  // Delete a product review
  static Future<Map<String, dynamic>> deleteProductReview({
    required int feedbackId,
    required String studentId,
  }) async {
    final urls = AfprotechApiConfig.getBaseUrls();
    String lastError = '';

    for (int i = 0; i < urls.length; i++) {
      try {
        final url =
            '${urls[i]}/backend/afprotechs_delete_review.php';

        final response = await http
            .post(
              Uri.parse(url),
              headers: {'Content-Type': 'application/x-www-form-urlencoded'},
              body: {
                'feedback_id': feedbackId.toString(),
                'student_id': studentId,
              },
            )
            .timeout(const Duration(seconds: 15));

        if (response.statusCode == 200) {
          final Map<String, dynamic> jsonResponse = json.decode(response.body);
          return jsonResponse;
        }
      } catch (e) {
        lastError = e.toString();
        continue;
      }
    }

    throw Exception('Unable to delete review: $lastError');
  }

  // Get possible image URLs for a product image
  static List<String> getImageUrls(String? imagePath) {
    if (imagePath == null || imagePath.isEmpty) return [];

    // Check if it's already a full URL
    if (imagePath.startsWith('http://') || imagePath.startsWith('https://')) {
      // Extract the path part and filename
      final uri = Uri.parse(imagePath);
      final filename = uri.pathSegments.isNotEmpty ? uri.pathSegments.last : '';

      List<String> urls = [imagePath]; // Include original URL first

      // Add alternative paths for the same filename
      if (filename.isNotEmpty) {
        // Try centralized_societree structure (NEW - PRIORITY)
        urls.add(
          'http://103.125.219.236/centralized_societree/uploads/afprotech_products/$filename',
        );
        urls.add(
          'http://192.168.1.187/centralized_societree/uploads/afprotech_products/$filename',
        );

        // Try societrees_web structure (OLD - FALLBACK)
        urls.add(
          'http://103.125.219.236/societrees_web/modules/afprotech/uploads/products/$filename',
        );
        urls.add(
          'http://192.168.1.187/societrees_web/modules/afprotech/uploads/products/$filename',
        );

        // Try direct uploads folder
        urls.add('http://103.125.219.236/uploads/afprotech_products/$filename');
        urls.add('http://192.168.1.187/uploads/afprotech_products/$filename');

        // Try localhost fallbacks
        urls.add(
          'http://localhost/centralized_societree/uploads/afprotech_products/$filename',
        );
        urls.add(
          'http://localhost/societrees_web/modules/afprotech/uploads/products/$filename',
        );
      }

      return urls;
    }

    // For relative paths, try multiple server structures
    final filename = imagePath.split('/').last;
    List<String> urls = [];

    // Get base URLs from config and try different image path structures
    final baseUrls = AfprotechApiConfig.getBaseUrls();

    for (String baseUrl in baseUrls) {
      // NEW: Try centralized_societree structure first (PRIORITY)
      if (baseUrl.contains('centralized_societree') ||
          !baseUrl.contains('societrees_web')) {
        urls.add('$baseUrl/uploads/afprotech_products/$filename');
        urls.add('$baseUrl/$imagePath');
      }

      // OLD: Try societrees_web structure (FALLBACK)
      if (baseUrl.contains('societrees_web')) {
        urls.add('$baseUrl/modules/afprotech/uploads/products/$filename');
        urls.add('$baseUrl/$imagePath');
      }
    }

    // Add specific fallback URLs for common server structures
    urls.addAll([
      // Primary online server - centralized_societree structure
      'http://103.125.219.236/centralized_societree/uploads/afprotech_products/$filename',
      'http://103.125.219.236/uploads/afprotech_products/$filename',

      // Primary online server - societrees_web structure (fallback)
      'http://103.125.219.236/societrees_web/modules/afprotech/uploads/products/$filename',

      // Local development servers
      'http://192.168.1.187/centralized_societree/uploads/afprotech_products/$filename',
      'http://192.168.1.187/societrees_web/modules/afprotech/uploads/products/$filename',
      'http://localhost/centralized_societree/uploads/afprotech_products/$filename',
      'http://localhost/societrees_web/modules/afprotech/uploads/products/$filename',
    ]);

    // Remove duplicates while preserving order
    final uniqueUrls = <String>[];
    for (String url in urls) {
      if (!uniqueUrls.contains(url)) {
        uniqueUrls.add(url);
      }
    }

    return uniqueUrls;
  }

  // Create a new order
  static Future<Map<String, dynamic>> createOrder({
    required String studentId,
    required int productId,
    required String productName,
    required int quantity,
    required double totalPrice,
    required String deliveryLocation,
    String? message,
  }) async {
    final baseUrls = AfprotechApiConfig.getBaseUrls();
    final urls = baseUrls.map((baseUrl) => '$baseUrl/backend/afprotechs_create_order.php').toList();
    
    // Add fallback URLs for backward compatibility
    urls.addAll([
      'http://103.125.219.236/backend/afprotechs_create_order.php',
      'http://103.125.219.236/societrees_web/backend/afprotechs_create_order.php',
      'http://192.168.1.187/societrees_web/backend/afprotechs_create_order.php',
      'http://localhost/societrees_web/backend/afprotechs_create_order.php',
    ]);

    for (int i = 0; i < urls.length; i++) {
      try {
        print('🛒 Attempting to create order via: ${urls[i]}');

        final response = await http
            .post(
              Uri.parse(urls[i]),
              headers: {'Content-Type': 'application/x-www-form-urlencoded'},
              body: {
                'student_id': studentId,
                'product_id': productId.toString(),
                'product_name': productName,
                'quantity': quantity.toString(),
                'total_price': totalPrice.toString(),
                'delivery_location': deliveryLocation,
                'message': message ?? '',
              },
            )
            .timeout(const Duration(seconds: 15));

        print('🛒 Response status: ${response.statusCode}');
        print('🛒 Response body: ${response.body}');

        if (response.statusCode == 200) {
          final result = json.decode(response.body);
          print('🛒 Order creation response: $result');
          return result;
        } else {
          print('🛒 HTTP Error: ${response.statusCode} - ${response.body}');
          throw Exception('HTTP ${response.statusCode}: ${response.body}');
        }
      } catch (e) {
        print('Failed to create order via ${urls[i]}: $e');
        if (i == urls.length - 1) {
          throw Exception('Failed to create order: $e');
        }
        continue;
      }
    }

    throw Exception('No servers available for order creation');
  }

  // Get orders for a specific student with buyer/seller information
  static Future<List<Map<String, dynamic>>> getUserOrders(
    String studentId, {
    String? type,
  }) async {
    final baseUrls = AfprotechApiConfig.getBaseUrls();
    final urls = baseUrls.map((baseUrl) => '$baseUrl/backend/afprotechs_get_user_orders.php').toList();
    
    // Add fallback URLs for backward compatibility
    urls.addAll([
      'http://103.125.219.236/backend/afprotechs_get_user_orders.php',
      'http://103.125.219.236/societrees_web/backend/afprotechs_get_user_orders.php',
      'http://192.168.1.187/societrees_web/backend/afprotechs_get_user_orders.php',
      'http://localhost/societrees_web/backend/afprotechs_get_user_orders.php',
    ]);

    for (int i = 0; i < urls.length; i++) {
      try {
        final url =
            '${urls[i]}?student_id=$studentId${type != null ? '&type=$type' : ''}';
        print('🛒 Attempting to get user orders via: $url');

        final response = await http
            .get(
              Uri.parse(url),
              headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Cache-Control': 'no-cache',
              },
            )
            .timeout(const Duration(seconds: 10));

        print('🛒 User orders response status: ${response.statusCode}');

        if (response.statusCode == 200) {
          final Map<String, dynamic> jsonResponse = json.decode(response.body);

          if (jsonResponse['success'] == true) {
            final orders = List<Map<String, dynamic>>.from(
              jsonResponse['data'] ?? [],
            );
            print(
              '🛒 Successfully loaded ${orders.length} user orders for student $studentId',
            );
            return orders;
          } else {
            print(
              '🛒 API returned success=false: ${jsonResponse['message'] ?? 'No message'}',
            );
          }
        } else {
          print('🛒 HTTP Error ${response.statusCode}: ${response.body}');
        }
      } catch (e) {
        print('Failed to get user orders via ${urls[i]}: $e');
        if (i == urls.length - 1) {
          throw Exception('Failed to get user orders: $e');
        }
        continue;
      }
    }

    throw Exception('No servers available for getting user orders');
  }

  // Get sales for a specific student
  static Future<List<Map<String, dynamic>>> getUserSales(
    String studentId,
  ) async {
    final baseUrls = AfprotechApiConfig.getBaseUrls();
    final urls = baseUrls.map((baseUrl) => '$baseUrl/backend/afprotechs_get_sales.php').toList();
    
    // Add fallback URLs for backward compatibility
    urls.addAll([
      'http://103.125.219.236/backend/afprotechs_get_sales.php',
      'http://103.125.219.236/societrees_web/backend/afprotechs_get_sales.php',
      'http://192.168.1.187/societrees_web/backend/afprotechs_get_sales.php',
      'http://localhost/societrees_web/backend/afprotechs_get_sales.php',
    ]);

    for (int i = 0; i < urls.length; i++) {
      try {
        final url = '${urls[i]}?student_id=$studentId';
        print('💰 Attempting to get sales via: $url');

        final response = await http
            .get(
              Uri.parse(url),
              headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Cache-Control': 'no-cache',
              },
            )
            .timeout(const Duration(seconds: 10));

        print('💰 Sales response status: ${response.statusCode}');
        print('💰 Sales response body: ${response.body}');

        if (response.statusCode == 200) {
          final Map<String, dynamic> jsonResponse = json.decode(response.body);
          print('💰 Sales response parsed: $jsonResponse');

          if (jsonResponse['success'] == true) {
            final sales = List<Map<String, dynamic>>.from(
              jsonResponse['data'] ?? [],
            );
            print(
              '💰 Successfully loaded ${sales.length} sales for student $studentId',
            );
            print('💰 Sales data: $sales');
            return sales;
          } else {
            print(
              '💰 API returned success=false: ${jsonResponse['message'] ?? 'No message'}',
            );
          }
        } else {
          print('💰 HTTP Error ${response.statusCode}: ${response.body}');
        }
      } catch (e) {
        print('Failed to get sales via ${urls[i]}: $e');
        if (i == urls.length - 1) {
          throw Exception('Failed to get sales: $e');
        }
        continue;
      }
    }

    throw Exception('No servers available for getting sales');
  }

  // Cancel an order
  static Future<Map<String, dynamic>> cancelOrder(int orderId) async {
    final baseUrls = AfprotechApiConfig.getBaseUrls();
    final urls = baseUrls.map((baseUrl) => '$baseUrl/backend/afprotechs_update_order_status.php').toList();
    
    // Add fallback URLs for backward compatibility
    urls.addAll([
      'http://103.125.219.236/backend/afprotechs_update_order_status.php',
      'http://103.125.219.236/societrees_web/backend/afprotechs_update_order_status.php',
      'http://192.168.1.187/societrees_web/backend/afprotechs_update_order_status.php',
      'http://localhost/societrees_web/backend/afprotechs_update_order_status.php',
    ]);

    for (int i = 0; i < urls.length; i++) {
      try {
        print('🚫 Attempting to cancel order via: ${urls[i]}');

        final response = await http
            .post(
              Uri.parse(urls[i]),
              headers: {'Content-Type': 'application/x-www-form-urlencoded'},
              body: {'order_id': orderId.toString(), 'new_status': 'cancelled'},
            )
            .timeout(const Duration(seconds: 10));

        print('🚫 Cancel order response status: ${response.statusCode}');
        print('🚫 Cancel order response body: ${response.body}');

        if (response.statusCode == 200) {
          final result = json.decode(response.body);
          print('🚫 Cancel order response: $result');
          return result;
        } else {
          print('🚫 HTTP Error: ${response.statusCode} - ${response.body}');
          throw Exception('HTTP ${response.statusCode}: ${response.body}');
        }
      } catch (e) {
        print('Failed to cancel order via ${urls[i]}: $e');
        if (i == urls.length - 1) {
          throw Exception('Failed to cancel order: $e');
        }
        continue;
      }
    }

    throw Exception('No servers available for cancelling order');
  }

  // Submit a student product request
  static Future<Map<String, dynamic>> submitStudentProduct({
    required String studentId,
    required String firstName,
    required String lastName,
    String? middleName,
    String? groupMembers,
    required String productName,
    required String productDescription,
    required double productPrice,
    required int productQuantity,
    String? productLocation,
    int? preparationTime,
    String? preparationUnit,
    String? productImage, // Base64 encoded image or image path
    String? productCategory,
  }) async {
    final urls = AfprotechApiConfig.getBaseUrls();
    String lastError = '';

    for (int i = 0; i < urls.length; i++) {
      try {
        final url = '${urls[i]}/backend/afprotechs_submit_student_product.php';
        print('📦 Attempting to submit product via: $url');

        final requestBody = {
          'student_id': studentId,
          'first_name': firstName,
          'middle_name': middleName ?? '',
          'last_name': lastName,
          'group_members': groupMembers ?? '',
          'product_name': productName,
          'product_description': productDescription,
          'product_price': productPrice.toString(),
          'product_quantity': productQuantity.toString(),
          'product_location': productLocation ?? 'USTP MOBOD',
          'preparation_time': (preparationTime ?? 10).toString(),
          'preparation_unit': preparationUnit ?? 'Minutes',
          'product_image': productImage ?? '',
          'product_category': productCategory ?? 'All Products',
        };

        final response = await http
            .post(
              Uri.parse(url),
              headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
              },
              body: json.encode(requestBody),
            )
            .timeout(const Duration(seconds: 30));

        print('📦 Response status: ${response.statusCode}');
        print('📦 Response body: ${response.body}');

        if (response.statusCode == 200) {
          final result = json.decode(response.body);
          print('📦 Product submission response: $result');
          return result;
        } else {
          print('📦 HTTP Error: ${response.statusCode} - ${response.body}');
          throw Exception('HTTP ${response.statusCode}: ${response.body}');
        }
      } catch (e) {
        print('Failed to submit product via ${urls[i]}: $e');
        lastError = e.toString();
        if (i == urls.length - 1) {
          throw Exception('Failed to submit product: $lastError');
        }
        continue;
      }
    }

    throw Exception('No servers available for product submission');
  }

  // Get reports data
  static Future<Map<String, dynamic>> getReportsData({
    String type = 'all',
    String? dateFrom,
    String? dateTo,
  }) async {
    final urls = AfprotechApiConfig.getBaseUrls();
    String lastError = '';

    for (int i = 0; i < urls.length; i++) {
      try {
        String url =
            '${urls[i]}/backend/afprotechs_get_reports_data.php?type=$type';
        if (dateFrom != null && dateFrom.isNotEmpty) {
          url += '&date_from=$dateFrom';
        }
        if (dateTo != null && dateTo.isNotEmpty) {
          url += '&date_to=$dateTo';
        }

        print('📊 Attempting to get reports data from: $url');

        final response = await http
            .get(
              Uri.parse(url),
              headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Cache-Control': 'no-cache',
              },
            )
            .timeout(const Duration(seconds: 10));

        if (response.statusCode == 200) {
          final Map<String, dynamic> jsonResponse = json.decode(response.body);
          if (jsonResponse['success'] == true) {
            print('✅ Reports data loaded successfully');
            return jsonResponse;
          } else {
            lastError =
                'API Error: ${jsonResponse['message'] ?? 'Unknown error'}';
          }
        }
      } catch (e) {
        print('Failed to get reports data from ${urls[i]}: $e');
        lastError = e.toString();
        continue;
      }
    }

    throw Exception('Unable to load reports data: $lastError');
  }

  // Get notifications for a student
  static Future<List<Map<String, dynamic>>> getNotifications(
    String studentId,
  ) async {
    final urls = AfprotechApiConfig.getBaseUrls();
    String lastError = '';

    for (int i = 0; i < urls.length; i++) {
      try {
        final url =
            '${urls[i]}/backend/afprotechs_get_notifications.php?student_id=$studentId';
        print('🔔 Attempting to get notifications from: $url');

        final response = await http
            .get(
              Uri.parse(url),
              headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Cache-Control': 'no-cache',
              },
            )
            .timeout(const Duration(seconds: 10));

        if (response.statusCode == 200) {
          final Map<String, dynamic> jsonResponse = json.decode(response.body);
          if (jsonResponse['success'] == true) {
            print('✅ Notifications loaded successfully');
            return List<Map<String, dynamic>>.from(jsonResponse['data'] ?? []);
          } else {
            lastError =
                'API Error: ${jsonResponse['message'] ?? 'Unknown error'}';
          }
        }
      } catch (e) {
        print('Failed to get notifications from ${urls[i]}: $e');
        lastError = e.toString();
        continue;
      }
    }

    throw Exception('Unable to load notifications: $lastError');
  }

  // Mark notification as read
  static Future<Map<String, dynamic>> markNotificationRead(
    int notificationId,
    String studentId,
  ) async {
    final urls = AfprotechApiConfig.getBaseUrls();
    String lastError = '';

    for (int i = 0; i < urls.length; i++) {
      try {
        final url =
            '${urls[i]}/backend/afprotechs_mark_notification_read.php';
        print('🔔 Attempting to mark notification read via: $url');

        final response = await http
            .post(
              Uri.parse(url),
              headers: {'Content-Type': 'application/x-www-form-urlencoded'},
              body: {
                'notification_id': notificationId.toString(),
                'student_id': studentId,
              },
            )
            .timeout(const Duration(seconds: 10));

        if (response.statusCode == 200) {
          final Map<String, dynamic> jsonResponse = json.decode(response.body);
          print('🔔 Mark notification read response: $jsonResponse');
          return jsonResponse;
        }
      } catch (e) {
        print('Failed to mark notification read via ${urls[i]}: $e');
        lastError = e.toString();
        continue;
      }
    }

    throw Exception('Unable to mark notification as read: $lastError');
  }

  // Get team shares for a specific student
  static Future<List<Map<String, dynamic>>> getTeamShares(
    String studentId,
  ) async {
    final urls = AfprotechApiConfig.getBaseUrls();
    String lastError = '';

    for (int i = 0; i < urls.length; i++) {
      try {
        final url =
            '${urls[i]}/backend/afprotechs_get_team_shares.php?student_id=$studentId';
        print('🤝 Attempting to get team shares from: $url');

        final response = await http
            .get(
              Uri.parse(url),
              headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Cache-Control': 'no-cache',
              },
            )
            .timeout(const Duration(seconds: 10));

        if (response.statusCode == 200) {
          final Map<String, dynamic> jsonResponse = json.decode(response.body);
          if (jsonResponse['success'] == true) {
            print('✅ Team shares loaded successfully');
            return List<Map<String, dynamic>>.from(jsonResponse['data'] ?? []);
          } else {
            lastError =
                'API Error: ${jsonResponse['message'] ?? 'Unknown error'}';
          }
        }
      } catch (e) {
        print('Failed to get team shares from ${urls[i]}: $e');
        lastError = e.toString();
        continue;
      }
    }

    throw Exception('Unable to load team shares: $lastError');
  }

  // Get student product sales for a specific student
  static Future<List<Map<String, dynamic>>> getStudentProductSales(
    String studentId,
  ) async {
    final urls = AfprotechApiConfig.getBaseUrls();
    String lastError = '';

    for (int i = 0; i < urls.length; i++) {
      try {
        final url =
            '${urls[i]}/backend/afprotechs_get_student_product_sales.php?student_id=$studentId';
        print('💰 Attempting to get student product sales from: $url');

        final response = await http
            .get(
              Uri.parse(url),
              headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Cache-Control': 'no-cache',
              },
            )
            .timeout(const Duration(seconds: 10));

        if (response.statusCode == 200) {
          final Map<String, dynamic> jsonResponse = json.decode(response.body);
          if (jsonResponse['success'] == true) {
            print('✅ Student product sales loaded successfully');
            return List<Map<String, dynamic>>.from(jsonResponse['data'] ?? []);
          } else {
            lastError =
                'API Error: ${jsonResponse['message'] ?? 'Unknown error'}';
          }
        }
      } catch (e) {
        print('Failed to get student product sales from ${urls[i]}: $e');
        lastError = e.toString();
        continue;
      }
    }

    throw Exception('Unable to load student product sales: $lastError');
  }

  // Get student products (for admin/pending products view)
  static Future<List<Map<String, dynamic>>> getStudentProducts({
    String? studentId,
    String? status,
    String? productId,
  }) async {
    final urls = AfprotechApiConfig.getBaseUrls();
    String lastError = '';

    for (int i = 0; i < urls.length; i++) {
      try {
        String url = '${urls[i]}/backend/afprotechs_get_student_products.php';
        
        // Add query parameters
        List<String> queryParams = [];
        if (studentId != null && studentId.isNotEmpty) {
          queryParams.add('student_id=${Uri.encodeComponent(studentId)}');
        }
        if (status != null && status.isNotEmpty) {
          queryParams.add('status=${Uri.encodeComponent(status)}');
        }
        if (productId != null && productId.isNotEmpty) {
          queryParams.add('product_id=${Uri.encodeComponent(productId)}');
        }
        
        if (queryParams.isNotEmpty) {
          url += '?${queryParams.join('&')}';
        }

        print('📦 Attempting to get student products from: $url');

        final response = await http
            .get(
              Uri.parse(url),
              headers: {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
                'Cache-Control': 'no-cache',
              },
            )
            .timeout(const Duration(seconds: 10));

        print('📦 Student products response status: ${response.statusCode}');

        if (response.statusCode == 200) {
          final Map<String, dynamic> jsonResponse = json.decode(response.body);
          if (jsonResponse['success'] == true) {
            final products = List<Map<String, dynamic>>.from(
              jsonResponse['data'] ?? [],
            );
            print('✅ Student products loaded successfully: ${products.length} products');
            return products;
          } else {
            print('⚠️ API returned success=false: ${jsonResponse['message'] ?? 'No message'}');
            lastError = 'API Error: ${jsonResponse['message'] ?? 'Unknown error'}';
          }
        } else {
          print('❌ HTTP Error: ${response.statusCode}');
          lastError = 'HTTP ${response.statusCode}: ${response.reasonPhrase}';
        }
      } catch (e) {
        print('Failed to get student products from ${urls[i]}: $e');
        lastError = e.toString();
        continue;
      }
    }

    throw Exception('Unable to load student products: $lastError');
  }
}
