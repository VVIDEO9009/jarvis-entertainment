import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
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

      final verificationEmail = result['email'] as String? ?? _email.text.trim();
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => VerifyEmailScreen(email: verificationEmail),
        ),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Registration complete nahi ho paayi. Dobara try karein.')),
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

class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({super.key, required this.email});
  final String email;

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  final _formKey = GlobalKey<FormState>();
  final _code = TextEditingController();
  final _api = ApiService();
  final _storage = AuthStorage();
  bool _loading = false;
  bool _resending = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final result = await _api.verifyEmail(email: widget.email, code: _code.text.trim());
      final token = result['access_token'] as String?;
      final user = result['user'] as Map<String, dynamic>?;
      if (token == null || user == null) {
        throw ApiException('Verification response incomplete. Please try again.');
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
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Verification complete nahi ho paayi. Dobara try karein.')),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resend() async {
    setState(() => _resending = true);
    try {
      await _api.resendEmailVerification(email: widget.email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Agar account verify hona baaki hai, naya code bhej diya jayega.')),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Verify email')),
    body: SafeArea(
      child: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('Email verification', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 12),
            Text('6-digit code ' + widget.email + ' par bheja gaya hai. Code 10 minutes tak valid rahega.'),
            const SizedBox(height: 24),
            TextFormField(
              controller: _code,
              keyboardType: TextInputType.number,
              maxLength: 6,
              validator: (value) => value == null || value.trim().length != 6 || int.tryParse(value.trim()) == null
                ? '6-digit code enter karein' : null,
              decoration: const InputDecoration(labelText: 'Verification code'),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _loading ? null : _verify,
              child: Text(_loading ? 'VERIFYING...' : 'VERIFY EMAIL'),
            ),
            TextButton(
              onPressed: _resending ? null : _resend,
              child: Text(_resending ? 'SENDING...' : 'Resend verification code'),
            ),
          ],
        ),
      ),
    ),
  );
}

class PasswordResetScreen extends StatefulWidget {
  const PasswordResetScreen({super.key, this.initialEmail = ''});
  final String initialEmail;

  @override
  State<PasswordResetScreen> createState() => _PasswordResetScreenState();
}

class _PasswordResetScreenState extends State<PasswordResetScreen> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _newPassword = TextEditingController();
  final _api = ApiService();
  bool _loading = false;
  bool _codeRequested = false;

  @override
  void initState() {
    super.initState();
    _email.text = widget.initialEmail;
  }

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _newPassword.dispose();
    super.dispose();
  }

  Future<void> _requestCode() async {
    final email = _email.text.trim();
    if (!RegExp(r'^[^@\\s]+@[^@\\s]+\\.[^@\\s]+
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

  Future<void> _forgotPassword() async {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PasswordResetScreen(initialEmail: _email.text.trim()),
      ),
    );
  }

  Future<void> _resendVerification() async {
    final email = _email.text.trim();
    if (email.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pehle email address enter karein.')),
      );
      return;
    }
    setState(() => _loading = true);
    try {
      await _api.resendEmailVerification(email: email);
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => VerifyEmailScreen(email: email)),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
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
          TextButton(
            onPressed: _loading ? null : _forgotPassword,
            child: const Text('Forgot password?'),
          ),
          TextButton(
            onPressed: _loading ? null : _resendVerification,
            child: const Text('Email verify nahi hua? Resend code'),
          ),
        ],
      ),
    ),
  );
}

class RoleDashboard extends StatefulWidget {
  const RoleDashboard({super.key, required this.user});
  final Map<String, dynamic> user;
  @override
  State<RoleDashboard> createState() => _RoleDashboardState();
}

class _RoleDashboardState extends State<RoleDashboard> {
  bool _checkingAdmin = true;
  bool _isAdmin = false;

  @override
  void initState() {
    super.initState();
    _checkAdmin();
  }

  Future<void> _checkAdmin() async {
    final token = await AuthStorage().readToken();
    var allowed = false;
    if (token != null) allowed = await ApiService().isAdmin(token);
    if (!mounted) return;
    setState(() { _isAdmin = allowed; _checkingAdmin = false; });
  }

  @override
  Widget build(BuildContext context) {
    if (_checkingAdmin) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_isAdmin) return const AdminDashboardScreen();

    final role = widget.user['role'] as String? ?? 'user';
    final isArtist = role == 'artist';
    final name = widget.user['full_name'] as String? ?? 'Member';
    return Scaffold(
      appBar: AppBar(
        title: Text(isArtist ? 'Artist Dashboard' : 'Hirer Dashboard'),
        actions: [
          IconButton(
            tooltip: 'Logout',
            onPressed: () async {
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
          Text('Namaste, $name', style: Theme.of(context).textTheme.headlineSmall),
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
              builder: (_) => ProfileScreen(isArtist: isArtist))),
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
          const Card(child: ListTile(
            leading: Icon(Icons.shield_outlined),
            title: Text('Secure Casting Communication'),
            subtitle: Text('Chat sirf project application ke andar available hai. Private contact details share na karein.'),
          )),
        ],
      ),
    );
  }
}

