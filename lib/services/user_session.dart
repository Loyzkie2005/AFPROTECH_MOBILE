import 'package:get/get.dart';

// Forward declaration to avoid circular import
class UserSessionController extends GetxController {
  static UserSessionController get instance => Get.find<UserSessionController>();
  
  var studentId = ''.obs;
  var firstName = ''.obs;
  var middleName = ''.obs;
  var lastName = ''.obs;
  var fullName = ''.obs;
  var course = ''.obs;
  var yearLevel = ''.obs;
  var section = ''.obs;
  var email = ''.obs;
  var phoneNumber = ''.obs;
  
  @override
  void onInit() {
    super.onInit();
    updateFromUserSession();
  }
  
  void updateFromUserSession() {
    studentId.value = UserSession.studentId ?? '';
    firstName.value = UserSession.firstName ?? '';
    middleName.value = UserSession.middleName ?? '';
    lastName.value = UserSession.lastName ?? '';
    fullName.value = UserSession.fullName ?? '';
    course.value = UserSession.course ?? '';
    yearLevel.value = UserSession.year ?? '';
    section.value = UserSession.section ?? '';
    email.value = UserSession.email ?? '';
    phoneNumber.value = UserSession.phoneNumber ?? '';
    
    print('  Email: "${email.value}"');
    print('  Phone: "${phoneNumber.value}"');
    
    // Debug print to see what values are being set
    print('UserSessionController updated:');
    print('  ID: "${studentId.value}"');
    print('  Name: "${firstName.value}" "${middleName.value}" "${lastName.value}"');
    print('  Course: "${course.value}"');
    print('  Year: "${yearLevel.value}"');
    print('  Section: "${section.value}"');
  }
}

class UserSession {
  static String? studentId;
  static String? firstName;
  static String? middleName;
  static String? lastName;
  static String? fullName;
  static String? course;
  static String? year;
  static String? section;
  static String? role;
  static String? department;
  static String? position;
  static String? email;
  static String? phoneNumber;
  static String? lastReceiptId;
  static Map<String, String>? lastReceiptSelections;
  static String? lastReceiptStudentId;

  static void setFromResponse(Map<String, dynamic> res) {
    // Temporary debug print to see what we're receiving
    print('UserSession.setFromResponse received: $res');
    
    final newId = (res['student_id'] ?? res['studentId'] ?? res['id'] ?? '').toString();
    final oldId = studentId;
    studentId = newId;
    firstName = (res['first_name'] ?? '').toString();
    middleName = (res['middle_name'] ?? '').toString();
    lastName = (res['last_name'] ?? '').toString();
    fullName = (res['full_name'] ?? '').toString();
    course = (res['course'] ?? '').toString();
    year = (res['year'] ?? res['year_level'] ?? '').toString(); // Handle both year and year_level
    section = (res['section'] ?? '').toString();
    role = (res['role'] ?? '').toString();
    department = (res['department'] ?? '').toString();
    position = (res['position'] ?? '').toString();
    email = (res['email'] ?? '').toString();
    phoneNumber = (res['phone_number'] ?? res['phone'] ?? '').toString();
    
    // Debug print email and phone
    print('UserSession parsed - Email: "$email", Phone: "$phoneNumber"');
    
    // Debug print the parsed values
    print('UserSession parsed - Course: "$course", Year: "$year", Section: "$section"');
    
    if (oldId != null && oldId != newId) {
      // Clear any cached receipt from a different account
      lastReceiptId = null;
      lastReceiptSelections = null;
      lastReceiptStudentId = null;
    }
    
    // Update reactive controller if it exists
    try {
      final controller = Get.find<UserSessionController>();
      controller.updateFromUserSession();
    } catch (e) {
      // Controller doesn't exist yet, that's fine
    }
  }

  static void clear() {
    studentId = null;
    firstName = null;
    middleName = null;
    lastName = null;
    fullName = null;
    course = null;
    year = null;
    section = null;
    role = null;
    department = null;
    position = null;
    email = null;
    phoneNumber = null;
    lastReceiptId = null;
    lastReceiptSelections = null;
    lastReceiptStudentId = null;
    
    // Also clear reactive controller if it exists
    try {
      final controller = Get.find<UserSessionController>();
      controller.updateFromUserSession();
    } catch (e) {
      // Controller doesn't exist, that's fine
    }
  }

  static void setLastReceipt({required String receiptId, required Map<String, String> selections}) {
    lastReceiptId = receiptId;
    lastReceiptSelections = Map<String, String>.from(selections);
    // Tie the cached receipt to the currently logged-in student
    lastReceiptStudentId = studentId;
  }
}