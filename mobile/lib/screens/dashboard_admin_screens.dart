part of '../main.dart';

class RoleDashboard extends StatefulWidget {
  const RoleDashboard({super.key, required this.user});
  final Map<String, dynamic> user;
  @override
  State<RoleDashboard> createState() => _RoleDashboardState();
}

class _RoleDashboardState extends State<RoleDashboard> {
  bool _isAdmin = false;
  int _unreadNotifications = 0;

  @override
  void initState() {
    super.initState();
    _currentUserIsArtist = widget.user['role'] == 'artist';
    if (_pendingNotificationTap) {
      _pendingNotificationTap = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          final pendingId = _pendingNotificationId;
          _pendingNotificationId = null;
          jarvisNavigatorKey.currentState?.push(MaterialPageRoute(
            builder: (_) => NotificationScreen(
              isArtist: _currentUserIsArtist,
              notificationId: pendingId,
            ),
          ));
        }
      });
    }
    _checkAdmin();
    _loadUnreadNotifications();
  }

  Future<void> _loadUnreadNotifications() async {
    final token = await AuthStorage().readToken();
    if (token == null) return;
    try {
      final count = await ApiService().getUnreadNotificationCount(token);
      if (mounted) setState(() => _unreadNotifications = count);
    } on ApiException {
      // Keep the dashboard usable if notifications are temporarily unavailable.
    }
  }

  Future<void> _openNotifications() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => NotificationScreen(isArtist: widget.user['role'] == 'artist')));
    await _loadUnreadNotifications();
  }

  Future<void> _checkAdmin() async {
    final token = await AuthStorage().readToken();
    if (token == null) return;
    final allowed = await ApiService().isAdmin(token);
    if (!mounted || !allowed) return;
    setState(() => _isAdmin = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_isAdmin) return const AdminDashboardScreen();

    final role = widget.user['role'] as String? ?? 'user';
    final isArtist = role == 'artist';
    final name = widget.user['full_name'] as String? ?? 'Member';
    return Scaffold(
      appBar: AppBar(
        title: Text(isArtist ? 'Artist Dashboard' : 'Hirer Dashboard'),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            onPressed: _openNotifications,
            icon: Stack(clipBehavior: Clip.none, children: [
              const Icon(Icons.notifications_none),
              if (_unreadNotifications > 0) Positioned(right: -2, top: -2, child: Container(width: 9, height: 9, decoration: BoxDecoration(color: Theme.of(context).colorScheme.error, shape: BoxShape.circle))),
            ]),
          ),
          IconButton(
            tooltip: 'Logout',
            onPressed: () async {
              await PushNotificationService.instance.stop();
              _currentUserIsArtist = null;
              _pendingNotificationTap = false;
              _pendingNotificationId = null;
              await AuthStorage().clearToken();
              if (!context.mounted) return;
              Navigator.pushAndRemoveUntil(context,
                MaterialPageRoute(builder: (_) => const WelcomeScreen()), (_) => false);
            },
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _FrostedPanel(
            child: Row(
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      colors: [Color(0xFFB86BFF), Color(0xFF6657FF)],
                    ),
                    border: Border.all(color: Colors.white38),
                  ),
                  child: Icon(
                    isArtist ? Icons.person : Icons.business_center_outlined,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('NAMASTE',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: const Color(0xFFFFA5DA),
                          letterSpacing: 1.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(name,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Colors.white, fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(isArtist ? 'Artist workspace' : 'Hirer workspace',
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.auto_awesome, color: Color(0xFFFFA5DA)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            isArtist
              ? 'Apni talent profile ko taiyar karein aur naye opportunities dekhein.'
              : 'Artists discover karein aur apne casting projects manage karein.',
            style: const TextStyle(color: Colors.white70, height: 1.4),
          ),
          const SizedBox(height: 20),
          _DashboardTile(
            icon: Icons.person_outline,
            title: isArtist ? 'My Artist Profile' : 'Organization Profile',
            subtitle: 'Profile details aur information',
            onTap: () => Navigator.push(context, MaterialPageRoute(
              builder: (_) => ProfileScreen(isArtist: isArtist))),
          ),
          _DashboardTile(
            icon: Icons.account_balance_wallet_outlined,
            title: 'My Wallet',
            subtitle: 'Balance aur transaction history dekhein',
            onTap: () => Navigator.push(context, MaterialPageRoute(
              builder: (_) => const WalletScreen())),
          ),
          _DashboardTile(
            icon: isArtist ? Icons.video_library_outlined : Icons.post_add,
            title: isArtist ? 'My Portfolio' : 'Post a Casting Project',
            subtitle: isArtist ? 'Photos, videos aur showreel manage karein' : 'Naye artists ke liye project publish karein',
            onTap: isArtist
              ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PortfolioScreen()))
              : () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CastingProjectsScreen(isArtist: false))),
          ),
          if (isArtist)
            _DashboardTile(
              icon: Icons.fact_check_outlined,
              title: 'Image Review & Appeals',
              subtitle: 'Flagged portfolio photos ka status aur appeal',
              onTap: () => Navigator.push(context, MaterialPageRoute(
                builder: (_) => const ImageReviewStatusScreen())),
            ),
          _DashboardTile(
            icon: isArtist ? Icons.work_outline : Icons.search,
            title: isArtist ? 'Casting Opportunities' : 'Find Artists',
            subtitle: isArtist ? 'Relevant projects aur auditions dekhein' : 'Talent categories mein artists search karein',
            onTap: isArtist
              ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CastingProjectsScreen(isArtist: true)))
              : () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PublicArtistPortfolioScreen())),
          ),
          if (isArtist)
            _DashboardTile(
              icon: Icons.assignment_outlined,
              title: 'My Applications',
              subtitle: 'Apne submitted applications ka status dekhein',
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MyApplicationsScreen())),
            ),
          _DashboardTile(
            icon: Icons.auto_awesome,
            title: 'JARVIS AI Assistant',
            subtitle: isArtist
              ? 'Smart casting matches aur profile improvement tips'
              : 'AI profile guidance aur artist match insights',
            onTap: () => Navigator.push(context, MaterialPageRoute(
              builder: (_) => AiAssistantScreen(isArtist: isArtist))),
          ),
          JarvisGlassCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(Icons.shield_outlined, color: Color(0xFFD8C5FF)),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Secure Casting Communication',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Chat sirf project application ke andar available hai. Private contact details share na karein.',
                        softWrap: true,
                        style: TextStyle(color: Colors.white70, height: 1.35),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AiAssistantScreen extends StatefulWidget {
  const AiAssistantScreen({
    super.key,
    required this.isArtist,
    this.api,
    this.storage,
  });
  final bool isArtist;
  final ApiService? api;
  final AuthStorage? storage;
  @override
  State<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends State<AiAssistantScreen> {
  late final ApiService _api = widget.api ?? ApiService();
  late final AuthStorage _storage = widget.storage ?? AuthStorage();
  final _auditionBrief = TextEditingController();
  bool _loading = true;
  bool _preparingAudition = false;
  String? _error;
  String? _recommendationError;
  String? _auditionError;
  String _auditionFormat = 'online';
  int _durationMinutes = 10;
  List<String> _tips = [];
  List<Map<String, dynamic>> _recommendations = [];
  Map<String, dynamic>? _auditionPlan;
  final Set<String> _checkedAuditionItems = <String>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _auditionBrief.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
      _recommendationError = null;
    });
    try {
      final token = await _storage.readToken();
      if (token == null) {
        throw ApiException('Session expire ho gaya. Dobara login karein.');
      }
      final coach = await _api.getAiProfileCoaching(token);
      final rawTips = coach['tips'];
      final tips = rawTips is List
          ? rawTips.whereType<String>().map((e) => e.trim()).where((e) => e.isNotEmpty).toList()
          : <String>[];
      var recommendations = <Map<String, dynamic>>[];
      String? recommendationError;
      if (widget.isArtist) {
        try {
          recommendations = await _api.getAiRecommendations(token);
        } on ApiException {
          recommendationError = 'Recommendations temporarily unavailable. Local profile tips are still available.';
        }
      }
      if (!mounted) return;
      setState(() {
        _tips = tips;
        _recommendations = recommendations;
        _recommendationError = recommendationError;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() { _error = e.message; _loading = false; });
    } catch (_) {
      if (mounted) setState(() {
        _error = 'AI Assistant abhi load nahi ho paaya. Internet connection check karke dobara try karein.';
        _loading = false;
      });
    }
  }

  Widget _errorState() => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: JarvisGlassCard(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined, size: 38),
            const SizedBox(height: 12),
            const Text('AI Assistant load nahi ho paaya',
              style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(_error ?? 'Please try again.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    ),
  );

  Future<void> _prepareAudition() async {
    if (_preparingAudition) return;
    setState(() { _preparingAudition = true; _auditionError = null; _auditionPlan = null; });
    try {
      final token = await _storage.readToken();
      if (token == null) throw ApiException('Please login again.');
      final result = await _api.prepareAiAudition(
        token,
        auditionBrief: _auditionBrief.text,
        auditionFormat: _auditionFormat,
        durationMinutes: _durationMinutes,
      );
      if (!mounted) return;
      setState(() {
        _auditionPlan = result;
        _checkedAuditionItems.clear();
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _auditionError = e.message);
    } catch (_) {
      if (mounted) setState(() => _auditionError = 'Audition plan abhi generate nahi ho paaya.');
    } finally {
      if (mounted) setState(() => _preparingAudition = false);
    }
  }

  Widget _auditionPlanView() {
    final plan = _auditionPlan!;
    final focusTips = (plan['focus_tips'] as List? ?? []).map((e) => e.toString());
    final checklist = (plan['checklist'] as List? ?? []).map((e) => e.toString());
    final practicePlan = (plan['practice_plan'] as List? ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Your preparation plan', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            ...focusTips.map((tip) => ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.lightbulb_outline),
              title: Text(tip),
            )),
            const Divider(),
            Text('Practice schedule', style: Theme.of(context).textTheme.titleMedium),
            ...practicePlan.map((stage) => ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(stage['stage']?.toString() ?? 'Practice'),
              trailing: Text('${stage['minutes'] ?? 0} min'),
            )),
            const Divider(),
            Text('Audition checklist', style: Theme.of(context).textTheme.titleMedium),
            ...checklist.map((item) => CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _checkedAuditionItems.contains(item),
              onChanged: (checked) => setState(() {
                if (checked == true) {
                  _checkedAuditionItems.add(item);
                } else {
                  _checkedAuditionItems.remove(item);
                }
              }),
              title: Text(item),
              controlAffinity: ListTileControlAffinity.leading,
            )),
            if (plan['notice'] is String) ...[
              const SizedBox(height: 8),
              Text(plan['notice'].toString(), style: Theme.of(context).textTheme.bodySmall),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('JARVIS AI Assistant')),
    body: _loading
      ? const Center(child: CircularProgressIndicator())
      : _error != null
        ? _errorState()
        : RefreshIndicator(
            onRefresh: _load,
            child: ListView(padding: const EdgeInsets.all(16), children: [
              const Card(child: ListTile(
                leading: Icon(Icons.auto_awesome),
                title: Text('JARVIS AI Insights'),
                subtitle: Text('Smart recommendations to support your decisions. You remain in control.'),
              )),
              Text('Profile Improvement Tips',
                style: Theme.of(context).textTheme.titleLarge),
              ..._tips.map((tip) => Card(child: ListTile(
                leading: const Icon(Icons.lightbulb_outline),
                title: Text(tip),
              ))),
              if (widget.isArtist) ...[
                const SizedBox(height: 12),
                Text('Recommended Casting',
                  style: Theme.of(context).textTheme.titleLarge),
                if (_recommendationError != null)
                  Card(child: ListTile(
                    leading: const Icon(Icons.info_outline),
                    title: Text(_recommendationError!),
                  )),
                if (_recommendations.isEmpty && _recommendationError == null)
                  const Card(child: ListTile(
                    title: Text('No matching open casting projects yet.'),
                    subtitle: Text('Complete your profile and check again later.'),
                  )),
                ..._recommendations.map((item) {
                  final project = Map<String, dynamic>.from(item['project'] as Map);
                  final score = item['match_score'] ?? 0;
                  final reasons = (item['reasons'] as List? ?? []).join(' ');
                  return Card(child: ListTile(
                    leading: CircleAvatar(child: Text('$score')),
                    title: Text(project['title']?.toString() ?? 'Casting'),
                    subtitle: Text('${project['category'] ?? ''} • ${project['city'] ?? ''}\n$reasons'),
                    isThreeLine: true,
                  ));
                }),
                const SizedBox(height: 16),
                Text('AI Audition Preparation',
                  style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                TextField(
                  controller: _auditionBrief,
                  maxLength: 1200,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Audition brief (optional)',
                    hintText: 'Paste the audition requirements or performance brief',
                    border: OutlineInputBorder(),
                  ),
                ),
                DropdownButtonFormField<String>(
                  initialValue: _auditionFormat,
                  decoration: const InputDecoration(labelText: 'Audition format'),
                  items: const [
                    DropdownMenuItem(value: 'online', child: Text('Online')),
                    DropdownMenuItem(value: 'offline', child: Text('In person')),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _auditionFormat = value);
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: _durationMinutes,
                  decoration: const InputDecoration(labelText: 'Practice time'),
                  items: [5, 10, 15, 20, 30].map((minutes) =>
                    DropdownMenuItem(value: minutes, child: Text('$minutes minutes'))
                  ).toList(),
                  onChanged: (value) {
                    if (value != null) setState(() => _durationMinutes = value);
                  },
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _preparingAudition ? null : _prepareAudition,
                  icon: _preparingAudition
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.auto_awesome),
                  label: Text(_preparingAudition ? 'Preparing...' : 'Prepare audition plan'),
                ),
                if (_auditionError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(_auditionError!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  ),
                if (_auditionPlan != null) ...[
                  const SizedBox(height: 12),
                  _auditionPlanView(),
                ],
              ],
              const SizedBox(height: 12),
              const Text('AI matching is advisory only. Scores are suggestions, not guarantees or automatic selection decisions. Audition preparation is a practice aid, not a performance assessment.'),
            ]),
          ),
  );
}


