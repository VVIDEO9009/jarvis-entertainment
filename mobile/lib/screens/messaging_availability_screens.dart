part of '../main.dart';

class CastingChatScreen extends StatefulWidget {
  const CastingChatScreen({
    super.key,
    required this.applicationId,
    required this.title,
  });

  final int applicationId;
  final String title;

  @override
  State<CastingChatScreen> createState() => _CastingChatScreenState();
}

class _CastingChatScreenState extends State<CastingChatScreen> {
  final _api = ApiService();
  final _storage = AuthStorage();
  final _message = TextEditingController();
  final _scroll = ScrollController();
  List<Map<String, dynamic>> _messages = [];
  bool _loading = true;
  bool _sending = false;
  bool _refreshing = false;
  bool _blockBusy = false;
  bool? _blockedByMe;
  bool? _blockedByOther;
  Timer? _refreshTimer;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 8),
      (_) => _load(silent: true),
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    _message.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<String> _token() async {
    final token = await _storage.readToken();
    if (token == null) throw ApiException('Session nahi mila. Dobara login karein.');
    return token;
  }

  Future<void> _load({bool silent = false}) async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      final token = await _token();
      final results = await Future.wait<dynamic>([
        _api.getCastingMessages(
          token: token, applicationId: widget.applicationId,
        ),
        _api.getCastingBlockStatus(
          token: token, applicationId: widget.applicationId,
        ),
      ]);
      final rows = results[0] as List<Map<String, dynamic>>;
      final blockStatus = results[1] as Map<String, dynamic>;
      if (!mounted) return;
      final hasNewMessages = rows.length > _messages.length;
      setState(() {
        _messages = rows;
        _blockedByMe = blockStatus['blocked_by_me'] == true;
        _blockedByOther = blockStatus['blocked_by_other'] == true;
        if (!silent) _error = null;
        _loading = false;
      });
      if (hasNewMessages && _scroll.hasClients) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scroll.hasClients) {
            _scroll.animateTo(
              _scroll.position.maxScrollExtent,
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
            );
          }
        });
      }
    } catch (e) {
      if (!mounted || silent) return;
      setState(() {
        _error = e is ApiException ? e.message : 'Chat load nahi ho paayi.';
        _loading = false;
      });
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _send() async {
    final text = _message.text.trim();
    if (text.isEmpty || _sending || _blockedByMe != false || _blockedByOther != false) return;
    setState(() => _sending = true);
    try {
      await _api.sendCastingMessage(
        token: await _token(),
        applicationId: widget.applicationId,
        body: text,
      );
      _message.clear();
      await _load();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }


  Future<void> _toggleBlock() async {
    if (_blockBusy || _blockedByOther == true) return;
    final isBlocked = _blockedByMe == true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(isBlocked ? 'Unblock participant?' : 'Block participant?'),
        content: Text(isBlocked
            ? 'Unblock karne par aap dono dobara is chat mein message bhej sakenge.'
            : 'Block karne par aap dono is conversation mein message nahi bhej paayenge. Aap baad mein unblock kar sakte hain.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('CANCEL'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(isBlocked ? 'UNBLOCK' : 'BLOCK'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _blockBusy = true);
    try {
      final token = await _token();
      if (isBlocked) {
        await _api.unblockCastingParticipant(
          token: token, applicationId: widget.applicationId,
        );
      } else {
        await _api.blockCastingParticipant(
          token: token, applicationId: widget.applicationId,
        );
      }
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(isBlocked
              ? 'Participant unblock ho gaya.'
              : 'Participant block ho gaya.')),
        );
      }
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
      await _load(silent: true);
    } finally {
      if (mounted) setState(() => _blockBusy = false);
    }
  }

  Future<void> _report(Map<String, dynamic> item) async {
    const reasons = <String, String>{
      'harassment': 'Harassment',
      'scam': 'Scam / fraud',
      'contact_sharing': 'Contact details sharing',
      'inappropriate': 'Inappropriate content',
      'other': 'Other',
    };
    var selected = 'harassment';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Report message'),
          content: DropdownButtonFormField<String>(
            value: selected,
            decoration: const InputDecoration(labelText: 'Reason'),
            items: reasons.entries.map((entry) => DropdownMenuItem(
              value: entry.key, child: Text(entry.value),
            )).toList(),
            onChanged: (value) {
              if (value != null) setDialogState(() => selected = value);
            },
          ),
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
    if (confirmed != true || !mounted) return;
    try {
      await _api.reportCastingMessage(
        token: await _token(),
        applicationId: widget.applicationId,
        messageId: item['id'] as int,
        reason: selected,
      );
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Report submit ho gayi. JARVIS team review karegi.')),
      );
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final canMessage = _blockedByMe == false && _blockedByOther == false;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 4,
        title: Row(
          children: [
            const CircleAvatar(
              radius: 18,
              backgroundColor: Color(0x3327D7C4),
              child: Icon(Icons.person_outline, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(
                    _blockedByMe == true || _blockedByOther == true
                        ? 'Messaging paused'
                        : 'JARVIS secure conversation',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: Colors.white60,
                      fontWeight: FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: _blockedByMe == true ? 'Unblock participant' : 'Block participant',
            onPressed: _blockBusy || _blockedByOther == true || _blockedByMe == null
                ? null : _toggleBlock,
            icon: _blockBusy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Icon(_blockedByMe == true ? Icons.lock_open : Icons.block),
          ),
          IconButton(
            tooltip: 'Refresh messages',
            onPressed: _refreshing ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: JarvisGlassBackdrop(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
              child: JarvisGlassCard(
                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
                borderRadius: BorderRadius.circular(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.shield_outlined, size: 19, color: Color(0xFF9BE7D9)),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        'Secure chat: phone number, email, external links aur social handles share na karein.',
                        style: theme.textTheme.bodySmall?.copyWith(color: Colors.white70),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_blockedByMe == true || _blockedByOther == true)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                child: JarvisGlassCard(
                  padding: const EdgeInsets.all(12),
                  borderRadius: BorderRadius.circular(14),
                  child: Row(
                    children: [
                      Icon(Icons.block, color: theme.colorScheme.error),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          _blockedByMe == true
                              ? 'Aapne is participant ko block kiya hai. Messages band hain.'
                              : 'Is participant ne aapko block kiya hai. Messages band hain.',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            Expanded(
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
                      : _messages.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(28),
                                child: JarvisGlassCard(
                                  padding: const EdgeInsets.all(24),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.forum_outlined, size: 44, color: Color(0xFFD8C5FF)),
                                      const SizedBox(height: 12),
                                      Text('Conversation shuru karein',
                                          style: theme.textTheme.titleMedium),
                                      const SizedBox(height: 6),
                                      Text(
                                        'Project, audition aur casting se judi baat yahin secure rakhein.',
                                        textAlign: TextAlign.center,
                                        style: theme.textTheme.bodySmall?.copyWith(color: Colors.white70),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            )
                          : ListView.builder(
                              controller: _scroll,
                              padding: const EdgeInsets.fromLTRB(14, 10, 14, 18),
                              itemCount: _messages.length,
                              itemBuilder: (context, index) {
                                final item = _messages[index];
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 9),
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: ConstrainedBox(
                                      constraints: BoxConstraints(
                                        maxWidth: MediaQuery.of(context).size.width * .84,
                                      ),
                                      child: JarvisGlassCard(
                                        padding: const EdgeInsets.fromLTRB(14, 10, 5, 7),
                                        borderRadius: BorderRadius.circular(18),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Flexible(
                                              child: Padding(
                                                padding: const EdgeInsets.only(top: 5, bottom: 5),
                                                child: Text(item['body'] as String? ?? ''),
                                              ),
                                            ),
                                            PopupMenuButton<String>(
                                              padding: EdgeInsets.zero,
                                              tooltip: 'Message options',
                                              onSelected: (value) {
                                                if (value == 'report') _report(item);
                                              },
                                              itemBuilder: (context) => const [
                                                PopupMenuItem(
                                                  value: 'report',
                                                  child: Row(
                                                    children: [
                                                      Icon(Icons.flag_outlined, size: 18),
                                                      SizedBox(width: 8),
                                                      Text('Report message'),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: JarvisGlassCard(
                  padding: const EdgeInsets.fromLTRB(12, 5, 6, 5),
                  borderRadius: BorderRadius.circular(24),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Padding(
                        padding: EdgeInsets.fromLTRB(2, 0, 8, 12),
                        child: Icon(Icons.chat_bubble_outline, color: Color(0xFFD8C5FF), size: 20),
                      ),
                      Expanded(
                        child: TextField(
                          enabled: canMessage && !_sending,
                          controller: _message,
                          minLines: 1,
                          maxLines: 4,
                          textCapitalization: TextCapitalization.sentences,
                          textInputAction: TextInputAction.newline,
                          decoration: const InputDecoration(
                            hintText: 'Secure message likhein...',
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: IconButton.filled(
                          tooltip: 'Send message',
                          onPressed: _sending || !canMessage ? null : _send,
                          icon: _sending
                              ? const SizedBox(
                                  width: 18, height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.send_rounded),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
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