class AiAssistantScreen extends StatefulWidget {
  const AiAssistantScreen({super.key, required this.isArtist});
  final bool isArtist;
  @override
  State<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends State<AiAssistantScreen> {
  final _api = ApiService();
  final _storage = AuthStorage();
  bool _loading = true;
  String? _error;
  List<String> _tips = [];
  List<Map<String, dynamic>> _recommendations = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final token = await _storage.readToken();
      if (token == null) throw ApiException('Please login again.');
      final coach = await _api.getAiProfileCoaching(token);
      final tips = (coach['tips'] as List? ?? []).map((e) => e.toString()).toList();
      final recommendations = widget.isArtist
        ? await _api.getAiRecommendations(token) : <Map<String, dynamic>>[];
      if (!mounted) return;
      setState(() {
        _tips = tips;
        _recommendations = recommendations;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() { _error = e.message; _loading = false; });
    } catch (_) {
      if (mounted) setState(() { _error = 'AI Assistant abhi load nahi ho paaya.'; _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('JARVIS AI Assistant')),
    body: _loading
      ? const Center(child: CircularProgressIndicator())
      : _error != null
        ? Center(child: Padding(padding: const EdgeInsets.all(20), child: Text(_error!)))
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
                if (_recommendations.isEmpty)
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
              ],
              const SizedBox(height: 12),
              const Text('AI matching is an early rule-based version. Scores are suggestions, not guarantees or automatic selection decisions.'),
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
  List<Map<String, dynamic>> _photoVerifications = [];
  List<Map<String, dynamic>> _imageReviews = [];
  List<Map<String, dynamic>> _managedUsers = [];
  List<Map<String, dynamic>> _accountActions = [];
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

  Future<void> _load() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final token = await _token();
      final overview = await _api.getAdminOverview(token);
      final reports = await _api.getAdminMessageReports(token);
      final photoVerifications = await _api.getPendingPhotoVerifications(token);
      final imageReviews = await _api.getAdminImageReviews(token, status: 'all');
      final managedUsers = await _api.getAdminUsers(token);
      final accountActions = await _api.getAdminAccountActions(token);
      if (!mounted) return;
      setState(() {
        _overview = overview;
        _reports = reports;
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
    body: _loading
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
      title: Text(widget.isArtist ? 'Casting Opportunities' : 'My Casting Projects'),
      actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
    ),
    floatingActionButton: widget.isArtist ? null : FloatingActionButton.extended(
      onPressed: _create, icon: const Icon(Icons.add), label: const Text('Post project')),
    body: Column(children: [
      if (widget.isArtist) Padding(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          TextField(controller: _query, decoration: const InputDecoration(
            labelText: 'Project title', prefixIcon: Icon(Icons.search))),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: TextField(controller: _category,
              decoration: const InputDecoration(labelText: 'Category'))),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: _city,
              decoration: const InputDecoration(labelText: 'City'))),
          ]),
          const SizedBox(height: 8),
          SizedBox(width: double.infinity, child: FilledButton(
            onPressed: _loading ? null : _load, child: const Text('SEARCH PROJECTS'))),
        ]),
      ),
      const Divider(height: 1),
      Expanded(child: _loading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
          ? Center(child: Text(_error!, textAlign: TextAlign.center))
          : _projects.isEmpty
            ? Center(child: Text(widget.isArtist
                ? 'Abhi koi open casting project nahi mila.'
                : 'Aapne abhi koi casting project post nahi kiya.'))
            : ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: _projects.length,
                itemBuilder: (context, index) {
                  final p = _projects[index];
                  final closed = p['status'] == 'closed';
                  final deadline = p['deadline'] as String?;
                  return Card(child: ListTile(
                    title: Text(p['title'] as String? ?? 'Casting project'),
                    subtitle: Text(
                      '${p['category'] ?? 'Talent'} • ${p['city'] ?? ''}'
                      '\n${p['description'] ?? ''}'
                      '${(p['compensation'] as String?)?.isNotEmpty == true ? '\nCompensation: ${p['compensation']}' : ''}'
                      '${deadline == null ? '' : '\nDeadline: $deadline'}',
                      maxLines: 5, overflow: TextOverflow.ellipsis),
                    isThreeLine: true,
                    trailing: widget.isArtist
                      ? FilledButton(
                          onPressed: () => _apply(p),
                          child: const Text('APPLY'))
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextButton(
                              onPressed: () => _viewApplicants(p),
                              child: const Text('APPLICANTS')),
                            if (!closed) TextButton(
                              onPressed: () => _close(p),
                              child: const Text('CLOSE')),
                          ],
                        ),
                  ));
                },
              )),
    ]),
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
    final date = DateTime.tryParse(audition['scheduled_at'] as String? ?? '');
    final dateText = date == null ? '' : MaterialLocalizations.of(context).formatFullDate(date.toLocal());
    final mode = (audition['mode'] ?? '').toString().toUpperCase();
    final place = audition['mode'] == 'online' ? (audition['meeting_url'] ?? '').toString() : (audition['location'] ?? '').toString();
    final instructions = (audition['instructions'] ?? '').toString();
    return '\nAUDITION INVITATION\n$dateText • $mode\n$place' + (instructions.isEmpty ? '' : '\nInstructions: $instructions');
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
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('My Applications'),
      actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
    ),
    body: _loading
      ? const Center(child: CircularProgressIndicator())
      : _error != null
        ? Center(child: Text(_error!, textAlign: TextAlign.center))
        : _applications.isEmpty
          ? const Center(child: Text('Aapne abhi kisi project mein apply nahi kiya.'))
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _applications.length,
              itemBuilder: (context, index) {
                final item = _applications[index];
                final status = item['status'] as String? ?? 'submitted';
                return Card(
                  child: ListTile(
                    leading: const Icon(Icons.assignment_outlined),
                    title: Text(item['project_title'] as String? ?? 'Casting project'),
                    subtitle: Text(
                      (item['project_category'] ?? 'Talent').toString() + ' • ' +
                      (item['project_city'] ?? '').toString() +
                      '\nStatus: ' + status.toUpperCase() +
                      '\n' + (item['message'] ?? '').toString() +
                      _auditionSummary(item['audition']),
                    ),
                    isThreeLine: true,
                    trailing: Wrap(
                      spacing: 4,
                      children: [
                        if (status == 'submitted' || status == 'shortlisted')
                          IconButton(
                            tooltip: 'Withdraw application',
                            icon: const Icon(Icons.undo),
                            onPressed: () => _withdraw(item),
                          ),
                        if (status != 'withdrawn')
                          IconButton(
                            tooltip: 'Open secure casting chat',
                            icon: const Icon(Icons.lock_outline),
                            onPressed: () => Navigator.push(context, MaterialPageRoute(
                              builder: (_) => CastingChatScreen(
                                applicationId: item['id'] as int,
                                title: item['project_title'] as String? ?? 'Casting project',
                              ),
                            )),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
  );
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
  final _experienceYears = TextEditingController(text: '0');
  final _skills = TextEditingController();
  final _bio = TextEditingController();
  final _languages = TextEditingController();
  final _api = ApiService();
  final _storage = AuthStorage();
  bool _loading = true;
  bool _saving = false;
  bool _profilePublic = true;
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
      _name.text = user['full_name'] as String? ?? '';
      _email = user['email'] as String?;
      _phone.text = user['phone'] as String? ?? '';
      if (widget.isArtist) {
        _category.text = data['category'] as String? ?? '';
        _city.text = data['city'] as String? ?? '';
        final details = await _api.getArtistProfileDetails(token);
        final visibility = await _api.getArtistProfileVisibility(token);
        _profilePublic = visibility['is_public'] as bool? ?? true;
        _experienceYears.text = (details['experience_years'] ?? 0).toString();
        _skills.text = details['skills'] as String? ?? '';
        _bio.text = details['bio'] as String? ?? '';
        _languages.text = details['languages'] as String? ?? '';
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
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _experienceYears,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Professional experience (years)',
                        helperText: '0 se 60 saal tak',
                      ),
                      validator: (value) {
                        final years = int.tryParse(value?.trim() ?? '');
                        if (years == null || years < 0 || years > 60) {
                          return '0 se 60 ke beech valid years likhein';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _skills,
                      minLines: 3,
                      maxLines: 5,
                      maxLength: 1200,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Skills',
                        hintText: 'Acting, Singing, Dance, Voice-over...',
                        helperText: 'Apni skills comma se alag karke likhein',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _bio,
                      minLines: 3,
                      maxLines: 5,
                      maxLength: 1500,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Artist bio',
                        hintText: 'Apne talent, training aur experience ke baare mein batayein...',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _languages,
                      maxLength: 500,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Languages',
                        hintText: 'Hindi, English, Awadhi...',
                        helperText: 'Woh languages likhein jinmein aap kaam kar sakte hain',
                      ),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      value: _profilePublic,
                      onChanged: (value) => setState(() => _profilePublic = value),
                      title: const Text('Public artist profile'),
                      subtitle: Text(_profilePublic
                        ? 'Hirers Discover Artists mein aapki profile dekh sakte hain.'
                        : 'Profile Hirers se hidden rahegi. Save Profile dabakar badlav save karein.'),
                      secondary: const Icon(Icons.visibility_outlined),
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
        IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
      ],
    ),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            children: [
              TextField(
                controller: _name,
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  labelText: 'Artist name',
                  prefixIcon: Icon(Icons.person_search),
                ),
                onSubmitted: (_) => _load(),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _category,
                      decoration: const InputDecoration(
                        labelText: 'Category',
                        hintText: 'Actor, Singer...',
                        prefixIcon: Icon(Icons.category_outlined),
                      ),
                      onSubmitted: (_) => _load(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _city,
                      decoration: const InputDecoration(
                        labelText: 'City',
                        prefixIcon: Icon(Icons.location_city),
                      ),
                      onSubmitted: (_) => _load(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _loading ? null : _load,
                      icon: const Icon(Icons.search),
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
                    icon: const Icon(Icons.filter_alt_off),
                  ),
                ],
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
              ? Center(child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      FilledButton(onPressed: _load, child: const Text('RETRY')),
                    ],
                  ),
                ))
              : _items.isEmpty
                ? const Center(
                    child: Text('Koi public artist result nahi mila. Filters badal kar dekhein.'),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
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
                      return Card(
                        child: ListTile(
                          leading: _thumbnail(item),
                          title: Text(item['title'] as String? ?? 'Portfolio work'),
                          subtitle: Text(
                            '$artist • $category' +
                            (city.isEmpty ? '' : ' • $city') +
                            (experience == 0 ? '' : '\nExperience: $experience years') +
                            (skills.isEmpty ? '' : '\nSkills: $skills') +
                            (languages.isEmpty ? '' : '\nLanguages: $languages') +
                            (bio.isEmpty ? '' : '\n$bio') +
                            (description.isEmpty ? '' : '\n$description'),
                            maxLines: 7,
                            overflow: TextOverflow.ellipsis,
                          ),
                          isThreeLine: description.isNotEmpty,
                          onTap: () {
                            final artistId =
                                (item['artist_user_id'] as num?)?.toInt() ?? 0;
                            if (artistId > 0) {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => PublicArtistProfileScreen(
                                    artistUserId: artistId,
                                  ),
                                ),
                              );
                            }
                          },
                        ),
                      );
                    },
                  ),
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
  String? _token;
  String? _error;
  bool _loading = true;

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
      if (mounted) setState(() => _profile = profile);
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
                                const CircleAvatar(
                                  radius: 30,
                                  child: Icon(Icons.person, size: 34),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  name,
                                  style: Theme.of(context).textTheme.headlineSmall,
                                ),
                                const SizedBox(height: 4),
                                Text(category + (city.isEmpty ? '' : ' • ' + city)),
                                if (experience > 0) ...[
                                  const SizedBox(height: 8),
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
    setState(() { _loading = true; _error = null; });
    try {
      _items = await _api.getMyPortfolio(await _token());
    } catch (e) {
      _error = e is ApiException ? e.message : 'Portfolio load nahi ho paaya.';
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
      _load();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('My Portfolio'),
      actions: [
        IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
      ],
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: _add,
      icon: const Icon(Icons.add),
      label: const Text('Add work'),
    ),
    body: _loading
      ? const Center(child: CircularProgressIndicator())
      : _error != null
        ? Center(child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_error!, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                FilledButton(onPressed: _load, child: const Text('RETRY')),
              ],
            ),
          ))
        : _items.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: Text(
                  'Abhi portfolio khaali hai. Add work dabakar apne photo, video ya showreel ka link jodein.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
              itemCount: _items.length,
              itemBuilder: (context, index) {
                final item = _items[index];
                final type = item['media_type'] as String? ?? 'photo';
                final title = item['title'] as String? ?? 'Untitled';
                return Card(
                  child: ListTile(
                    leading: Icon(
                      type == 'video' || type == 'showreel'
                        ? Icons.play_circle_outline
                        : Icons.image_outlined,
                    ),
                    title: Text(title),
                    subtitle: Text(
                      type.toUpperCase() +
                      (item['is_public'] == true ? ' • Public' : ' • Private') +
                      '\n' + (item['media_url'] as String? ?? ''),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    isThreeLine: true,
                    trailing: IconButton(
                      tooltip: 'Delete',
                      onPressed: () => _delete(item),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ),
                );
              },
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
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Photo gallery se upload kar sakte hain (JPEG, PNG, WEBP; max 8 MB). Video aur showreel ke liye abhi link use karein.',
          ),
          const SizedBox(height: 20),
          TextFormField(
            controller: _title,
            decoration: const InputDecoration(labelText: 'Title *'),
            validator: (v) => v == null || v.trim().length < 2
              ? 'Title kam se kam 2 characters ka ho' : null,
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            value: _type,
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
            icon: const Icon(Icons.photo_library_outlined),
            label: Text(_selectedImage == null ? 'CHOOSE PHOTO FROM GALLERY' : 'CHANGE SELECTED PHOTO'),
          ),
          if (_selectedImage != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Selected: ${_selectedImage!.name}', maxLines: 2, overflow: TextOverflow.ellipsis),
            ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _url,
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
          TextFormField(
            controller: _description,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Description (optional)'),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Public portfolio item'),
            subtitle: const Text('Public item artist discovery mein dikhaya ja sakta hai.'),
            value: _public,
            onChanged: (value) => setState(() => _public = value),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'SAVING...' : 'SAVE PORTFOLIO ITEM'),
          ),
        ],
      ),
    ),
  );
}