class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});
  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final _api = ApiService();
  final _storage = AuthStorage();
  Map<String, dynamic> _overview = {};
  List<Map<String, dynamic>> _reports = [];
  List<Map<String, dynamic>> _castingReviewReports = [];
  List<Map<String, dynamic>> _photoVerifications = [];
  List<Map<String, dynamic>> _imageReviews = [];
  List<Map<String, dynamic>> _managedUsers = [];
  List<Map<String, dynamic>> _accountActions = [];
  List<Map<String, dynamic>> _hirerVerifications = [];
  List<Map<String, dynamic>> _projectReports = [];
  bool _trustLoading = true;
  String? _hirerVerificationError;
  String? _projectReportsError;
  String? _castingReviewReportsError;
  bool _loading = true;
  bool _actionBusy = false;
  String? _error;

  Future<String> _token() async {
    final token = await _storage.readToken();
    if (token == null) throw ApiException('Session expire ho gaya. Dobara login karein.');
    return token;
  }

  Map<String, String>? _verificationImageHeaders(String url, String token) {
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

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _loadTrustSafety() async {
    if (mounted) {
      setState(() {
        _trustLoading = true;
        _hirerVerificationError = null;
        _projectReportsError = null;
        _castingReviewReportsError = null;
      });
    }
    try {
      final token = await _token();
      // Load each moderation queue independently. A single unavailable endpoint
      // must not hide the other Trust & Safety queues.
      try {
        final rows = await _api.getAdminHirerVerifications(token);
        if (mounted) setState(() => _hirerVerifications = rows);
      } catch (_) {
        if (mounted) setState(() => _hirerVerificationError = 'Hirer verification queue unavailable.');
      }
      try {
        final rows = await _api.getAdminCastingProjectReports(token);
        if (mounted) setState(() => _projectReports = rows);
      } catch (_) {
        if (mounted) setState(() => _projectReportsError = 'Casting project reports unavailable.');
      }
      try {
        final rows = await _api.getAdminCastingReviewReports(token);
        if (mounted) setState(() => _castingReviewReports = rows);
      } catch (_) {
        if (mounted) setState(() => _castingReviewReportsError = 'Casting review reports unavailable.');
      }
    } catch (e) {
      final message = e is ApiException ? e.message : 'Trust safety review load nahi hua.';
      if (mounted) setState(() {
        _hirerVerificationError = message;
        _projectReportsError = message;
        _castingReviewReportsError = message;
      });
    } finally {
      if (mounted) setState(() => _trustLoading = false);
    }
  }

  Future<void> _reviewTrustItem({required int id, required bool verification, required String decision}) async {
    if (_actionBusy) return;
    final noteController = TextEditingController();
    final note = await showDialog<String?>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(verification
          ? (decision == 'approved' ? 'Approve hirer organization' : 'Reject hirer verification')
          : (decision == 'resolved' ? 'Resolve project report' : 'Dismiss project report')),
        content: TextField(
          controller: noteController, maxLength: 500, maxLines: 3,
          decoration: const InputDecoration(labelText: 'Admin review note (optional)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('CANCEL')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, noteController.text.trim()), child: const Text('CONFIRM')),
        ],
      ),
    );
    noteController.dispose();
    if (note == null || !mounted) return;
    setState(() => _actionBusy = true);
    try {
      if (verification) {
        await _api.reviewAdminHirerVerification(
          token: await _token(), verificationId: id, decision: decision, reviewNote: note);
      } else {
        await _api.reviewAdminCastingProjectReport(
          token: await _token(), reportId: id, decision: decision, reviewNote: note);
      }
      await _loadTrustSafety();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  Future<void> _load() async {
    _loadTrustSafety();
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final token = await _token();
      final results = await Future.wait<dynamic>([
        _api.getAdminOverview(token),
        _api.getAdminMessageReports(token),
        _api.getPendingPhotoVerifications(token),
        _api.getAdminImageReviews(token, status: 'all'),
        _api.getAdminUsers(token),
        _api.getAdminAccountActions(token),
        _api.getAdminCastingReviewReports(token),
      ]);
      final overview = results[0] as Map<String, dynamic>;
      final reports = results[1] as List<Map<String, dynamic>>;
      final photoVerifications = results[2] as List<Map<String, dynamic>>;
      final imageReviews = results[3] as List<Map<String, dynamic>>;
      final managedUsers = results[4] as List<Map<String, dynamic>>;
      final accountActions = results[5] as List<Map<String, dynamic>>;
      final castingReviewReports = results[6] as List<Map<String, dynamic>>;
      if (!mounted) return;
      setState(() {
        _overview = overview;
        _reports = reports;
        _castingReviewReports = castingReviewReports;
        _photoVerifications = photoVerifications;
        _imageReviews = imageReviews.where((row) => row['status'] == 'pending' || row['status'] == 'appeal_pending').toList();
        _managedUsers = managedUsers;
        _accountActions = accountActions;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : 'Admin dashboard load nahi hua.';
        _loading = false;
      });
    }
  }

  Future<void> _review(Map<String, dynamic> report, String decision) async {
    if (_actionBusy) return;
    setState(() => _actionBusy = true);
    try {
      await _api.reviewAdminMessageReport(
        token: await _token(), reportId: report['id'] as int, decision: decision);
      await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(decision == 'reviewed' ? 'Report reviewed mark ho gayi.' : 'Report dismiss kar di gayi.')));
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  Future<void> _decideCastingReviewReport(
    Map<String, dynamic> report,
    String decision,
  ) async {
    if (_actionBusy) return;
    final noteController = TextEditingController();
    final note = await showDialog<String?>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(decision == 'hide' ? 'Hide casting review' : 'Dismiss review report'),
        content: TextField(
          controller: noteController,
          maxLength: 500,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Admin note (optional)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('CANCEL'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, noteController.text.trim()),
            child: const Text('CONFIRM'),
          ),
        ],
      ),
    );
    noteController.dispose();
    if (note == null || !mounted) return;
    setState(() => _actionBusy = true);
    try {
      await _api.decideAdminCastingReviewReport(
        token: await _token(),
        reportId: report['id'] as int,
        decision: decision,
        adminNote: note,
      );
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(decision == 'hide'
            ? 'Casting review public profile se hide kar di gayi.'
            : 'Review report dismiss kar di gayi.'),
        ));
      }
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  Future<void> _reviewImage(Map<String, dynamic> review, String decision) async {
    if (_actionBusy) return;
    final noteController = TextEditingController();
    final note = await showDialog<String?>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(decision == 'approved' ? 'Approve portfolio image' : 'Reject portfolio image'),
        content: TextField(
          controller: noteController, maxLength: 500, maxLines: 3,
          decoration: const InputDecoration(labelText: 'Review note (optional)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext),
            child: const Text('CANCEL')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, noteController.text.trim()),
            child: const Text('CONFIRM')),
        ],
      ),
    );
    noteController.dispose();
    if (note == null || !mounted) return;
    setState(() => _actionBusy = true);
    try {
      await _api.reviewAdminImage(
        token: await _token(), reviewId: review['id'] as int,
        decision: decision, reviewNote: note);
      await _load();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  Widget _quarantinedImage(Map<String, dynamic> review) {
    final relative = review['image_url']?.toString() ?? '';
    if (relative.isEmpty) return const SizedBox.shrink();
    final url = Uri.parse(ApiService.baseUrl).resolve(relative).toString();
    return FutureBuilder<String>(
      future: _token(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const SizedBox(height: 120,
          child: Center(child: CircularProgressIndicator()));
        return Image.network(
          url,
          headers: _verificationImageHeaders(url, snapshot.data!),
          height: 180, width: double.infinity, fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => const Text('Quarantined image load nahi hui.'),
        );
      },
    );
  }

  Future<void> _reviewPhoto(
    Map<String, dynamic> verification,
    String decision,
  ) async {
    if (_actionBusy) return;
    final noteController = TextEditingController();
    final note = await showDialog<String?>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(decision == 'approved' ? 'Approve photo verification' : 'Reject photo verification'),
        content: TextField(
          controller: noteController,
          maxLength: 500,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Review note (optional)',
            hintText: 'Reason ya short note',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('CANCEL'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, noteController.text.trim()),
            child: const Text('CONFIRM'),
          ),
        ],
      ),
    );
    noteController.dispose();
    if (note == null || !mounted) return;

    setState(() => _actionBusy = true);
    try {
      await _api.reviewPhotoVerification(
        token: await _token(),
        verificationId: verification['id'] as int,
        decision: decision,
        reviewNote: note,
      );
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(decision == 'approved'
            ? 'Photo verification approve ho gayi.'
            : 'Photo verification reject ho gayi.'),
        ));
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  Widget _verificationImage(String label, String? url) {
    if (url == null || url.isEmpty) {
      return Expanded(child: Text('$label URL unavailable'));
    }
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 6),
          FutureBuilder<String>(
            future: _token(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const SizedBox(
                  height: 150,
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (!snapshot.hasData) {
                return Container(
                  height: 150,
                  alignment: Alignment.center,
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  child: const Text('Session unavailable'),
                );
              }
              return ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.network(
                  url,
                  headers: _verificationImageHeaders(url, snapshot.data!),
                  height: 150,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    height: 150,
                    alignment: Alignment.center,
                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                    child: const Text('Image load nahi hui'),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _openUserDetails(Map<String, dynamic> user) async {
    try {
      final details = await _api.getAdminUserDetails(
        await _token(), user['id'] as int);
      if (!mounted) return;
      await Navigator.push(context, MaterialPageRoute(
        builder: (_) => AdminUserDetailsScreen(details: details)));
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _changeAccountStatus(
    Map<String, dynamic> user,
    bool activate,
  ) async {
    if (_actionBusy) return;
    final reasonController = TextEditingController();
    final reason = await showDialog<String?>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(activate ? 'Reactivate account' : 'Suspend account'),
        content: TextField(
          controller: reasonController,
          autofocus: true,
          maxLength: 500,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Reason (required)',
            hintText: 'Kam se kam 3 characters',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('CANCEL'),
          ),
          FilledButton(
            onPressed: () {
              final value = reasonController.text.trim();
              if (value.length >= 3) Navigator.pop(dialogContext, value);
            },
            child: const Text('CONFIRM'),
          ),
        ],
      ),
    );
    reasonController.dispose();
    if (reason == null || !mounted) return;
    setState(() => _actionBusy = true);
    try {
      await _api.setAdminUserStatus(
        token: await _token(),
        userId: user['id'] as int,
        isActive: activate,
        reason: reason,
      );
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(activate ? 'Account reactivate ho gaya.' : 'Account suspend ho gaya.'),
        ));
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  Future<void> _logout() async {
    await PushNotificationService.instance.stop();
    await _storage.clearToken();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(context,
      MaterialPageRoute(builder: (_) => const WelcomeScreen()), (_) => false);
  }

  Widget _stat(String label, dynamic value, IconData icon) => Expanded(
    child: Card(child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 22),
        const SizedBox(height: 10),
        Text('$value', style: Theme.of(context).textTheme.headlineSmall),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ]),
    )),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('JARVIS Admin Control'),
      actions: [
        IconButton(onPressed: _load, tooltip: 'Refresh', icon: const Icon(Icons.refresh)),
        IconButton(onPressed: _logout, tooltip: 'Logout', icon: const Icon(Icons.logout)),
      ],
    ),
    body: JarvisGlassBackdrop(
      child: _loading
      ? const Center(child: CircularProgressIndicator())
      : _error != null
        ? Center(child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(onPressed: _load, child: const Text('RETRY')),
            ]),
          ))
        : RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                JarvisGlassCard(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: const Color(0x3327D7C4),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: const Icon(Icons.admin_panel_settings_outlined, size: 26),
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Admin workspace',
                              style: Theme.of(context).textTheme.titleLarge),
                            const SizedBox(height: 3),
                            Text('Platform health, safety reviews aur account controls',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white70)),
                          ],
                        ),
                      ),
                      const Icon(Icons.shield_outlined, color: Color(0xFF9BE7D9)),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text('Platform Overview', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                Row(children: [
                  _stat('Total users', _overview['total_users'] ?? 0, Icons.people_outline),
                  _stat('Artists', _overview['artists'] ?? 0, Icons.theater_comedy_outlined),
                ]),
                Row(children: [
                  _stat('Hirers', _overview['hirers'] ?? 0, Icons.business_outlined),
                  _stat('Active', _overview['active_users'] ?? 0, Icons.verified_user_outlined),
                ]),
                Row(children: [
                  _stat('Pending reports', _overview['pending_message_reports'] ?? 0, Icons.flag_outlined),
                  _stat('Photo checks', _overview['pending_photo_verifications'] ?? 0, Icons.face_retouching_natural),
                ]),
                const SizedBox(height: 20),
                Text('Pending Message Reports', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                if (_reports.isEmpty)
                  const Card(child: ListTile(
                    leading: Icon(Icons.check_circle_outline),
                    title: Text('No pending reports'),
                    subtitle: Text('Abhi review ke liye koi message report nahi hai.'),
                  )),
                ..._reports.map((report) => Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Report #${report['id']} • ${report['reason']}',
                        style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 6),
                      Text('Project: ${report['project_title']}'),
                      Text('Sender: ${report['sender_name']} • Reported by: ${report['reporter_name']}'),
                      const SizedBox(height: 8),
                      Text('" ${report['message_body']} "'),
                      if ((report['details'] as String? ?? '').isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text('Details: ${report['details']}'),
                      ],
                      const SizedBox(height: 10),
                      Wrap(spacing: 8, children: [
                        OutlinedButton(
                          onPressed: _actionBusy ? null : () => _review(report, 'dismissed'),
                          child: const Text('DISMISS')),
                        FilledButton(
                          onPressed: _actionBusy ? null : () => _review(report, 'reviewed'),
                          child: const Text('MARK REVIEWED')),
                      ]),
                    ]),
                  ),
                )),
                const SizedBox(height: 20),
                Text('Hirer Organization Verification',
                  style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                if (_trustLoading)
                  const JarvisGlassCard(child: ListTile(
                    leading: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                    title: Text('Loading trust and safety reviews...'),
                  ))
                else if (_hirerVerificationError != null)
                  JarvisGlassCard(child: ListTile(
                    leading: const Icon(Icons.warning_amber_outlined),
                    title: const Text('Hirer verification queue unavailable'),
                    subtitle: Text(_hirerVerificationError!),
                    trailing: TextButton(onPressed: _loadTrustSafety, child: const Text('RETRY')),
                  ))
                else if (_hirerVerifications.isEmpty)
                  const JarvisGlassCard(child: ListTile(
                    leading: Icon(Icons.verified_user_outlined),
                    title: Text('No pending hirer verifications'),
                  )),
                ..._hirerVerifications.map((verification) => JarvisGlassCard(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(verification['organization_name']?.toString() ?? 'Organization',
                        style: Theme.of(context).textTheme.titleMedium),
                      Text('${verification['organization_type']} • Hirer #${verification['hirer_user_id']}'),
                      Text(verification['website_url']?.toString() ?? ''),
                      Text('Public reference: ${verification['public_reference'] ?? ''}'),
                      if ((verification['review_note'] as String? ?? '').isNotEmpty)
                        Text('Previous note: ${verification['review_note']}'),
                      const SizedBox(height: 8),
                      Wrap(spacing: 8, children: [
                        OutlinedButton(
                          onPressed: _actionBusy ? null : () => _reviewTrustItem(
                            id: verification['id'] as int, verification: true, decision: 'rejected'),
                          child: const Text('REJECT')),
                        FilledButton(
                          onPressed: _actionBusy ? null : () => _reviewTrustItem(
                            id: verification['id'] as int, verification: true, decision: 'approved'),
                          child: const Text('APPROVE')),
                      ]),
                    ]),
                  ),
                )),
                const SizedBox(height: 20),
                Text('Casting Project Safety Reports',
                  style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                if (_trustLoading)
                  const JarvisGlassCard(child: ListTile(title: Text('Loading project reports...')))
                else if (_projectReportsError != null)
                  JarvisGlassCard(child: ListTile(
                    leading: const Icon(Icons.warning_amber_outlined),
                    title: const Text('Project reports unavailable'),
                    subtitle: Text(_projectReportsError!),
                    trailing: TextButton(onPressed: _loadTrustSafety, child: const Text('RETRY')),
                  ))
                else if (_projectReports.isEmpty)
                  const JarvisGlassCard(child: ListTile(
                    leading: Icon(Icons.flag_outlined),
                    title: Text('No pending casting project reports'),
                  )),
                ..._projectReports.map((report) => JarvisGlassCard(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(report['project_title']?.toString() ?? 'Casting project',
                        style: Theme.of(context).textTheme.titleMedium),
                      Text('Reporter: ${report['reporter_name']} • ${report['reason']}'),
                      if ((report['details'] as String? ?? '').isNotEmpty)
                        Text('Details: ${report['details']}'),
                      const SizedBox(height: 8),
                      Wrap(spacing: 8, children: [
                        OutlinedButton(
                          onPressed: _actionBusy ? null : () => _reviewTrustItem(
                            id: report['id'] as int, verification: false, decision: 'dismissed'),
                          child: const Text('DISMISS')),
                        FilledButton(
                          onPressed: _actionBusy ? null : () => _reviewTrustItem(
                            id: report['id'] as int, verification: false, decision: 'resolved'),
                          child: const Text('RESOLVE')),
                      ]),
                    ]),
                  ),
                )),
                const SizedBox(height: 20),
                Text('Casting Review Reports',
                  style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                if (_trustLoading)
                  const JarvisGlassCard(child: ListTile(title: Text('Loading casting review reports...')))
                else if (_castingReviewReportsError != null)
                  JarvisGlassCard(child: ListTile(
                    leading: const Icon(Icons.warning_amber_outlined),
                    title: const Text('Casting review reports unavailable'),
                    subtitle: Text(_castingReviewReportsError!),
                    trailing: TextButton(onPressed: _loadTrustSafety, child: const Text('RETRY')),
                  ))
                else if (_castingReviewReports.isEmpty)
                  const JarvisGlassCard(child: ListTile(
                    leading: Icon(Icons.rate_review_outlined),
                    title: Text('No pending casting review reports'),
                    subtitle: Text('Reported casting reviews yahan Admin review ke liye aayenge.'),
                  )),
                ..._castingReviewReports.map((report) => JarvisGlassCard(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Review #${report['review_id']} • ${report['reason']}',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 6),
                        Text('Rating: ${report['rating']} / 5 • Reporter #${report['reporter_user_id']}'),
                        if ((report['comment'] as String? ?? '').isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text('"${report['comment']}"'),
                        ],
                        if ((report['details'] as String? ?? '').isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text('Report details: ${report['details']}'),
                        ],
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          children: [
                            OutlinedButton(
                              onPressed: _actionBusy ? null
                                : () => _decideCastingReviewReport(report, 'dismiss'),
                              child: const Text('DISMISS REPORT'),
                            ),
                            FilledButton(
                              onPressed: _actionBusy || report['review_status'] == 'hidden'
                                ? null
                                : () => _decideCastingReviewReport(report, 'hide'),
                              child: const Text('HIDE REVIEW'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                )),
                const SizedBox(height: 20),
                Text('Pending Photo Verifications',
                  style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                if (_photoVerifications.isEmpty)
                  const Card(child: ListTile(
                    leading: Icon(Icons.verified_outlined),
                    title: Text('No pending photo verifications'),
                    subtitle: Text('Abhi koi photo verification review ke liye pending nahi hai.'),
                  )),
                ..._photoVerifications.map((verification) => Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Verification #${verification['id']}',
                          style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 10),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _verificationImage('Profile photo',
                              verification['profile_photo_url'] as String?),
                            const SizedBox(width: 10),
                            _verificationImage('Selfie',
                              verification['selfie_url'] as String?),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          children: [
                            OutlinedButton(
                              onPressed: _actionBusy ? null
                                : () => _reviewPhoto(verification, 'rejected'),
                              child: const Text('REJECT'),
                            ),
                            FilledButton(
                              onPressed: _actionBusy ? null
                                : () => _reviewPhoto(verification, 'approved'),
                              child: const Text('APPROVE'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                )),
                const SizedBox(height: 20),
                Text('Portfolio Image Safety Review',
                  style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                if (_imageReviews.isEmpty)
                  const Card(child: ListTile(
                    leading: Icon(Icons.verified_outlined),
                    title: Text('No pending image reviews'),
                  )),
                ..._imageReviews.map((review) => Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Image #${review['id']} • ${review['status']}',
                        style: Theme.of(context).textTheme.titleMedium),
                      Text('Artist: ${review['artist_name']} • User #${review['owner_user_id']}'),
                      Text('Detected: ${(review['detected_categories'] as List? ?? []).join(', ')}'),
                      if ((review['appeal_reason'] as String? ?? '').isNotEmpty)
                        Text('Artist appeal: ${review['appeal_reason']}'),
                      const SizedBox(height: 8),
                      _quarantinedImage(review),
                      const SizedBox(height: 10),
                      Wrap(spacing: 8, children: [
                        OutlinedButton(
                          onPressed: _actionBusy ? null : () => _reviewImage(review, 'rejected'),
                          child: const Text('REJECT')),
                        FilledButton(
                          onPressed: _actionBusy ? null : () => _reviewImage(review, 'approved'),
                          child: const Text('APPROVE')),
                      ]),
                    ]),
                  ),
                )),
                const SizedBox(height: 20),
                Text('Artist & Hirer Accounts',
                  style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                if (_managedUsers.isEmpty)
                  const Card(child: ListTile(
                    leading: Icon(Icons.people_outline),
                    title: Text('No artist or hirer accounts found'),
                  )),
                ..._managedUsers.map((managedUser) => Card(
                  child: ListTile(
                    title: Text(managedUser['full_name']?.toString() ?? 'Member'),
                    subtitle: Text(
                      '${managedUser['role']} • ID ${managedUser['id']} • '
                      '${managedUser['is_active'] == true ? 'Active' : 'Suspended'}',
                    ),
                    isThreeLine: true,
                    onTap: () => _openUserDetails(managedUser),
                    trailing: _actionBusy
                      ? const SizedBox(width: 20, height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : TextButton(
                          onPressed: () => _changeAccountStatus(
                            managedUser, managedUser['is_active'] != true),
                          child: Text(managedUser['is_active'] == true
                            ? 'SUSPEND' : 'REACTIVATE'),
                        ),
                  ),
                )),
                const SizedBox(height: 20),
                Text('Account Action Audit Log',
                  style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                if (_accountActions.isEmpty)
                  const Card(child: ListTile(
                    leading: Icon(Icons.history),
                    title: Text('No account actions recorded yet'),
                  )),
                ..._accountActions.map((action) => Card(
                  child: ListTile(
                    leading: Icon(action['action'] == 'suspended'
                      ? Icons.block : Icons.restore),
                    title: Text('${action['action']} • User #${action['target_user_id']}'),
                    subtitle: Text(
                      'Admin #${action['admin_user_id']}\n'
                      'Reason: ${action['reason']}\n'
                      '${action['created_at']}',
                    ),
                    isThreeLine: true,
                  ),
                )),
                const SizedBox(height: 16),
                const Card(child: ListTile(
                  leading: Icon(Icons.info_outline),
                  title: Text('Moderation safety'),
                  subtitle: Text('Report review se account suspend ya message delete nahi hota. Aise actions ke liye audited moderation workflow alag se banega.'),
                )),
              ],
            ),
          ),
      ),
  );
}


