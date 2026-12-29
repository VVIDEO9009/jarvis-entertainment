import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_entertainment/glass_ui.dart';

void main() {
  testWidgets('shared glass backdrop renders its child', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: JarvisGlassBackdrop(
          child: Scaffold(body: Center(child: Text('JARVIS surface'))),
        ),
      ),
    );

    expect(find.text('JARVIS surface'), findsOneWidget);
    expect(find.byType(JarvisGlassBackdrop), findsOneWidget);
  });

  testWidgets('glass card renders content with bounded layout', (tester) async {
    await tester.view.setPhysicalSize(const Size(800, 1200));
    await tester.view.setDevicePixelRatio(1);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: JarvisGlassCard(
              child: Text('Profile information'),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Profile information'), findsOneWidget);
    expect(find.byType(BackdropFilter), findsOneWidget);
  });
}
