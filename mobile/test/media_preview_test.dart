import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_entertainment/api_service.dart';
import 'package:jarvis_entertainment/video_preview.dart';

void main() {
  group('video preview URL validation', () {
    test('accepts HTTPS URLs in release builds', () {
      expect(
        isAllowedVideoPreviewUri(
          Uri.parse('https://media.example.com/private/video.mp4'),
          isRelease: true,
        ),
        isTrue,
      );
    });

    test('rejects HTTP URLs in release builds', () {
      expect(
        isAllowedVideoPreviewUri(
          Uri.parse('http://media.example.com/video.mp4'),
          isRelease: true,
        ),
        isFalse,
      );
    });

    test('allows HTTP only for non-release development', () {
      expect(
        isAllowedVideoPreviewUri(
          Uri.parse('http://10.0.2.2:8000/uploads/123'),
          isRelease: false,
        ),
        isTrue,
      );
    });

    test('rejects missing host and unsupported schemes', () {
      expect(isAllowedVideoPreviewUri(Uri.parse('https:///video.mp4'), isRelease: false), isFalse);
      expect(isAllowedVideoPreviewUri(Uri.parse('file:///tmp/video.mp4'), isRelease: false), isFalse);
      expect(isAllowedVideoPreviewUri(null, isRelease: false), isFalse);
    });
  });

  group('API base URL validation', () {
    test('uses HTTPS production endpoint by default in release', () {
      expect(
        resolveApiBaseUrl(isRelease: true, configured: ''),
        'https://jarvis-entertainment-backend.onrender.com',
      );
    });

    test('rejects insecure release endpoint', () {
      expect(
        () => resolveApiBaseUrl(isRelease: true, configured: 'http://api.example.com'),
        throwsStateError,
      );
    });

    test('normalizes trailing slash for configured endpoint', () {
      expect(
        resolveApiBaseUrl(isRelease: false, configured: 'https://api.example.com/'),
        'https://api.example.com',
      );
    });
  });
}
