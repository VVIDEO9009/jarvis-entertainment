import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_entertainment/api_service.dart';

void main() {
  group('resolveApiBaseUrl', () {
    test('uses the Android emulator URL only in debug builds', () {
      expect(
        resolveApiBaseUrl(isRelease: false, configured: ''),
        'http://10.0.2.2:8000',
      );
    });

    test('accepts HTTPS API URLs for release builds', () {
      expect(
        resolveApiBaseUrl(
          isRelease: true,
          configured: 'https://api.example.test/',
        ),
        'https://api.example.test',
      );
    });

    test('uses the deployed HTTPS backend when release configuration is omitted', () {
      expect(
        resolveApiBaseUrl(isRelease: true, configured: ''),
        'https://jarvis-entertainment-backend.onrender.com',
      );
    });

    test('rejects HTTP in release builds', () {
      expect(
        () => resolveApiBaseUrl(
          isRelease: true,
          configured: 'http://api.example.test',
        ),
        throwsStateError,
      );
    });

    test('rejects API URLs containing credentials or query parameters', () {
      expect(
        () => resolveApiBaseUrl(
          isRelease: true,
          configured: 'https://user:password@api.example.test?token=secret',
        ),
        throwsStateError,
      );
    });

    test('rejects malformed API URLs', () {
      expect(
        () => resolveApiBaseUrl(
          isRelease: false,
          configured: 'not-a-url',
        ),
        throwsStateError,
      );
    });
  });
}
