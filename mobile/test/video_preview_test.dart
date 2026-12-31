import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_entertainment/video_preview.dart';

void main() {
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
