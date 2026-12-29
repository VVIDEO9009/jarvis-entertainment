import 'package:flutter/material.dart';
import 'api_service.dart';
import 'auth_storage.dart';

void main() => runApp(const JarvisEntertainmentApp());

class JarvisEntertainmentApp extends StatelessWidget {
  const JarvisEntertainmentApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'JARVIS ENTERTAINMENT',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF8055FF),
        brightness: Brightness.dark,
      ),
      scaffoldBackgroundColor: const Color(0xFF10101A),
      useMaterial3: true,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF1B1B29),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
    ),
    home: const WelcomeScreen(),
  );
}

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.movie_creation_outlined, size: 76),
              const SizedBox(height: 24),
              Text(
                'JARVIS ENTERTAINMENT',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 12),
              Text('Talent meets opportunity.',
                style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 36),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => _openRegistration(context, 'artist'),
                  child: const Text('I AM AN ARTIST'),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => _openRegistration(context, 'hirer'),
                  child: const Text('I WANT TO HIRE ARTISTS'),
                ),
              ),
              const SizedBox(height: 20),
              TextButton(
                onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const LoginScreen())),
                child: const Text('Already have an account? Login'),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  void _openRegistration(BuildContext context, String role) =>
      Navigator.push(context, MaterialPageRoute(
        builder: (_) => RegistrationScreen(role: role),
      ));
}

class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({super.key, required this.role});
  final String role;

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _phone = TextEditingController();
  final _category = TextEditingController();
  final _city = TextEditingController();
  final _organization = TextEditingController();
  final _organizationType = TextEditingController();
  final _api = ApiService();
  final _storage = AuthStorage();
  bool _loading = false;
  bool _hidePassword = true;
  bool get _isArtist => widget.role == 'artist';

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _phone.dispose();
    _category.dispose();
    _city.dispose();
    _organization.dispose();
    _organizationType.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final result = _isArtist
        ? await _api.registerArtist(
            fullName: _name.text,
            email: _email.text,
            password: _password.text,
            phone: _phone.text,
            category: _category.text,
            city: _city.text,
          )
        : await _api.registerHirer(
            fullName: _name.text,
            email: _email.text,
            password: _password.text,
            phone: _phone.text,
            organizationName: _organization.text,
            organizationType: _organizationType.text,
          );

      final token = result['access_token'] as String?;
      final user = result['user'] as Map<String, dynamic>?;
      if (token == null || user == null) {
        throw ApiException('Server response incomplete. Please try again.');
      }
      await _storage.saveToken(token);
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => RoleDashboard(user: user)),
        (_) => false,
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Account create hua, lekin session save nahi ho paaya. Login karein.')),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _isArtist ? 'Artist Registration' : 'Hirer Registration';
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(title, style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 8),
              const Text('Apni details bhariye. * wale fields zaroori hain.'),
              const SizedBox(height: 24),
              _field(_name, 'Full name *',
                validator: (v) => v == null || v.trim().length < 2
                  ? 'Kam se kam 2 characters likhein' : null),
              const SizedBox(height: 14),
              _field(_email, 'Email address *',
                keyboardType: TextInputType.emailAddress,
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'Email zaroori hai';
                  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim())) {
                    return 'Valid email likhein';
                  }
                  return null;
                }),
              const SizedBox(height: 14),
              TextFormField(
                controller: _password,
                obscureText: _hidePassword,
                validator: (v) => v == null || v.length < 8
                  ? 'Password kam se kam 8 characters ka ho' : null,
                decoration: InputDecoration(
                  labelText: 'Password *',
                  suffixIcon: IconButton(
                    onPressed: () => setState(() => _hidePassword = !_hidePassword),
                    icon: Icon(_hidePassword ? Icons.visibility : Icons.visibility_off),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              _field(_phone, 'Phone number (optional)',
                keyboardType: TextInputType.phone),
              const SizedBox(height: 14),
              if (_isArtist) ...[
                _field(_category, 'Artist category (e.g. Actor, Singer)'),
                const SizedBox(height: 14),
                _field(_city, 'City'),
              ] else ...[
                _field(_organization, 'Company / Organization name'),
                const SizedBox(height: 14),
                _field(_organizationType, 'Organization type'),
              ],
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _loading ? null : _submit,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: _loading
                    ? const SizedBox(width: 20, height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('CREATE ACCOUNT'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) => TextFormField(
    controller: controller,
    keyboardType: keyboardType,
    validator: validator,
    decoration: InputDecoration(labelText: label),
  );
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _api = ApiService();
  final _storage = AuthStorage();
  bool _loading = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final result = await _api.login(
        email: _email.text.trim(),
        password: _password.text,
      );
      final token = result['access_token'] as String?;
      final user = result['user'] as Map<String, dynamic>?;
      if (token == null || user == null) {
        throw ApiException('Server response incomplete. Please try again.');
      }
      await _storage.saveToken(token);
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => RoleDashboard(user: user)),
        (_) => false,
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Login session save nahi ho paaya. Dobara try karein.')),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Login')),
    body: Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Welcome back',
            style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 24),
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            validator: (v) => v == null || v.trim().isEmpty
              ? 'Email zaroori hai' : null,
            decoration: const InputDecoration(labelText: 'Email address'),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _password,
            obscureText: true,
            validator: (v) => v == null || v.isEmpty
              ? 'Password zaroori hai' : null,
            decoration: const InputDecoration(labelText: 'Password'),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _loading ? null : _login,
            child: Text(_loading ? 'PLEASE WAIT...' : 'LOGIN'),
          ),
        ],
      ),
    ),
  );
}

