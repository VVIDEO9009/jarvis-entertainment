import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_entertainment/video_preview.dart';

void main() {
  test('video preview URL policy requires HTTPS for release builds', () {
    expect(isAllowedVideoPreviewUri(Uri.parse('https://cdn.example/showreel.mp4'), isRelease: true), isTrue);
    expect(isAllowedVideoPreviewUri(Uri.parse('http://cdn.example/showreel.mp4'), isRelease: true), isFalse);
    expect(isAllowedVideoPreviewUri(Uri.parse('http://localhost:8000/showreel.mp4'), isRelease: false), isTrue);
    expect(isAllowedVideoPreviewUri(Uri.parse('file:///private/showreel.mp4'), isRelease: false), isFalse);
  });

  testWidgets('video preview rejects malformed and non-web URLs safely', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showVideoPreview(
                context: context,
                title: 'Test showreel',
                url: 'file:///private/video.mp4',
              ),
              child: const Text('Preview'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Preview'));
    await tester.pump();
    expect(find.text('Invalid video URL.'), findsOneWidget);
  });
}
