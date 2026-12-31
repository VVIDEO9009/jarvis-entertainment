import 'dart:async';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:image_picker/image_picker.dart';
import 'api_service.dart';
import 'auth_storage.dart';
import 'push_notification_service.dart';
import 'wallet_screen.dart';
import 'glass_ui.dart';
import 'video_preview.dart';

part 'screens/notification_screen.dart';
part 'screens/casting_projects_screen.dart';
part 'screens/profile_screen.dart';
part 'screens/portfolio_screen.dart';
part 'screens/casting_chat_screen.dart';
part 'screens/auth_screens.dart';
part 'screens/dashboard_admin_screens.dart';


final GlobalKey<NavigatorState> jarvisNavigatorKey = GlobalKey<NavigatorState>();
bool? _currentUserIsArtist;
bool _pendingNotificationTap = false;
int? _pendingNotificationId;

void _openNotificationInbox([RemoteMessage? message]) {
  final notificationId = int.tryParse(
    message?.data['notification_id']?.toString() ?? '',
  );
  final navigator = jarvisNavigatorKey.currentState;
  if (_currentUserIsArtist == null || navigator == null) {
    _pendingNotificationTap = true;
    _pendingNotificationId = notificationId;
    return;
  }
  navigator.push(MaterialPageRoute(
    builder: (_) => NotificationScreen(
      isArtist: _currentUserIsArtist,
      notificationId: notificationId,
    ),
  ));
}

void _showForegroundNotification(RemoteMessage message) {
  final context = jarvisNavigatorKey.currentContext;
  if (context == null) return;
  final notification = message.notification;
  final title = notification?.title ?? 'JARVIS ENTERTAINMENT';
  final body = notification?.body ?? 'Aapke liye nayi notification hai.';
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
    SnackBar(
      content: Text('$title\n$body'),
      action: SnackBarAction(
        label: 'DEKHEIN',
        onPressed: () => _openNotificationInbox(message),
      ),
    ),
  );
}

void main() => runApp(const JarvisEntertainmentApp());

class JarvisEntertainmentApp extends StatelessWidget {
  const JarvisEntertainmentApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    navigatorKey: jarvisNavigatorKey,
    title: 'JARVIS ENTERTAINMENT',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF8055FF),
        brightness: Brightness.dark,
      ),
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: const Color(0xFF17142A),
      dividerColor: Colors.white24,
      useMaterial3: true,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: Colors.white.withValues(alpha: .085),
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.black.withValues(alpha: .18),
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.white24),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: Colors.white70,
        textColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: const Color(0xFF875BFF),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white.withValues(alpha: .08),
        hintStyle: TextStyle(color: Colors.white60),
        labelStyle: TextStyle(color: Colors.white70),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(15)),
          borderSide: BorderSide(color: Colors.white24),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(15)),
          borderSide: BorderSide(color: Color(0xFFFF8CCF), width: 1.4),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(15)),
          borderSide: BorderSide(color: Colors.redAccent),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(15)),
          borderSide: BorderSide(color: Colors.redAccent),
        ),
      ),
    ),
    builder: (context, child) => _GlobalFrostedBackdrop(
      child: child ?? const SizedBox.shrink(),
    ),
    home: const AuthEntryScreen(),
  );
}

class _CastingMetaChip extends StatelessWidget {
  const _CastingMetaChip({
    required this.icon,
    required this.label,
    this.accent = Colors.white70,
  });

  final IconData icon;
  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .07),
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: Colors.white.withValues(alpha: .15)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: accent),
        const SizedBox(width: 5),
        Text(label, style: TextStyle(color: accent, fontSize: 11, fontWeight: FontWeight.w700)),
      ],
    ),
  );
}


class CastingApplicantsScreen extends StatefulWidget {
  const CastingApplicantsScreen({
    super.key, required this.projectId, required this.projectTitle,
  });
  final int projectId;
  final String projectTitle;

  @override
  State<CastingApplicantsScreen> createState() => _CastingApplicantsScreenState();
}

