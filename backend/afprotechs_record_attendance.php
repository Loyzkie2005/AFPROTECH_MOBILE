<?php
header('Content-Type: application/json');
header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Methods: GET, POST, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type');

// Handle preflight requests
if ($_SERVER['REQUEST_METHOD'] == 'OPTIONS') {
    exit(0);
}

require_once 'config.php';

try {
    $student_id = isset($_POST['student_id']) ? trim($_POST['student_id']) : '';
    
    if (empty($student_id)) {
        echo json_encode([
            'success' => false,
            'message' => 'Student ID is required'
        ]);
        exit;
    }
    
    // Create attendance table if it doesn't exist
    $createAttendanceTable = "CREATE TABLE IF NOT EXISTS afprotech_attendance (
        id INT AUTO_INCREMENT PRIMARY KEY,
        student_id VARCHAR(20) NOT NULL,
        student_name VARCHAR(255),
        section VARCHAR(100),
        course VARCHAR(100),
        year VARCHAR(10),
        recorded_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        INDEX idx_student_id (student_id),
        INDEX idx_recorded_at (recorded_at)
    )";
    $pdo->exec($createAttendanceTable);
    
    // Create students table if it doesn't exist (for demo purposes)
    $createStudentsTable = "CREATE TABLE IF NOT EXISTS afprotech_students (
        id INT AUTO_INCREMENT PRIMARY KEY,
        student_id VARCHAR(20) UNIQUE NOT NULL,
        name VARCHAR(255) NOT NULL,
        section VARCHAR(100),
        course VARCHAR(100),
        year VARCHAR(10),
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    )";
    $pdo->exec($createStudentsTable);
    
    // Check if student exists in students table
    $stmt = $pdo->prepare("SELECT * FROM afprotech_students WHERE student_id = ?");
    $stmt->execute([$student_id]);
    $student = $stmt->fetch(PDO::FETCH_ASSOC);
    
    if (!$student) {
        // Create a default student record
        $stmt = $pdo->prepare("
            INSERT INTO afprotech_students (student_id, name, section, course, year) 
            VALUES (?, ?, ?, ?, ?)
        ");
        $stmt->execute([
            $student_id,
            'Student ' . $student_id,
            'BSFT-4A',
            'BS Food Technology',
            '4'
        ]);
        
        // Fetch the created student
        $stmt = $pdo->prepare("SELECT * FROM afprotech_students WHERE student_id = ?");
        $stmt->execute([$student_id]);
        $student = $stmt->fetch(PDO::FETCH_ASSOC);
    }
    
    // Check if attendance already recorded today
    $today = date('Y-m-d');
    $stmt = $pdo->prepare("
        SELECT * FROM afprotech_attendance 
        WHERE student_id = ? AND DATE(recorded_at) = ?
    ");
    $stmt->execute([$student_id, $today]);
    $existingAttendance = $stmt->fetch(PDO::FETCH_ASSOC);
    
    $alreadyRecorded = false;
    
    if (!$existingAttendance) {
        // Record new attendance
        $stmt = $pdo->prepare("
            INSERT INTO afprotech_attendance (student_id, student_name, section, course, year) 
            VALUES (?, ?, ?, ?, ?)
        ");
        $stmt->execute([
            $student_id,
            $student['name'],
            $student['section'],
            $student['course'],
            $student['year']
        ]);
    } else {
        $alreadyRecorded = true;
    }
    
    echo json_encode([
        'success' => true,
        'message' => $alreadyRecorded ? 'Attendance already recorded today' : 'Attendance recorded successfully',
        'already_recorded' => $alreadyRecorded,
        'student' => [
            'id_number' => $student['student_id'],
            'name' => $student['name'],
            'section' => $student['section'],
            'course' => $student['course'],
            'year' => $student['year']
        ]
    ]);
    
} catch (Exception $e) {
    echo json_encode([
        'success' => false,
        'error' => 'Failed to record attendance: ' . $e->getMessage()
    ]);
}
?>