class AdminUserDetailsScreen extends StatelessWidget {
  const AdminUserDetailsScreen({super.key, required this.details});
  final Map<String, dynamic> details;

  Widget _row(BuildContext context, String label, dynamic value) {
    final text = value == null || value.toString().trim().isEmpty
      ? 'Not provided' : value.toString();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 125, child: Text(label,
          style: Theme.of(context).textTheme.labelLarge)),
        Expanded(child: SelectableText(text)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = Map<String, dynamic>.from(details['profile'] as Map? ?? {});
    final portfolio = (details['portfolio'] as List? ?? [])
      .map((item) => Map<String, dynamic>.from(item as Map)).toList();
    final verification = details['photo_verification'] as Map?;
    return Scaffold(
      appBar: AppBar(title: const Text('Account Details')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Card(child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(details['full_name']?.toString() ?? 'Member',
              style: Theme.of(context).textTheme.titleLarge),
            _row(context, 'User ID', details['id']),
            _row(context, 'Role', details['role']),
            _row(context, 'Account', details['is_active'] == true ? 'Active' : 'Suspended'),
            ...profile.entries.map((entry) => _row(context,
              entry.key.replaceAll('_', ' '), entry.value)),
          ]),
        )),
        const SizedBox(height: 12),
        Text('Photo Verification', style: Theme.of(context).textTheme.titleLarge),
        Card(child: Padding(
          padding: const EdgeInsets.all(14),
          child: verification == null
            ? const Text('Not submitted')
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _row(context, 'Status', verification['status']),
                _row(context, 'Review note', verification['review_note']),
                _row(context, 'Reviewed by', verification['reviewed_by']),
              ]),
        )),
        const SizedBox(height: 12),
        Text('Portfolio (${portfolio.length})',
          style: Theme.of(context).textTheme.titleLarge),
        if (portfolio.isEmpty)
          const Card(child: ListTile(title: Text('No portfolio items'))),
        ...portfolio.map((item) => Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(item['title']?.toString() ?? 'Untitled',
                style: Theme.of(context).textTheme.titleMedium),
              _row(context, 'Type', item['media_type']),
              _row(context, 'Visibility', item['is_public'] == true ? 'Public' : 'Private'),
              if ((item['description'] as String? ?? '').isNotEmpty)
                _row(context, 'Description', item['description']),
              _row(context, 'Media URL', item['media_url']),
            ]),
          ),
        )),
        const SizedBox(height: 20),
        const Card(child: ListTile(
          leading: Icon(Icons.lock_outline),
          title: Text('Admin-only information'),
          subtitle: Text('Contact details are intentionally hidden. Private portfolio metadata is visible only to authorized admins.'),
        )),
      ]),
    );
  }
}


