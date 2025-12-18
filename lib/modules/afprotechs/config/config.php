<?php
/**
 * AFPROTECH Configuration
 * Main configuration file for AFPROTECH module
 */

// =====================================================
// DATABASE CONFIGURATION
// =====================================================

// Primary database (online server)
define('DB_HOST_PRIMARY', '103.125.219.236');
define('DB_USER_PRIMARY', 'societree');
define('DB_PASS_PRIMARY', 'socieTree12345');
define('DB_NAME_PRIMARY', 'societree');

// Fallback database (local XAMPP)
define('DB_HOST_FALLBACK', 'localhost');
define('DB_USER_FALLBACK', 'root');
define('DB_PASS_FALLBACK', '');
define('DB_NAME_FALLBACK', 'societree');

// =====================================================
// API CONFIGURATION
// =====================================================

// API Base URLs
define('API_BASE_URL_LOCAL', 'http://192.168.0.129/societrees_web');
define('API_BASE_URL_ONLINE', 'http://103.125.219.236/societree_web');

// API Endpoints
define('API_EVENTS_ENDPOINT', '/modules/afprotech/backend/afprotechs_get_events.php');
define('API_ANNOUNCEMENTS_ENDPOINT', '/modules/afprotech/backend/afprotechs_get_announcements.php');
define('API_CREATE_EVENT_ENDPOINT', '/modules/afprotech/backend/afprotechs_create_event.php');
define('API_UPDATE_EVENT_ENDPOINT', '/modules/afprotech/backend/afprotechs_update_event.php');
define('API_DELETE_EVENT_ENDPOINT', '/modules/afprotech/backend/afprotechs_delete_event.php');
define('API_COUNTDOWN_ENDPOINT', '/modules/afprotech/backend/afprotechs_get_countdown.php');

// =====================================================
// SECURITY CONFIGURATION
// =====================================================

// CORS Settings
define('CORS_ALLOWED_ORIGINS', '*');
define('CORS_ALLOWED_METHODS', 'GET, POST, PUT, DELETE, OPTIONS');
define('CORS_ALLOWED_HEADERS', 'Content-Type, Authorization');

// =====================================================
// APPLICATION SETTINGS
// =====================================================

// Timezone
define('APP_TIMEZONE', 'Asia/Manila');
date_default_timezone_set(APP_TIMEZONE);

// Error Reporting
define('DEBUG_MODE', true); // Set to false in production
if (DEBUG_MODE) {
    error_reporting(E_ALL);
    ini_set('display_errors', 1);
} else {
    error_reporting(0);
    ini_set('display_errors', 0);
}

// Mobile API Timeouts (seconds)
define('MOBILE_API_TIMEOUT_LOCAL', 10);
define('MOBILE_API_TIMEOUT_ONLINE', 15);

// =====================================================
// HELPER FUNCTIONS
// =====================================================

/**
 * Get database connection with fallback
 */
function getAfprotechDbConnection() {
    try {
        // Try primary database first
        $conn = new mysqli(DB_HOST_PRIMARY, DB_USER_PRIMARY, DB_PASS_PRIMARY, DB_NAME_PRIMARY);
        if (!$conn->connect_error) {
            $conn->set_charset("utf8mb4");
            return $conn;
        }
    } catch (Exception $e) {
        // Primary failed, try fallback
    }
    
    try {
        // Try fallback database
        $conn = new mysqli(DB_HOST_FALLBACK, DB_USER_FALLBACK, DB_PASS_FALLBACK, DB_NAME_FALLBACK);
        if (!$conn->connect_error) {
            $conn->set_charset("utf8mb4");
            return $conn;
        }
    } catch (Exception $e) {
        // Both failed
    }
    
    throw new Exception("Unable to connect to any database server");
}

/**
 * Set CORS headers
 */
function setAfprotechCorsHeaders() {
    header('Access-Control-Allow-Origin: ' . CORS_ALLOWED_ORIGINS);
    header('Access-Control-Allow-Methods: ' . CORS_ALLOWED_METHODS);
    header('Access-Control-Allow-Headers: ' . CORS_ALLOWED_HEADERS);
    header('Content-Type: application/json');
}

/**
 * Handle preflight requests
 */
function handleAfprotechPreflight() {
    if ($_SERVER['REQUEST_METHOD'] == 'OPTIONS') {
        setAfprotechCorsHeaders();
        exit(0);
    }
}

/**
 * Format response for mobile app
 */
function formatAfprotechResponse($success, $data = null, $message = null) {
    $response = [
        'success' => $success,
        'timestamp' => date('Y-m-d H:i:s'),
        'server' => 'AFPROTECH Backend'
    ];
    
    if ($data !== null) {
        $response['data'] = $data;
        if (is_array($data)) {
            $response['count'] = count($data);
        }
    }
    
    if ($message !== null) {
        $response['message'] = $message;
    }
    
    return $response;
}

// =====================================================
// INITIALIZATION
// =====================================================

// Set timezone
date_default_timezone_set(APP_TIMEZONE);

?>