class _CastingApplicantsScreenState extends State<CastingApplicantsScreen> {
  final _api = ApiService();
  final _storage = AuthStorage();
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _applications = [];
  List<Map<String, dynamic>> _aiMatches = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final token = await _storage.readToken();
      if (token == null) throw ApiException('Session nahi mila. Dobara login karein.');
      _applications = await _api.getProjectApplications(token, widget.projectId);
      try {
        _aiMatches = await _api.getAiArtistMatches(token, widget.projectId);
      } on ApiException {
        _aiMatches = [];
      }
    } catch (e) {
      _error = e is ApiException ? e.message : 'Applications load nahi ho paayi.';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _manageAudition(Map<String, dynamic> application) async {
    final existing = application['audition'] is Map
        ? Map<String, dynamic>.from(application['audition'] as Map)
        : null;
    final location = TextEditingController(text: existing?['location'] as String? ?? '');
    final meetingUrl = TextEditingController(text: existing?['meeting_url'] as String? ?? '');
    final instructions = TextEditingController(text: existing?['instructions'] as String? ?? '');
    final parsed = DateTime.tryParse(existing?['scheduled_at'] as String? ?? '');
    DateTime selectedDate = parsed?.toLocal() ?? DateTime.now().add(const Duration(days: 1));
    TimeOfDay selectedTime = parsed == null ? const TimeOfDay(hour: 11, minute: 0) : TimeOfDay.fromDateTime(parsed.toLocal());
    String mode = existing?['mode'] as String? ?? 'online';
    String? validationError;
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(existing == null ? 'Schedule audition' : 'Manage audition'),
          content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.calendar_today),
              title: const Text('Audition date'),
              subtitle: Text(MaterialLocalizations.of(context).formatMediumDate(selectedDate)),
              onTap: () async {
                final picked = await showDatePicker(context: context,
                  initialDate: selectedDate.isBefore(DateTime.now()) ? DateTime.now() : selectedDate,
                  firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 365)));
                if (picked != null) setDialogState(() => selectedDate = picked);
              }),
            ListTile(contentPadding: EdgeInsets.zero, leading: const Icon(Icons.access_time),
              title: const Text('Audition time'), subtitle: Text(selectedTime.format(context)),
              onTap: () async {
                final picked = await showTimePicker(context: context, initialTime: selectedTime);
                if (picked != null) setDialogState(() => selectedTime = picked);
              }),
            DropdownButtonFormField<String>(value: mode,
              decoration: const InputDecoration(labelText: 'Audition mode'),
              items: const [DropdownMenuItem(value: 'online', child: Text('Online')),
                DropdownMenuItem(value: 'offline', child: Text('Offline'))],
              onChanged: (value) => setDialogState(() => mode = value ?? 'online')),
            if (mode == 'online') TextField(controller: meetingUrl,
              decoration: const InputDecoration(labelText: 'Secure meeting link (HTTPS)'))
            else TextField(controller: location,
              decoration: const InputDecoration(labelText: 'Audition location')),
            TextField(controller: instructions, maxLines: 3,
              decoration: const InputDecoration(labelText: 'Instructions (optional)')),
            if (validationError != null) Padding(padding: const EdgeInsets.only(top: 8),
              child: Text(validationError!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
          ])),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('CLOSE')),
            if (existing != null && existing['status'] == 'scheduled') TextButton(
              onPressed: () => Navigator.pop(dialogContext, {'cancel': true}),
              child: const Text('CANCEL AUDITION')),
            FilledButton(onPressed: () {
              final scheduledAt = DateTime(selectedDate.year, selectedDate.month, selectedDate.day,
                selectedTime.hour, selectedTime.minute);
              if (!scheduledAt.isAfter(DateTime.now())) {
                setDialogState(() => validationError = 'Please choose a future date and time.'); return;
              }
              if (mode == 'online' && !meetingUrl.text.trim().startsWith('https://')) {
                setDialogState(() => validationError = 'Enter a secure HTTPS meeting link.'); return;
              }
              if (mode == 'offline' && location.text.trim().isEmpty) {
                setDialogState(() => validationError = 'Enter the audition location.'); return;
              }
              Navigator.pop(dialogContext, {'scheduledAt': scheduledAt, 'mode': mode,
                'location': location.text, 'meetingUrl': meetingUrl.text, 'instructions': instructions.text});
            }, child: Text(existing == null ? 'SCHEDULE' : 'SAVE CHANGES')),
          ],
        ),
      ),
    );
    location.dispose(); meetingUrl.dispose(); instructions.dispose();
    if (!mounted || result == null) return;
    try {
      final token = await _storage.readToken();
      if (token == null) throw ApiException('Session nahi mila. Dobara login karein.');
      if (result['cancel'] == true) {
        await _api.cancelAudition(token: token, projectId: widget.projectId, applicationId: application['id'] as int);
      } else {
        await _api.scheduleAudition(token: token, projectId: widget.projectId,
          applicationId: application['id'] as int, scheduledAt: result['scheduledAt'] as DateTime,
          mode: result['mode'] as String, location: result['location'] as String,
          meetingUrl: result['meetingUrl'] as String, instructions: result['instructions'] as String);
      }
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(result['cancel'] == true ? 'Audition cancelled.' : 'Audition invitation saved.')));
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _setStatus(Map<String, dynamic> application, String status) async {
    try {
      final token = await _storage.readToken();
      if (token == null) throw ApiException('Session nahi mila. Dobara login karein.');
      await _api.updateApplicationStatus(
        token: token,
        projectId: widget.projectId,
        applicationId: application['id'] as int,
        status: status,
      );
      await _load();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('Applicants: ${widget.projectTitle}')),
    body: _loading
      ? const Center(child: CircularProgressIndicator())
      : _error != null
        ? Center(child: Text(_error!, textAlign: TextAlign.center))
        : _applications.isEmpty
          ? const Center(child: Text('Abhi koi application nahi aayi.'))
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _applications.length,
              itemBuilder: (context, index) {
                final a = _applications[index];
                final current = a['status'] as String? ?? 'submitted';
                final matchingRows = _aiMatches.where((m) => m['application_id'] == a['id']).toList();
                final match = matchingRows.isEmpty ? null : matchingRows.first;
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const CircleAvatar(child: Icon(Icons.person_outline)),
                          title: Text(a['artist_name'] as String? ?? 'Artist'),
                          subtitle: Text(a['message'] as String? ?? ''),
                        ),
                        if (match != null) ...[
                          const SizedBox(height: 6),
                          Chip(
                            avatar: const Icon(Icons.auto_awesome, size: 16),
                            label: Text('AI match: ${match['match_score']} / 100'),
                          ),
                          Text((match['reasons'] as List? ?? []).join(' ')),
                        ],
                        Text('STATUS: ' + current.toUpperCase(),
                          style: Theme.of(context).textTheme.labelLarge),
                        const SizedBox(height: 8),
                        if (current == 'submitted' || current == 'shortlisted')
                          Align(alignment: Alignment.centerLeft, child: OutlinedButton.icon(
                            icon: const Icon(Icons.event_available),
                            label: Text(a['audition'] is Map && (a['audition'] as Map)['status'] == 'scheduled'
                                ? 'MANAGE AUDITION' : 'SCHEDULE AUDITION'),
                            onPressed: () => _manageAudition(a),
                          )),
                        if (current == 'selected')
                          Align(
                            alignment: Alignment.centerLeft,
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.task_alt),
                              label: const Text('CONFIRM COMPLETION / REVIEW'),
                              onPressed: () => _confirmCastingAndReview(
                                context, ApiService(), AuthStorage(), a['id'] as int,
                              ),
                            ),
                          ),
                        if (current == 'submitted' || current == 'shortlisted')
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              if (current == 'submitted')
                                OutlinedButton(
                                  onPressed: () => _setStatus(a, 'shortlisted'),
                                  child: const Text('SHORTLIST'),
                                ),
                              OutlinedButton(
                                onPressed: () => _setStatus(a, 'rejected'),
                                child: const Text('REJECT'),
                              ),
                              FilledButton(
                                onPressed: () => _setStatus(a, 'selected'),
                                child: const Text('SELECT'),
                              ),
                            ],
                          )
                        else
                          Text(
                            current == 'withdrawn'
                                ? 'This application was withdrawn by the artist.'
                                : 'This application has a final decision.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.lock_outline),
                            label: const Text('OPEN SECURE CHAT'),
                            onPressed: () => Navigator.push(context, MaterialPageRoute(
                              builder: (_) => CastingChatScreen(
                                applicationId: a['id'] as int,
                                title: a['artist_name'] as String? ?? 'Artist',
                              ),
                            )),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
  );
}

class MyApplicationsScreen extends StatefulWidget {
  const MyApplicationsScreen({super.key});

  @override
  State<MyApplicationsScreen> createState() => _MyApplicationsScreenState();
}