Future<void> _confirmCastingAndReview(
  BuildContext context,
  ApiService api,
  AuthStorage storage,
  int applicationId,
) async {
  try {
    final token = await storage.readToken();
    if (token == null) throw ApiException('Session nahi mila. Dobara login karein.');
    final completion = await api.confirmCastingCompletion(
      token: token,
      applicationId: applicationId,
    );
    if (completion['reviewed_by_current_user'] == true) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('You have already reviewed this engagement.')),
        );
      }
      return;
    }
    if (completion['completed'] != true) {
      final message = completion['hirer_confirmed'] == true
          ? 'Aapki completion confirmation save ho gayi. Doosre participant ki confirmation ka intezar hai.'
          : 'Aapki completion confirmation save ho gayi. Doosre participant ki confirmation ke baad review de sakenge.';
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
      return;
    }

    final comment = TextEditingController();
    var rating = 5;
    final payload = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Rate this casting engagement'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$rating / 5 stars', style: Theme.of(context).textTheme.titleMedium),
              Slider(
                value: rating.toDouble(),
                min: 1,
                max: 5,
                divisions: 4,
                label: '$rating',
                onChanged: (value) => setDialogState(() => rating = value.round()),
              ),
              TextField(
                controller: comment,
                maxLength: 1000,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Review (optional)',
                  hintText: 'Share your experience',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('LATER'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, {
                'rating': rating,
                'comment': comment.text,
              }),
              child: const Text('SUBMIT REVIEW'),
            ),
          ],
        ),
      ),
    );
    comment.dispose();
    if (payload == null) return;
    await api.createCastingReview(
      token: token,
      applicationId: applicationId,
      rating: payload['rating'] as int,
      comment: payload['comment'] as String,
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Your review has been submitted.')),
      );
    }
  } on ApiException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }
}