class CastingChatScreen extends StatefulWidget {
  const CastingChatScreen({
    super.key, required this.applicationId, required this.title,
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
      final rows = await _api.getCastingMessages(
        token: token, applicationId: widget.applicationId,
      );
      final blockStatus = await _api.getCastingBlockStatus(
        token: token, applicationId: widget.applicationId,
      );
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
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.title),
      actions: [
        IconButton(
          tooltip: _blockedByMe == true ? 'Unblock participant' : 'Block participant',
          onPressed: _blockBusy || _blockedByOther == true || _blockedByMe == null
              ? null : _toggleBlock,
          icon: _blockBusy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : Icon(_blockedByMe == true ? Icons.lock_open : Icons.block),
        ),
        IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
      ],
    ),
    body: Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: const Text(
            'JARVIS secure chat: phone number, email, external links aur social handles share karna allowed nahi hai.',
            textAlign: TextAlign.center,
          ),
        ),
        if (_blockedByMe == true || _blockedByOther == true)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            color: Theme.of(context).colorScheme.errorContainer,
            child: Text(
              _blockedByMe == true
                  ? 'Aapne is participant ko block kiya hai. Messages band hain.'
                  : 'Is participant ne aapko block kiya hai. Messages band hain.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer),
            ),
          ),
        Expanded(
          child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
              ? Center(child: Text(_error!, textAlign: TextAlign.center))
              : _messages.isEmpty
                ? const Center(child: Text('Abhi conversation shuru nahi hui.'))
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.all(12),
                    itemCount: _messages.length,
                    itemBuilder: (context, index) {
                      final item = _messages[index];
                      return Align(
                        alignment: Alignment.centerLeft,
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 6),
                                    child: Text(item['body'] as String? ?? ''),
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  tooltip: 'Report message',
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
                      );
                    },
                  ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    enabled: _blockedByMe == false && _blockedByOther == false && !_sending,
                    controller: _message,
                    minLines: 1,
                    maxLines: 4,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      hintText: 'Project ke baare mein message likhein...',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _sending || _blockedByMe != false || _blockedByOther != false ? null : _send,
                  icon: _sending
                    ? const SizedBox(
                        width: 18, height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send),
                ),
              ],
            ),
          ),
        ),
      ],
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
      actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
    ),
    body: _loading
      ? const Center(child: CircularProgressIndicator())
      : ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('Casting teams ko batayein ki aap kis din available hain ya busy. Aapki dates private rahengi jab tak availability sharing feature enable na ho.'),
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: _chooseDate,
              icon: const Icon(Icons.calendar_today),
              label: Text(_dateKey(_selectedDate)),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _status,
              decoration: const InputDecoration(labelText: 'Availability status'),
              items: const [
                DropdownMenuItem(value: 'available', child: Text('Available')),
                DropdownMenuItem(value: 'unavailable', child: Text('Busy / Unavailable')),
              ],
              onChanged: (value) { if (value != null) setState(() => _status = value); },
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
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'SAVING...' : 'SAVE DATE'),
            ),
            const SizedBox(height: 24),
            Text('Saved dates', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            if (_error != null) Text(_error!),
            if (_entries.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Text('Abhi koi date save nahi hai.'),
              ),
            ..._entries.map((item) {
              final available = item['status'] == 'available';
              return Card(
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
              );
            }),
          ],
        ),
  );
}
).hasMatch(email)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Valid email address enter karein.')),
      );
      return;
    }
    setState(() => _loading = true);
    try {
      await _api.requestPasswordReset(email: email);
      if (!mounted) return;
      setState(() => _codeRequested = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Agar account eligible hai, reset code email par bhej diya jayega.')),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resetPassword() async {
    final code = _code.text.trim();
    if (code.length != 6 || int.tryParse(code) == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('6-digit reset code enter karein.')),
      );
      return;
    }
    if (_newPassword.text.length < 8) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Naya password kam se kam 8 characters ka ho.')),
      );
      return;
    }
    setState(() => _loading = true);
    try {
      await _api.resetPassword(
        email: _email.text.trim(),
        code: code,
        newPassword: _newPassword.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password reset ho gaya. Ab naye password se login karein.')),
      );
      Navigator.pop(context);
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Reset password')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Forgot password?', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 12),
          const Text('Apne verified email par one-time reset code mangwayein.'),
          const SizedBox(height: 24),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Email address'),
          ),
          if (_codeRequested) ...[
            const SizedBox(height: 14),
            TextField(
              controller: _code,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(labelText: '6-digit reset code'),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _newPassword,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'New password'),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _loading ? null : (_codeRequested ? _resetPassword : _requestCode),
            child: Text(_loading ? 'PLEASE WAIT...' : (_codeRequested ? 'RESET PASSWORD' : 'SEND RESET CODE')),
          ),
          if (_codeRequested)
            TextButton(
              onPressed: _loading ? null : _requestCode,
              child: const Text('Resend reset code'),
            ),
        ],
      ),
    ),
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

  Future<void> _resendVerification() async {
    final email = _email.text.trim();
    if (email.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pehle email address enter karein.')),
      );
      return;
    }
    setState(() => _loading = true);
    try {
      await _api.resendEmailVerification(email: email);
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => VerifyEmailScreen(email: email)),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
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
          TextButton(
            onPressed: _loading ? null : _resendVerification,
            child: const Text('Email verify nahi hua? Resend code'),
          ),
        ],
      ),
    ),
  );
}