class _MyApplicationsScreenState extends State<MyApplicationsScreen> {
  final _api = ApiService();
  final _storage = AuthStorage();
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _applications = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final token = await _storage.readToken();
      if (token == null) throw ApiException('Session nahi mila. Dobara login karein.');
      _applications = await _api.getMyApplications(token);
    } catch (e) {
      _error = e is ApiException ? e.message : 'Applications load nahi ho paayi.';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _auditionSummary(dynamic value) {
    if (value is! Map) return '';
    final audition = Map<String, dynamic>.from(value);
    if (audition['status'] == 'cancelled') return '\nAudition: CANCELLED';
    final responseStatus = audition['status'] == 'accepted'
      ? 'ACCEPTED' : audition['status'] == 'declined' ? 'DECLINED' : 'AWAITING RESPONSE';
    final date = DateTime.tryParse(audition['scheduled_at'] as String? ?? '');
    final dateText = date == null ? '' : MaterialLocalizations.of(context).formatFullDate(date.toLocal());
    final mode = (audition['mode'] ?? '').toString().toUpperCase();
    final place = audition['mode'] == 'online' ? (audition['meeting_url'] ?? '').toString() : (audition['location'] ?? '').toString();
    final instructions = (audition['instructions'] ?? '').toString();
    return '\nAUDITION INVITATION • $responseStatus\n$dateText • $mode\n$place' + (instructions.isEmpty ? '' : '\nInstructions: $instructions');
  }

  Future<void> _respondToAudition(
    Map<String, dynamic> item, String response,
  ) async {
    final accepted = response == 'accepted';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(accepted ? 'Accept audition invitation?' : 'Decline audition invitation?'),
        content: Text(accepted
          ? 'Confirm that you can attend this audition. The hirer will be notified.'
          : 'Confirm that you cannot attend this audition. The hirer will be notified.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('CANCEL'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(accepted ? 'ACCEPT' : 'DECLINE'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final token = await _storage.readToken();
      if (token == null) throw ApiException('Session nahi mila. Dobara login karein.');
      await _api.respondToAudition(
        token: token,
        projectId: item['project_id'] as int,
        applicationId: item['id'] as int,
        response: response,
      );
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(accepted
          ? 'Audition accepted. Hirer ko notify kar diya gaya hai.'
          : 'Audition declined. Hirer ko notify kar diya gaya hai.')),
      );
    } catch (e) {
      if (mounted) {
        final message = e is ApiException ? e.message : 'Audition response submit nahi ho paaya.';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
    }
  }

  Future<void> _withdraw(Map<String, dynamic> item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Withdraw application?'),
        content: const Text(
          'Are you sure you want to withdraw this application? '
          'The hirer will no longer see it in the applicant list.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('CANCEL'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('WITHDRAW'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final token = await _storage.readToken();
      if (token == null) throw ApiException('Session nahi mila. Dobara login karein.');
      await _api.withdrawMyApplication(
        token: token,
        projectId: item['project_id'] as int,
      );
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Application withdrawn successfully.')),
        );
      }
    } catch (e) {
      if (mounted) {
        final message = e is ApiException ? e.message : 'Application withdraw nahi hui.';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Applications'),
        actions: [
          IconButton(
            tooltip: 'Refresh applications',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: JarvisGlassBackdrop(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: JarvisGlassCard(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.cloud_off_outlined, size: 38),
                            const SizedBox(height: 10),
                            Text(_error!, textAlign: TextAlign.center),
                            const SizedBox(height: 14),
                            FilledButton.icon(
                              onPressed: _load,
                              icon: const Icon(Icons.refresh),
                              label: const Text('RETRY'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                : _applications.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: JarvisGlassCard(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.assignment_outlined, size: 44),
                                const SizedBox(height: 12),
                                Text('Abhi koi application nahi hai',
                                    style: theme.textTheme.titleMedium),
                                const SizedBox(height: 6),
                                Text(
                                  'Jab aap kisi casting project ke liye apply karenge, '
                                  'uska status yahan dikhega.',
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          final wide = constraints.maxWidth >= 720;
                          return ListView.builder(
                            padding: EdgeInsets.all(wide ? 22 : 12),
                            itemCount: _applications.length,
                            itemBuilder: (context, index) {
                              final item = _applications[index];
                              final status = item['status'] as String? ?? 'submitted';
                              final audition = item['audition'];
                              final auditionPending =
                                  audition is Map && audition['status'] == 'scheduled';
                              final title = item['project_title'] as String? ??
                                  'Casting project';
                              final category =
                                  (item['project_category'] ?? 'Talent').toString();
                              final city = (item['project_city'] ?? '').toString();
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: JarvisGlassCard(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Icon(Icons.assignment_outlined, size: 24),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(title,
                                                    style: theme.textTheme.titleMedium),
                                                const SizedBox(height: 4),
                                                Text(
                                                  [category, city]
                                                      .where((v) => v.isNotEmpty)
                                                      .join(' • '),
                                                  style: theme.textTheme.bodySmall,
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 10, vertical: 6),
                                            decoration: BoxDecoration(
                                              color: Colors.white.withValues(alpha: .10),
                                              borderRadius: BorderRadius.circular(30),
                                              border: Border.all(color: Colors.white24),
                                            ),
                                            child: Text(status.toUpperCase(),
                                                style: theme.textTheme.labelSmall),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        (item['message'] ?? '').toString(),
                                        style: theme.textTheme.bodyMedium,
                                      ),
                                      if (audition is Map) ...[
                                        const SizedBox(height: 8),
                                        Text(
                                          _auditionSummary(audition),
                                          style: theme.textTheme.bodySmall,
                                        ),
                                      ],
                                      const SizedBox(height: 12),
                                      Wrap(
                                        spacing: 4,
                                        runSpacing: 4,
                                        alignment: WrapAlignment.end,
                                        children: [
                                          if (auditionPending)
                                            IconButton(
                                              tooltip: 'Accept audition invitation',
                                              icon: const Icon(Icons.check_circle_outline),
                                              onPressed: () =>
                                                  _respondToAudition(item, 'accepted'),
                                            ),
                                          if (auditionPending)
                                            IconButton(
                                              tooltip: 'Decline audition invitation',
                                              icon: const Icon(Icons.cancel_outlined),
                                              onPressed: () =>
                                                  _respondToAudition(item, 'declined'),
                                            ),
                                          if (status == 'selected')
                                            IconButton(
                                              tooltip: 'Confirm completion and review',
                                              icon: const Icon(Icons.task_alt),
                                              onPressed: () => _confirmCastingAndReview(
                                                context, _api, _storage,
                                                item['id'] as int,
                                              ),
                                            ),
                                          if (status == 'submitted' ||
                                              status == 'shortlisted')
                                            IconButton(
                                              tooltip: 'Withdraw application',
                                              icon: const Icon(Icons.undo),
                                              onPressed: () => _withdraw(item),
                                            ),
                                          if (status != 'withdrawn')
                                            IconButton(
                                              tooltip: 'Open secure casting chat',
                                              icon: const Icon(Icons.lock_outline),
                                              onPressed: () => Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (_) => CastingChatScreen(
                                                    applicationId: item['id'] as int,
                                                    title: title,
                                                  ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),
      ),
    );
  }
}

class CreateCastingProjectScreen extends StatefulWidget {
  const CreateCastingProjectScreen({super.key});

  @override
  State<CreateCastingProjectScreen> createState() => _CreateCastingProjectScreenState();
}

class _CreateCastingProjectScreenState extends State<CreateCastingProjectScreen> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _category = TextEditingController();
  final _description = TextEditingController();
  final _city = TextEditingController();
  final _compensation = TextEditingController();
  final _audition = TextEditingController();
  final _api = ApiService();
  final _storage = AuthStorage();
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose(); _category.dispose(); _description.dispose();
    _city.dispose(); _compensation.dispose(); _audition.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final token = await _storage.readToken();
      if (token == null) throw ApiException('Session nahi mila. Dobara login karein.');
      await _api.createCastingProject(token: token, title: _title.text,
        category: _category.text, description: _description.text,
        city: _city.text, compensation: _compensation.text,
        auditionDetails: _audition.text);
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _input(TextEditingController c, String label, {int lines = 1,
      String? Function(String?)? validator}) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(controller: c, maxLines: lines,
      decoration: InputDecoration(labelText: label), validator: validator));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Post Casting Project')),
    body: Form(key: _form, child: ListView(padding: const EdgeInsets.all(20),
      children: [
        _input(_title, 'Project title *', validator: (v) =>
          v == null || v.trim().length < 3 ? 'Title likhein' : null),
        _input(_category, 'Talent category *', validator: (v) =>
          v == null || v.trim().length < 2 ? 'Category likhein' : null),
        _input(_description, 'Project description *', lines: 5, validator: (v) =>
          v == null || v.trim().length < 20 ? 'Kam se kam 20 characters likhein' : null),
        _input(_city, 'City *', validator: (v) =>
          v == null || v.trim().length < 2 ? 'City likhein' : null),
        _input(_compensation, 'Compensation (optional)'),
        _input(_audition, 'Audition details (optional)', lines: 3),
        const SizedBox(height: 8),
        FilledButton(onPressed: _saving ? null : _save,
          child: Text(_saving ? 'PUBLISHING...' : 'PUBLISH PROJECT')),
      ])),
  );
}

class _DashboardTile extends StatelessWidget {
  const _DashboardTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(15),
                gradient: const LinearGradient(
                  colors: [Color(0xFF9C63FF), Color(0xFF5D56D9)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(color: Colors.white24),
              ),
              child: Icon(icon, color: Colors.white, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                    style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(subtitle,
                    style: const TextStyle(
                      color: Colors.white70, fontSize: 12, height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.arrow_forward_ios_rounded,
              color: Color(0xFFFFA5DA), size: 16),
          ],
        ),
      ),
    ),
  );
}


class HirerVerificationScreen extends StatefulWidget {
  const HirerVerificationScreen({super.key});

  @override
  State<HirerVerificationScreen> createState() => _HirerVerificationScreenState();
}

class _HirerVerificationScreenState extends State<HirerVerificationScreen> {
  final _api = ApiService();
  final _storage = AuthStorage();
  final _formKey = GlobalKey<FormState>();
  final _organization = TextEditingController();
  final _type = TextEditingController();
  final _website = TextEditingController();
  final _reference = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  String _status = 'not_submitted';
  String? _reviewNote;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _organization.dispose();
    _type.dispose();
    _website.dispose();
    _reference.dispose();
    super.dispose();
  }

  Future<String> _token() async {
    final token = await _storage.readToken();
    if (token == null) throw ApiException('Session expire ho gaya. Dobara login karein.');
    return token;
  }

  Future<void> _load() async {
    try {
      final data = await _api.getMyHirerVerification(await _token());
      if (!mounted) return;
      setState(() {
        _status = data['status'] as String? ?? 'not_submitted';
        _organization.text = data['organization_name'] as String? ?? '';
        _type.text = data['organization_type'] as String? ?? '';
        _website.text = data['website_url'] as String? ?? '';
        _reviewNote = data['review_note'] as String?;
      });
    } catch (e) {
      _error = e is ApiException ? e.message : 'Verification status load nahi hua.';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await _api.submitHirerVerification(
        token: await _token(),
        organizationName: _organization.text,
        organizationType: _type.text,
        websiteUrl: _website.text,
        publicReference: _reference.text,
      );
      if (!mounted) return;
      setState(() {
        _status = 'pending';
        _reviewNote = null;
        _reference.clear();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Verification request Admin review ke liye submit ho gayi.')),
      );
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(TextEditingController controller, String label, {String? Function(String?)? validator}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: controller,
          decoration: InputDecoration(labelText: label),
          validator: validator,
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Organization verification')),
    body: _loading
      ? const Center(child: CircularProgressIndicator())
      : _error != null
        ? Center(child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(_error!, textAlign: TextAlign.center),
          ))
        : ListView(
            padding: const EdgeInsets.all(18),
            children: [
              JarvisGlassCard(
                padding: const EdgeInsets.all(18),
                child: Row(children: [
                  Icon(
                    _status == 'approved' ? Icons.verified : Icons.shield_outlined,
                    color: _status == 'approved' ? const Color(0xFF55D6B0) : Colors.white70,
                    size: 30,
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _status == 'approved' ? 'Verified hirer'
                          : _status == 'pending' ? 'Under Admin review'
                          : _status == 'rejected' ? 'More information required'
                          : 'Build trust with artists',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _status == 'approved' ? 'Your organization verification is approved.'
                          : _status == 'pending' ? 'Your request is pending. The verified badge appears only after approval.'
                          : _status == 'rejected' ? (_reviewNote ?? 'You can update the details and submit again.')
                          : 'Submit public organization details for a manual review.',
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ],
                  )),
                ]),
              ),
              if (_status != 'approved' && _status != 'pending') ...[
                const SizedBox(height: 18),
                Form(
                  key: _formKey,
                  child: JarvisGlassCard(
                    padding: const EdgeInsets.all(18),
                    child: Column(children: [
                      _field(_organization, 'Organization name *', validator: (v) =>
                        v == null || v.trim().length < 2 ? 'Organization name likhein' : null),
                      _field(_type, 'Organization type *', validator: (v) =>
                        v == null || v.trim().length < 2 ? 'Organization type likhein' : null),
                      _field(_website, 'Public website (HTTPS) *', validator: (v) {
                        final uri = Uri.tryParse(v?.trim() ?? '');
                        return uri == null || uri.scheme != 'https' || uri.host.isEmpty
                          ? 'Valid HTTPS website link dein' : null;
                      }),
                      _field(_reference, 'Public business reference *', validator: (v) =>
                        v == null || v.trim().length < 5 ? 'Public reference detail likhein' : null),
                      const SizedBox(height: 6),
                      const Text(
                        'Aadhaar, PAN, passwords, bank/payment details ya private identity documents submit na karein.',
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: _saving ? null : _submit,
                          child: Text(_saving ? 'SUBMITTING...' : 'SUBMIT FOR REVIEW'),
                        ),
                      ),
                    ]),
                  ),
                ),
              ],
            ],
          ),
  );
}


class PublicArtistPortfolioScreen extends StatefulWidget {
  const PublicArtistPortfolioScreen({super.key});

  @override
  State<PublicArtistPortfolioScreen> createState() =>
      _PublicArtistPortfolioScreenState();
}

class _PublicArtistPortfolioScreenState
    extends State<PublicArtistPortfolioScreen> {
  final _api = ApiService();
  final _storage = AuthStorage();
  final _name = TextEditingController();
  final _category = TextEditingController();
  final _city = TextEditingController();
  bool _loading = true;
  String? _error;
  String? _token;
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _category.dispose();
    _city.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      _token ??= await _storage.readToken();
      if (_token == null) throw ApiException('Session nahi mila. Dobara login karein.');
      final results = await _api.getPublicPortfolio(
        _token!,
        name: _name.text,
        category: _category.text,
        city: _city.text,
      );
      if (mounted) setState(() => _items = results);
    } catch (e) {
      _error = e is ApiException ? e.message : 'Artists ki portfolio load nahi ho paayi.';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Map<String, String>? _imageHeaders(String url) {
    final token = _token;
    if (token == null) return null;
    final imageUri = Uri.tryParse(url);
    final apiUri = Uri.tryParse(ApiService.baseUrl);
    if (imageUri == null || apiUri == null ||
        imageUri.scheme != apiUri.scheme ||
        imageUri.host != apiUri.host ||
        imageUri.port != apiUri.port) {
      return null;
    }
    return {'Authorization': 'Bearer $token'};
  }

  Widget _thumbnail(Map<String, dynamic> item) {
    final type = item['media_type'] as String? ?? '';
    final url = item['media_url'] as String? ?? '';
    if (type != 'photo' || url.isEmpty) {
      return const CircleAvatar(child: Icon(Icons.play_circle_outline));
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Image.network(
        url,
        width: 64,
        height: 64,
        fit: BoxFit.cover,
        headers: _imageHeaders(url),
        errorBuilder: (_, __, ___) => const SizedBox(
          width: 64,
          height: 64,
          child: Icon(Icons.broken_image_outlined),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Discover Artists'),
      actions: [
        IconButton(
          tooltip: 'Refresh artists',
          onPressed: _loading ? null : _load,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    body: JarvisGlassBackdrop(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 7),
            child: JarvisGlassCard(
              padding: const EdgeInsets.all(15),
              borderRadius: BorderRadius.circular(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.auto_awesome, color: Color(0xFFD8C5FF)),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          'Find the right talent',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                      Text(
                        'DISCOVER',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          letterSpacing: 1.2,
                          color: Colors.white60,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _name,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _load(),
                    decoration: const InputDecoration(
                      labelText: 'Artist name',
                      prefixIcon: Icon(Icons.person_search_rounded),
                    ),
                  ),
                  const SizedBox(height: 9),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final categoryField = TextField(
                        controller: _category,
                        textInputAction: TextInputAction.next,
                        onSubmitted: (_) => _load(),
                        decoration: const InputDecoration(
                          labelText: 'Category',
                          hintText: 'Actor, Singer...',
                          prefixIcon: Icon(Icons.category_outlined),
                        ),
                      );
                      final cityField = TextField(
                        controller: _city,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => _load(),
                        decoration: const InputDecoration(
                          labelText: 'City',
                          prefixIcon: Icon(Icons.location_city_outlined),
                        ),
                      );
                      if (constraints.maxWidth < 390) {
                        return Column(
                          children: [
                            categoryField,
                            const SizedBox(height: 9),
                            cityField,
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(child: categoryField),
                          const SizedBox(width: 9),
                          Expanded(child: cityField),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 11),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _loading ? null : _load,
                          icon: const Icon(Icons.search_rounded),
                          label: const Text('SEARCH ARTISTS'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'Clear filters',
                        onPressed: _loading ? null : () {
                          _name.clear();
                          _category.clear();
                          _city.clear();
                          _load();
                        },
                        icon: const Icon(Icons.filter_alt_off_rounded),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (_loading)
            const LinearProgressIndicator(minHeight: 2)
          else
            const SizedBox(height: 2),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: JarvisGlassCard(
                            padding: const EdgeInsets.all(22),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.cloud_off_rounded, size: 38, color: Colors.white70),
                                const SizedBox(height: 10),
                                Text(_error!, textAlign: TextAlign.center),
                                const SizedBox(height: 14),
                                FilledButton.icon(
                                  onPressed: _load,
                                  icon: const Icon(Icons.refresh_rounded),
                                  label: const Text('TRY AGAIN'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    : _items.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: JarvisGlassCard(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.people_outline_rounded, size: 46, color: Color(0xFFD8C5FF)),
                                    const SizedBox(height: 12),
                                    Text(
                                      'No artists found',
                                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                                    ),
                                    const SizedBox(height: 6),
                                    const Text(
                                      'Try a different name, talent category or city.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(color: Colors.white70),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
                            itemCount: _items.length,
                            itemBuilder: (context, index) {
                              final item = _items[index];
                              final artist = item['artist_name'] as String? ?? 'Artist';
                              final category = item['category'] as String? ?? 'Talent';
                              final city = item['city'] as String? ?? '';
                              final description = item['description'] as String? ?? '';
                              final experience = item['experience_years'] as int? ?? 0;
                              final skills = item['skills'] as String? ?? '';
                              final bio = item['bio'] as String? ?? '';
                              final languages = item['languages'] as String? ?? '';
                              final title = item['title'] as String? ?? 'Portfolio work';
                              return JarvisGlassCard(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.all(14),
                                borderRadius: BorderRadius.circular(22),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(16),
                                  onTap: () {
                                    final artistId = (item['artist_user_id'] as num?)?.toInt() ?? 0;
                                    if (artistId > 0) {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => PublicArtistProfileScreen(artistUserId: artistId),
                                        ),
                                      );
                                    }
                                  },
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(15),
                                            child: SizedBox(
                                              width: 76,
                                              height: 76,
                                              child: _thumbnail(item),
                                            ),
                                          ),
                                          const SizedBox(width: 13),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  artist,
                                                  maxLines: 1,
                                                  overflow: TextOverflow.ellipsis,
                                                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                                                ),
                                                const SizedBox(height: 4),
                                                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                                                  style: const TextStyle(color: Colors.white70)),
                                                const SizedBox(height: 8),
                                                Wrap(
                                                  spacing: 6,
                                                  runSpacing: 6,
                                                  children: [
                                                    _ArtistDiscoveryChip(icon: Icons.category_outlined, label: category),
                                                    if (city.isNotEmpty)
                                                      _ArtistDiscoveryChip(icon: Icons.location_on_outlined, label: city),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (experience > 0 || skills.isNotEmpty || languages.isNotEmpty || bio.isNotEmpty || description.isNotEmpty) ...[
                                        const SizedBox(height: 13),
                                        const Divider(height: 1, color: Colors.white24),
                                        const SizedBox(height: 10),
                                        if (experience > 0)
                                          _ArtistDiscoveryDetail(icon: Icons.workspace_premium_outlined, text: '$experience years experience'),
                                        if (skills.isNotEmpty)
                                          _ArtistDiscoveryDetail(icon: Icons.stars_outlined, text: skills, maxLines: 2),
                                        if (languages.isNotEmpty)
                                          _ArtistDiscoveryDetail(icon: Icons.translate_rounded, text: languages, maxLines: 1),
                                        if (bio.isNotEmpty)
                                          Padding(
                                            padding: const EdgeInsets.only(top: 6),
                                            child: Text(bio, maxLines: 2, overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(color: Colors.white70, height: 1.4)),
                                          ),
                                        if (description.isNotEmpty)
                                          Padding(
                                            padding: const EdgeInsets.only(top: 5),
                                            child: Text(description, maxLines: 2, overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(color: Colors.white60, fontSize: 12, height: 1.4)),
                                          ),
                                      ],
                                      const SizedBox(height: 13),
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: TextButton.icon(
                                          onPressed: () {
                                            final artistId = (item['artist_user_id'] as num?)?.toInt() ?? 0;
                                            if (artistId > 0) {
                                              Navigator.of(context).push(
                                                MaterialPageRoute(
                                                  builder: (_) => PublicArtistProfileScreen(artistUserId: artistId),
                                                ),
                                              );
                                            }
                                          },
                                          icon: const Icon(Icons.person_search_rounded, size: 18),
                                          label: const Text('VIEW ARTIST PROFILE'),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
          ),
        ],
      ),
    ),
  );
}

class _ArtistDiscoveryChip extends StatelessWidget {
  const _ArtistDiscoveryChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: .07),
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: Colors.white.withValues(alpha: .15)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: const Color(0xFFD8C5FF)),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.white70, fontWeight: FontWeight.w700)),
      ],
    ),
  );
}

class _ArtistDiscoveryDetail extends StatelessWidget {
  const _ArtistDiscoveryDetail({required this.icon, required this.text, this.maxLines = 1});

  final IconData icon;
  final String text;
  final int maxLines;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 15, color: const Color(0xFFD8C5FF)),
        const SizedBox(width: 7),
        Expanded(
          child: Text(text, maxLines: maxLines, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: Colors.white70, height: 1.35)),
        ),
      ],
    ),
  );
}


