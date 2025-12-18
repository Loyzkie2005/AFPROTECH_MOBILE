import 'dart:convert';
import 'package:http/http.dart' as http;
import '../modules/usg/model/announcement_model.dart';

class ApiService {
  final String baseUrl;

  ApiService({required this.baseUrl});

  static const Duration _timeout = Duration(seconds: 10);

  Map<String, String> get _jsonHeaders => {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  Future<Map<String, dynamic>> login({
    required String studentId,
    required String password,
    bool acceptTerms = false,
  }) async {
    final uri = Uri.parse('$baseUrl/login.php');
    final res = await http
        .post(
          uri,
          headers: _jsonHeaders,
          body: jsonEncode({'student_id': studentId, 'password': password, 'accept_terms': acceptTerms}),
        )
        .timeout(_timeout);
    return _decode(res);
  }

  Future<Map<String, dynamic>> getUser({
    required String studentId,
  }) async {
    final uri = Uri.parse('$baseUrl/get_user.php').replace(queryParameters: {
      'student_id': studentId,
    });
    final res = await http.get(uri).timeout(_timeout);
    return _decode(res);
  }

  Future<Map<String, dynamic>> updateUserContact({
    required String studentId,
    String? email,
    String? phone,
  }) async {
    final uri = Uri.parse('$baseUrl/update_user_contact.php');
    final payload = {
      'student_id': studentId,
      if (email != null) 'email': email,
      if (phone != null) 'phone': phone,
    };
    final res = await http
        .post(
          uri,
          headers: _jsonHeaders,
          body: jsonEncode(payload),
        )
        .timeout(_timeout);
    return _decode(res);
  }

  Future<Map<String, dynamic>> changePassword({
    required String studentId,
    required String currentPassword,
    required String newPassword,
  }) async {
    final uri = Uri.parse('$baseUrl/change_password.php');
    final payload = {
      'student_id': studentId,
      'current_password': currentPassword,
      'new_password': newPassword,
    };
    final res = await http
        .post(
          uri,
          headers: _jsonHeaders,
          body: jsonEncode(payload),
        )
        .timeout(_timeout);
    return _decode(res);
  }

  Future<Map<String, dynamic>> requestPasswordOtp({
    required String studentId,
    String method = 'email',
    String? phone,
    String? email,
  }) async {
    final uri = Uri.parse('$baseUrl/forgot_request_otp.php');
    final payload = {
      'student_id': studentId,
      'method': method,
      if (phone != null && phone.isNotEmpty) 'phone': phone,
      if (email != null && email.isNotEmpty) 'email': email,
    };
    final res = await http
        .post(
          uri,
          headers: _jsonHeaders,
          body: jsonEncode(payload),
        )
        .timeout(_timeout);
    return _decode(res);
  }

  Future<Map<String, dynamic>> resetPasswordWithOtp({
    required String studentId,
    required String otp,
    required String newPassword,
  }) async {
    final uri = Uri.parse('$baseUrl/forgot_reset_password.php');
    final res = await http
        .post(
          uri,
          headers: _jsonHeaders,
          body: jsonEncode({'student_id': studentId, 'otp': otp, 'new_password': newPassword}),
        )
        .timeout(_timeout);
    return _decode(res);
  }

  Future<Map<String, dynamic>> registerCandidateBase64({
    required String studentId,
    required String firstName,
    required String middleName,
    required String lastName,
    required String organization,
    required String position,
    required String course,
    required String yearSection,
    required String platform,
    String? candidateType,
    String? partyName,
    String? photoBase64,
    String? photoMimeType,
  }) async {
    final uri = Uri.parse('$baseUrl/register_candidate.php');
    final payload = {
      'student_id': studentId,
      'first_name': firstName,
      'middle_name': middleName,
      'last_name': lastName,
      'organization': organization,
      'position': position,
      'course': course,
      'year_section': yearSection,
      'platform': platform,
      if (candidateType != null && candidateType.isNotEmpty)
        'candidate_type': candidateType,
      if (partyName != null && partyName.isNotEmpty) 'party_name': partyName,
      if (photoBase64 != null && photoBase64.isNotEmpty)
        'photo_base64': photoBase64,
      if (photoMimeType != null && photoMimeType.isNotEmpty)
        'photo_mime': photoMimeType,
    };
    final res = await http
        .post(uri, headers: _jsonHeaders, body: jsonEncode(payload))
        .timeout(_timeout);
    return _decode(res);
  }

  Future<Map<String, dynamic>> register({
    required String studentId,
    required String password,
  }) async {
    final uri = Uri.parse('$baseUrl/register.php');
    final res = await http
        .post(
          uri,
          headers: _jsonHeaders,
          body: jsonEncode({'student_id': studentId, 'password': password}),
        )
        .timeout(_timeout);
    return _decode(res);
  }

  Future<Map<String, dynamic>> registerCandidate({
    required String studentId,
    required String firstName,
    required String middleName,
    required String lastName,
    required String organization,
    required String position,
    required String course,
    required String yearSection,
    required String platform,
    String? candidateType,
    String? partyName,
    required String photoUrl,
  }) async {
    final uri = Uri.parse('$baseUrl/register_candidate.php');
    final payload = {
      'student_id': studentId,
      'first_name': firstName,
      'middle_name': middleName,
      'last_name': lastName,
      'organization': organization,
      'position': position,
      'course': course,
      'year_section': yearSection,
      'platform': platform,
      if (candidateType != null && candidateType.isNotEmpty)
        'candidate_type': candidateType,
      if (partyName != null && partyName.isNotEmpty) 'party_name': partyName,
      'photo_url': photoUrl,
    };
    final res = await http
        .post(uri, headers: _jsonHeaders, body: jsonEncode(payload))
        .timeout(_timeout);
    return _decode(res);
  }

  Future<Map<String, dynamic>> registerCandidateMultipart({
    required String studentId,
    required String firstName,
    required String middleName,
    required String lastName,
    required String organization,
    required String position,
    required String course,
    required String yearSection,
    required String platform,
    String? candidateType,
    String? partyName,
    String? photoFilePath,
    String? partyLogoFilePath,
  }) async {
    final uri = Uri.parse('$baseUrl/register_candidate.php');
    final req = http.MultipartRequest('POST', uri);
    req.fields.addAll({
      'student_id': studentId,
      'first_name': firstName,
      'middle_name': middleName,
      'last_name': lastName,
      'organization': organization,
      'position': position,
      'course': course,
      'year_section': yearSection,
      'platform': platform,
    });
    if (candidateType != null && candidateType.isNotEmpty) {
      req.fields['candidate_type'] = candidateType;
    }
    if (partyName != null && partyName.isNotEmpty) {
      req.fields['party_name'] = partyName;
    }
    if (photoFilePath != null && photoFilePath.isNotEmpty) {
      try {
        req.files.add(
          await http.MultipartFile.fromPath('photo', photoFilePath),
        );
      } catch (_) {
        // ignore silently; server will handle missing photo
      }
    }
    if (partyLogoFilePath != null && partyLogoFilePath.isNotEmpty) {
      try {
        req.files.add(
          await http.MultipartFile.fromPath('party_logo', partyLogoFilePath),
        );
      } catch (_) {}
    }
    final streamed = await req.send().timeout(_timeout);
    final res = await http.Response.fromStream(streamed);
    return _decode(res);
  }

  Future<Map<String, dynamic>> deleteCandidate({
    required int candidateId,
  }) async {
    final uri = Uri.parse('$baseUrl/delete_candidate.php');
    final res = await http
        .post(
          uri,
          headers: _jsonHeaders,
          body: jsonEncode({'candidate_id': candidateId}),
        )
        .timeout(_timeout);
    return _decode(res);
  }

  Future<Map<String, dynamic>> deleteParty({required String partyName}) async {
    final uri = Uri.parse('$baseUrl/delete_party.php');
    final res = await http
        .post(
          uri,
          headers: _jsonHeaders,
          body: jsonEncode({'party_name': partyName}),
        )
        .timeout(_timeout);
    return _decode(res);
  }

  Future<Map<String, dynamic>> getCandidates() async {
    final uri = Uri.parse('$baseUrl/get_candidates.php');
    final res = await http.get(uri).timeout(_timeout);
    return _decode(res);
  }

  Future<Map<String, dynamic>> getParties() async {
    final uri = Uri.parse('$baseUrl/get_parties.php');
    final res = await http.get(uri).timeout(_timeout);
    return _decode(res);
  }

  Future<Map<String, dynamic>> updateCandidateMultipart({
    required int candidateId,
    String? studentId,
    String? firstName,
    String? middleName,
    String? lastName,
    String? organization,
    String? position,
    String? course,
    String? yearSection,
    String? platform,
    String? candidateType,
    String? partyName,
    String? photoFilePath,
    String? partyLogoFilePath,
  }) async {
    final uri = Uri.parse('$baseUrl/update_candidate.php');
    final req = http.MultipartRequest('POST', uri);
    req.fields['candidate_id'] = candidateId.toString();
    void addField(String key, String? value) {
      if (value != null) {
        req.fields[key] = value;
      }
    }
    addField('student_id', studentId);
    addField('first_name', firstName);
    addField('middle_name', middleName);
    addField('last_name', lastName);
    addField('organization', organization);
    addField('position', position);
    addField('course', course);
    addField('year_section', yearSection);
    addField('platform', platform);
    addField('candidate_type', candidateType);
    addField('party_name', partyName);
    if (photoFilePath != null && photoFilePath.isNotEmpty) {
      try {
        req.files.add(await http.MultipartFile.fromPath('photo', photoFilePath));
      } catch (_) {}
    }
    if (partyLogoFilePath != null && partyLogoFilePath.isNotEmpty) {
      try {
        req.files.add(await http.MultipartFile.fromPath('party_logo', partyLogoFilePath));
      } catch (_) {}
    }
    final streamed = await req.send().timeout(_timeout);
    final res = await http.Response.fromStream(streamed);
    return _decode(res);
  }

  Map<String, dynamic> _decode(http.Response res) {
    try {
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode < 200 || res.statusCode >= 300) {
        // Debug: log non-2xx JSON responses
        // ignore: avoid_print
        print('API ${res.request?.url} -> ${res.statusCode} JSON: ${res.body}');
        return {
          'success': body['success'] == true,
          'message': body['message'] ?? 'Request failed',
          'status': res.statusCode,
        };
      }
      return body;
    } catch (_) {
      // Debug: log invalid JSON responses
      final raw = res.body;
      // ignore: avoid_print
      print(
        'API ${res.request?.url} -> ${res.statusCode} RAW: ${raw.substring(0, raw.length > 300 ? 300 : raw.length)}',
      );
      // Provide clearer messages for common HTML error pages
      String friendlyMessage = 'Invalid server response';
      if (res.statusCode == 404) {
        friendlyMessage = 'Endpoint not found (404). Please verify the backend path and that the file exists.';
      } else if (res.statusCode >= 500) {
        friendlyMessage = 'Server error (${res.statusCode}). Please try again later.';
      }
      return {
        'success': false,
        'message': friendlyMessage,
        'status': res.statusCode,
        'raw': raw,
      };
    }
  }

  Future<Map<String, dynamic>> getAnnouncements() async {
  final uri = Uri.parse('$baseUrl/usg_announcement_retrieve.php'); // <-- FIXED
  final res = await http
      .get(
        uri,
        headers: _jsonHeaders,
      )
      .timeout(_timeout);
  return _decode(res);
  }

  Future<List<Announcement>> getAnnouncementsList() async {
    try {
      final response = await getAnnouncements();
      
      if (response['success'] == true) {
        final List<dynamic> data = response['announcements'] ?? [];
        
        return data.map((item) {
          return Announcement.fromJson(Map<String, dynamic>.from(item));
        }).toList();
      } else {
        throw Exception(response['message'] ?? 'Failed to load announcements');
      }
    } catch (e) {
      rethrow;
    }
  }
}