class RoleDashboard extends StatefulWidget {
  const RoleDashboard({super.key, required this.user});
  final Map<String, dynamic> user;
  @override
  State<RoleDashboard> createState() => _RoleDashboardState();
}

class _RoleDashboardState extends State<RoleDashboard> {
  bool _checkingAdmin = true;
  bool _isAdmin = false;

  @override
  void initState() {
    super.initState();
    _checkAdmin();
  }

  Future<void> _checkAdmin() async {
    final token = await AuthStorage().readToken();
    var allowed = false;
    if (token != null) allowed = await ApiService().isAdmin(token);
    if (!mounted) return;
    setState(() { _isAdmin = allowed; _checkingAdmin = false; });
  }

  @override
  Widget build(BuildContext context) {
    if (_checkingAdmin) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_isAdmin) return const AdminDashboardScreen();

    final role = widget.user['role'] as String? ?? 'user';
    final isArtist = role == 'artist';
    final name = widget.user['full_name'] as String? ?? 'Member';
    return Scaffold(
      appBar: AppBar(
        title: Text(isArtist ? 'Artist Dashboard' : 'Hirer Dashboard'),
        actions: [
          IconButton(
            tooltip: 'Logout',
            onPressed: () async {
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
          Text('Namaste, $name', style: Theme.of(context).textTheme.headlineSmall),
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
              builder: (_) => ProfileScreen(isArtist: isArtist))),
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
          const Card(child: ListTile(
            leading: Icon(Icons.shield_outlined),
            title: Text('Secure Casting Communication'),
            subtitle: Text('Chat sirf project application ke andar available hai. Private contact details share na karein.'),
          )),
        ],
      ),
    );
  }
}