class RoleDashboard extends StatelessWidget {
  const RoleDashboard({super.key, required this.user});
  final Map<String, dynamic> user;

  @override
  Widget build(BuildContext context) {
    final role = user['role'] as String? ?? 'user';
    final isArtist = role == 'artist';
    final name = user['full_name'] as String? ?? 'Member';

    return Scaffold(
      appBar: AppBar(
        title: Text(isArtist ? 'Artist Dashboard' : 'Hirer Dashboard'),
        actions: [
          IconButton(
            tooltip: 'Logout',
            onPressed: () async {
              await AuthStorage().clearToken();
              if (!context.mounted) return;
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => const WelcomeScreen()),
                (_) => false,
              );
            },
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Namaste, $name',
            style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(isArtist
            ? 'Apni talent profile ko taiyar karein aur naye opportunities dekhein.'
            : 'Artists discover karein aur apne casting projects manage karein.'),
          const SizedBox(height: 24),
          _DashboardTile(
            icon: Icons.person_outline,
            title: isArtist ? 'My Artist Profile' : 'Organization Profile',
            subtitle: 'Profile details aur information',
            onTap: () => Navigator.push(context, MaterialPageRoute(
              builder: (_) => ProfileScreen(isArtist: isArtist),
            )),
          ),
          _DashboardTile(
            icon: isArtist ? Icons.video_library_outlined : Icons.post_add,
            title: isArtist ? 'My Portfolio' : 'Post a Casting Project',
            subtitle: isArtist
              ? 'Photos, videos aur showreel add karein'
              : 'Naye artists ke liye project publish karein',
          ),
          _DashboardTile(
            icon: isArtist ? Icons.work_outline : Icons.search,
            title: isArtist ? 'Casting Opportunities' : 'Find Artists',
            subtitle: isArtist
              ? 'Relevant projects aur auditions dekhein'
              : 'Talent categories mein artists search karein',
          ),
          _DashboardTile(
            icon: Icons.chat_bubble_outline,
            title: 'Messages',
            subtitle: 'Secure communication (coming next)',
          ),
          const SizedBox(height: 16),
          const Text(
            'Dashboard ka basic structure taiyar hai. Profile, portfolio, casting aur messaging features agle development steps mein connect honge.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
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
    child: ListTile(
      leading: Icon(icon, size: 28),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    ),
  );
}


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
  final _api = ApiService();
  final _storage = AuthStorage();
  bool _loading = true;
  bool _saving = false;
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
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final token = await _storage.readToken();
      if (token == null) throw ApiException('Session nahi mila. Dobara login karein.');
      final data = await _api.getMyProfile(token);
      final user = data['user'] as Map<String, dynamic>;
      _name.text = user['full_name'] as String? ?? '';
      _email = user['email'] as String?;
      _phone.text = user['phone'] as String? ?? '';
      if (widget.isArtist) {
        _category.text = data['category'] as String? ?? '';
        _city.text = data['city'] as String? ?? '';
      } else {
        _organization.text = data['organization_name'] as String? ?? '';
        _organizationType.text = data['organization_type'] as String? ?? '';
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
      } else {
        await _api.updateHirerProfile(
          token: token,
          fullName: _name.text,
          phone: _phone.text,
          organizationName: _organization.text,
          organizationType: _organizationType.text,
        );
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

  @override
  Widget build(BuildContext context) {
    final title = widget.isArtist ? 'My Artist Profile' : 'Organization Profile';
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: _loading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
          ? Center(child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(_error!, textAlign: TextAlign.center),
            ))
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(title, style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _name,
                    decoration: const InputDecoration(labelText: 'Full name *'),
                    validator: (v) => v == null || v.trim().length < 2
                      ? 'Kam se kam 2 characters likhein' : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    initialValue: _email,
                    readOnly: true,
                    decoration: const InputDecoration(labelText: 'Email (read only)'),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'Phone number'),
                  ),
                  const SizedBox(height: 14),
                  if (widget.isArtist) ...[
                    TextFormField(
                      controller: _category,
                      decoration: const InputDecoration(labelText: 'Artist category'),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _city,
                      decoration: const InputDecoration(labelText: 'City'),
                    ),
                  ] else ...[
                    TextFormField(
                      controller: _organization,
                      decoration: const InputDecoration(labelText: 'Organization name'),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _organizationType,
                      decoration: const InputDecoration(labelText: 'Organization type'),
                    ),
                  ],
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: Text(_saving ? 'SAVING...' : 'SAVE PROFILE'),
                  ),
                ],
              ),
            ),
    );
  }
}
