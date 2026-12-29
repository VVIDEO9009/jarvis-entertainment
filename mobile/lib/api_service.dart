import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiService {
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );

  Future<Map<String, dynamic>> registerArtist({
    required String fullName, required String email, required String password,
    String? phone, String? category, String? city,
  }) => _post('/api/v1/auth/register/artist', {
    'full_name': fullName, 'email': email, 'password': password,
    'phone': _emptyToNull(phone), 'category': _emptyToNull(category),
    'city': _emptyToNull(city),
  });

  Future<Map<String, dynamic>> registerHirer({
    required String fullName, required String email, required String password,
    String? phone, String? organizationName, String? organizationType,
  }) => _post('/api/v1/auth/register/hirer', {
    'full_name': fullName, 'email': email, 'password': password,
    'phone': _emptyToNull(phone),
    'organization_name': _emptyToNull(organizationName),
    'organization_type': _emptyToNull(organizationType),
  });

  Future<Map<String, dynamic>> login({
    required String email, required String password,
  }) => _post('/api/v1/auth/login', {'email': email, 'password': password});

  Future<Map<String, dynamic>> getMyProfile(String token) =>
      _send('GET', '/api/v1/profile/me', token: token);

  Future<Map<String, dynamic>> updateArtistProfile({
    required String token,
    required String fullName,
    String? phone,
    String? category,
    String? city,
  }) => _send('PUT', '/api/v1/profile/artist', token: token, body: {
    'full_name': fullName,
    'phone': _emptyToNull(phone),
    'category': _emptyToNull(category),
    'city': _emptyToNull(city),
  });

  Future<Map<String, dynamic>> updateHirerProfile({
    required String token,
    required String fullName,
    String? phone,
    String? organizationName,
    String? organizationType,
  }) => _send('PUT', '/api/v1/profile/hirer', token: token, body: {
    'full_name': fullName,
    'phone': _emptyToNull(phone),
    'organization_name': _emptyToNull(organizationName),
    'organization_type': _emptyToNull(organizationType),
  });

  Future<Map<String, dynamic>> _post(String path, Map<String, dynamic> body) =>
      _send('POST', path, body: body);

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    String? token,
    Map<String, dynamic>? body,
  }) async {
    try {
      final headers = <String, String>{'Content-Type': 'application/json'};
      if (token != null) headers['Authorization'] = 'Bearer $token';
      final uri = Uri.parse('$baseUrl$path');
      final request = http.Request(method, uri)..headers.addAll(headers);
      if (body != null) request.body = jsonEncode(body);
      final streamed = await request.send().timeout(const Duration(seconds: 20));
      final response = await http.Response.fromStream(streamed);
      final decoded = response.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 200 && response.statusCode < 300) return decoded;
      final detail = decoded['detail'];
      if (detail is String) throw ApiException(detail);
      if (detail is List) {
        throw ApiException(detail.map((item) => item is Map ? item['msg'] : item).join(', '));
      }
      throw ApiException('Request failed (${response.statusCode}).');
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Server se connection nahi ho paaya. API URL aur server status check karein.');
    }
  }

  String? _emptyToNull(String? value) {
    final trimmed = value?.trim();
    return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }
}

class ApiException implements Exception {
  ApiException(this.message);
  final String message;
  @override
  String toString() => message;
}
