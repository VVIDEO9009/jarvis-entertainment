import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

String resolveApiBaseUrl({
  required bool isRelease,
  required String configured,
}) {
  final candidate = configured.trim();
  if (candidate.isEmpty) {
    if (isRelease) {
      throw StateError('Release builds require API_BASE_URL with HTTPS.');
    }
    return 'http://10.0.2.2:8000';
  }

  final uri = Uri.tryParse(candidate);
  if (uri == null ||
      !uri.hasAuthority ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment ||
      (uri.scheme != 'https' && uri.scheme != 'http') ||
      (isRelease && uri.scheme != 'https')) {
    throw StateError('API_BASE_URL must be a valid HTTPS URL in release builds.');
  }
  return candidate.replaceFirst(RegExp(r'/+class ApiService {
  static String get baseUrl => resolveApiBaseUrl(
    isRelease: kReleaseMode,
    configured: const String.fromEnvironment('API_BASE_URL'),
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


  Future<void> registerPushDevice({
    required String authToken,
    required String deviceToken,
    required String platform,
  }) async {
    await _send(
      'POST',
      '/api/v1/push/devices',
      token: authToken,
      body: {'token': deviceToken, 'platform': platform},
    );
  }

  Future<void> unregisterPushDevice({
    required String authToken,
    required String deviceToken,
    required String platform,
  }) async {
    await _send(
      'DELETE',
      '/api/v1/push/devices',
      token: authToken,
      body: {'token': deviceToken, 'platform': platform},
    );
  }

  Future<Map<String, dynamic>> verifyEmail({
    required String email, required String code,
  }) => _post('/api/v1/auth/verify-email', {'email': email, 'code': code});

  Future<Map<String, dynamic>> resendEmailVerification({
    required String email,
  }) => _post('/api/v1/auth/resend-verification', {'email': email});

  Future<Map<String, dynamic>> requestPasswordReset({
    required String email,
  }) => _post('/api/v1/auth/request-password-reset', {'email': email});

  Future<Map<String, dynamic>> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) => _post('/api/v1/auth/reset-password', {
    'email': email,
    'code': code,
    'new_password': newPassword,
  });

  Future<List<Map<String, dynamic>>> getNotifications(
    String token, {int limit = 30, int offset = 0, bool unreadOnly = false}
  ) async {
    try {
      final query = <String, String>{
        'limit': '$limit',
        'offset': '$offset',
        if (unreadOnly) 'unread_only': 'true',
      };
      final uri = Uri.parse('$baseUrl/api/v1/notifications')
          .replace(queryParameters: query);
      final response = await http.get(
        uri, headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 20));
      final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300 && decoded is List) {
        return decoded.map((item) {
          if (item is! Map) {
            throw ApiException('Notification response invalid hai.');
          }
          return Map<String, dynamic>.from(item);
        }).toList();
      }
      final detail = decoded is Map ? decoded['detail'] : null;
      throw ApiException(detail is String ? detail : 'Notifications load nahi ho paayi.');
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Notifications server se load nahi ho paayi. Connection check karein.');
    }
  }

  Future<int> getUnreadNotificationCount(String token) async {
    final result = await _send('GET', '/api/v1/notifications/unread-count', token: token);
    return result['unread_count'] as int? ?? 0;
  }

  Future<void> markNotificationRead(String token, int notificationId) async {
    await _send('POST', '/api/v1/notifications/$notificationId/read', token: token);
  }

  Future<int> markAllNotificationsRead(String token) async {
    final result = await _send('POST', '/api/v1/notifications/read-all', token: token);
    return result['updated_count'] as int? ?? 0;
  }



  Future<bool> isAdmin(String token) async {
    try {
      final result = await _send('GET', '/api/v1/admin/me', token: token);
      return result['is_admin'] == true;
    } on ApiException {
      return false;
    }
  }

  Future<Map<String, dynamic>> getAiProfileCoaching(String token) =>
      _send('GET', '/api/v1/ai/profile-coach', token: token);

  Future<List<Map<String, dynamic>>> getAiRecommendations(String token) async {
    final result = await _send('GET', '/api/v1/ai/recommendations', token: token);
    final rows = result['recommendations'] as List? ?? [];
    return rows.map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  Future<List<Map<String, dynamic>>> getAiArtistMatches(
    String token, int projectId,
  ) async {
    final result = await _send(
      'GET', '/api/v1/ai/projects/$projectId/matches', token: token);
    final rows = result['matches'] as List? ?? [];
    return rows.map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }


  Future<Map<String, dynamic>> prepareAiAudition(
    String token, {
    String? auditionBrief,
    required String auditionFormat,
    required int durationMinutes,
  }) => _send('POST', '/api/v1/ai/audition-prep', token: token, body: {
    'audition_brief': _emptyToNull(auditionBrief),
    'audition_format': auditionFormat,
    'duration_minutes': durationMinutes,
  });

  Future<Map<String, dynamic>> getAdminOverview(String token) =>
      _send('GET', '/api/v1/admin/overview', token: token);

  Future<List<Map<String, dynamic>>> getAdminMessageReports(
    String token, {String status = 'pending'}
  ) async {
    final uri = Uri.parse('$baseUrl/api/v1/admin/message-reports')
        .replace(queryParameters: {'status': status});
    final response = await http.get(
      uri, headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 20));
    final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && decoded is List) {
      return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    }
    final detail = decoded is Map ? decoded['detail'] : null;
    throw ApiException(detail is String ? detail : 'Reports load nahi ho paayi.');
  }

  Future<Map<String, dynamic>> reviewAdminMessageReport({
    required String token, required int reportId, required String decision,
  }) => _send(
    'PATCH', '/api/v1/admin/message-reports/$reportId',
    token: token, body: {'decision': decision},
  );

  Future<List<Map<String, dynamic>>> getPendingPhotoVerifications(
    String token,
  ) async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/v1/photo-verification/admin/pending'),
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 20));
    final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && decoded is List) {
      return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    }
    final detail = decoded is Map ? decoded['detail'] : null;
    throw ApiException(detail is String
      ? detail : 'Photo verification requests load nahi ho paayi.');
  }

  Future<Map<String, dynamic>> reviewPhotoVerification({
    required String token,
    required int verificationId,
    required String decision,
    String? reviewNote,
  }) => _send(
    'PATCH',
    '/api/v1/photo-verification/admin/$verificationId',
    token: token,
    body: {
      'decision': decision,
      'review_note': _emptyToNull(reviewNote),
    },
  );

  Future<List<Map<String, dynamic>>> getMyImageReviews(String token) async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/v1/portfolio/image-reviews/mine'),
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 20));
    final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && decoded is List) {
      return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    }
    final detail = decoded is Map ? decoded['detail'] : null;
    throw ApiException(detail is String ? detail : 'Image review status load nahi hua.');
  }

  Future<Map<String, dynamic>> appealImageReview({
    required String token, required int reviewId, required String reason,
  }) => _send('POST', '/api/v1/portfolio/image-reviews/$reviewId/appeal',
      token: token, body: {'reason': reason.trim()});

  Future<List<Map<String, dynamic>>> getAdminImageReviews(
    String token, {String status = 'pending'}
  ) async {
    final uri = Uri.parse('$baseUrl/api/v1/admin/image-reviews')
        .replace(queryParameters: {'status': status});
    final response = await http.get(uri, headers: {'Authorization': 'Bearer $token'})
        .timeout(const Duration(seconds: 20));
    final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && decoded is List) {
      return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    }
    final detail = decoded is Map ? decoded['detail'] : null;
    throw ApiException(detail is String ? detail : 'Image reviews load nahi hue.');
  }

  Future<Map<String, dynamic>> reviewAdminImage({
    required String token, required int reviewId, required String decision,
    String? reviewNote,
  }) => _send('PATCH', '/api/v1/admin/image-reviews/$reviewId',
      token: token, body: {
        'decision': decision,
        'review_note': _emptyToNull(reviewNote),
      });

  Future<List<Map<String, dynamic>>> getAdminUsers(
    String token, {String role = 'all', String? search}
  ) async {
    final params = <String, String>{'role': role};
    if (search != null && search.trim().isNotEmpty) params['search'] = search.trim();
    final uri = Uri.parse('$baseUrl/api/v1/admin/users').replace(queryParameters: params);
    final response = await http.get(uri, headers: {'Authorization': 'Bearer $token'})
        .timeout(const Duration(seconds: 20));
    final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && decoded is List) {
      return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    }
    final detail = decoded is Map ? decoded['detail'] : null;
    throw ApiException(detail is String ? detail : 'User list load nahi hui.');
  }

  Future<Map<String, dynamic>> setAdminUserStatus({
    required String token,
    required int userId,
    required bool isActive,
    required String reason,
  }) => _send(
    'PATCH', '/api/v1/admin/users/$userId/status',
    token: token,
    body: {'is_active': isActive, 'reason': reason.trim()},
  );

  Future<List<Map<String, dynamic>>> getAdminAccountActions(String token) async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/v1/admin/account-actions'),
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 20));
    final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && decoded is List) {
      return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    }
    final detail = decoded is Map ? decoded['detail'] : null;
    throw ApiException(detail is String ? detail : 'Account action history load nahi hui.');
  }

  Future<Map<String, dynamic>> getAdminUserDetails(
    String token, int userId,
  ) => _send('GET', '/api/v1/admin/users/$userId/details', token: token);

  Future<Map<String, dynamic>> getArtistProfileVisibility(String token) =>
      _send('GET', '/api/v1/profile/artist/visibility', token: token);

  Future<Map<String, dynamic>> updateArtistProfileVisibility({
    required String token, required bool isPublic,
  }) => _send('PUT', '/api/v1/profile/artist/visibility',
      token: token, body: {'is_public': isPublic});

  Future<Map<String, dynamic>> getArtistProfileDetails(String token) =>
      _send('GET', '/api/v1/profile/artist/details', token: token);

  Future<Map<String, dynamic>> updateArtistProfileDetails({
    required String token,
    required int experienceYears,
    String? skills,
    String? bio,
    String? languages,
  }) => _send('PUT', '/api/v1/profile/artist/details', token: token, body: {
    'experience_years': experienceYears,
    'skills': _emptyToNull(skills),
    'bio': _emptyToNull(bio),
    'languages': _emptyToNull(languages),
  });

  Future<Map<String, dynamic>> getArtistSocialStats(
    String token, int artistUserId,
  ) => _send(
    'GET', '/api/v1/profile/artists/$artistUserId/social', token: token,
  );

  Future<Map<String, dynamic>> followArtist(
    String token, int artistUserId,
  ) => _send(
    'POST', '/api/v1/profile/artists/$artistUserId/follow', token: token,
  );

  Future<Map<String, dynamic>> unfollowArtist(
    String token, int artistUserId,
  ) => _send(
    'DELETE', '/api/v1/profile/artists/$artistUserId/follow', token: token,
  );

  Future<Map<String, dynamic>> updateProfilePhoto({
    required String token,
    required int uploadId,
  }) => _send(
    'PUT', '/api/v1/profile/photo',
    token: token,
    body: {'upload_id': uploadId},
  );

  Future<void> deleteProfilePhoto(String token) async {
    await _send('DELETE', '/api/v1/profile/photo', token: token);
  }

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


  Future<List<Map<String, dynamic>>> getMyPortfolio(String token) async {
    try {
      final response = await http.get(
        Uri.parse(baseUrl + '/api/v1/portfolio'),
        headers: {'Authorization': 'Bearer ' + token},
      ).timeout(const Duration(seconds: 20));
      final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is List) {
          return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
        }
        throw ApiException('Portfolio response invalid hai.');
      }
      final detail = decoded is Map ? decoded['detail'] : null;
      throw ApiException(detail is String ? detail : 'Portfolio load nahi ho paaya (' + response.statusCode.toString() + ').');
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Portfolio server se load nahi ho paaya.');
    }
  }


  Future<Map<String, dynamic>> getPublicArtistProfile(
    String token,
    int artistUserId,
  ) async {
    try {
      final uri = Uri.parse(
        baseUrl + '/api/v1/portfolio/public/artists/' + artistUserId.toString(),
      );
      final response = await http.get(
        uri,
        headers: {'Authorization': 'Bearer ' + token},
      ).timeout(const Duration(seconds: 20));
      final decoded = response.body.isEmpty ? <String, dynamic>{} : jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300 && decoded is Map) {
        final profile = Map<String, dynamic>.from(decoded);
        final photoUrl = profile['profile_photo_url'];
        if (photoUrl is String && photoUrl.startsWith('/')) {
          profile['profile_photo_url'] = Uri.parse(baseUrl).resolve(photoUrl).toString();
        }
        return profile;
      }
      final detail = decoded is Map ? decoded['detail'] : null;
      throw ApiException(detail is String ? detail : 'Artist profile load nahi ho paayi.');
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Artist profile server se load nahi ho paayi.');
    }
  }

  Future<List<Map<String, dynamic>>> getPublicPortfolio(
    String token, {
    String? name,
    String? category,
    String? city,
  }) async {
    try {
      final query = <String, String>{};
      if (name != null && name.trim().isNotEmpty) query['q'] = name.trim();
      if (category != null && category.trim().isNotEmpty) query['category'] = category.trim();
      if (city != null && city.trim().isNotEmpty) query['city'] = city.trim();
      final uri = Uri.parse(baseUrl + '/api/v1/portfolio/public')
          .replace(queryParameters: query.isEmpty ? null : query);
      final response = await http.get(
        uri,
        headers: {'Authorization': 'Bearer ' + token},
      ).timeout(const Duration(seconds: 20));
      final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is List) {
          return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
        }
        throw ApiException('Public portfolio response invalid hai.');
      }
      final detail = decoded is Map ? decoded['detail'] : null;
      throw ApiException(detail is String ? detail : 'Public portfolio load nahi ho paaya.');
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Artists ki portfolio list load nahi ho paayi.');
    }
  }

  Future<Map<String, dynamic>> uploadPortfolioImage({
    required String token,
    required String filePath,
  }) async {
    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse(baseUrl + '/api/v1/portfolio/upload'),
      );
      request.headers['Authorization'] = 'Bearer $token';
      request.files.add(await http.MultipartFile.fromPath('file', filePath));
      final streamed = await request.send().timeout(const Duration(seconds: 45));
      final response = await http.Response.fromStream(streamed);
      final decoded = response.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 200 && response.statusCode < 300) return decoded;
      final detail = decoded['detail'];
      throw ApiException(detail is String ? detail : 'Image upload failed (' + response.statusCode.toString() + ').');
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Image upload nahi ho paaya. Connection aur file check karein.');
    }
  }

  Future<Map<String, dynamic>> addPortfolioItem({
    required String token,
    required String title,
    required String mediaType,
    required String mediaUrl,
    String? description,
    bool isPublic = true,
  }) => _send('POST', '/api/v1/portfolio', token: token, body: {
    'title': title.trim(),
    'media_type': mediaType,
    'media_url': mediaUrl.trim(),
    'description': _emptyToNull(description),
    'is_public': isPublic,
  });

  Future<void> deletePortfolioItem({
    required String token,
    required int itemId,
  }) async {
    await _send('DELETE', '/api/v1/portfolio/' + itemId.toString(), token: token);
  }


  Future<List<Map<String, dynamic>>> getCastingProjects(
    String token, {String? query, String? category, String? city}
  ) async {
    final params = <String, String>{};
    if (query != null && query.trim().isNotEmpty) params['q'] = query.trim();
    if (category != null && category.trim().isNotEmpty) params['category'] = category.trim();
    if (city != null && city.trim().isNotEmpty) params['city'] = city.trim();
    final uri = Uri.parse(baseUrl + '/api/v1/casting-projects/open')
        .replace(queryParameters: params.isEmpty ? null : params);
    final response = await http.get(uri, headers: {'Authorization': 'Bearer $token'})
        .timeout(const Duration(seconds: 20));
    final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && decoded is List) {
      return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    }
    final detail = decoded is Map ? decoded['detail'] : null;
    throw ApiException(detail is String ? detail : 'Casting projects load nahi ho paaye.');
  }

  Future<List<Map<String, dynamic>>> getMyCastingProjects(String token) async {
    final response = await http.get(
      Uri.parse(baseUrl + '/api/v1/casting-projects/mine'),
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 20));
    final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && decoded is List) {
      return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    }
    final detail = decoded is Map ? decoded['detail'] : null;
    throw ApiException(detail is String ? detail : 'Aapke projects load nahi ho paaye.');
  }

  Future<Map<String, dynamic>> createCastingProject({
    required String token, required String title, required String category,
    required String description, required String city,
    String? compensation, String? auditionDetails,
  }) => _send('POST', '/api/v1/casting-projects', token: token, body: {
    'title': title.trim(), 'category': category.trim(),
    'description': description.trim(), 'city': city.trim(),
    'compensation': _emptyToNull(compensation),
    'audition_details': _emptyToNull(auditionDetails),
  });

  Future<void> closeCastingProject({required String token, required int projectId}) async {
    await _send('PATCH', '/api/v1/casting-projects/$projectId/close', token: token);
  }


  Future<List<Map<String, dynamic>>> getArtistAvailability(String token) async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/v1/artist/availability'),
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 20));
    final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && decoded is List) {
      return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    }
    final detail = decoded is Map ? decoded['detail'] : null;
    throw ApiException(detail is String ? detail : 'Availability load nahi ho paayi.');
  }

  Future<Map<String, dynamic>> setArtistAvailability({
    required String token,
    required String date,
    required String status,
    String? note,
  }) => _send('PUT', '/api/v1/artist/availability', token: token, body: {
    'available_date': date,
    'status': status,
    'note': _emptyToNull(note),
  });

  Future<void> deleteArtistAvailability({
    required String token,
    required int availabilityId,
  }) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/api/v1/artist/availability/$availabilityId'),
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 20));
    if (response.statusCode != 204) {
      final decoded = response.body.isEmpty ? {} : jsonDecode(response.body);
      final detail = decoded is Map ? decoded['detail'] : null;
      throw ApiException(detail is String ? detail : 'Availability entry delete nahi hui.');
    }
  }

  Future<Map<String, dynamic>> _post(String path, Map<String, dynamic> body) =>
      _send('POST', path, body: body);


  Future<Map<String, dynamic>> applyToCastingProject({
    required String token, required int projectId, required String message,
  }) => _send('POST', '/api/v1/casting-projects/$projectId/applications',
      token: token, body: {'message': message.trim()});

  Future<List<Map<String, dynamic>>> getProjectApplications(
      String token, int projectId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/v1/casting-projects/$projectId/applications'),
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 20));
    final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && decoded is List) {
      return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    }
    final detail = decoded is Map ? decoded['detail'] : null;
    throw ApiException(detail is String ? detail : 'Applications load nahi ho paayi.');
  }

  Future<void> updateApplicationStatus({
    required String token,
    required int projectId,
    required int applicationId,
    required String status,
  }) async {
    await _send('PATCH',
      '/api/v1/casting-projects/$projectId/applications/$applicationId',
      token: token, body: {'status': status});
  }

  Future<void> withdrawMyApplication({
    required String token,
    required int projectId,
  }) async {
    await _send(
      'PATCH',
      '/api/v1/casting-projects/$projectId/applications/withdraw',
      token: token,
    );
  }

  Future<Map<String, dynamic>> scheduleAudition({
    required String token,
    required int projectId,
    required int applicationId,
    required DateTime scheduledAt,
    required String mode,
    String? location,
    String? meetingUrl,
    String? instructions,
  }) => _send(
    'PUT',
    '/api/v1/casting-projects/$projectId/applications/$applicationId/audition',
    token: token,
    body: {
      'scheduled_at': scheduledAt.toUtc().toIso8601String(),
      'mode': mode,
      'location': location?.trim(),
      'meeting_url': meetingUrl?.trim(),
      'instructions': instructions?.trim(),
    },
  );

  Future<void> cancelAudition({
    required String token,
    required int projectId,
    required int applicationId,
  }) async {
    await _send(
      'DELETE',
      '/api/v1/casting-projects/$projectId/applications/$applicationId/audition',
      token: token,
    );
  }

  Future<List<Map<String, dynamic>>> getMyApplications(String token) async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/v1/casting-projects/my-applications'),
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 20));
    final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && decoded is List) {
      return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    }
    final detail = decoded is Map ? decoded['detail'] : null;
    throw ApiException(detail is String ? detail : 'Aapki applications load nahi ho paayi.');
  }



  Future<List<Map<String, dynamic>>> getCastingMessages({
    required String token, required int applicationId,
  }) async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/v1/casting-applications/$applicationId/messages'),
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 20));
    final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && decoded is List) {
      return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    }
    final detail = decoded is Map ? decoded['detail'] : null;
    throw ApiException(detail is String ? detail : 'Messages load nahi ho paaye.');
  }

  Future<Map<String, dynamic>> sendCastingMessage({
    required String token, required int applicationId, required String body,
  }) => _send('POST', '/api/v1/casting-applications/$applicationId/messages',
      token: token, body: {'body': body.trim()});


  Future<Map<String, dynamic>> getCastingBlockStatus({
    required String token,
    required int applicationId,
  }) async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/v1/casting-applications/$applicationId/block-status'),
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 20));
    final decoded = response.body.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && decoded is Map) {
      return Map<String, dynamic>.from(decoded);
    }
    final detail = decoded is Map ? decoded['detail'] : null;
    throw ApiException(detail is String ? detail : 'Block status load nahi ho paaya.');
  }

  Future<Map<String, dynamic>> blockCastingParticipant({
    required String token,
    required int applicationId,
  }) => _send(
    'POST',
    '/api/v1/casting-applications/$applicationId/block',
    token: token,
  );

  Future<Map<String, dynamic>> unblockCastingParticipant({
    required String token,
    required int applicationId,
  }) => _send(
    'DELETE',
    '/api/v1/casting-applications/$applicationId/block',
    token: token,
  );

  Future<Map<String, dynamic>> reportCastingMessage({
    required String token,
    required int applicationId,
    required int messageId,
    required String reason,
    String? details,
  }) => _send(
    'POST',
    '/api/v1/casting-applications/$applicationId/messages/$messageId/report',
    token: token,
    body: {'reason': reason, 'details': _emptyToNull(details)},
  );

  Future<Map<String, dynamic>> getMyHirerVerification(String token) =>
      _send('GET', '/api/v1/hirer-verification/me', token: token);

  Future<Map<String, dynamic>> submitHirerVerification({
    required String token,
    required String organizationName,
    required String organizationType,
    required String websiteUrl,
    required String publicReference,
  }) => _send('POST', '/api/v1/hirer-verification', token: token, body: {
    'organization_name': organizationName.trim(),
    'organization_type': organizationType.trim(),
    'website_url': websiteUrl.trim(),
    'public_reference': publicReference.trim(),
  });

  Future<Map<String, dynamic>> reportCastingProject({
    required String token,
    required int projectId,
    required String reason,
    String? details,
  }) => _send('POST', '/api/v1/casting-projects/$projectId/reports',
      token: token, body: {'reason': reason, 'details': _emptyToNull(details)});

  Future<List<Map<String, dynamic>>> getAdminHirerVerifications(
    String token, {String status = 'pending'}
  ) async {
    final uri = Uri.parse('$baseUrl/api/v1/admin/hirer-verifications')
        .replace(queryParameters: {'status': status});
    final response = await http.get(uri, headers: {'Authorization': 'Bearer $token'})
        .timeout(const Duration(seconds: 20));
    final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && decoded is List) {
      return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    }
    final detail = decoded is Map ? decoded['detail'] : null;
    throw ApiException(detail is String ? detail : 'Hirer verifications load nahi ho paayi.');
  }

  Future<Map<String, dynamic>> reviewAdminHirerVerification({
    required String token, required int verificationId, required String decision,
    String? reviewNote,
  }) => _send('PATCH', '/api/v1/admin/hirer-verifications/$verificationId',
      token: token, body: {'decision': decision, 'review_note': _emptyToNull(reviewNote)});

  Future<List<Map<String, dynamic>>> getAdminCastingProjectReports(
    String token, {String status = 'pending'}
  ) async {
    final uri = Uri.parse('$baseUrl/api/v1/admin/casting-project-reports')
        .replace(queryParameters: {'status': status});
    final response = await http.get(uri, headers: {'Authorization': 'Bearer $token'})
        .timeout(const Duration(seconds: 20));
    final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && decoded is List) {
      return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    }
    final detail = decoded is Map ? decoded['detail'] : null;
    throw ApiException(detail is String ? detail : 'Casting project reports load nahi ho paayi.');
  }

  Future<Map<String, dynamic>> reviewAdminCastingProjectReport({
    required String token, required int reportId, required String decision,
    String? reviewNote,
  }) => _send('PATCH', '/api/v1/admin/casting-project-reports/$reportId',
      token: token, body: {'decision': decision, 'review_note': _emptyToNull(reviewNote)});


  Future<Map<String, dynamic>> confirmCastingCompletion({
    required String token,
    required int applicationId,
  }) => _send(
    'POST', '/api/v1/casting-applications/$applicationId/completion/confirm',
    token: token,
  );

  Future<Map<String, dynamic>> getCastingCompletion({
    required String token,
    required int applicationId,
  }) => _send(
    'GET', '/api/v1/casting-applications/$applicationId/completion',
    token: token,
  );

  Future<Map<String, dynamic>> createCastingReview({
    required String token,
    required int applicationId,
    required int rating,
    String? comment,
  }) => _send(
    'POST', '/api/v1/casting-applications/$applicationId/reviews',
    token: token,
    body: {'rating': rating, 'comment': _emptyToNull(comment)},
  );

  Future<Map<String, dynamic>> getUserRatingSummary(
    int userId, {int offset = 0, int limit = 20}
  ) => _send(
    'GET', '/api/v1/users/$userId/ratings?offset=$offset&limit=$limit',
  );

  Future<Map<String, dynamic>> reportCastingReview({
    required String token,
    required int reviewId,
    required String reason,
    String? details,
  }) => _send(
    'POST', '/api/v1/casting-reviews/$reviewId/reports',
    token: token,
    body: {'reason': reason, 'details': _emptyToNull(details)},
  );

  Future<List<Map<String, dynamic>>> getAdminCastingReviewReports(
    String token, {String status = 'pending'}
  ) async {
    final uri = Uri.parse('$baseUrl/api/v1/admin/casting-review-reports')
        .replace(queryParameters: {'status': status});
    final response = await http.get(
      uri, headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 20));
    final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && decoded is List) {
      return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    }
    final detail = decoded is Map ? decoded['detail'] : null;
    throw ApiException(detail is String ? detail : 'Casting review reports load nahi ho paayi.');
  }

  Future<Map<String, dynamic>> decideAdminCastingReviewReport({
    required String token,
    required int reportId,
    required String decision,
    String? adminNote,
  }) => _send(
    'PATCH', '/api/v1/admin/casting-review-reports/$reportId',
    token: token,
    body: {'decision': decision, 'admin_note': _emptyToNull(adminNote)},
  );



  Future<Map<String, dynamic>> respondToAudition({
    required String token,
    required int projectId,
    required int applicationId,
    required String response,
  }) => _send(
    'PATCH',
    '/api/v1/casting-projects/$projectId/applications/$applicationId/audition/response',
    token: token,
    body: {'response': response},
  );


  Future<Map<String, dynamic>> getWallet(String token) =>
      _send('GET', '/api/v1/wallet', token: token);

  Future<List<Map<String, dynamic>>> getWalletTransactions(
    String token, {int limit = 50, int offset = 0}
  ) async {
    final uri = Uri.parse('$baseUrl/api/v1/wallet/transactions')
        .replace(queryParameters: {'limit': '$limit', 'offset': '$offset'});
    final response = await http.get(
      uri, headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 20));
    final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && decoded is List) {
      return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    }
    final detail = decoded is Map ? decoded['detail'] : null;
    throw ApiException(detail is String ? detail : 'Wallet transactions load nahi ho paaye.');
  }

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
), '');
}

