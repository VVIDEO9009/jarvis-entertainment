part of '../main.dart';

class CastingProjectsScreen extends StatefulWidget {
  const CastingProjectsScreen({super.key, required this.isArtist});
  final bool isArtist;

  @override
  State<CastingProjectsScreen> createState() => _CastingProjectsScreenState();
}

class _CastingProjectsScreenState extends State<CastingProjectsScreen> {
  final _api = ApiService();
  final _storage = AuthStorage();
  final _query = TextEditingController();
  final _category = TextEditingController();
  final _city = TextEditingController();
  bool _loading = true;
  List<Map<String, dynamic>> _projects = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _query.dispose();
    _category.dispose();
    _city.dispose();
    super.dispose();
  }

  Future<String> _token() async {
    final token = await _storage.readToken();
    if (token == null) throw ApiException('Session nahi mila. Dobara login karein.');
    return token;
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final token = await _token();
      _projects = widget.isArtist
        ? await _api.getCastingProjects(token, query: _query.text,
            category: _category.text, city: _city.text)
        : await _api.getMyCastingProjects(token);
    } catch (e) {
      _error = e is ApiException ? e.message : 'Projects load nahi ho paaye.';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _create() async {
    final created = await Navigator.push<bool>(context,
      MaterialPageRoute(builder: (_) => const CreateCastingProjectScreen()));
    if (created == true) _load();
  }

  Future<void> _close(Map<String, dynamic> project) async {
    final id = project['id'] as int?;
    if (id == null) return;
    try {
      await _api.closeCastingProject(token: await _token(), projectId: id);
      _load();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)));
    }
  }


  Future<void> _reportProject(Map<String, dynamic> project) async {
    const reasons = <String, String>{
      'suspicious_payment': 'Suspicious payment request',
      'fake_listing': 'Fake or misleading casting',
      'misleading_details': 'Misleading project details',
      'off_platform_contact': 'Requests contact outside JARVIS',
      'other': 'Other safety concern',
    };
    String reason = reasons.keys.first;
    final details = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Report casting project'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<String>(
              value: reason,
              decoration: const InputDecoration(labelText: 'Reason'),
              items: reasons.entries.map((entry) => DropdownMenuItem(
                value: entry.key, child: Text(entry.value),
              )).toList(),
              onChanged: (value) {
                if (value != null) setDialogState(() => reason = value);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: details,
              maxLength: 1000,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Additional details (optional)',
              ),
            ),
            const Text('Reports are private and reviewed by the JARVIS team.'),
          ]),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('CANCEL'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('SUBMIT REPORT'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) {
      details.dispose();
      return;
    }
    try {
      await _api.reportCastingProject(
        token: await _token(),
        projectId: project['id'] as int,
        reason: reason,
        details: details.text,
      );
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Report privately submit ho gayi.')),
      );
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      details.dispose();
    }
  }

  Future<void> _apply(Map<String, dynamic> project) async {
    final controller = TextEditingController();
    final message = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Apply for this project'),
        content: TextField(
          controller: controller, maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'Introduce yourself *',
            hintText: 'Your experience, skills and why you fit this role...',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext),
            child: const Text('CANCEL')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: const Text('SUBMIT')),
        ],
      ),
    );
    final text = message?.trim() ?? '';
    controller.dispose();
    if (text.length < 10) {
      if (message != null && mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Application message kam se kam 10 characters ka ho.')));
      return;
    }
    try {
      await _api.applyToCastingProject(
        token: await _token(), projectId: project['id'] as int, message: text);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Application submit ho gayi.')));
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _viewApplicants(Map<String, dynamic> project) async {
    await Navigator.push(context, MaterialPageRoute(
      builder: (_) => CastingApplicantsScreen(
        projectId: project['id'] as int,
        projectTitle: project['title'] as String? ?? 'Casting project',
      )));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.isArtist ? 'Casting Opportunities' : 'My Projects'),
      actions: [
        IconButton(
          tooltip: 'Refresh projects',
          onPressed: _loading ? null : _load,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    ),
    floatingActionButton: widget.isArtist
        ? null
        : FloatingActionButton.extended(
            onPressed: _create,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Post project'),
          ),
    body: JarvisGlassBackdrop(
      child: Column(
        children: [
          if (widget.isArtist)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
              child: JarvisGlassCard(
                padding: const EdgeInsets.all(15),
                borderRadius: BorderRadius.circular(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.tune_rounded, color: Color(0xFFD8C5FF)),
                        const SizedBox(width: 9),
                        Text(
                          'Find your next opportunity',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 13),
                    TextField(
                      controller: _query,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _load(),
                      decoration: const InputDecoration(
                        labelText: 'Project title',
                        prefixIcon: Icon(Icons.search_rounded),
                      ),
                    ),
                    const SizedBox(height: 9),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final compact = constraints.maxWidth < 390;
                        final fields = [
                          TextField(
                            controller: _category,
                            textInputAction: TextInputAction.next,
                            decoration: const InputDecoration(
                              labelText: 'Talent category',
                              prefixIcon: Icon(Icons.category_outlined),
                            ),
                          ),
                          TextField(
                            controller: _city,
                            textInputAction: TextInputAction.search,
                            onSubmitted: (_) => _load(),
                            decoration: const InputDecoration(
                              labelText: 'City',
                              prefixIcon: Icon(Icons.location_city_outlined),
                            ),
                          ),
                        ];
                        if (compact) {
                          return Column(
                            children: [
                              fields[0],
                              const SizedBox(height: 9),
                              fields[1],
                            ],
                          );
                        }
                        return Row(
                          children: [
                            Expanded(child: fields[0]),
                            const SizedBox(width: 9),
                            Expanded(child: fields[1]),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _loading ? null : _load,
                        icon: const Icon(Icons.search_rounded),
                        label: const Text('SEARCH PROJECTS'),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
              child: JarvisGlassCard(
                padding: const EdgeInsets.all(17),
                borderRadius: BorderRadius.circular(22),
                child: Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: const Color(0xFFB28AFF).withValues(alpha: .17),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: const Icon(Icons.movie_filter_outlined, color: Color(0xFFE0D2FF)),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Your casting workspace',
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                          const SizedBox(height: 3),
                          const Text('Manage projects, review applicants and schedule auditions.',
                            style: TextStyle(color: Colors.white70, height: 1.35)),
                        ],
                      ),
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
                    : _projects.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: JarvisGlassCard(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      widget.isArtist ? Icons.search_off_rounded : Icons.post_add_rounded,
                                      size: 44,
                                      color: const Color(0xFFD8C5FF),
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      widget.isArtist
                                          ? 'No open casting projects yet'
                                          : 'Your workspace is ready',
                                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                                      textAlign: TextAlign.center,
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      widget.isArtist
                                          ? 'Try another category or city, or check again later.'
                                          : 'Post your first project to start receiving artist applications.',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(color: Colors.white70, height: 1.4),
                                    ),
                                    if (!widget.isArtist) ...[
                                      const SizedBox(height: 15),
                                      FilledButton.icon(
                                        onPressed: _create,
                                        icon: const Icon(Icons.add_rounded),
                                        label: const Text('POST A PROJECT'),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(14, 8, 14, 100),
                            itemCount: _projects.length,
                            itemBuilder: (context, index) {
                              final p = _projects[index];
                              final closed = p['status'] == 'closed';
                              final deadline = p['deadline'] as String?;
                              final title = p['title'] as String? ?? 'Casting project';
                              final category = p['category'] as String? ?? 'Talent';
                              final city = p['city'] as String? ?? '';
                              final description = p['description'] as String? ?? '';
                              final compensation = p['compensation'] as String? ?? '';
                              return JarvisGlassCard(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.all(16),
                                borderRadius: BorderRadius.circular(22),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          width: 42,
                                          height: 42,
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(14),
                                            color: const Color(0xFFB28AFF).withValues(alpha: .17),
                                          ),
                                          child: const Icon(Icons.movie_creation_outlined, color: Color(0xFFE0D2FF)),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(title,
                                                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                                              const SizedBox(height: 7),
                                              Wrap(
                                                spacing: 7,
                                                runSpacing: 6,
                                                children: [
                                                  _CastingMetaChip(icon: Icons.category_outlined, label: category),
                                                  if (city.isNotEmpty)
                                                    _CastingMetaChip(icon: Icons.location_on_outlined, label: city),
                                                  _CastingMetaChip(
                                                    icon: closed ? Icons.lock_outline : Icons.circle,
                                                    label: closed ? 'CLOSED' : 'OPEN',
                                                    accent: closed ? Colors.white54 : const Color(0xFF8DE8CC),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (description.isNotEmpty) ...[
                                      const SizedBox(height: 13),
                                      Text(
                                        description,
                                        maxLines: 4,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(color: Colors.white70, height: 1.45),
                                      ),
                                    ],
                                    if (compensation.isNotEmpty || deadline != null) ...[
                                      const SizedBox(height: 13),
                                      const Divider(color: Colors.white24, height: 1),
                                      const SizedBox(height: 10),
                                      Wrap(
                                        spacing: 14,
                                        runSpacing: 8,
                                        children: [
                                          if (compensation.isNotEmpty)
                                            _CastingMetaChip(icon: Icons.payments_outlined, label: compensation),
                                          if (deadline != null)
                                            _CastingMetaChip(icon: Icons.event_outlined, label: 'Deadline: $deadline'),
                                        ],
                                      ),
                                    ],
                                    const SizedBox(height: 14),
                                    if (widget.isArtist)
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.stretch,
                                        children: [
                                          FilledButton.icon(
                                            onPressed: closed ? null : () => _apply(p),
                                            icon: const Icon(Icons.send_rounded),
                                            label: Text(closed ? 'APPLICATIONS CLOSED' : 'APPLY NOW'),
                                          ),
                                          Align(
                                            alignment: Alignment.centerRight,
                                            child: TextButton.icon(
                                              onPressed: () => _reportProject(p),
                                              icon: const Icon(Icons.flag_outlined, size: 17),
                                              label: const Text('REPORT LISTING'),
                                            ),
                                          ),
                                        ],
                                      )
                                    else
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          OutlinedButton.icon(
                                            onPressed: () => _viewApplicants(p),
                                            icon: const Icon(Icons.people_alt_outlined),
                                            label: const Text('APPLICANTS'),
                                          ),
                                          if (!closed)
                                            TextButton.icon(
                                              onPressed: () => _close(p),
                                              icon: const Icon(Icons.lock_outline),
                                              label: const Text('CLOSE PROJECT'),
                                            ),
                                        ],
                                      ),
                                  ],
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


