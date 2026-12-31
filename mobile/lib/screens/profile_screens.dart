part of '../main.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.isArtist});
  final bool isArtist;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _category = TextEditingController();
  final _city = TextEditingController();
  final _organization = TextEditingController();
  final _organizationType = TextEditingController();
  final _experienceYears = TextEditingController(text: '0');
  final _skills = TextEditingController();
  final _bio = TextEditingController();
  final _languages = TextEditingController();
  final _api = ApiService();
  final _storage = AuthStorage();
  final _picker = ImagePicker();
  XFile? _selectedProfilePhoto;
  Uint8List? _selectedProfilePhotoBytes;
  String? _profilePhotoUrl;
  String? _profilePhotoToken;
  bool _loading = true;
  bool _saving = false;
  bool _profilePublic = true;
  double? _averageRating;
  int _reviewCount = 0;
  String? _email;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _category.dispose();
    _city.dispose();
    _organization.dispose();
    _organizationType.dispose();
    _experienceYears.dispose();
    _skills.dispose();
    _bio.dispose();
    _languages.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final token = await _storage.readToken();
      if (token == null) throw ApiException('Session nahi mila. Dobara login karein.');
      final data = await _api.getMyProfile(token);
      final user = data['user'] as Map<String, dynamic>;
      _profilePhotoToken = token;
      _profilePhotoUrl = user['profile_photo_url'] as String?;
      _name.text = user['full_name'] as String? ?? '';
      _email = user['email'] as String?;
      _phone.text = user['phone'] as String? ?? '';
      if (widget.isArtist) {
        _category.text = data['category'] as String? ?? '';
        _city.text = data['city'] as String? ?? '';
        final results = await Future.wait<dynamic>([
          _api.getArtistProfileDetails(token),
          _api.getArtistProfileVisibility(token),
        ]);
        final details = results[0] as Map<String, dynamic>;
        final visibility = results[1] as Map<String, dynamic>;
        _profilePublic = visibility['is_public'] as bool? ?? true;
        _experienceYears.text = (details['experience_years'] ?? 0).toString();
        _skills.text = details['skills'] as String? ?? '';
        _bio.text = details['bio'] as String? ?? '';
        _languages.text = details['languages'] as String? ?? '';
      } else {
        _organization.text = data['organization_name'] as String? ?? '';
        _organizationType.text = data['organization_type'] as String? ?? '';
      }
      try {
        final ratings = await _api.getUserRatingSummary(user['id'] as int);
        _averageRating = (ratings['average_rating'] as num?)?.toDouble();
        _reviewCount = ratings['review_count'] as int? ?? 0;
      } on ApiException {
        // Keep profile editing available if the optional rating summary fails.
      }
    } catch (e) {
      _error = e is ApiException ? e.message : 'Profile load nahi ho paaya.';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final token = await _storage.readToken();
      if (token == null) throw ApiException('Session expire ho gaya. Dobara login karein.');
      if (widget.isArtist) {
        await _api.updateArtistProfile(
          token: token,
          fullName: _name.text,
          phone: _phone.text,
          category: _category.text,
          city: _city.text,
        );
        await _api.updateArtistProfileDetails(
          token: token,
          experienceYears: int.parse(_experienceYears.text.trim()),
          skills: _skills.text,
          bio: _bio.text,
          languages: _languages.text,
        );
        await _api.updateArtistProfileVisibility(
          token: token,
          isPublic: _profilePublic,
        );
      } else {
        await _api.updateHirerProfile(
          token: token,
          fullName: _name.text,
          phone: _phone.text,
          organizationName: _organization.text,
          organizationType: _organizationType.text,
        );
      }
      if (_selectedProfilePhoto != null) {
        final uploaded = await _api.uploadPortfolioImage(
          token: token,
          filePath: _selectedProfilePhoto!.path,
        );
        if (uploaded['status'] == 'pending_review') {
          throw ApiException(
            'Photo safety review mein bheji gayi hai. Approval ke baad ise profile photo set karein.',
          );
        }
        final uploadId = uploaded['upload_id'] as int;
        final photo = await _api.updateProfilePhoto(token: token, uploadId: uploadId);
        _profilePhotoUrl = photo['profile_photo_url'] as String?;
        _selectedProfilePhoto = null;
        _selectedProfilePhotoBytes = null;
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile successfully update ho gayi.')),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _chooseProfilePhoto() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 88,
      maxWidth: 1600,
      maxHeight: 1600,
    );
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (!mounted) return;
    setState(() {
      _selectedProfilePhoto = picked;
      _selectedProfilePhotoBytes = bytes;
    });
  }

  Widget _sectionTitle(IconData icon, String label) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 10),
    child: Row(children: [
      Icon(icon, color: const Color(0xFFFFA5DA), size: 19),
      const SizedBox(width: 9),
      Text(label, style: const TextStyle(color: Colors.white,
        fontWeight: FontWeight.w700, letterSpacing: .4)),
    ]),
  );

  Widget _field(TextEditingController controller, String label, {
    String? hint, int minLines = 1, int maxLines = 1,
    TextInputType? keyboardType, String? helperText, int? maxLength,
    String? Function(String?)? validator,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 13),
    child: TextFormField(
      controller: controller, minLines: minLines, maxLines: maxLines,
      keyboardType: keyboardType, maxLength: maxLength, validator: validator,
      style: const TextStyle(color: Colors.white),
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(labelText: label, hintText: hint,
        helperText: helperText, alignLabelWithHint: maxLines > 1,
        counterStyle: const TextStyle(color: Colors.white54)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final title = widget.isArtist ? 'My Artist Profile' : 'Organization Profile';
    ImageProvider<Object>? profilePhotoImage;
    if (_selectedProfilePhotoBytes != null) {
      profilePhotoImage =
          MemoryImage(_selectedProfilePhotoBytes!) as ImageProvider<Object>;
    } else if (_profilePhotoUrl != null && _profilePhotoToken != null) {
      profilePhotoImage = NetworkImage(
        '${ApiService.baseUrl}$_profilePhotoUrl',
        headers: {'Authorization': 'Bearer $_profilePhotoToken'},
      ) as ImageProvider<Object>;
    }
    return Scaffold(
      appBar: AppBar(title: Text(title)),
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
                        const SizedBox(height: 12),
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
            : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
                children: [
                  _FrostedPanel(
                    child: Row(children: [
                      CircleAvatar(
                        radius: 30,
                        backgroundColor: const Color(0xFF875BFF),
                        backgroundImage: profilePhotoImage,
                        child: _selectedProfilePhotoBytes == null && _profilePhotoUrl == null
                            ? Icon(widget.isArtist ? Icons.person_rounded
                                : Icons.business_rounded, color: Colors.white, size: 28)
                            : null,
                      ),
                      const SizedBox(width: 14),
                      Expanded(child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(widget.isArtist ? 'ARTIST ACCOUNT' : 'HIRER ACCOUNT',
                            style: const TextStyle(color: Color(0xFFFFA5DA),
                              fontSize: 11, letterSpacing: 1.2,
                              fontWeight: FontWeight.w800)),
                          const SizedBox(height: 4),
                          Text(title, style: const TextStyle(color: Colors.white,
                            fontSize: 19, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 3),
                          const Text('Keep your details up to date',
                            style: TextStyle(color: Colors.white70, fontSize: 12)),
                        ],
                      )),
                    ]),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 10, bottom: 12),
                      child: OutlinedButton.icon(
                        onPressed: _saving ? null : _chooseProfilePhoto,
                        icon: const Icon(Icons.add_a_photo_outlined),
                        label: Text(_selectedProfilePhotoBytes != null
                            ? 'Photo selected — save profile'
                            : (_profilePhotoUrl == null ? 'Add profile photo' : 'Change profile photo')),
                      ),
                    ),
                  ),
                  _FrostedPanel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _sectionTitle(Icons.person_outline_rounded, 'PERSONAL DETAILS'),
                        _field(_name, 'Full name *', validator: (v) =>
                          v == null || v.trim().length < 2
                            ? 'Kam se kam 2 characters likhein' : null),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 13),
                          child: TextFormField(initialValue: _email, readOnly: true,
                            style: const TextStyle(color: Colors.white70),
                            decoration: const InputDecoration(
                              labelText: 'Email address',
                              helperText: 'Email address yahan change nahi ho sakta',
                              prefixIcon: Icon(Icons.mail_outline_rounded))),
                        ),
                        _field(_phone, 'Phone number', keyboardType: TextInputType.phone),
                        const SizedBox(height: 12),
                        JarvisGlassCard(
                          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                          child: Row(
                            children: [
                              const Icon(Icons.star_rounded, color: Color(0xFFFFD166), size: 30),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _averageRating == null ? 'No ratings yet' : _averageRating!.toStringAsFixed(1),
                                      style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '$_reviewCount completed engagement review${_reviewCount == 1 ? '' : 's'}',
                                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (widget.isArtist) ...[
                          _sectionTitle(Icons.stars_rounded, 'ARTIST INFORMATION'),
                          _field(_category, 'Artist category', hint: 'Actor, Singer, Dancer...'),
                          _field(_city, 'City', hint: 'Your current city'),
                          _field(_experienceYears, 'Professional experience (years)',
                            keyboardType: TextInputType.number,
                            helperText: '0 se 60 saal tak',
                            validator: (value) {
                              final years = int.tryParse(value?.trim() ?? '');
                              if (years == null || years < 0 || years > 60) {
                                return '0 se 60 ke beech valid years likhein';
                              }
                              return null;
                            }),
                          _field(_skills, 'Skills',
                            hint: 'Acting, Singing, Dance, Voice-over...',
                            minLines: 2, maxLines: 4, maxLength: 1200,
                            helperText: 'Apni skills comma se alag karke likhein'),
                          _field(_bio, 'Artist bio',
                            hint: 'Apne talent, training aur experience ke baare mein batayein...',
                            minLines: 3, maxLines: 5, maxLength: 1500),
                          _field(_languages, 'Languages',
                            hint: 'Hindi, English, Awadhi...', maxLength: 500),
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: .055),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: Colors.white24)),
                            child: SwitchListTile.adaptive(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                              value: _profilePublic,
                              activeColor: const Color(0xFFFF8CCF),
                              onChanged: (value) => setState(() => _profilePublic = value),
                              title: const Text('Public artist profile',
                                style: TextStyle(color: Colors.white)),
                              subtitle: Text(_profilePublic
                                ? 'Hirers Discover Artists mein aapki profile dekh sakte hain.'
                                : 'Profile Hirers se hidden rahegi. Save Profile dabakar badlav save karein.',
                                style: const TextStyle(color: Colors.white70, fontSize: 12)),
                              secondary: const Icon(Icons.visibility_outlined,
                                color: Color(0xFFFFA5DA)),
                            ),
                          ),
                        ] else ...[
                          _sectionTitle(Icons.business_center_outlined, 'ORGANIZATION DETAILS'),
                          _field(_organization, 'Organization name'),
                          _field(_organizationType, 'Organization type'),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: () => Navigator.push(context, MaterialPageRoute(
                              builder: (_) => const HirerVerificationScreen(),
                            )),
                            icon: const Icon(Icons.verified_user_outlined),
                            label: const Text('HIRER ORGANIZATION VERIFICATION'),
                          ),
                        ],
                        const SizedBox(height: 20),
                        _GradientAuthButton(
                          label: _saving ? 'SAVING...' : 'SAVE PROFILE',
                          onPressed: _saving ? null : _save),
                      ],
                    ),
                  ),
                ],
              ),
            ),
      ),
    );
  }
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

