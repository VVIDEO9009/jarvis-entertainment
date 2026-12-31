import 'package:material_ui/material_ui.dart';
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
