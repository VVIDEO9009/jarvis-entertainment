import 'package:flutter/material.dart';
import 'api_service.dart';

void main() => runApp(const JarvisEntertainmentApp());

class JarvisEntertainmentApp extends StatelessWidget {
  const JarvisEntertainmentApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'JARVIS ENTERTAINMENT',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF8055FF), brightness: Brightness.dark),
      scaffoldBackgroundColor: const Color(0xFF10101A),
      useMaterial3: true,
      inputDecorationTheme: InputDecorationTheme(
        filled: true, fillColor: const Color(0xFF1B1B29),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      ),
    ),
    home: const WelcomeScreen(),
  );
}

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(child: Center(child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Icon(Icons.movie_creation_outlined, size: 76),
        const SizedBox(height: 24),
        Text('JARVIS ENTERTAINMENT', textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold, letterSpacing: 1.2)),
        const SizedBox(height: 12),
        Text('Talent meets opportunity.', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 36),
        SizedBox(width: double.infinity, child: FilledButton(
          onPressed: () => _openRegistration(context, 'artist'), child: const Text('I AM AN ARTIST'))),
        const SizedBox(height: 12),
        SizedBox(width: double.infinity, child: OutlinedButton(
          onPressed: () => _openRegistration(context, 'hirer'), child: const Text('I WANT TO HIRE ARTISTS'))),
        const SizedBox(height: 20),
        TextButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginScreen())),
          child: const Text('Already have an account? Login')),
      ]),
    ))),
  );
  void _openRegistration(BuildContext context, String role) => Navigator.push(
    context, MaterialPageRoute(builder: (_) => RegistrationScreen(role: role)));
}