class ApiService {
  static String get baseUrl => resolveApiBaseUrl(
    isRelease: kReleaseMode,
    configured: const String.fromEnvironment('API_BASE_URL'),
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


  Future<void> registerPushDevice({
    required String authToken,
    required String deviceToken,
    required String platform,
  }) async {
    await _send(
      'POST',
      '/api/v1/push/devices',
      token: authToken,
      body: {'token': deviceToken, 'platform': platform},
    );
  }

  Future<void> unregisterPushDevice({
    required String authToken,
    required String deviceToken,
    required String platform,
  }) async {
    await _send(
      'DELETE',
      '/api/v1/push/devices',
      token: authToken,
      body: {'token': deviceToken, 'platform': platform},
    );
  }

  Future<Map<String, dynamic>> verifyEmail({
    required String email, required String code,
  }) => _post('/api/v1/auth/verify-email', {'email': email, 'code': code});

  Future<Map<String, dynamic>> resendEmailVerification({
    required String email,
  }) => _post('/api/v1/auth/resend-verification', {'email': email});

  Future<Map<String, dynamic>> requestPasswordReset({
    required String email,
  }) => _post('/api/v1/auth/request-password-reset', {'email': email});

  Future<Map<String, dynamic>> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) => _post('/api/v1/auth/reset-password', {
    'email': email,
    'code': code,
    'new_password': newPassword,
  });

