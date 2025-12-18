class AfprotechApiConfig {
  // Production mode - set to true when deploying to production
  static const bool isProduction = true; // Set to false for development
  
  // Primary server (online database server) - ALWAYS FIRST
  static const String onlineBaseUrl = 'http://103.125.219.236';

  // Mobile-specific direct URLs - ONLINE SERVERS FIRST for production
  static const List<String> mobileDirectUrls = [
    // ONLINE SERVERS - HIGHEST PRIORITY (try multiple paths)
    'http://103.125.219.236/societrees_web',
    'http://103.125.219.236',
    'http://103.125.219.236/public_html',
    'http://103.125.219.236/htdocs',

    // Current development machine IP (from ipconfig) - for development only
    'http://192.168.1.187/societrees_web',
    'http://192.168.1.187',

    // Local WiFi IP ranges (try multiple IPs) - for development only
    'http://192.168.1.100',
    'http://192.168.1.100/societrees_web',
    'http://192.168.1.101/societrees_web',
    'http://192.168.1.102/societrees_web',
    'http://192.168.1.180/societrees_web',
    'http://192.168.1.181/societrees_web',
    'http://192.168.1.182/societrees_web',
    'http://192.168.1.183/societrees_web',
    'http://192.168.1.184/societrees_web',
    'http://192.168.1.185/societrees_web',
    'http://192.168.1.186/societrees_web',
    'http://192.168.1.188/societrees_web',
    'http://192.168.1.189/societrees_web',
    'http://192.168.1.190/societrees_web',
    'http://192.168.0.100/societrees_web',
    'http://192.168.0.101/societrees_web',
    'http://192.168.0.102/societrees_web',
    'http://10.0.0.100/societrees_web',
    'http://10.0.0.101/societrees_web',

    // Localhost variants (for emulator) - for development only
    'http://localhost',
    'http://localhost/societrees_web',
    'http://127.0.0.1/societrees_web',
  ];

  // Secondary server (local XAMPP - only when laptop is on same network)
  static const String localBaseUrl = 'http://192.168.1.187/societrees_web';

  // Alternative online paths
  static const List<String> fallbackServers = [
    'http://103.125.219.236/public_html',
    'http://103.125.219.236/htdocs',
    'http://103.125.219.236/www',
    'http://103.125.219.236/centralized_societree',
  ];

  // Get base URLs for API calls - prioritize based on mode
  static List<String> getBaseUrls() {
    if (isProduction) {
      // In production, ONLY use online servers - NO LOCAL SERVERS
      return [
        'http://103.125.219.236/societrees_web',
        'http://103.125.219.236',
        'http://103.125.219.236/public_html',
        'http://103.125.219.236/htdocs',
        'http://103.125.219.236/www',
      ];
    } else {
      // In development, use all servers
      return mobileDirectUrls;
    }
  }

  // All servers in priority order
  static List<String> get allServers => [
    ...mobileDirectUrls,
    ...fallbackServers,
    localBaseUrl,
  ];

  // API endpoints
  static const String eventsEndpoint =
      '/modules/afprotech/backend/afprotechs_get_events.php';
  static const String createEventEndpoint =
      '/modules/afprotech/backend/afprotechs_create_event.php';
  static const String updateEventEndpoint =
      '/modules/afprotech/backend/afprotechs_update_event.php';
  static const String deleteEventEndpoint =
      '/modules/afprotech/backend/afprotechs_delete_event.php';
  static const String announcementsEndpoint =
      '/modules/afprotech/backend/afprotechs_get_announcements.php';
  static const String countdownEndpoint =
      '/modules/afprotech/backend/afprotechs_countdown.php';
  static const String setCountdownEndpoint =
      '/modules/afprotech/backend/afprotechs_set_countdown.php';
  static const String stopCountdownEndpoint =
      '/modules/afprotech/backend/afprotechs_stop_countdown.php';
  static const String recordAttendanceEndpoint =
      '/modules/afprotech/backend/afprotechs_record_attendance.php';
  static const String testConnectionEndpoint =
      '/modules/afprotech/backend/test_connection.php';
  static const String productsEndpoint =
      '/modules/afprotech/backend/afprotechs_get_products.php';
  static const String searchStudentsEndpoint =
      '/modules/afprotech/backend/afprotechs_search_students.php';

  // Get full URL for specific endpoint and server
  static String getUrl(String server, String endpoint) => '$server$endpoint';

  // Get all possible URLs for an endpoint
  static List<String> getEventsUrls() {
    List<String> urls = allServers
        .map((server) => getUrl(server, eventsEndpoint))
        .toList();
    // Add direct backend URLs as fallback
    urls.addAll([
      'http://103.125.219.236/backend/afprotechs_get_events.php',
      'http://103.125.219.236/afprotechs_get_events.php',
    ]);
    return urls;
  }

  static List<String> getAnnouncementsUrls() {
    List<String> urls = allServers
        .map((server) => getUrl(server, announcementsEndpoint))
        .toList();
    // Add direct backend URLs as fallback
    urls.addAll([
      'http://103.125.219.236/backend/afprotechs_get_announcements.php',
      'http://103.125.219.236/afprotechs_get_announcements.php',
    ]);
    return urls;
  }

  static List<String> getCountdownUrls() =>
      getBaseUrls().map((server) => getUrl(server, countdownEndpoint)).toList();
  static List<String> getSetCountdownUrls() =>
      getBaseUrls().map((server) => getUrl(server, setCountdownEndpoint)).toList();
  static List<String> getStopCountdownUrls() => getBaseUrls()
      .map((server) => getUrl(server, stopCountdownEndpoint))
      .toList();
  static List<String> getRecordAttendanceUrls() => getBaseUrls()
      .map((server) => getUrl(server, recordAttendanceEndpoint))
      .toList();
  static List<String> getCreateEventUrls() =>
      getBaseUrls().map((server) => getUrl(server, createEventEndpoint)).toList();
  static List<String> getUpdateEventUrls() =>
      getBaseUrls().map((server) => getUrl(server, updateEventEndpoint)).toList();
  static List<String> getDeleteEventUrls() =>
      getBaseUrls().map((server) => getUrl(server, deleteEventEndpoint)).toList();
  static List<String> getTestConnectionUrls() => getBaseUrls()
      .map((server) => getUrl(server, testConnectionEndpoint))
      .toList();

  static List<String> getProductsUrls() {
    List<String> urls = getBaseUrls()
        .map((server) => getUrl(server, productsEndpoint))
        .toList();
    // Add direct backend URLs as fallback
    urls.addAll([
      'http://103.125.219.236/backend/afprotechs_get_products.php',
      'http://103.125.219.236/afprotechs_get_products.php',
    ]);
    return urls;
  }

  static List<String> getSearchStudentsUrls() {
    List<String> urls = getBaseUrls()
        .map((server) => getUrl(server, searchStudentsEndpoint))
        .toList();
    // Add direct backend URLs as fallback
    urls.addAll([
      'http://103.125.219.236/backend/afprotechs_search_students.php',
      'http://103.125.219.236/afprotechs_search_students.php',
    ]);
    return urls;
  }
}