class PublicArtistProfileScreen extends StatefulWidget {
  const PublicArtistProfileScreen({super.key, required this.artistUserId});
  final int artistUserId;

  @override
  State<PublicArtistProfileScreen> createState() =>
      _PublicArtistProfileScreenState();
}

class _PublicArtistProfileScreenState extends State<PublicArtistProfileScreen> {
  final _api = ApiService();
  final _storage = AuthStorage();
  Map<String, dynamic>? _profile;
  Map<String, dynamic>? _ratings;
  String? _token;
  String? _error;
  bool _loading = true;
  bool _isFollowing = false;
  bool _followBusy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      _token ??= await _storage.readToken();
      if (_token == null) {
        throw ApiException('Session nahi mila. Dobara login karein.');
      }
      final profile = await _api.getPublicArtistProfile(
        _token!,
        widget.artistUserId,
      );
      Map<String, dynamic>? ratings;
      Map<String, dynamic>? social;
      try {
        ratings = await _api.getUserRatingSummary(widget.artistUserId);
      } on ApiException {
        // Public profile remains available if the optional ratings request fails.
      }
      try {
        social = await _api.getArtistSocialStats(_token!, widget.artistUserId);
      } on ApiException {
        // Keep the public profile visible if social counters are temporarily unavailable.
      }
      if (mounted) {
        setState(() {
          _profile = {
            ...profile,
            if (social != null) ...social,
          };
          _isFollowing = social?['is_following'] as bool? ?? false;
          _ratings = ratings;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = e is ApiException
            ? e.message
            : 'Artist profile load nahi ho paayi.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleFollow() async {
    final token = _token;
    if (token == null || _followBusy) return;
    setState(() => _followBusy = true);
    try {
      final result = _isFollowing
          ? await _api.unfollowArtist(token, widget.artistUserId)
          : await _api.followArtist(token, widget.artistUserId);
      if (!mounted) return;
      setState(() {
        _isFollowing = result['is_following'] as bool? ?? !_isFollowing;
        _profile = {...?_profile, ...result};
      });
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    } finally {
      if (mounted) setState(() => _followBusy = false);
    }
  }

  Future<void> _reportReview(int reviewId, String reason) async {
    final token = _token;
    if (token == null) return;
    try {
      await _api.reportCastingReview(
        token: token,
        reviewId: reviewId,
        reason: reason,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Review report Admin team ko bhej di gayi.')),
        );
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    }
  }

  Map<String, String>? _imageHeaders(String url) {
    final token = _token;
    final imageUri = Uri.tryParse(url);
    final apiUri = Uri.tryParse(ApiService.baseUrl);
    if (token == null || imageUri == null || apiUri == null ||
        imageUri.scheme != apiUri.scheme ||
        imageUri.host != apiUri.host ||
        imageUri.port != apiUri.port) {
      return null;
    }
    return {'Authorization': 'Bearer ' + token};
  }

  // ignore: unused_element
  Widget _profileTag(String label) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
  decoration: BoxDecoration(
    color: Colors.white.withValues(alpha: .09),
    borderRadius: BorderRadius.circular(30),
    border: Border.all(color: Colors.white24),
  ),
  child: Text(label,
    style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600)),
);

Widget _profileMetric(String label, String value, {IconData? icon}) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 14, color: const Color(0xFFFFC66D)),
              const SizedBox(width: 3),
            ],
            Text(value,
              style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16,
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(label,
          style: const TextStyle(color: Colors.white70, fontSize: 11),
        ),
      ],
    );
  }

  Widget _section(String title, String value, IconData icon) {
    if (value.trim().isEmpty) return const SizedBox.shrink();
    return Card(
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(value),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = _profile;
    final portfolio = profile?['portfolio'] is List
        ? List<Map<String, dynamic>>.from(
            (profile!['portfolio'] as List).map(
              (item) => Map<String, dynamic>.from(item as Map),
            ),
          )
        : <Map<String, dynamic>>[];
    final name = profile?['artist_name'] as String? ?? 'Artist Profile';
    final category = profile?['category'] as String? ?? 'Talent';
    final city = profile?['city'] as String? ?? '';
    final experience = profile?['experience_years'] as int? ?? 0;
    final photoUrl = profile?['profile_photo_url'] as String? ?? '';
    final isVerified = profile?['is_verified'] as bool? ?? false;
    final followers = profile?['followers_count']?.toString() ?? '—';
    final fans = profile?['fans_count']?.toString() ?? '—';
    final ratingAverage = (_ratings?['average_rating'] as num?)?.toDouble();
    final ratingCount = (_ratings?['review_count'] as num?)?.toInt() ?? 0;
    final reviews = _ratings?['reviews'] is List
        ? List<Map<String, dynamic>>.from(
            (_ratings!['reviews'] as List).map((item) => Map<String, dynamic>.from(item as Map)),
          )
        : <Map<String, dynamic>>[];
    final rating = profile?['rating']?.toString() ?? '—';

    return Scaffold(
      appBar: AppBar(title: Text(name)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _load,
                          child: const Text('RETRY'),
                        ),
                      ],
                    ),
                  ),
                )
              : profile == null
                  ? const Center(child: Text('Public profile available nahi hai.'))
                  : ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 76,
                                  height: 76,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: const LinearGradient(
                                      colors: [Color(0xFFB86BFF), Color(0xFF6657FF)],
                                    ),
                                    border: Border.all(color: Colors.white54, width: 2),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: photoUrl.isNotEmpty
                                      ? Image.network(
                                          photoUrl,
                                          fit: BoxFit.cover,
                                          headers: _imageHeaders(photoUrl),
                                          errorBuilder: (_, __, ___) => const Icon(
                                            Icons.person, size: 38, color: Colors.white,
                                          ),
                                        )
                                      : const Icon(Icons.person, size: 38, color: Colors.white),
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        name,
                                        style: Theme.of(context).textTheme.headlineSmall,
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF9A62FF).withValues(alpha: .22),
                                        borderRadius: BorderRadius.circular(30),
                                        border: Border.all(color: Colors.white30),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            isVerified ? Icons.verified : Icons.person_outline,
                                            size: 14,
                                            color: isVerified
                                                ? const Color(0xFF55D6B0)
                                                : const Color(0xFFFFA5DA),
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            isVerified ? 'VERIFIED' : 'ARTIST',
                                            style: const TextStyle(
                                              fontSize: 10, letterSpacing: 1,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                Text(category + (city.isEmpty ? '' : ' • ' + city)),
                                const SizedBox(height: 16),
                                Row(
                                  children: [
                                    Expanded(child: _profileMetric('Followers', followers)),
                                    Expanded(child: _profileMetric('Fans', fans)),
                                    Expanded(child: _profileMetric('Rating', rating,
                                      icon: Icons.star_rounded)),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                SizedBox(
                                  width: double.infinity,
                                  child: OutlinedButton.icon(
                                    onPressed: _followBusy ? null : _toggleFollow,
                                    icon: _followBusy
                                        ? const SizedBox(
                                            width: 16, height: 16,
                                            child: CircularProgressIndicator(strokeWidth: 2),
                                          )
                                        : Icon(_isFollowing
                                            ? Icons.person_remove_alt_1
                                            : Icons.person_add_alt_1),
                                    label: Text(_isFollowing ? 'Following' : 'Follow Artist'),
                                  ),
                                ),
                                if (experience > 0) ...[
                                  const SizedBox(height: 12),
                                  Text('Experience: $experience years'),
                                ],
                              ],
                            ),
                          ),
                        ),
                        _section(
                          'Professional Bio',
                          profile['bio'] as String? ?? '',
                          Icons.badge_outlined,
                        ),
                        _section(
                          'Skills',
                          profile['skills'] as String? ?? '',
                          Icons.stars_outlined,
                        ),
                        _section(
                          'Languages',
                          profile['languages'] as String? ?? '',
                          Icons.language,
                        ),
                        const SizedBox(height: 12),
                        JarvisGlassCard(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(Icons.star_rounded, color: Color(0xFFFFD166), size: 30),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        ratingAverage == null
                                            ? 'No ratings yet'
                                            : ratingAverage.toStringAsFixed(1) + ' / 5',
                                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '${ratingCount} review${ratingCount == 1 ? '' : 's'}',
                                      style: const TextStyle(color: Colors.white70),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'CASTING REVIEWS',
                                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                    letterSpacing: 1.1,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (reviews.isEmpty)
                                  const Padding(
                                    padding: EdgeInsets.only(top: 10),
                                    child: Text(
                                      'Completed casting engagements ke reviews yahan dikhai denge.',
                                      style: TextStyle(color: Colors.white70),
                                    ),
                                  )
                                else
                                  ...reviews.map((review) {
                                    final stars = (review['rating'] as num?)?.toInt() ?? 0;
                                    final comment = review['comment'] as String? ?? '';
                                    final created = DateTime.tryParse(
                                      review['created_at'] as String? ?? '',
                                    );
                                    final dateLabel = created == null
                                        ? ''
                                        : '${created.day.toString().padLeft(2, '0')}/${created.month.toString().padLeft(2, '0')}/${created.year}';
                                    return Padding(
                                      padding: const EdgeInsets.only(top: 12),
                                      child: Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withValues(alpha: .06),
                                          borderRadius: BorderRadius.circular(14),
                                          border: Border.all(color: Colors.white12),
                                        ),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Text(
                                                  '★' * stars,
                                                  style: const TextStyle(
                                                    color: Color(0xFFFFD166),
                                                    letterSpacing: 2,
                                                    fontSize: 16,
                                                  ),
                                                ),
                                                const Spacer(),
                                                const Text(
                                                  'CASTING PARTICIPANT',
                                                  style: TextStyle(
                                                    color: Colors.white60,
                                                    fontSize: 9,
                                                    letterSpacing: .7,
                                                  ),
                                                ),
                                                PopupMenuButton<String>(
                                                  tooltip: 'Report review',
                                                  icon: const Icon(
                                                    Icons.flag_outlined,
                                                    size: 18,
                                                    color: Colors.white60,
                                                  ),
                                                  onSelected: (reason) => _reportReview(
                                                    review['id'] as int,
                                                    reason,
                                                  ),
                                                  itemBuilder: (context) => const [
                                                    PopupMenuItem(
                                                      value: 'harassment',
                                                      child: Text('Harassment'),
                                                    ),
                                                    PopupMenuItem(
                                                      value: 'hate_speech',
                                                      child: Text('Hate speech'),
                                                    ),
                                                    PopupMenuItem(
                                                      value: 'spam',
                                                      child: Text('Spam'),
                                                    ),
                                                    PopupMenuItem(
                                                      value: 'privacy',
                                                      child: Text('Privacy concern'),
                                                    ),
                                                    PopupMenuItem(
                                                      value: 'false_information',
                                                      child: Text('False information'),
                                                    ),
                                                    PopupMenuItem(
                                                      value: 'other',
                                                      child: Text('Other'),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                            if (comment.trim().isNotEmpty) ...[
                                              const SizedBox(height: 8),
                                              Text(comment),
                                            ],
                                            if (dateLabel.isNotEmpty) ...[
                                              const SizedBox(height: 6),
                                              Text(
                                                dateLabel,
                                                style: const TextStyle(
                                                  color: Colors.white54,
                                                  fontSize: 11,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    );
                                  }),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'PUBLIC PORTFOLIO',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        ...portfolio.map((item) {
                          final type = item['media_type'] as String? ?? '';
                          final url = item['media_url'] as String? ?? '';
                          final description =
                              item['description'] as String? ?? '';
                          return Card(
                            child: ListTile(
                              leading: type == 'photo' && url.isNotEmpty
                                  ? ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: Image.network(
                                        url,
                                        width: 64,
                                        height: 64,
                                        fit: BoxFit.cover,
                                        headers: _imageHeaders(url),
                                        errorBuilder: (_, __, ___) =>
                                            const SizedBox(
                                          width: 64,
                                          height: 64,
                                          child: Icon(Icons.broken_image_outlined),
                                        ),
                                      ),
                                    )
                                  : const CircleAvatar(
                                      child: Icon(Icons.play_circle_outline),
                                    ),
                              title: Text(
                                item['title'] as String? ?? 'Portfolio work',
                              ),
                              subtitle: description.isEmpty
                                  ? Text(type.toUpperCase())
                                  : Text(type.toUpperCase() + ' • ' + description),
                            ),
                          );
                        }),
                      ],
                    ),
    );
  }
}


