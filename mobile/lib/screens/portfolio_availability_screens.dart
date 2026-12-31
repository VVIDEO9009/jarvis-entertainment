part of '../main.dart';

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
  XFile? _selectedVideo;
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
        _selectedVideo = null;
        _type = 'photo';
      });
    }
  }

  Future<void> _chooseVideo() async {
    final picked = await _picker.pickVideo(
      source: ImageSource.gallery,
      maxDuration: const Duration(minutes: 5),
    );
    if (picked == null || !mounted) return;
    final size = await picked.length();
    if (size > 100 * 1024 * 1024) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Video 100 MB se chhota hona chahiye.')),
      );
      return;
    }
    setState(() {
      _selectedVideo = picked;
      _selectedImage = null;
    });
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
      } else if (_selectedVideo != null) {
        final uploaded = await _api.uploadPortfolioVideo(
          token: token,
          filePath: _selectedVideo!.path,
        );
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
                  'Photo (8 MB) ya video/showreel (100 MB, max 5 minutes) gallery se upload karein. MP4, MOV aur WebM supported hain.',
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
                  initialValue: _type,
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
                        if (value == 'photo') _selectedVideo = null;
                      });
                    }
                  },
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: _saving ? null : (_type == 'photo' ? _chooseImage : _chooseVideo),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: Colors.white38),
                    backgroundColor: Colors.white.withValues(alpha: .06),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  ),
                  icon: Icon(_type == 'photo' ? Icons.photo_library_outlined : Icons.video_library_outlined),
                  label: Text(_type == 'photo'
                      ? (_selectedImage == null ? 'CHOOSE PHOTO FROM GALLERY' : 'CHANGE SELECTED PHOTO')
                      : (_selectedVideo == null ? 'CHOOSE VIDEO / SHOWREEL' : 'CHANGE SELECTED VIDEO')),
                ),
                if (_selectedVideo != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: OutlinedButton.icon(
                      onPressed: _saving ? null : () => showLocalVideoPreview(
                        context: context,
                        title: _title.text.trim().isEmpty
                            ? 'Showreel preview' : _title.text.trim(),
                        filePath: _selectedVideo!.path,
                      ),
                      icon: const Icon(Icons.play_circle_outline),
                      label: const Text('PREVIEW SELECTED VIDEO'),
                    ),
                  ),
                if (_selectedImage != null || _selectedVideo != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'Selected: ${_selectedImage?.name ?? _selectedVideo?.name}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Color(0xFFFFA4D9)),
                    ),
                  ),
                const SizedBox(height: 14),
                const _AuthLabel('Media Link'),
                TextFormField(
                  controller: _url,
                  style: const TextStyle(color: Colors.white),
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(labelText: 'Media URL (optional if file selected)'),
                  validator: (v) {
                    if ((_selectedImage != null || _selectedVideo != null) &&
                        (v ?? '').trim().isEmpty) return null;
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
              activeThumbColor: const Color(0xFFFF8BCF),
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