class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({super.key, required this.role});
  final String role;
  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController(), _email = TextEditingController(),
      _password = TextEditingController(), _phone = TextEditingController(),
      _category = TextEditingController(), _city = TextEditingController(),
      _organization = TextEditingController(), _organizationType = TextEditingController();
  final _api = ApiService();
  bool _loading = false, _hidePassword = true;
  bool get _isArtist => widget.role == 'artist';

  @override
  void dispose() {
    _name.dispose(); _email.dispose(); _password.dispose(); _phone.dispose();
    _category.dispose(); _city.dispose(); _organization.dispose(); _organizationType.dispose();
    super.dispose();
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Ye field zaroori hai' : null;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final result = _isArtist
        ? await _api.registerArtist(fullName: _name.text, email: _email.text,
            password: _password.text, phone: _phone.text, category: _category.text, city: _city.text)
        : await _api.registerHirer(fullName: _name.text, email: _email.text,
            password: _password.text, phone: _phone.text,
            organizationName: _organization.text, organizationType: _organizationType.text);
      if (!mounted) return;
      final user = result['user'] as Map<String, dynamic>?;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Registration successful: ${user?['full_name'] ?? ''}')));
      Navigator.pop(context);
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _isArtist ? 'Artist Registration' : 'Hirer Registration';
    return Scaffold(appBar: AppBar(title: Text(title)), body: SafeArea(child: Form(
      key: _formKey,
      child: ListView(padding: const EdgeInsets.all(20), children: [
        Text(title, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        const Text('Apni details bhariye. * wale fields zaroori hain.'),
        const SizedBox(height: 24),
        _field(_name, 'Full name *', validator: _required),
        const SizedBox(height: 14),
        _field(_email, 'Email address *', keyboardType: TextInputType.emailAddress,
          validator: (v) {
            if (v == null || v.trim().isEmpty) return 'Email zaroori hai';
            if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim())) return 'Valid email likhein';
            return null;
          }),
        const SizedBox(height: 14),
        TextFormField(controller: _password, obscureText: _hidePassword,
          validator: (v) => v == null || v.length < 8 ? 'Password kam se kam 8 characters ka ho' : null,
          decoration: InputDecoration(labelText: 'Password *', suffixIcon: IconButton(
            onPressed: () => setState(() => _hidePassword = !_hidePassword),
            icon: Icon(_hidePassword ? Icons.visibility : Icons.visibility_off)))),
        const SizedBox(height: 14),
        _field(_phone, 'Phone number (optional)', keyboardType: TextInputType.phone),
        const SizedBox(height: 14),
        if (_isArtist) ...[
          _field(_category, 'Artist category (e.g. Actor, Singer)'),
          const SizedBox(height: 14), _field(_city, 'City'),
        ] else ...[
          _field(_organization, 'Company / Organization name'),
          const SizedBox(height: 14), _field(_organizationType, 'Organization type'),
        ],
        const SizedBox(height: 24),
        FilledButton(onPressed: _loading ? null : _submit, child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: _loading ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
            : const Text('CREATE ACCOUNT'))),
      ]),
    )));
  }

  Widget _field(TextEditingController controller, String label, {
    TextInputType? keyboardType, String? Function(String?)? validator,
  }) => TextFormField(controller: controller, keyboardType: keyboardType,
      validator: validator, decoration: InputDecoration(labelText: label));
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController(), _password = TextEditingController();
  final _api = ApiService();
  bool _loading = false;
  @override
  void dispose() { _email.dispose(); _password.dispose(); super.dispose(); }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final result = await _api.login(email: _email.text, password: _password.text);
      if (!mounted) return;
      final user = result['user'] as Map<String, dynamic>?;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Login successful. Welcome ${user?['full_name'] ?? ''}')));
      // Secure token storage and role-based dashboard navigation are next.
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Login')),
    body: Form(key: _formKey, child: ListView(padding: const EdgeInsets.all(20), children: [
      Text('Welcome back', style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 24),
      TextFormField(controller: _email, keyboardType: TextInputType.emailAddress,
        validator: (v) => v == null || v.trim().isEmpty ? 'Email zaroori hai' : null,
        decoration: const InputDecoration(labelText: 'Email address')),
      const SizedBox(height: 14),
      TextFormField(controller: _password, obscureText: true,
        validator: (v) => v == null || v.isEmpty ? 'Password zaroori hai' : null,
        decoration: const InputDecoration(labelText: 'Password')),
      const SizedBox(height: 24),
      FilledButton(onPressed: _loading ? null : _login,
        child: Text(_loading ? 'PLEASE WAIT...' : 'LOGIN')),
    ])),
  );
}
).hasMatch(v.trim())) return 'Valid email likhein';
            return null;
          }),
        const SizedBox(height: 14),
        TextFormField(controller: _password, obscureText: _hidePassword,
          validator: (v) => v == null || v.length < 8 ? 'Password kam se kam 8 characters ka ho' : null,
          decoration: InputDecoration(labelText: 'Password *', suffixIcon: IconButton(
            onPressed: () => setState(() => _hidePassword = !_hidePassword),
            icon: Icon(_hidePassword ? Icons.visibility : Icons.visibility_off)))),
        const SizedBox(height: 14),
        _field(_phone, 'Phone number (optional)', keyboardType: TextInputType.phone),
        const SizedBox(height: 14),
        if (_isArtist) ...[
          _field(_category, 'Artist category (e.g. Actor, Singer)'),
          const SizedBox(height: 14), _field(_city, 'City'),
        ] else ...[
          _field(_organization, 'Company / Organization name'),
          const SizedBox(height: 14), _field(_organizationType, 'Organization type'),
        ],
        const SizedBox(height: 24),
        FilledButton(onPressed: _loading ? null : _submit, child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: _loading ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
            : const Text('CREATE ACCOUNT'))),
      ]),
    )));
  }

  Widget _field(TextEditingController controller, String label, {
    TextInputType? keyboardType, String? Function(String?)? validator,
  }) => TextFormField(controller: controller, keyboardType: keyboardType,
      validator: validator, decoration: InputDecoration(labelText: label));
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController(), _password = TextEditingController();
  final _api = ApiService();
  bool _loading = false;
  @override
  void dispose() { _email.dispose(); _password.dispose(); super.dispose(); }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final result = await _api.login(email: _email.text, password: _password.text);
      if (!mounted) return;
      final user = result['user'] as Map<String, dynamic>?;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Login successful. Welcome ${user?['full_name'] ?? ''}')));
      // Secure token storage and role-based dashboard navigation are next.
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Login')),
    body: Form(key: _formKey, child: ListView(padding: const EdgeInsets.all(20), children: [
      Text('Welcome back', style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 24),
      TextFormField(controller: _email, keyboardType: TextInputType.emailAddress,
        validator: (v) => v == null || v.trim().isEmpty ? 'Email zaroori hai' : null,
        decoration: const InputDecoration(labelText: 'Email address')),
      const SizedBox(height: 14),
      TextFormField(controller: _password, obscureText: true,
        validator: (v) => v == null || v.isEmpty ? 'Password zaroori hai' : null,
        decoration: const InputDecoration(labelText: 'Password')),
      const SizedBox(height: 24),
      FilledButton(onPressed: _loading ? null : _login,
        child: Text(_loading ? 'PLEASE WAIT...' : 'LOGIN')),
    ])),
  );
}