class ImageReviewStatusScreen extends StatefulWidget {
  const ImageReviewStatusScreen({super.key});
  @override
  State<ImageReviewStatusScreen> createState() => _ImageReviewStatusScreenState();
}

class _ImageReviewStatusScreenState extends State<ImageReviewStatusScreen> {
  final _api = ApiService();
  final _storage = AuthStorage();
  List<Map<String, dynamic>> _reviews = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final token = await _storage.readToken();
      if (token == null) throw ApiException('Session expire ho gaya. Login karein.');
      _reviews = await _api.getMyImageReviews(token);
    } catch (e) {
      _error = e is ApiException ? e.message : 'Image review status load nahi hua.';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _addApprovedImage(Map<String, dynamic> review) async {
    final mediaUrl = review['media_url']?.toString() ?? '';
    final reviewId = review['id']?.toString() ?? '';
    if (mediaUrl.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Approved image URL abhi available nahi hai.')),
      );
      return;
    }

    try {
      final token = await _storage.readToken();
      if (token == null) throw ApiException('Session expire ho gaya. Login karein.');
      final existingItems = await _api.getMyPortfolio(token);
      if (existingItems.any((item) => item['media_url'] == mediaUrl)) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Yeh approved photo pehle se portfolio mein hai.')),
        );
        return;
      }

      final titleController = TextEditingController(text: 'Approved portfolio photo');
      final title = await showDialog<String?>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Add approved photo'),
          content: TextField(
            controller: titleController,
            autofocus: true,
            maxLength: 160,
            decoration: const InputDecoration(labelText: 'Portfolio title'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('CANCEL'),
            ),
            FilledButton(
              onPressed: () {
                final value = titleController.text.trim();
                if (value.length >= 2) Navigator.pop(dialogContext, value);
              },
              child: const Text('ADD TO PORTFOLIO'),
            ),
          ],
        ),
      );
      titleController.dispose();
      if (title == null || !mounted) return;

      await _api.addPortfolioItem(
        token: token,
        title: title,
        mediaType: 'photo',
        mediaUrl: mediaUrl,
        description: 'Approved image review #$reviewId',
        isPublic: true,
      );
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Approved photo portfolio mein add ho gayi.')),
      );
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Photo portfolio mein add nahi ho paayi. Dobara try karein.')),
      );
    }
  }

  Future<void> _appeal(Map<String, dynamic> review) async {
    final controller = TextEditingController();
    final reason = await showDialog<String?>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Appeal image decision'),
        content: TextField(
          controller: controller, autofocus: true, maxLines: 4, maxLength: 1000,
          decoration: const InputDecoration(
            labelText: 'Explain why this image should be reconsidered',
            hintText: 'At least 10 characters'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext),
            child: const Text('CANCEL')),
          FilledButton(onPressed: () {
            final value = controller.text.trim();
            if (value.length >= 10) Navigator.pop(dialogContext, value);
          }, child: const Text('SUBMIT APPEAL')),
        ],
      ),
    );
    controller.dispose();
    if (reason == null || !mounted) return;
    try {
      final token = await _storage.readToken();
      if (token == null) throw ApiException('Session expire ho gaya. Login karein.');
      await _api.appealImageReview(
        token: token, reviewId: review['id'] as int, reason: reason);
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Appeal admin review ke liye bhej di gayi.')));
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Image Review & Appeals')),
    body: _loading
      ? const Center(child: CircularProgressIndicator())
      : _error != null
        ? Center(child: Text(_error!))
        : _reviews.isEmpty
          ? const Center(child: Text('Abhi koi image review pending nahi hai.'))
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: _reviews.map((review) {
                  final status = review['status']?.toString() ?? 'unknown';
                  final categories = (review['detected_categories'] as List? ?? [])
                      .map((e) => e.toString()).join(', ');
                  return Card(child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Image #${review['id']} • ${status.replaceAll('_', ' ')}'),
                      if (categories.isNotEmpty) Text('Detected: $categories'),
                      if ((review['review_note'] as String? ?? '').isNotEmpty)
                        Text('Admin note: ${review['review_note']}'),
                      if (review['appeal_status'] != null)
                        Text('Appeal: ${review['appeal_status']}'),
                      if ((review['appeal_review_note'] as String? ?? '').isNotEmpty)
                        Text('Appeal note: ${review['appeal_review_note']}'),
                      if (status == 'rejected' && review['appeal_status'] == null)
                        OutlinedButton(
                          onPressed: () => _appeal(review),
                          child: const Text('APPEAL THIS DECISION')),
                      if (status == 'approved') ...[
                        const Text('Your image has passed review. Add it to your public artist portfolio.'),
                        const SizedBox(height: 8),
                        FilledButton.icon(
                          onPressed: () => _addApprovedImage(review),
                          icon: const Icon(Icons.add_photo_alternate_outlined),
                          label: const Text('ADD TO PORTFOLIO'),
                        ),
                      ],
                    ]),
                  ));
                }).toList(),
              ),
            ),
  );
}

