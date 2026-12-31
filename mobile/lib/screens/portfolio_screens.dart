part of '../main.dart';

class PortfolioScreen extends StatefulWidget {
  const PortfolioScreen({super.key});

  @override
  State<PortfolioScreen> createState() => _PortfolioScreenState();
}

class _PortfolioScreenState extends State<PortfolioScreen> {
  final _api = ApiService();
  final _storage = AuthStorage();
  bool _loading = true;
  String? _error;
  String? _authToken;
  String _filter = 'all';
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<String> _token() async {
    final token = await _storage.readToken();
    if (token == null) throw ApiException('Session nahi mila. Dobara login karein.');
    return token;
  }

  Future<void> _load() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final token = await _token();
      final items = await _api.getMyPortfolio(token);
      if (mounted) setState(() {
        _authToken = token;
        _items = items;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e is ApiException
          ? e.message : 'Portfolio load nahi ho paaya.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _add() async {
    final added = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const AddPortfolioItemScreen()),
    );
    if (added == true) _load();
  }

  Map<String, String>? _imageHeaders(String url) {
    final uri = Uri.tryParse(url);
    final base = Uri.tryParse(ApiService.baseUrl);
    final token = _authToken;
    if (token == null || uri == null || base == null ||
        uri.scheme != base.scheme || uri.host != base.host ||
        uri.port != base.port) return null;
    return {'Authorization': 'Bearer $token'};
  }

  Future<void> _delete(Map<String, dynamic> item) async {
    final id = item['id'] as int?;
    if (id == null) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete portfolio item?'),
        content: const Text('Yeh item aapke portfolio se hata diya jayega.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('CANCEL'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('DELETE'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await _api.deletePortfolioItem(token: await _token(), itemId: id);
      await _load();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  Future<void> _preview(Map<String, dynamic> item) async {
    final type = item['media_type'] as String? ?? 'photo';
    final url = item['media_url'] as String? ?? '';
    final title = item['title'] as String? ?? 'Portfolio work';

    if (url.isEmpty) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(title),
          content: const Text('Media link available nahi hai.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('CLOSE'),
            ),
          ],
        ),
      );
      return;
    }

    if (type != 'photo') {
      await showVideoPreview(
        context: context,
        title: title,
        url: url,
        headers: _imageHeaders(url),
      );
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: JarvisGlassCard(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.network(
                  url,
                  headers: _imageHeaders(url),
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Padding(
                    padding: EdgeInsets.all(30),
                    child: Icon(Icons.broken_image_outlined, size: 48),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _mediaPreview(Map<String, dynamic> item) {
    final type = item['media_type'] as String? ?? 'photo';
    final url = item['media_url'] as String? ?? '';
    if (type != 'photo' || url.isEmpty) {
      return Container(
        height: 118,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: Colors.white.withValues(alpha: .07),
        ),
        child: Center(
          child: Icon(
            type == 'showreel' ? Icons.movie_creation_outlined : Icons.play_circle_outline,
            size: 42,
            color: const Color(0xFFD8C5FF),
          ),
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        height: 118,
        width: double.infinity,
        child: Image.network(
          url,
          headers: _imageHeaders(url),
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(
            color: Colors.white.withValues(alpha: .07),
            child: const Center(child: Icon(Icons.broken_image_outlined, size: 34)),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visibleItems = _items.where((item) {
      final type = item['media_type'] as String? ?? 'photo';
      if (_filter == 'photo') return type == 'photo';
      if (_filter == 'video') return type == 'video' || type == 'showreel';
      return true;
    }).toList();
    final photoCount = _items.where((item) => item['media_type'] == 'photo').length;
    final videoCount = _items.length - photoCount;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Portfolio'),
        actions: [
          IconButton(
            tooltip: 'Refresh portfolio',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const Icon(Icons.add),
        label: const Text('Add work'),
      ),
      body: JarvisGlassBackdrop(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.cloud_off_outlined, size: 38),
                          const SizedBox(height: 12),
                          Text(_error!, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          FilledButton(onPressed: _load, child: const Text('RETRY')),
                        ],
                      ),
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 100),
                      children: [
                        JarvisGlassCard(
                          padding: const EdgeInsets.all(16),
                          borderRadius: BorderRadius.circular(22),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.collections_bookmark_outlined, color: Color(0xFFD8C5FF)),
                                  const SizedBox(width: 9),
                                  Expanded(
                                    child: Text(
                                      'Your creative showcase',
                                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                                    ),
                                  ),
                                  Text(
                                    '${_items.length} WORKS',
                                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                      color: Colors.white60,
                                      letterSpacing: 1,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(child: _portfolioStat('Photos', photoCount, Icons.image_outlined)),
                                  Container(width: 1, height: 38, color: Colors.white24),
                                  Expanded(child: _portfolioStat('Videos / reels', videoCount, Icons.play_circle_outline)),
                                  Container(width: 1, height: 38, color: Colors.white24),
                                  Expanded(child: _portfolioStat('Public', _items.where((item) => item['is_public'] == true).length, Icons.public)),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Wrap(
                                spacing: 8,
                                children: [
                                  _filterChip('All', 'all'),
                                  _filterChip('Photos', 'photo'),
                                  _filterChip('Videos & reels', 'video'),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (visibleItems.isEmpty)
                          JarvisGlassCard(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              children: [
                                const Icon(Icons.photo_library_outlined, size: 42, color: Colors.white70),
                                const SizedBox(height: 10),
                                Text(
                                  _items.isEmpty
                                      ? 'Abhi portfolio khaali hai. Add work dabakar apne photo, video ya showreel ka link jodein.'
                                      : 'Is filter mein abhi koi work nahi hai.',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Colors.white70),
                                ),
                                if (_items.isEmpty) ...[
                                  const SizedBox(height: 14),
                                  FilledButton.icon(
                                    onPressed: _add,
                                    icon: const Icon(Icons.add),
                                    label: const Text('ADD YOUR FIRST WORK'),
                                  ),
                                ],
                              ],
                            ),
                          )
                        else
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final columns = constraints.maxWidth >= 760 ? 3 : 2;
                              return GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: visibleItems.length,
                                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: columns,
                                  crossAxisSpacing: 10,
                                  mainAxisSpacing: 10,
                                  childAspectRatio: .76,
                                ),
                                itemBuilder: (context, index) {
                                  final item = visibleItems[index];
                                  final type = item['media_type'] as String? ?? 'photo';
                                  final title = item['title'] as String? ?? 'Untitled';
                                  final description = item['description'] as String? ?? '';
                                  final isPublic = item['is_public'] == true;
                                  return JarvisGlassCard(
                                    padding: const EdgeInsets.all(10),
                                    borderRadius: BorderRadius.circular(18),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: Stack(
                                            fit: StackFit.expand,
                                            children: [
                                              _mediaPreview(item),
                                              Positioned(
                                                right: 6,
                                                top: 6,
                                                child: Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                                                  decoration: BoxDecoration(
                                                    color: Colors.black.withValues(alpha: .55),
                                                    borderRadius: BorderRadius.circular(20),
                                                  ),
                                                  child: Text(
                                                    isPublic ? 'PUBLIC' : 'PRIVATE',
                                                    style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w800),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(height: 9),
                                        Text(
                                          title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontWeight: FontWeight.w800),
                                        ),
                                        if (description.isNotEmpty) ...[
                                          const SizedBox(height: 3),
                                          Text(
                                            description,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(color: Colors.white70, fontSize: 11),
                                          ),
                                        ],
                                        const SizedBox(height: 6),
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                type.toUpperCase(),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(color: Colors.white60, fontSize: 9, letterSpacing: .6),
                                              ),
                                            ),
                                            IconButton(
                                              tooltip: 'Preview',
                                              visualDensity: VisualDensity.compact,
                                              onPressed: () => _preview(item),
                                              icon: const Icon(Icons.open_in_full, size: 17),
                                            ),
                                            IconButton(
                                              tooltip: 'Delete',
                                              visualDensity: VisualDensity.compact,
                                              onPressed: () => _delete(item),
                                              icon: const Icon(Icons.delete_outline, size: 18),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                      ],
                    ),
                  ),
      ),
    );
  }

  Widget _portfolioStat(String label, int value, IconData icon) => Column(
    children: [
      Icon(icon, size: 18, color: const Color(0xFFD8C5FF)),
      const SizedBox(height: 4),
      Text('$value', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
      Text(label, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60, fontSize: 10)),
    ],
  );

  Widget _filterChip(String label, String value) => ChoiceChip(
    label: Text(label),
    selected: _filter == value,
    onSelected: (_) => setState(() => _filter = value),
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

