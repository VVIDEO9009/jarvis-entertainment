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
              initialValue: reason,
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
            SizedBox(
              // Reserve enough vertical space for the results on compact phones.
              // The filter card itself remains scrollable when accessibility text
              // scaling or the on-screen keyboard reduces the available viewport.
              height: MediaQuery.sizeOf(context).height < 600 ? 180 : 275,
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
              child: JarvisGlassCard(
                padding: EdgeInsets.all(MediaQuery.sizeOf(context).height < 600 ? 10 : 15),
                borderRadius: BorderRadius.circular(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.tune_rounded, color: Color(0xFFD8C5FF)),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            'Find your next opportunity',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: MediaQuery.sizeOf(context).height < 600 ? 7 : 13),
                    TextField(
                      controller: _query,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _load(),
                      decoration: InputDecoration(
                        isDense: MediaQuery.sizeOf(context).height < 600,
                        labelText: 'Project title',
                        prefixIcon: const Icon(Icons.search_rounded),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                      ),
                    ),
                    SizedBox(height: MediaQuery.sizeOf(context).height < 600 ? 5 : 9),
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
                          // Keep both short filters on one row to avoid a
                          // vertical overflow on 320x568 phones.
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _category,
                                  textInputAction: TextInputAction.next,
                                  decoration: const InputDecoration(
                                    isDense: true,
                                    labelText: 'Category',
                                    prefixIcon: Icon(Icons.category_outlined),
                                    prefixIconConstraints: BoxConstraints(minWidth: 34),
                                    contentPadding: EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextField(
                                  controller: _city,
                                  textInputAction: TextInputAction.search,
                                  onSubmitted: (_) => _load(),
                                  decoration: const InputDecoration(
                                    isDense: true,
                                    labelText: 'City',
                                    prefixIcon: Icon(Icons.location_city_outlined),
                                    prefixIconConstraints: BoxConstraints(minWidth: 34),
                                    contentPadding: EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                                  ),
                                ),
                              ),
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
                    SizedBox(height: MediaQuery.sizeOf(context).height < 600 ? 7 : 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _loading ? null : _load,
                        icon: const Icon(Icons.search_rounded, size: 18),
                        label: const Text('SEARCH PROJECTS'),
                        style: MediaQuery.sizeOf(context).height < 600
                            ? FilledButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(vertical: 8),
                              )
                            : null,
                      ),
                    ),
                  ],
                ),
                    ),
                  ),
                ),
              )
          else
            Padding(
              padding: EdgeInsets.fromLTRB(
                14,
                MediaQuery.sizeOf(context).height < 600 ? 8 : 14,
                14,
                4,
              ),
              child: JarvisGlassCard(
                padding: EdgeInsets.all(
                  MediaQuery.sizeOf(context).height < 600 ? 11 : 17,
                ),
                borderRadius: BorderRadius.circular(22),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: MediaQuery.sizeOf(context).height < 600 ? 40 : 46,
                      height: MediaQuery.sizeOf(context).height < 600 ? 40 : 46,
                      decoration: BoxDecoration(
                        color: const Color(0xFFB28AFF).withValues(alpha: .17),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: const Icon(Icons.movie_filter_outlined, color: Color(0xFFE0D2FF)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Your casting workspace',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 3),
                          const Text(
                            'Manage projects, review applicants and schedule auditions.',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: Colors.white70, height: 1.25),
                          ),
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
                        ? SingleChildScrollView(
                            padding: const EdgeInsets.all(12),
                            child: Center(
                              child: JarvisGlassCard(
                                padding: const EdgeInsets.all(18),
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
