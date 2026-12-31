import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jarvis_entertainment/api_service.dart';
import 'package:jarvis_entertainment/auth_storage.dart';
import 'package:jarvis_entertainment/main.dart';

class _FakeStorage extends AuthStorage {
  _FakeStorage(this.token);
  final String? token;

  @override
  Future<String?> readToken() async => token;
}

class _FakeApi extends ApiService {
  Map<String, dynamic> coach = {
    'tips': ['Add a clear artist bio.'],
  };
  List<Map<String, dynamic>> recommendations = [
    {
      'project': {
        'id': 1,
        'title': 'Short film actor',
        'category': 'Actor',
        'city': 'Ayodhya',
      },
      'match_score': 80,
      'reasons': ['Category matches.'],
    },
  ];
  Map<String, dynamic> auditionPlan = {
    'focus_tips': ['Study the script and emotional beats.'],
    'practice_plan': [
      {'stage': 'Warm-up', 'minutes': 2},
      {'stage': 'Practice', 'minutes': 6},
      {'stage': 'Review', 'minutes': 2},
    ],
    'checklist': ['Test camera and microphone.'],
    'notice': 'Local practice aid; no external AI processing.',
  };
  bool failRecommendations = false;
  bool failAudition = false;
  int auditionCalls = 0;
  String? submittedBrief;
  String? submittedFormat;
  int? submittedDuration;

  @override
  Future<Map<String, dynamic>> getAiProfileCoaching(String token) async => coach;

  @override
  Future<List<Map<String, dynamic>>> getAiRecommendations(String token) async {
    if (failRecommendations) throw ApiException('temporary provider issue');
    return recommendations;
  }

  @override
  Future<Map<String, dynamic>> prepareAiAudition(
    String token, {
    String? auditionBrief,
    required String auditionFormat,
    required int durationMinutes,
  }) async {
    auditionCalls++;
    submittedBrief = auditionBrief;
    submittedFormat = auditionFormat;
    submittedDuration = durationMinutes;
    if (failAudition) throw ApiException('Audition service unavailable');
    return auditionPlan;
  }
}

void main() {
  testWidgets('artist sees AI profile tips, matches and audition preparation',
      (tester) async {
    final api = _FakeApi();
    await tester.pumpWidget(MaterialApp(
      home: AiAssistantScreen(isArtist: true, api: api, storage: _FakeStorage('token')),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Profile Improvement Tips'), findsOneWidget);
    expect(find.text('Add a clear artist bio.'), findsOneWidget);
    expect(find.text('Recommended Casting'), findsOneWidget);
    expect(find.text('Short film actor'), findsOneWidget);
    expect(find.text('AI Audition Preparation'), findsOneWidget);
    await tester.dragUntilVisible(
      find.text('Prepare audition plan'), find.byType(ListView), const Offset(0, -400));
    expect(find.text('Prepare audition plan'), findsOneWidget);
  });

  testWidgets('artist can generate and view a tailored audition plan',
      (tester) async {
    final api = _FakeApi();
    await tester.pumpWidget(MaterialApp(
      home: AiAssistantScreen(isArtist: true, api: api, storage: _FakeStorage('token')),
    ));
    await tester.pumpAndSettle();

    final briefField = find.byWidgetPredicate((widget) =>
      widget is TextField && widget.decoration?.labelText == 'Audition brief (optional)');
    await tester.dragUntilVisible(briefField, find.byType(ListView), const Offset(0, -400));
    await tester.enterText(briefField, 'Perform a short monologue');
    await tester.dragUntilVisible(
      find.text('Prepare audition plan'), find.byType(ListView), const Offset(0, -400));
    await tester.tap(find.text('Prepare audition plan'));
    await tester.pumpAndSettle();

    expect(api.auditionCalls, 1);
    expect(api.submittedBrief, 'Perform a short monologue');
    expect(api.submittedFormat, 'online');
    expect(api.submittedDuration, 10);
    expect(find.text('Your preparation plan'), findsOneWidget);
    expect(find.text('Study the script and emotional beats.'), findsOneWidget);
    expect(find.text('Warm-up'), findsOneWidget);
    expect(find.text('Test camera and microphone.'), findsOneWidget);
  });

  testWidgets('recommendation service failure does not hide local profile tips',
      (tester) async {
    final api = _FakeApi()..failRecommendations = true;
    await tester.pumpWidget(MaterialApp(
      home: AiAssistantScreen(isArtist: true, api: api, storage: _FakeStorage('token')),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Add a clear artist bio.'), findsOneWidget);
    expect(find.textContaining('Recommendations temporarily unavailable'), findsOneWidget);
    expect(find.text('AI Audition Preparation'), findsOneWidget);
  });

  testWidgets('audition service failure is shown without losing the assistant',
      (tester) async {
    final api = _FakeApi()..failAudition = true;
    await tester.pumpWidget(MaterialApp(
      home: AiAssistantScreen(isArtist: true, api: api, storage: _FakeStorage('token')),
    ));
    await tester.pumpAndSettle();

    await tester.dragUntilVisible(
      find.text('Prepare audition plan'), find.byType(ListView), const Offset(0, -400));
    await tester.tap(find.text('Prepare audition plan'));
    await tester.pumpAndSettle();

    expect(find.text('Audition service unavailable'), findsOneWidget);
    expect(find.text('Profile Improvement Tips'), findsOneWidget);
  });

  testWidgets('hirer receives coaching but not artist audition controls',
      (tester) async {
    final api = _FakeApi();
    await tester.pumpWidget(MaterialApp(
      home: AiAssistantScreen(isArtist: false, api: api, storage: _FakeStorage('token')),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Add a clear artist bio.'), findsOneWidget);
    expect(find.text('AI Audition Preparation'), findsNothing);
    expect(find.text('Prepare audition plan'), findsNothing);
    expect(api.auditionCalls, 0);
  });

  testWidgets('expired session does not call AI endpoints', (tester) async {
    final api = _FakeApi();
    await tester.pumpWidget(MaterialApp(
      home: AiAssistantScreen(isArtist: true, api: api, storage: _FakeStorage(null)),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Please login again.'), findsOneWidget);
    expect(api.auditionCalls, 0);
  });
}