class AddPortfolioItemScreen extends StatefulWidget {
  const AddPortfolioItemScreen({super.key});

  @override
  State<AddPortfolioItemScreen> createState() => _AddPortfolioItemScreenState();
}

class _AddPortfolioItemScreenState extends State<AddPortfolioItemScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _url = TextEditingController();
  final _description = TextEditingController();
  final _api = ApiService();
  final _storage = AuthStorage();
  final _picker = ImagePicker();
  XFile? _selectedImage;
  String _type = 'photo';
  bool _public = true;
  bool _saving = false;

  Future<void> _chooseImage() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 90,
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedImage = picked;
        _type = 'photo';
      });
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _url.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final token = await _storage.readToken();
      if (token == null) throw ApiException('Session nahi mila. Dobara login karein.');
      var mediaUrl = _url.text.trim();
      if (_selectedImage != null) {
        final uploaded = await _api.uploadPortfolioImage(
          token: token,
          filePath: _selectedImage!.path,
        );
        if (uploaded['status'] == 'pending_review') {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text(
              'Photo private review mein bhej di gayi hai. Approval ke baad status dekh sakte hain.')),
          );
          Navigator.pop(context, true);
          return;
        }
        mediaUrl = uploaded['media_url'] as String;
      }
      await _api.addPortfolioItem(
        token: token,
        title: _title.text,
        mediaType: _type,
        mediaUrl: mediaUrl,
        description: _description.text,
        isPublic: _public,
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Add Portfolio Work')),
    body: Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _FrostedPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.auto_awesome_rounded, color: Color(0xFFFFA4D9)),
                    SizedBox(width: 10),
                    Expanded(child: Text('Showcase your talent',
                      style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700))),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Photo gallery se upload kar sakte hain (JPEG, PNG, WEBP; max 8 MB). Video aur showreel ke liye abhi link use karein.',
                  style: TextStyle(color: Colors.white70, height: 1.4),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _FrostedPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _AuthLabel('Work Title'),
                TextFormField(
                  controller: _title,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(labelText: 'Title *'),
                  validator: (v) => v == null || v.trim().length < 2
                    ? 'Title kam se kam 2 characters ka ho' : null,
                ),
                const SizedBox(height: 14),
                const _AuthLabel('Media Type'),
                DropdownButtonFormField<String>(
                  value: _type,
                  dropdownColor: const Color(0xFF292344),
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(labelText: 'Media type'),
                  items: const [
                    DropdownMenuItem(value: 'photo', child: Text('Photo')),
                    DropdownMenuItem(value: 'video', child: Text('Video')),
                    DropdownMenuItem(value: 'showreel', child: Text('Showreel')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() {
                        _type = value;
                        if (value != 'photo') _selectedImage = null;
                      });
                    }
                  },
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: _saving ? null : _chooseImage,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white38),
                    backgroundColor: Colors.white.withValues(alpha: .06),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  ),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: Text(_selectedImage == null ? 'CHOOSE PHOTO FROM GALLERY' : 'CHANGE SELECTED PHOTO'),
                ),
                if (_selectedImage != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text('Selected: ${_selectedImage!.name}', maxLines: 2,
                      overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFFFFA4D9))),
                  ),
                const SizedBox(height: 14),
                const _AuthLabel('Media Link'),
                TextFormField(
                  controller: _url,
                  style: const TextStyle(color: Colors.white),
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(labelText: 'Media URL (optional if photo selected)'),
                  validator: (v) {
                    if (_selectedImage != null && (v ?? '').trim().isEmpty) return null;
                    final uri = Uri.tryParse((v ?? '').trim());
                    if (uri == null || !uri.hasScheme ||
                        (uri.scheme != 'https' && uri.scheme != 'http') ||
                        uri.host.isEmpty) {
                      return 'Valid http/https link likhein';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                const _AuthLabel('Description'),
                TextFormField(
                  controller: _description,
                  style: const TextStyle(color: Colors.white),
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Description (optional)'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _FrostedPanel(
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeColor: const Color(0xFFFF8BCF),
              title: const Text('Public portfolio item', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
              subtitle: const Text('Public item artist discovery mein dikhaya ja sakta hai.',
                style: TextStyle(color: Colors.white70)),
              value: _public,
              onChanged: (value) => setState(() => _public = value),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 54,
            child: FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.cloud_upload_outlined),
              label: Text(_saving ? 'SAVING...' : 'SAVE PORTFOLIO ITEM'),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    ),
  );
}

class ArtistAvailabilityScreen extends StatefulWidget {
  const ArtistAvailabilityScreen({super.key});

  @override
  State<ArtistAvailabilityScreen> createState() => _ArtistAvailabilityScreenState();
}

class _ArtistAvailabilityScreenState extends State<ArtistAvailabilityScreen> {
  final _api = ApiService();
  final _storage = AuthStorage();
  final _note = TextEditingController();
  DateTime _selectedDate = DateTime.now();
  String _status = 'available';
  bool _loading = true;
  bool _saving = false;
  String? _error;
  List<Map<String, dynamic>> _entries = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  Future<String> _token() async {
    final token = await _storage.readToken();
    if (token == null) throw ApiException('Session nahi mila. Dobara login karein.');
    return token;
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final rows = await _api.getArtistAvailability(await _token());
      if (!mounted) return;
      setState(() => _entries = rows);
    } catch (e) {
      if (mounted) setState(() => _error = e is ApiException ? e.message : 'Availability load nahi ho paayi.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _chooseDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate.isBefore(DateTime.now())
          ? DateTime.now() : _selectedDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 366)),
    );
    if (picked != null && mounted) setState(() => _selectedDate = picked);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await _api.setArtistAvailability(
        token: await _token(),
        date: _dateKey(_selectedDate),
        status: _status,
        note: _note.text,
      );
      _note.clear();
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Availability save ho gayi.')),
      );
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete(Map<String, dynamic> item) async {
    try {
      await _api.deleteArtistAvailability(
        token: await _token(), availabilityId: item['id'] as int,
      );
      await _load();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('My Availability Calendar'),
      actions: [
        IconButton(
          tooltip: 'Refresh availability',
          onPressed: _loading ? null : _load,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    body: JarvisGlassBackdrop(
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                JarvisGlassCard(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.event_available_rounded, color: Color(0xFFD8C5FF)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Set your availability',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Casting teams ko batayein ki aap kis din available hain ya busy. '
                        'Aapki dates private rahengi jab tak availability sharing feature enable na ho.',
                        style: TextStyle(color: Colors.white70, height: 1.4),
                      ),
                      const SizedBox(height: 16),
                      OutlinedButton.icon(
                        onPressed: _chooseDate,
                        icon: const Icon(Icons.calendar_today_rounded),
                        label: Text(_dateKey(_selectedDate)),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: _status,
                        decoration: const InputDecoration(labelText: 'Availability status'),
                        items: const [
                          DropdownMenuItem(value: 'available', child: Text('Available')),
                          DropdownMenuItem(value: 'unavailable', child: Text('Busy / Unavailable')),
                        ],
                        onChanged: (value) {
                          if (value != null) setState(() => _status = value);
                        },
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _note,
                        maxLength: 500,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Note (optional)',
                          hintText: 'e.g. Morning only',
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _saving ? null : _save,
                          icon: _saving
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.save_outlined),
                          label: Text(_saving ? 'SAVING...' : 'SAVE DATE'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: Text('Saved dates', style: Theme.of(context).textTheme.titleLarge),
                    ),
                    JarvisGlassCard(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      child: Text('${_entries.length} dates'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_error != null)
                  JarvisGlassCard(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        const Icon(Icons.cloud_off_outlined, color: Colors.orangeAccent),
                        const SizedBox(width: 10),
                        Expanded(child: Text(_error!)),
                        IconButton(
                          tooltip: 'Retry',
                          onPressed: _load,
                          icon: const Icon(Icons.refresh_rounded),
                        ),
                      ],
                    ),
                  ),
                if (_entries.isEmpty && _error == null)
                  const JarvisGlassCard(
                    padding: EdgeInsets.all(22),
                    child: Column(
                      children: [
                        Icon(Icons.calendar_month_outlined, size: 36, color: Color(0xFFD8C5FF)),
                        SizedBox(height: 10),
                        Text('Abhi koi date save nahi hai.'),
                      ],
                    ),
                  ),
                ..._entries.map((item) {
                  final available = item['status'] == 'available';
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: JarvisGlassCard(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      child: ListTile(
                        leading: Icon(
                          available ? Icons.event_available : Icons.event_busy,
                          color: available ? Colors.green : Colors.orange,
                        ),
                        title: Text(item['available_date'] as String? ?? ''),
                        subtitle: Text(
                          (available ? 'Available' : 'Busy / Unavailable') +
                          ((item['note'] as String?)?.isNotEmpty == true ? '\n${item['note']}' : ''),
                        ),
                        isThreeLine: (item['note'] as String?)?.isNotEmpty == true,
                        trailing: IconButton(
                          tooltip: 'Remove date',
                          onPressed: () => _delete(item),
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
    ),
  );
}