class AiAssistantScreen extends StatefulWidget {
  const AiAssistantScreen({super.key, required this.isArtist});
  final bool isArtist;
  @override
  State<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends State<AiAssistantScreen> {
  final _api = ApiService();
  final _storage = AuthStorage();
  bool _loading = true;
  String? _error;
  List<String> _tips = [];
  List<Map<String, dynamic>> _recommendations = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final token = await _storage.readToken();
      if (token == null) throw ApiException('Please login again.');
      final coach = await _api.getAiProfileCoaching(token);
      final tips = (coach['tips'] as List? ?? []).map((e) => e.toString()).toList();
      final recommendations = widget.isArtist
        ? await _api.getAiRecommendations(token) : <Map<String, dynamic>>[];
      if (!mounted) return;
      setState(() {
        _tips = tips;
        _recommendations = recommendations;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() { _error = e.message; _loading = false; });
    } catch (_) {
      if (mounted) setState(() { _error = 'AI Assistant abhi load nahi ho paaya.'; _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('JARVIS AI Assistant')),
    body: _loading
      ? const Center(child: CircularProgressIndicator())
      : _error != null
        ? Center(child: Padding(padding: const EdgeInsets.all(20), child: Text(_error!)))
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
                if (_recommendations.isEmpty)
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
              ],
              const SizedBox(height: 12),
              const Text('AI matching is an early rule-based version. Scores are suggestions, not guarantees or automatic selection decisions.'),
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
  List<Map<String, dynamic>> _photoVerifications = [];
  List<Map<String, dynamic>> _imageReviews = [];
  List<Map<String, dynamic>> _managedUsers = [];
  List<Map<String, dynamic>> _accountActions = [];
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

  Future<void> _load() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final token = await _token();
      final overview = await _api.getAdminOverview(token);
      final reports = await _api.getAdminMessageReports(token);
      final photoVerifications = await _api.getPendingPhotoVerifications(token);
      final imageReviews = await _api.getAdminImageReviews(token, status: 'all');
      final managedUsers = await _api.getAdminUsers(token);
      final accountActions = await _api.getAdminAccountActions(token);
      if (!mounted) return;
      setState(() {
        _overview = overview;
        _reports = reports;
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
    body: _loading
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
      title: Text(widget.isArtist ? 'Casting Opportunities' : 'My Casting Projects'),
      actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
    ),
    floatingActionButton: widget.isArtist ? null : FloatingActionButton.extended(
      onPressed: _create, icon: const Icon(Icons.add), label: const Text('Post project')),
    body: Column(children: [
      if (widget.isArtist) Padding(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          TextField(controller: _query, decoration: const InputDecoration(
            labelText: 'Project title', prefixIcon: Icon(Icons.search))),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: TextField(controller: _category,
              decoration: const InputDecoration(labelText: 'Category'))),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: _city,
              decoration: const InputDecoration(labelText: 'City'))),
          ]),
          const SizedBox(height: 8),
          SizedBox(width: double.infinity, child: FilledButton(
            onPressed: _loading ? null : _load, child: const Text('SEARCH PROJECTS'))),
        ]),
      ),
      const Divider(height: 1),
      Expanded(child: _loading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
          ? Center(child: Text(_error!, textAlign: TextAlign.center))
          : _projects.isEmpty
            ? Center(child: Text(widget.isArtist
                ? 'Abhi koi open casting project nahi mila.'
                : 'Aapne abhi koi casting project post nahi kiya.'))
            : ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: _projects.length,
                itemBuilder: (context, index) {
                  final p = _projects[index];
                  final closed = p['status'] == 'closed';
                  final deadline = p['deadline'] as String?;
                  return Card(child: ListTile(
                    title: Text(p['title'] as String? ?? 'Casting project'),
                    subtitle: Text(
                      '${p['category'] ?? 'Talent'} • ${p['city'] ?? ''}'
                      '\n${p['description'] ?? ''}'
                      '${(p['compensation'] as String?)?.isNotEmpty == true ? '\nCompensation: ${p['compensation']}' : ''}'
                      '${deadline == null ? '' : '\nDeadline: $deadline'}',
                      maxLines: 5, overflow: TextOverflow.ellipsis),
                    isThreeLine: true,
                    trailing: widget.isArtist
                      ? FilledButton(
                          onPressed: () => _apply(p),
                          child: const Text('APPLY'))
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextButton(
                              onPressed: () => _viewApplicants(p),
                              child: const Text('APPLICANTS')),
                            if (!closed) TextButton(
                              onPressed: () => _close(p),
                              child: const Text('CLOSE')),
                          ],
                        ),
                  ));
                },
              )),
    ]),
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
    final date = DateTime.tryParse(audition['scheduled_at'] as String? ?? '');
    final dateText = date == null ? '' : MaterialLocalizations.of(context).formatFullDate(date.toLocal());
    final mode = (audition['mode'] ?? '').toString().toUpperCase();
    final place = audition['mode'] == 'online' ? (audition['meeting_url'] ?? '').toString() : (audition['location'] ?? '').toString();
    final instructions = (audition['instructions'] ?? '').toString();
    return '\nAUDITION INVITATION\n$dateText • $mode\n$place' + (instructions.isEmpty ? '' : '\nInstructions: $instructions');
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
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('My Applications'),
      actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
    ),
    body: _loading
      ? const Center(child: CircularProgressIndicator())
      : _error != null
        ? Center(child: Text(_error!, textAlign: TextAlign.center))
        : _applications.isEmpty
          ? const Center(child: Text('Aapne abhi kisi project mein apply nahi kiya.'))
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: _applications.length,
              itemBuilder: (context, index) {
                final item = _applications[index];
                final status = item['status'] as String? ?? 'submitted';
                return Card(
                  child: ListTile(
                    leading: const Icon(Icons.assignment_outlined),
                    title: Text(item['project_title'] as String? ?? 'Casting project'),
                    subtitle: Text(
                      (item['project_category'] ?? 'Talent').toString() + ' • ' +
                      (item['project_city'] ?? '').toString() +
                      '\nStatus: ' + status.toUpperCase() +
                      '\n' + (item['message'] ?? '').toString() +
                      _auditionSummary(item['audition']),
                    ),
                    isThreeLine: true,
                    trailing: Wrap(
                      spacing: 4,
                      children: [
                        if (status == 'submitted' || status == 'shortlisted')
                          IconButton(
                            tooltip: 'Withdraw application',
                            icon: const Icon(Icons.undo),
                            onPressed: () => _withdraw(item),
                          ),
                        if (status != 'withdrawn')
                          IconButton(
                            tooltip: 'Open secure casting chat',
                            icon: const Icon(Icons.lock_outline),
                            onPressed: () => Navigator.push(context, MaterialPageRoute(
                              builder: (_) => CastingChatScreen(
                                applicationId: item['id'] as int,
                                title: item['project_title'] as String? ?? 'Casting project',
                              ),
                            )),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
  );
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
  final _experienceYears = TextEditingController(text: '0');
  final _skills = TextEditingController();
  final _bio = TextEditingController();
  final _languages = TextEditingController();
  final _api = ApiService();
  final _storage = AuthStorage();
  bool _loading = true;
  bool _saving = false;
  bool _profilePublic = true;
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
      _name.text = user['full_name'] as String? ?? '';
      _email = user['email'] as String?;
      _phone.text = user['phone'] as String? ?? '';
      if (widget.isArtist) {
        _category.text = data['category'] as String? ?? '';
        _city.text = data['city'] as String? ?? '';
        final details = await _api.getArtistProfileDetails(token);
        final visibility = await _api.getArtistProfileVisibility(token);
        _profilePublic = visibility['is_public'] as bool? ?? true;
        _experienceYears.text = (details['experience_years'] ?? 0).toString();
        _skills.text = details['skills'] as String? ?? '';
        _bio.text = details['bio'] as String? ?? '';
        _languages.text = details['languages'] as String? ?? '';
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
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _experienceYears,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Professional experience (years)',
                        helperText: '0 se 60 saal tak',
                      ),
                      validator: (value) {
                        final years = int.tryParse(value?.trim() ?? '');
                        if (years == null || years < 0 || years > 60) {
                          return '0 se 60 ke beech valid years likhein';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _skills,
                      minLines: 3,
                      maxLines: 5,
                      maxLength: 1200,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Skills',
                        hintText: 'Acting, Singing, Dance, Voice-over...',
                        helperText: 'Apni skills comma se alag karke likhein',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _bio,
                      minLines: 3,
                      maxLines: 5,
                      maxLength: 1500,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Artist bio',
                        hintText: 'Apne talent, training aur experience ke baare mein batayein...',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _languages,
                      maxLength: 500,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Languages',
                        hintText: 'Hindi, English, Awadhi...',
                        helperText: 'Woh languages likhein jinmein aap kaam kar sakte hain',
                      ),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      value: _profilePublic,
                      onChanged: (value) => setState(() => _profilePublic = value),
                      title: const Text('Public artist profile'),
                      subtitle: Text(_profilePublic
                        ? 'Hirers Discover Artists mein aapki profile dekh sakte hain.'
                        : 'Profile Hirers se hidden rahegi. Save Profile dabakar badlav save karein.'),
                      secondary: const Icon(Icons.visibility_outlined),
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
        IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
      ],
    ),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            children: [
              TextField(
                controller: _name,
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  labelText: 'Artist name',
                  prefixIcon: Icon(Icons.person_search),
                ),
                onSubmitted: (_) => _load(),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _category,
                      decoration: const InputDecoration(
                        labelText: 'Category',
                        hintText: 'Actor, Singer...',
                        prefixIcon: Icon(Icons.category_outlined),
                      ),
                      onSubmitted: (_) => _load(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _city,
                      decoration: const InputDecoration(
                        labelText: 'City',
                        prefixIcon: Icon(Icons.location_city),
                      ),
                      onSubmitted: (_) => _load(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _loading ? null : _load,
                      icon: const Icon(Icons.search),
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
                    icon: const Icon(Icons.filter_alt_off),
                  ),
                ],
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
              ? Center(child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      FilledButton(onPressed: _load, child: const Text('RETRY')),
                    ],
                  ),
                ))
              : _items.isEmpty
                ? const Center(
                    child: Text('Koi public artist result nahi mila. Filters badal kar dekhein.'),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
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
                      return Card(
                        child: ListTile(
                          leading: _thumbnail(item),
                          title: Text(item['title'] as String? ?? 'Portfolio work'),
                          subtitle: Text(
                            '$artist • $category' +
                            (city.isEmpty ? '' : ' • $city') +
                            (experience == 0 ? '' : '\nExperience: $experience years') +
                            (skills.isEmpty ? '' : '\nSkills: $skills') +
                            (languages.isEmpty ? '' : '\nLanguages: $languages') +
                            (bio.isEmpty ? '' : '\n$bio') +
                            (description.isEmpty ? '' : '\n$description'),
                            maxLines: 7,
                            overflow: TextOverflow.ellipsis,
                          ),
                          isThreeLine: description.isNotEmpty,
                          onTap: () {
                            final artistId =
                                (item['artist_user_id'] as num?)?.toInt() ?? 0;
                            if (artistId > 0) {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => PublicArtistProfileScreen(
                                    artistUserId: artistId,
                                  ),
                                ),
                              );
                            }
                          },
                        ),
                      );
                    },
                  ),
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
  String? _token;
  String? _error;
  bool _loading = true;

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
      if (mounted) setState(() => _profile = profile);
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
                                const CircleAvatar(
                                  radius: 30,
                                  child: Icon(Icons.person, size: 34),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  name,
                                  style: Theme.of(context).textTheme.headlineSmall,
                                ),
                                const SizedBox(height: 4),
                                Text(category + (city.isEmpty ? '' : ' • ' + city)),
                                if (experience > 0) ...[
                                  const SizedBox(height: 8),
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
    setState(() { _loading = true; _error = null; });
    try {
      _items = await _api.getMyPortfolio(await _token());
    } catch (e) {
      _error = e is ApiException ? e.message : 'Portfolio load nahi ho paaya.';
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
      _load();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('My Portfolio'),
      actions: [
        IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
      ],
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: _add,
      icon: const Icon(Icons.add),
      label: const Text('Add work'),
    ),
    body: _loading
      ? const Center(child: CircularProgressIndicator())
      : _error != null
        ? Center(child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_error!, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                FilledButton(onPressed: _load, child: const Text('RETRY')),
              ],
            ),
          ))
        : _items.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: Text(
                  'Abhi portfolio khaali hai. Add work dabakar apne photo, video ya showreel ka link jodein.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
              itemCount: _items.length,
              itemBuilder: (context, index) {
                final item = _items[index];
                final type = item['media_type'] as String? ?? 'photo';
                final title = item['title'] as String? ?? 'Untitled';
                return Card(
                  child: ListTile(
                    leading: Icon(
                      type == 'video' || type == 'showreel'
                        ? Icons.play_circle_outline
                        : Icons.image_outlined,
                    ),
                    title: Text(title),
                    subtitle: Text(
                      type.toUpperCase() +
                      (item['is_public'] == true ? ' • Public' : ' • Private') +
                      '\n' + (item['media_url'] as String? ?? ''),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    isThreeLine: true,
                    trailing: IconButton(
                      tooltip: 'Delete',
                      onPressed: () => _delete(item),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ),
                );
              },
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
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Photo gallery se upload kar sakte hain (JPEG, PNG, WEBP; max 8 MB). Video aur showreel ke liye abhi link use karein.',
          ),
          const SizedBox(height: 20),
          TextFormField(
            controller: _title,
            decoration: const InputDecoration(labelText: 'Title *'),
            validator: (v) => v == null || v.trim().length < 2
              ? 'Title kam se kam 2 characters ka ho' : null,
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            value: _type,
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
            icon: const Icon(Icons.photo_library_outlined),
            label: Text(_selectedImage == null ? 'CHOOSE PHOTO FROM GALLERY' : 'CHANGE SELECTED PHOTO'),
          ),
          if (_selectedImage != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Selected: ${_selectedImage!.name}', maxLines: 2, overflow: TextOverflow.ellipsis),
            ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _url,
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
          TextFormField(
            controller: _description,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Description (optional)'),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Public portfolio item'),
            subtitle: const Text('Public item artist discovery mein dikhaya ja sakta hai.'),
            value: _public,
            onChanged: (value) => setState(() => _public = value),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'SAVING...' : 'SAVE PORTFOLIO ITEM'),
          ),
        ],
      ),
    ),
  );
}



