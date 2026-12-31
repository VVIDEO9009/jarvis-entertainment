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
                              activeThumbColor: const Color(0xFFFF8CCF),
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