  Future<List<Map<String, dynamic>>> getNotifications(
    String token, {int limit = 30, int offset = 0, bool unreadOnly = false}
  ) async {
    try {
      final query = <String, String>{
        'limit': '$limit',
        'offset': '$offset',
        if (unreadOnly) 'unread_only': 'true',
      };
      final uri = Uri.parse('$baseUrl/api/v1/notifications')
          .replace(queryParameters: query);
      final response = await http.get(
        uri, headers: {'Authorization': 'Bearer $token'},
      ).timeout(const Duration(seconds: 20));
      final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300 && decoded is List) {
        return decoded.map((item) {
          if (item is! Map) {
            throw ApiException('Notification response invalid hai.');
          }
          return Map<String, dynamic>.from(item);
        }).toList();
      }
      final detail = decoded is Map ? decoded['detail'] : null;
      throw ApiException(detail is String ? detail : 'Notifications load nahi ho paayi.');
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Notifications server se load nahi ho paayi. Connection check karein.');
    }
  }

  Future<int> getUnreadNotificationCount(String token) async {
    final result = await _send('GET', '/api/v1/notifications/unread-count', token: token);
    return result['unread_count'] as int? ?? 0;
  }

  Future<void> markNotificationRead(String token, int notificationId) async {
    await _send('POST', '/api/v1/notifications/$notificationId/read', token: token);
  }

  Future<int> markAllNotificationsRead(String token) async {
    final result = await _send('POST', '/api/v1/notifications/read-all', token: token);
    return result['updated_count'] as int? ?? 0;
  }



  Future<bool> isAdmin(String token) async {
    try {
      final result = await _send('GET', '/api/v1/admin/me', token: token);
      return result['is_admin'] == true;
    } on ApiException {
      return false;
    }
  }

  Future<Map<String, dynamic>> getAiProfileCoaching(String token) =>
      _send('GET', '/api/v1/ai/profile-coach', token: token);

  Future<List<Map<String, dynamic>>> getAiRecommendations(String token) async {
    final result = await _send('GET', '/api/v1/ai/recommendations', token: token);
    final rows = result['recommendations'] as List? ?? [];
    return rows.map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  Future<List<Map<String, dynamic>>> getAiArtistMatches(
    String token, int projectId,
  ) async {
    final result = await _send(
      'GET', '/api/v1/ai/projects/$projectId/matches', token: token);
    final rows = result['matches'] as List? ?? [];
    return rows.map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }


  Future<Map<String, dynamic>> prepareAiAudition(
    String token, {
    String? auditionBrief,
    required String auditionFormat,
    required int durationMinutes,
  }) => _send('POST', '/api/v1/ai/audition-prep', token: token, body: {
    'audition_brief': _emptyToNull(auditionBrief),
    'audition_format': auditionFormat,
    'duration_minutes': durationMinutes,
  });

  Future<Map<String, dynamic>> getAdminOverview(String token) =>
      _send('GET', '/api/v1/admin/overview', token: token);

  Future<List<Map<String, dynamic>>> getAdminMessageReports(
    String token, {String status = 'pending'}
  ) async {
    final uri = Uri.parse('$baseUrl/api/v1/admin/message-reports')
        .replace(queryParameters: {'status': status});
    final response = await http.get(
      uri, headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 20));
    final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && decoded is List) {
      return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    }
    final detail = decoded is Map ? decoded['detail'] : null;
    throw ApiException(detail is String ? detail : 'Reports load nahi ho paayi.');
  }

  Future<Map<String, dynamic>> reviewAdminMessageReport({
    required String token, required int reportId, required String decision,
  }) => _send(
    'PATCH', '/api/v1/admin/message-reports/$reportId',
    token: token, body: {'decision': decision},
  );

  Future<List<Map<String, dynamic>>> getPendingPhotoVerifications(
    String token,
  ) async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/v1/photo-verification/admin/pending'),
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 20));
    final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && decoded is List) {
      return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    }
    final detail = decoded is Map ? decoded['detail'] : null;
    throw ApiException(detail is String
      ? detail : 'Photo verification requests load nahi ho paayi.');
  }

  Future<Map<String, dynamic>> reviewPhotoVerification({
    required String token,
    required int verificationId,
    required String decision,
    String? reviewNote,
  }) => _send(
    'PATCH',
    '/api/v1/photo-verification/admin/$verificationId',
    token: token,
    body: {
      'decision': decision,
      'review_note': _emptyToNull(reviewNote),
    },
  );

  Future<List<Map<String, dynamic>>> getMyImageReviews(String token) async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/v1/portfolio/image-reviews/mine'),
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 20));
    final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && decoded is List) {
      return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    }
    final detail = decoded is Map ? decoded['detail'] : null;
    throw ApiException(detail is String ? detail : 'Image review status load nahi hua.');
  }

  Future<Map<String, dynamic>> appealImageReview({
    required String token, required int reviewId, required String reason,
  }) => _send('POST', '/api/v1/portfolio/image-reviews/$reviewId/appeal',
      token: token, body: {'reason': reason.trim()});

  Future<List<Map<String, dynamic>>> getAdminImageReviews(
    String token, {String status = 'pending'}
  ) async {
    final uri = Uri.parse('$baseUrl/api/v1/admin/image-reviews')
        .replace(queryParameters: {'status': status});
    final response = await http.get(uri, headers: {'Authorization': 'Bearer $token'})
        .timeout(const Duration(seconds: 20));
    final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && decoded is List) {
      return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    }
    final detail = decoded is Map ? decoded['detail'] : null;
    throw ApiException(detail is String ? detail : 'Image reviews load nahi hue.');
  }

  Future<Map<String, dynamic>> reviewAdminImage({
    required String token, required int reviewId, required String decision,
    String? reviewNote,
  }) => _send('PATCH', '/api/v1/admin/image-reviews/$reviewId',
      token: token, body: {
        'decision': decision,
        'review_note': _emptyToNull(reviewNote),
      });

  Future<List<Map<String, dynamic>>> getAdminUsers(
    String token, {String role = 'all', String? search}
  ) async {
    final params = <String, String>{'role': role};
    if (search != null && search.trim().isNotEmpty) params['search'] = search.trim();
    final uri = Uri.parse('$baseUrl/api/v1/admin/users').replace(queryParameters: params);
    final response = await http.get(uri, headers: {'Authorization': 'Bearer $token'})
        .timeout(const Duration(seconds: 20));
    final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && decoded is List) {
      return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    }
    final detail = decoded is Map ? decoded['detail'] : null;
    throw ApiException(detail is String ? detail : 'User list load nahi hui.');
  }

  Future<Map<String, dynamic>> setAdminUserStatus({
    required String token,
    required int userId,
    required bool isActive,
    required String reason,
  }) => _send(
    'PATCH', '/api/v1/admin/users/$userId/status',
    token: token,
    body: {'is_active': isActive, 'reason': reason.trim()},
  );

  Future<List<Map<String, dynamic>>> getAdminAccountActions(String token) async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/v1/admin/account-actions'),
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 20));
    final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && decoded is List) {
      return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    }
    final detail = decoded is Map ? decoded['detail'] : null;
    throw ApiException(detail is String ? detail : 'Account action history load nahi hui.');
  }

  Future<Map<String, dynamic>> getAdminUserDetails(
    String token, int userId,
  ) => _send('GET', '/api/v1/admin/users/$userId/details', token: token);

  Future<Map<String, dynamic>> getArtistProfileVisibility(String token) =>
      _send('GET', '/api/v1/profile/artist/visibility', token: token);

  Future<Map<String, dynamic>> updateArtistProfileVisibility({
    required String token, required bool isPublic,
  }) => _send('PUT', '/api/v1/profile/artist/visibility',
      token: token, body: {'is_public': isPublic});

  Future<Map<String, dynamic>> getArtistProfileDetails(String token) =>
      _send('GET', '/api/v1/profile/artist/details', token: token);

  Future<Map<String, dynamic>> updateArtistProfileDetails({
    required String token,
    required int experienceYears,
    String? skills,
    String? bio,
    String? languages,
  }) => _send('PUT', '/api/v1/profile/artist/details', token: token, body: {
    'experience_years': experienceYears,
    'skills': _emptyToNull(skills),
    'bio': _emptyToNull(bio),
    'languages': _emptyToNull(languages),
  });

  Future<Map<String, dynamic>> getArtistSocialStats(
    String token, int artistUserId,
  ) => _send(
    'GET', '/api/v1/profile/artists/$artistUserId/social', token: token,
  );

  Future<Map<String, dynamic>> followArtist(
    String token, int artistUserId,
  ) => _send(
    'POST', '/api/v1/profile/artists/$artistUserId/follow', token: token,
  );

  Future<Map<String, dynamic>> unfollowArtist(
    String token, int artistUserId,
  ) => _send(
    'DELETE', '/api/v1/profile/artists/$artistUserId/follow', token: token,
  );

  Future<Map<String, dynamic>> updateProfilePhoto({
    required String token,
    required int uploadId,
  }) => _send(
    'PUT', '/api/v1/profile/photo',
    token: token,
    body: {'upload_id': uploadId},
  );

  Future<void> deleteProfilePhoto(String token) async {
    await _send('DELETE', '/api/v1/profile/photo', token: token);
  }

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


  Future<List<Map<String, dynamic>>> getMyPortfolio(String token) async {
    try {
      final response = await http.get(
        Uri.parse(baseUrl + '/api/v1/portfolio'),
        headers: {'Authorization': 'Bearer ' + token},
      ).timeout(const Duration(seconds: 20));
      final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is List) {
          return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
        }
        throw ApiException('Portfolio response invalid hai.');
      }
      final detail = decoded is Map ? decoded['detail'] : null;
      throw ApiException(detail is String ? detail : 'Portfolio load nahi ho paaya (' + response.statusCode.toString() + ').');
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Portfolio server se load nahi ho paaya.');
    }
  }


  Future<Map<String, dynamic>> getPublicArtistProfile(
    String token,
    int artistUserId,
  ) async {
    try {
      final uri = Uri.parse(
        baseUrl + '/api/v1/portfolio/public/artists/' + artistUserId.toString(),
      );
      final response = await http.get(
        uri,
        headers: {'Authorization': 'Bearer ' + token},
      ).timeout(const Duration(seconds: 20));
      final decoded = response.body.isEmpty ? <String, dynamic>{} : jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300 && decoded is Map) {
        final profile = Map<String, dynamic>.from(decoded);
        final photoUrl = profile['profile_photo_url'];
        if (photoUrl is String && photoUrl.startsWith('/')) {
          profile['profile_photo_url'] = Uri.parse(baseUrl).resolve(photoUrl).toString();
        }
        return profile;
      }
      final detail = decoded is Map ? decoded['detail'] : null;
      throw ApiException(detail is String ? detail : 'Artist profile load nahi ho paayi.');
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Artist profile server se load nahi ho paayi.');
    }
  }

  Future<List<Map<String, dynamic>>> getPublicPortfolio(
    String token, {
    String? name,
    String? category,
    String? city,
  }) async {
    try {
      final query = <String, String>{};
      if (name != null && name.trim().isNotEmpty) query['q'] = name.trim();
      if (category != null && category.trim().isNotEmpty) query['category'] = category.trim();
      if (city != null && city.trim().isNotEmpty) query['city'] = city.trim();
      final uri = Uri.parse(baseUrl + '/api/v1/portfolio/public')
          .replace(queryParameters: query.isEmpty ? null : query);
      final response = await http.get(
        uri,
        headers: {'Authorization': 'Bearer ' + token},
      ).timeout(const Duration(seconds: 20));
      final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is List) {
          return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
        }
        throw ApiException('Public portfolio response invalid hai.');
      }
      final detail = decoded is Map ? decoded['detail'] : null;
      throw ApiException(detail is String ? detail : 'Public portfolio load nahi ho paaya.');
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Artists ki portfolio list load nahi ho paayi.');
    }
  }

  Future<Map<String, dynamic>> uploadPortfolioImage({
    required String token,
    required String filePath,
  }) async {
    try {
      final request = http.MultipartRequest(
        'POST',
        Uri.parse(baseUrl + '/api/v1/portfolio/upload'),
      );
      request.headers['Authorization'] = 'Bearer $token';
      request.files.add(await http.MultipartFile.fromPath('file', filePath));
      final streamed = await request.send().timeout(const Duration(seconds: 45));
      final response = await http.Response.fromStream(streamed);
      final decoded = response.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 200 && response.statusCode < 300) return decoded;
      final detail = decoded['detail'];
      throw ApiException(detail is String ? detail : 'Image upload failed (' + response.statusCode.toString() + ').');
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException('Image upload nahi ho paaya. Connection aur file check karein.');
    }
  }

  Future<Map<String, dynamic>> addPortfolioItem({
    required String token,
    required String title,
    required String mediaType,
    required String mediaUrl,
    String? description,
    bool isPublic = true,
  }) => _send('POST', '/api/v1/portfolio', token: token, body: {
    'title': title.trim(),
    'media_type': mediaType,
    'media_url': mediaUrl.trim(),
    'description': _emptyToNull(description),
    'is_public': isPublic,
  });

  Future<void> deletePortfolioItem({
    required String token,
    required int itemId,
  }) async {
    await _send('DELETE', '/api/v1/portfolio/' + itemId.toString(), token: token);
  }


  Future<List<Map<String, dynamic>>> getCastingProjects(
    String token, {String? query, String? category, String? city}
  ) async {
    final params = <String, String>{};
    if (query != null && query.trim().isNotEmpty) params['q'] = query.trim();
    if (category != null && category.trim().isNotEmpty) params['category'] = category.trim();
    if (city != null && city.trim().isNotEmpty) params['city'] = city.trim();
    final uri = Uri.parse(baseUrl + '/api/v1/casting-projects/open')
        .replace(queryParameters: params.isEmpty ? null : params);
    final response = await http.get(uri, headers: {'Authorization': 'Bearer $token'})
        .timeout(const Duration(seconds: 20));
    final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && decoded is List) {
      return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    }
    final detail = decoded is Map ? decoded['detail'] : null;
    throw ApiException(detail is String ? detail : 'Casting projects load nahi ho paaye.');
  }

  Future<List<Map<String, dynamic>>> getMyCastingProjects(String token) async {
    final response = await http.get(
      Uri.parse(baseUrl + '/api/v1/casting-projects/mine'),
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 20));
    final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && decoded is List) {
      return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    }
    final detail = decoded is Map ? decoded['detail'] : null;
    throw ApiException(detail is String ? detail : 'Aapke projects load nahi ho paaye.');
  }

  Future<Map<String, dynamic>> createCastingProject({
    required String token, required String title, required String category,
    required String description, required String city,
    String? compensation, String? auditionDetails,
  }) => _send('POST', '/api/v1/casting-projects', token: token, body: {
    'title': title.trim(), 'category': category.trim(),
    'description': description.trim(), 'city': city.trim(),
    'compensation': _emptyToNull(compensation),
    'audition_details': _emptyToNull(auditionDetails),
  });

  Future<void> closeCastingProject({required String token, required int projectId}) async {
    await _send('PATCH', '/api/v1/casting-projects/$projectId/close', token: token);
  }


  Future<List<Map<String, dynamic>>> getArtistAvailability(String token) async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/v1/artist/availability'),
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 20));
    final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && decoded is List) {
      return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    }
    final detail = decoded is Map ? decoded['detail'] : null;
    throw ApiException(detail is String ? detail : 'Availability load nahi ho paayi.');
  }

  Future<Map<String, dynamic>> setArtistAvailability({
    required String token,
    required String date,
    required String status,
    String? note,
  }) => _send('PUT', '/api/v1/artist/availability', token: token, body: {
    'available_date': date,
    'status': status,
    'note': _emptyToNull(note),
  });

  Future<void> deleteArtistAvailability({
    required String token,
    required int availabilityId,
  }) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/api/v1/artist/availability/$availabilityId'),
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 20));
    if (response.statusCode != 204) {
      final decoded = response.body.isEmpty ? {} : jsonDecode(response.body);
      final detail = decoded is Map ? decoded['detail'] : null;
      throw ApiException(detail is String ? detail : 'Availability entry delete nahi hui.');
    }
  }

  Future<Map<String, dynamic>> _post(String path, Map<String, dynamic> body) =>
      _send('POST', path, body: body);


  Future<Map<String, dynamic>> applyToCastingProject({
    required String token, required int projectId, required String message,
  }) => _send('POST', '/api/v1/casting-projects/$projectId/applications',
      token: token, body: {'message': message.trim()});

  Future<List<Map<String, dynamic>>> getProjectApplications(
      String token, int projectId) async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/v1/casting-projects/$projectId/applications'),
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 20));
    final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && decoded is List) {
      return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    }
    final detail = decoded is Map ? decoded['detail'] : null;
    throw ApiException(detail is String ? detail : 'Applications load nahi ho paayi.');
  }

  Future<void> updateApplicationStatus({
    required String token,
    required int projectId,
    required int applicationId,
    required String status,
  }) async {
    await _send('PATCH',
      '/api/v1/casting-projects/$projectId/applications/$applicationId',
      token: token, body: {'status': status});
  }

  Future<void> withdrawMyApplication({
    required String token,
    required int projectId,
  }) async {
    await _send(
      'PATCH',
      '/api/v1/casting-projects/$projectId/applications/withdraw',
      token: token,
    );
  }

  Future<Map<String, dynamic>> scheduleAudition({
    required String token,
    required int projectId,
    required int applicationId,
    required DateTime scheduledAt,
    required String mode,
    String? location,
    String? meetingUrl,
    String? instructions,
  }) => _send(
    'PUT',
    '/api/v1/casting-projects/$projectId/applications/$applicationId/audition',
    token: token,
    body: {
      'scheduled_at': scheduledAt.toUtc().toIso8601String(),
      'mode': mode,
      'location': location?.trim(),
      'meeting_url': meetingUrl?.trim(),
      'instructions': instructions?.trim(),
    },
  );

  Future<void> cancelAudition({
    required String token,
    required int projectId,
    required int applicationId,
  }) async {
    await _send(
      'DELETE',
      '/api/v1/casting-projects/$projectId/applications/$applicationId/audition',
      token: token,
    );
  }

  Future<List<Map<String, dynamic>>> getMyApplications(String token) async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/v1/casting-projects/my-applications'),
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 20));
    final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && decoded is List) {
      return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    }
    final detail = decoded is Map ? decoded['detail'] : null;
    throw ApiException(detail is String ? detail : 'Aapki applications load nahi ho paayi.');
  }



  Future<List<Map<String, dynamic>>> getCastingMessages({
    required String token, required int applicationId,
  }) async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/v1/casting-applications/$applicationId/messages'),
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 20));
    final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && decoded is List) {
      return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    }
    final detail = decoded is Map ? decoded['detail'] : null;
    throw ApiException(detail is String ? detail : 'Messages load nahi ho paaye.');
  }

  Future<Map<String, dynamic>> sendCastingMessage({
    required String token, required int applicationId, required String body,
  }) => _send('POST', '/api/v1/casting-applications/$applicationId/messages',
      token: token, body: {'body': body.trim()});


  Future<Map<String, dynamic>> getCastingBlockStatus({
    required String token,
    required int applicationId,
  }) async {
    final response = await http.get(
      Uri.parse('$baseUrl/api/v1/casting-applications/$applicationId/block-status'),
      headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 20));
    final decoded = response.body.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && decoded is Map) {
      return Map<String, dynamic>.from(decoded);
    }
    final detail = decoded is Map ? decoded['detail'] : null;
    throw ApiException(detail is String ? detail : 'Block status load nahi ho paaya.');
  }

  Future<Map<String, dynamic>> blockCastingParticipant({
    required String token,
    required int applicationId,
  }) => _send(
    'POST',
    '/api/v1/casting-applications/$applicationId/block',
    token: token,
  );

  Future<Map<String, dynamic>> unblockCastingParticipant({
    required String token,
    required int applicationId,
  }) => _send(
    'DELETE',
    '/api/v1/casting-applications/$applicationId/block',
    token: token,
  );

  Future<Map<String, dynamic>> reportCastingMessage({
    required String token,
    required int applicationId,
    required int messageId,
    required String reason,
    String? details,
  }) => _send(
    'POST',
    '/api/v1/casting-applications/$applicationId/messages/$messageId/report',
    token: token,
    body: {'reason': reason, 'details': _emptyToNull(details)},
  );

  Future<Map<String, dynamic>> getMyHirerVerification(String token) =>
      _send('GET', '/api/v1/hirer-verification/me', token: token);

  Future<Map<String, dynamic>> submitHirerVerification({
    required String token,
    required String organizationName,
    required String organizationType,
    required String websiteUrl,
    required String publicReference,
  }) => _send('POST', '/api/v1/hirer-verification', token: token, body: {
    'organization_name': organizationName.trim(),
    'organization_type': organizationType.trim(),
    'website_url': websiteUrl.trim(),
    'public_reference': publicReference.trim(),
  });

  Future<Map<String, dynamic>> reportCastingProject({
    required String token,
    required int projectId,
    required String reason,
    String? details,
  }) => _send('POST', '/api/v1/casting-projects/$projectId/reports',
      token: token, body: {'reason': reason, 'details': _emptyToNull(details)});

  Future<List<Map<String, dynamic>>> getAdminHirerVerifications(
    String token, {String status = 'pending'}
  ) async {
    final uri = Uri.parse('$baseUrl/api/v1/admin/hirer-verifications')
        .replace(queryParameters: {'status': status});
    final response = await http.get(uri, headers: {'Authorization': 'Bearer $token'})
        .timeout(const Duration(seconds: 20));
    final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && decoded is List) {
      return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    }
    final detail = decoded is Map ? decoded['detail'] : null;
    throw ApiException(detail is String ? detail : 'Hirer verifications load nahi ho paayi.');
  }

  Future<Map<String, dynamic>> reviewAdminHirerVerification({
    required String token, required int verificationId, required String decision,
    String? reviewNote,
  }) => _send('PATCH', '/api/v1/admin/hirer-verifications/$verificationId',
      token: token, body: {'decision': decision, 'review_note': _emptyToNull(reviewNote)});

  Future<List<Map<String, dynamic>>> getAdminCastingProjectReports(
    String token, {String status = 'pending'}
  ) async {
    final uri = Uri.parse('$baseUrl/api/v1/admin/casting-project-reports')
        .replace(queryParameters: {'status': status});
    final response = await http.get(uri, headers: {'Authorization': 'Bearer $token'})
        .timeout(const Duration(seconds: 20));
    final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && decoded is List) {
      return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    }
    final detail = decoded is Map ? decoded['detail'] : null;
    throw ApiException(detail is String ? detail : 'Casting project reports load nahi ho paayi.');
  }

  Future<Map<String, dynamic>> reviewAdminCastingProjectReport({
    required String token, required int reportId, required String decision,
    String? reviewNote,
  }) => _send('PATCH', '/api/v1/admin/casting-project-reports/$reportId',
      token: token, body: {'decision': decision, 'review_note': _emptyToNull(reviewNote)});


  Future<Map<String, dynamic>> confirmCastingCompletion({
    required String token,
    required int applicationId,
  }) => _send(
    'POST', '/api/v1/casting-applications/$applicationId/completion/confirm',
    token: token,
  );

  Future<Map<String, dynamic>> getCastingCompletion({
    required String token,
    required int applicationId,
  }) => _send(
    'GET', '/api/v1/casting-applications/$applicationId/completion',
    token: token,
  );

  Future<Map<String, dynamic>> createCastingReview({
    required String token,
    required int applicationId,
    required int rating,
    String? comment,
  }) => _send(
    'POST', '/api/v1/casting-applications/$applicationId/reviews',
    token: token,
    body: {'rating': rating, 'comment': _emptyToNull(comment)},
  );

  Future<Map<String, dynamic>> getUserRatingSummary(
    int userId, {int offset = 0, int limit = 20}
  ) => _send(
    'GET', '/api/v1/users/$userId/ratings?offset=$offset&limit=$limit',
  );

  Future<Map<String, dynamic>> reportCastingReview({
    required String token,
    required int reviewId,
    required String reason,
    String? details,
  }) => _send(
    'POST', '/api/v1/casting-reviews/$reviewId/reports',
    token: token,
    body: {'reason': reason, 'details': _emptyToNull(details)},
  );

  Future<List<Map<String, dynamic>>> getAdminCastingReviewReports(
    String token, {String status = 'pending'}
  ) async {
    final uri = Uri.parse('$baseUrl/api/v1/admin/casting-review-reports')
        .replace(queryParameters: {'status': status});
    final response = await http.get(
      uri, headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 20));
    final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && decoded is List) {
      return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    }
    final detail = decoded is Map ? decoded['detail'] : null;
    throw ApiException(detail is String ? detail : 'Casting review reports load nahi ho paayi.');
  }

  Future<Map<String, dynamic>> decideAdminCastingReviewReport({
    required String token,
    required int reportId,
    required String decision,
    String? adminNote,
  }) => _send(
    'PATCH', '/api/v1/admin/casting-review-reports/$reportId',
    token: token,
    body: {'decision': decision, 'admin_note': _emptyToNull(adminNote)},
  );



  Future<Map<String, dynamic>> respondToAudition({
    required String token,
    required int projectId,
    required int applicationId,
    required String response,
  }) => _send(
    'PATCH',
    '/api/v1/casting-projects/$projectId/applications/$applicationId/audition/response',
    token: token,
    body: {'response': response},
  );


  Future<Map<String, dynamic>> getWallet(String token) =>
      _send('GET', '/api/v1/wallet', token: token);

  Future<List<Map<String, dynamic>>> getWalletTransactions(
    String token, {int limit = 50, int offset = 0}
  ) async {
    final uri = Uri.parse('$baseUrl/api/v1/wallet/transactions')
        .replace(queryParameters: {'limit': '$limit', 'offset': '$offset'});
    final response = await http.get(
      uri, headers: {'Authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 20));
    final decoded = response.body.isEmpty ? [] : jsonDecode(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300 && decoded is List) {
      return decoded.map((item) => Map<String, dynamic>.from(item as Map)).toList();
    }
    final detail = decoded is Map ? decoded['detail'] : null;
    throw ApiException(detail is String ? detail : 'Wallet transactions load nahi ho paaye.');
  }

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
