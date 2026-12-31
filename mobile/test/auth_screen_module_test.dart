import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_entertainment/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('auth entry exposes sign-in and account creation actions', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AuthEntryScreen()));

    expect(find.text('JARVIS ENTERTAINMENT'), findsOneWidget);
    expect(find.text('CREATE ACCOUNT'), findsOneWidget);
    expect(find.text('SIGN IN'), findsOneWidget);
  });

  testWidgets('welcome screen exposes separate artist and hirer registration paths', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: WelcomeScreen()));

    expect(find.text('Create Your Account'), findsOneWidget);
    expect(find.text('I AM AN ARTIST'), findsOneWidget);
    expect(find.text('I WANT TO HIRE ARTISTS'), findsOneWidget);
  });

  testWidgets('artist registration path opens the artist registration form', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: WelcomeScreen()));

    await tester.tap(find.text('I AM AN ARTIST'));
    await tester.pumpAndSettle();

    expect(find.text('Artist Registration'), findsWidgets);
    expect(find.text('CREATE ACCOUNT'), findsOneWidget);
  });


  testWidgets('artist registration validates required fields before submission', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: WelcomeScreen()));
    await tester.tap(find.text('I AM AN ARTIST'));
    await tester.pumpAndSettle();

    final submitButton = find.text('CREATE ACCOUNT');
    await tester.ensureVisible(submitButton);
    await tester.pumpAndSettle();
    await tester.tap(submitButton);
    await tester.pumpAndSettle();

    expect(find.text('Kam se kam 2 characters likhein'), findsOneWidget);
    expect(find.text('Email zaroori hai'), findsOneWidget);
    expect(find.text('Password kam se kam 8 characters ka ho'), findsOneWidget);
  });

  testWidgets('login validates email and password before submission', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));

    await tester.tap(find.text('SIGN IN'));
    await tester.pump();

    expect(find.text('Valid email address enter karein'), findsOneWidget);
    expect(find.text('Password zaroori hai'), findsOneWidget);
  });

  testWidgets('hirer registration path opens the hirer registration form', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: WelcomeScreen()));

    await tester.tap(find.text('I WANT TO HIRE ARTISTS'));
    await tester.pumpAndSettle();

    expect(find.text('Hirer Registration'), findsWidgets);
    expect(find.text('CREATE ACCOUNT'), findsOneWidget);
  });
}