class CastingChatScreen extends StatefulWidget {
  const CastingChatScreen({
    super.key, required this.applicationId, required this.title,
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
      final rows = await _api.getCastingMessages(
        token: token, applicationId: widget.applicationId,
      );
      final blockStatus = await _api.getCastingBlockStatus(
        token: token, applicationId: widget.applicationId,
      );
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
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.title),
      actions: [
        IconButton(
          tooltip: _blockedByMe == true ? 'Unblock participant' : 'Block participant',
          onPressed: _blockBusy || _blockedByOther == true || _blockedByMe == null
              ? null : _toggleBlock,
          icon: _blockBusy
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : Icon(_blockedByMe == true ? Icons.lock_open : Icons.block),
        ),
        IconButton(onPressed: _load, icon: const Icon(Icons.refresh)),
      ],
    ),
    body: Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: const Text(
            'JARVIS secure chat: phone number, email, external links aur social handles share karna allowed nahi hai.',
            textAlign: TextAlign.center,
          ),
        ),
        if (_blockedByMe == true || _blockedByOther == true)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            color: Theme.of(context).colorScheme.errorContainer,
            child: Text(
              _blockedByMe == true
                  ? 'Aapne is participant ko block kiya hai. Messages band hain.'
                  : 'Is participant ne aapko block kiya hai. Messages band hain.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer),
            ),
          ),
        Expanded(
          child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
              ? Center(child: Text(_error!, textAlign: TextAlign.center))
              : _messages.isEmpty
                ? const Center(child: Text('Abhi conversation shuru nahi hui.'))
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.all(12),
                    itemCount: _messages.length,
                    itemBuilder: (context, index) {
                      final item = _messages[index];
                      return Align(
                        alignment: Alignment.centerLeft,
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(vertical: 6),
                                    child: Text(item['body'] as String? ?? ''),
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  tooltip: 'Report message',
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
                      );
                    },
                  ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    enabled: _blockedByMe == false && _blockedByOther == false && !_sending,
                    controller: _message,
                    minLines: 1,
                    maxLines: 4,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      hintText: 'Project ke baare mein message likhein...',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _sending || _blockedByMe != false || _blockedByOther != false ? null : _send,
                  icon: _sending
                    ? const SizedBox(
                        width: 18, height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send),
                ),
              ],
            ),
          ),
        ),
      ],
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
      actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
    ),
    body: _loading
      ? const Center(child: CircularProgressIndicator())
      : ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('Casting teams ko batayein ki aap kis din available hain ya busy. Aapki dates private rahengi jab tak availability sharing feature enable na ho.'),
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: _chooseDate,
              icon: const Icon(Icons.calendar_today),
              label: Text(_dateKey(_selectedDate)),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _status,
              decoration: const InputDecoration(labelText: 'Availability status'),
              items: const [
                DropdownMenuItem(value: 'available', child: Text('Available')),
                DropdownMenuItem(value: 'unavailable', child: Text('Busy / Unavailable')),
              ],
              onChanged: (value) { if (value != null) setState(() => _status = value); },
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
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'SAVING...' : 'SAVE DATE'),
            ),
            const SizedBox(height: 24),
            Text('Saved dates', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            if (_error != null) Text(_error!),
            if (_entries.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Text('Abhi koi date save nahi hai.'),
              ),
            ..._entries.map((item) {
              final available = item['status'] == 'available';
              return Card(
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
              );
            }),
          ],
        ),
  );
}
