import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'api_service.dart';
import 'auth_storage.dart';
import 'glass_ui.dart';
import 'push_notification_service.dart';

final GlobalKey<NavigatorState> jarvisNavigatorKey = GlobalKey<NavigatorState>();

void main() => runApp(const JarvisEntertainmentApp());

void _openNotificationInbox() {
  final navigator = jarvisNavigatorKey.currentState;
  if (navigator == null) return;
  navigator.push(
    MaterialPageRoute(builder: (_) => const NotificationScreen()),
  );
}

void _showForegroundNotification(RemoteMessage message) {
  final context = jarvisNavigatorKey.currentContext;
  if (context == null) return;
  final notification = message.notification;
  final title = notification?.title ?? 'JARVIS ENTERTAINMENT';
  final body = notification?.body ?? 'Aapke liye nayi notification hai.';
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
    SnackBar(
      content: Text('$title\n$body'),
      action: SnackBarAction(
        label: 'DEKHEIN',
        onPressed: _openNotificationInbox,
      ),
    ),
  );
}

class JarvisEntertainmentApp extends StatelessWidget {
  const JarvisEntertainmentApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    navigatorKey: jarvisNavigatorKey,
    title: 'JARVIS ENTERTAINMENT',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF8055FF),
        brightness: Brightness.dark,
      ),
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: const Color(0xFF17142A),
      useMaterial3: true,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: Colors.white,
          fontSize: 19,
          fontWeight: FontWeight.w800,
          letterSpacing: .2,
        ),
        iconTheme: IconThemeData(color: Colors.white, size: 22),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFF8867E8),
          foregroundColor: Colors.white,
          disabledBackgroundColor: Colors.white12,
          disabledForegroundColor: Colors.white38,
          padding: const EdgeInsets.symmetric(horizontal: 19, vertical: 14),
          textStyle: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w900,
            letterSpacing: .8,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: Colors.white,
          side: BorderSide(color: Colors.white.withOpacity(.28)),
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
          textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: Color(0xFF8867E8),
        foregroundColor: Colors.white,
        elevation: 8,
        shape: StadiumBorder(),
      ),
      cardTheme: CardThemeData(
        color: Colors.white.withOpacity(.085),
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.black.withOpacity(.16),
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.white24),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white.withOpacity(.08),
        hintStyle: const TextStyle(color: Colors.white60),
        labelStyle: const TextStyle(color: Colors.white70),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: Colors.white24),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: Color(0xFFFF8CCF), width: 1.4),
        ),
      ),
    ),
    builder: (context, child) => JarvisGlassBackdrop(
      child: child ?? const SizedBox.shrink(),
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
          padding: const EdgeInsets.fromLTRB(22, 28, 22, 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                JarvisGlassCard(
                  padding: const EdgeInsets.fromLTRB(22, 30, 22, 24),
                  borderRadius: 30,
                  child: Column(
                    children: [
                      Container(
                        width: 88,
                        height: 88,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF9B78FF), Color(0xFFEC75C4)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(27),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF9B78FF).withOpacity(.28),
                              blurRadius: 28,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        child: const Icon(Icons.movie_creation_outlined,
                          size: 48, color: Colors.white),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'JARVIS ENTERTAINMENT',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.1,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Talent meets opportunity.',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: Colors.white70,
                        ),
                      ),
                      const SizedBox(height: 22),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 8,
                        runSpacing: 8,
                        children: const [
                          _WelcomeFeature(icon: Icons.person_search_outlined, label: 'Discover talent'),
                          _WelcomeFeature(icon: Icons.campaign_outlined, label: 'Casting calls'),
                          _WelcomeFeature(icon: Icons.auto_awesome, label: 'AI assistance'),
                        ],
                      ),
                      const SizedBox(height: 28),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () => _openRegistration(context, 'artist'),
                          icon: const Icon(Icons.mic_external_on_outlined),
                          label: const Text('JOIN AS AN ARTIST'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => _openRegistration(context, 'hirer'),
                          icon: const Icon(Icons.movie_filter_outlined),
                          label: const Text('HIRE ARTISTS'),
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Divider(color: Colors.white24),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () => Navigator.push(context,
                          MaterialPageRoute(builder: (_) => const LoginScreen())),
                        child: const Text('Already have an account?  Login'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Create • Connect • Collaborate',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: Colors.white60,
                    letterSpacing: 1.1,
                  ),
                ),
              ],
            ),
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

class _WelcomeFeature extends StatelessWidget {
  const _WelcomeFeature({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
    decoration: BoxDecoration(
      color: Colors.white.withOpacity(.07),
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: Colors.white24),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: const Color(0xFFD8C5FF)),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.white70)),
      ],
    ),
  );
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
              JarvisGlassCard(
                padding: const EdgeInsets.all(18),
                borderRadius: 22,
                child: Row(
                  children: [
                    Container(
                      width: 48, height: 48,
                      decoration: BoxDecoration(
                        color: const Color(0x3327D7C4),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Icon(_isArtist ? Icons.mic_external_on_outlined : Icons.movie_filter_outlined,
                        color: const Color(0xFFD8C5FF), size: 26),
                    ),
                    const SizedBox(width: 13),
                    Expanded(child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        const Text('Apni details bhariye. * wale fields zaroori hain.',
                          style: TextStyle(color: Colors.white70, height: 1.35)),
                      ],
                    )),
                  ],
                ),
              ),
              const SizedBox(height: 18),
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
      await PushNotificationService.instance.start(
        onNotificationTap: _openNotificationInbox,
        onForegroundMessage: _showForegroundNotification,
      );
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
            JarvisGlassCard(
              padding: const EdgeInsets.all(18),
              borderRadius: 22,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.mark_email_read_outlined, size: 34, color: Color(0xFFD8C5FF)),
                  const SizedBox(height: 10),
                  Text('Email verification',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Text('6-digit code ' + widget.email + ' par bheja gaya hai. Code 10 minutes tak valid rahega.',
                    style: const TextStyle(color: Colors.white70, height: 1.4)),
                ],
              ),
            ),
            const SizedBox(height: 18),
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
    final at = email.indexOf('@');
    if (at < 1 || !email.substring(at + 1).contains('.')) {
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
      await _api.resetPassword(email: _email.text.trim(), code: code, newPassword: _newPassword.text);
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
          JarvisGlassCard(
            padding: const EdgeInsets.all(18),
            borderRadius: 22,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.password_rounded, size: 34, color: Color(0xFFD8C5FF)),
                const SizedBox(height: 10),
                Text('Forgot password?',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 7),
                const Text('Apne verified email par one-time reset code mangwayein.',
                  style: TextStyle(color: Colors.white70, height: 1.4)),
              ],
            ),
          ),
          const SizedBox(height: 18),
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
      await PushNotificationService.instance.start(
        onNotificationTap: _openNotificationInbox,
        onForegroundMessage: _showForegroundNotification,
      );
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
          JarvisGlassCard(
            padding: const EdgeInsets.all(18),
            borderRadius: 22,
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 25,
                  backgroundColor: Color(0x3327D7C4),
                  child: Icon(Icons.lock_open_rounded, color: Color(0xFFD8C5FF)),
                ),
                const SizedBox(width: 13),
                Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Welcome back',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 3),
                    const Text('Login karke apne JARVIS workspace par jaayein.',
                      style: TextStyle(color: Colors.white70)),
                  ],
                )),
              ],
            ),
          ),
          const SizedBox(height: 18),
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

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  final _api = ApiService();
  final _storage = AuthStorage();
  List<Map<String, dynamic>> _notifications = [];
  bool _loading = true;
  String? _error;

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
      final rows = await _api.getNotifications(token);
      if (!mounted) return;
      setState(() => _notifications = rows);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _markRead(Map<String, dynamic> notification) async {
    if (notification['is_read'] == true) return;
    final token = await _storage.readToken();
    if (token == null) return;
    try {
      await _api.markNotificationRead(token, notification['id'] as int);
      if (!mounted) return;
      await _load();
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _markAllRead() async {
    final token = await _storage.readToken();
    if (token == null) return;
    try {
      await _api.markAllNotificationsRead(token);
      if (!mounted) return;
      await _load();
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  String _formatDate(dynamic value) {
    final parsed = DateTime.tryParse(value?.toString() ?? '');
    if (parsed == null) return '';
    final local = parsed.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    return '$day/$month/${local.year}';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Notifications'),
      actions: [
        TextButton(onPressed: _loading ? null : _markAllRead, child: const Text('Mark all read')),
      ],
    ),
    body: JarvisGlassBackdrop(
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: JarvisGlassCard(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.cloud_off_outlined, size: 34, color: Colors.orangeAccent),
                          const SizedBox(height: 10),
                          Text(_error!, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: _load,
                            icon: const Icon(Icons.refresh),
                            label: const Text('RETRY'),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: _notifications.isEmpty
                      ? ListView(
                          padding: const EdgeInsets.all(20),
                          children: const [
                            SizedBox(height: 110),
                            JarvisGlassCard(
                              padding: EdgeInsets.all(24),
                              child: Column(
                                children: [
                                  Icon(Icons.notifications_none, size: 42, color: Color(0xFFD8C5FF)),
                                  SizedBox(height: 12),
                                  Text('Abhi koi notification nahi hai.'),
                                  SizedBox(height: 4),
                                  Text(
                                    'Naye updates yahan dikhai denge.',
                                    style: TextStyle(color: Colors.white70),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: _notifications.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final item = _notifications[index];
                            final isRead = item['is_read'] == true;
                            return JarvisGlassCard(
                              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                              borderRadius: 19,
                              child: ListTile(
                                contentPadding: EdgeInsets.zero,
                                minVerticalPadding: 5,
                                leading: Container(
                                  width: 43,
                                  height: 43,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: isRead
                                          ? [Colors.white12, Colors.white10]
                                          : [const Color(0x665F48A8), const Color(0x3327D7C4)],
                                    ),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: Colors.white.withOpacity(.13)),
                                  ),
                                  child: Icon(
                                    isRead ? Icons.notifications_none : Icons.notifications_active,
                                    color: isRead ? Colors.white70 : const Color(0xFFD8C5FF),
                                  ),
                                ),
                                title: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        item['title']?.toString() ?? 'Notification',
                                        style: TextStyle(
                                          fontWeight: isRead ? FontWeight.w500 : FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    if (!isRead)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: const Color(0x3327D7C4),
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: const Color(0x5527D7C4)),
                                        ),
                                        child: const Text('NEW',
                                          style: TextStyle(fontSize: 9, letterSpacing: .7,
                                            fontWeight: FontWeight.w800, color: Color(0xFF9BE7D9))),
                                      ),
                                  ],
                                ),
                                subtitle: Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(item['body']?.toString() ?? ''),
                                ),
                                trailing: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(_formatDate(item['created_at']),
                                      style: Theme.of(context).textTheme.labelSmall),
                                    if (!isRead) ...[
                                      const SizedBox(height: 5),
                                      Container(
                                        width: 7,
                                        height: 7,
                                        decoration: const BoxDecoration(
                                          color: Color(0xFFD8C5FF),
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                onTap: () => _markRead(item),
                              ),
                            );
                          },
                        ),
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
  int _unreadNotifications = 0;

  @override
  void initState() {
    super.initState();
    _checkAdmin();
    _loadUnreadNotifications();
  }

  Future<void> _loadUnreadNotifications() async {
    final token = await AuthStorage().readToken();
    if (token == null) return;
    try {
      final count = await ApiService().getUnreadNotificationCount(token);
      if (mounted) setState(() => _unreadNotifications = count);
    } on ApiException {
      // Dashboard remains available when notifications are temporarily offline.
    }
  }

  Future<void> _openNotifications() async {
    await Navigator.push(context,
      MaterialPageRoute(builder: (_) => const NotificationScreen()));
    await _loadUnreadNotifications();
  }

  Future<void> _checkAdmin() async {
    final token = await AuthStorage().readToken();
    var allowed = false;
    if (token != null) allowed = await ApiService().isAdmin(token);
    if (!mounted) return;
    setState(() { _isAdmin = allowed; _checkingAdmin = false; });
  }

  void _open(Widget screen) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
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
    final firstName = name.trim().isEmpty ? 'Member' : name.trim().split(RegExp(r'\s+')).first;
    final actions = <_WorkspaceAction>[
      _WorkspaceAction(
        icon: Icons.person_rounded,
        title: isArtist ? 'My Profile' : 'Organization Profile',
        subtitle: 'Profile details and visibility',
        tint: const Color(0xFFB99AFF),
        onTap: () => _open(ProfileScreen(isArtist: isArtist)),
      ),
      _WorkspaceAction(
        icon: isArtist ? Icons.video_library_rounded : Icons.post_add_rounded,
        title: isArtist ? 'My Portfolio' : 'Casting Projects',
        subtitle: isArtist ? 'Manage photos, videos and showreel' : 'Create and manage casting calls',
        tint: const Color(0xFF75DCCB),
        onTap: () => _open(isArtist ? const PortfolioScreen() : const CastingProjectsScreen(isArtist: false)),
      ),
      _WorkspaceAction(
        icon: isArtist ? Icons.work_rounded : Icons.search_rounded,
        title: isArtist ? 'Casting Calls' : 'Discover Artists',
        subtitle: isArtist ? 'Explore roles and opportunities' : 'Find talent for your next project',
        tint: const Color(0xFFFFA6D5),
        onTap: () => _open(isArtist ? const CastingProjectsScreen(isArtist: true) : const PublicArtistPortfolioScreen()),
      ),
      _WorkspaceAction(
        icon: Icons.auto_awesome_rounded,
        title: 'JARVIS AI',
        subtitle: isArtist ? 'Smart matches and profile guidance' : 'Artist match insights and brief help',
        tint: const Color(0xFFFFD27D),
        onTap: () => _open(AiAssistantScreen(isArtist: isArtist)),
      ),
    ];

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        titleSpacing: 20,
        title: const Text('JARVIS', style: TextStyle(
          fontWeight: FontWeight.w900, letterSpacing: 2.2, fontSize: 18)),
        actions: [
          _GlassIconButton(
            icon: Icons.notifications_none_rounded,
            badge: _unreadNotifications > 0,
            onTap: _openNotifications,
          ),
          const SizedBox(width: 8),
          _GlassIconButton(
            icon: Icons.logout_rounded,
            onTap: () async {
              await PushNotificationService.instance.stop();
              await AuthStorage().clearToken();
              if (!context.mounted) return;
              Navigator.pushAndRemoveUntil(context,
                MaterialPageRoute(builder: (_) => const WelcomeScreen()), (_) => false);
            },
          ),
          const SizedBox(width: 14),
        ],
      ),
      body: JarvisGlassBackdrop(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 650;
              return ListView(
                padding: EdgeInsets.fromLTRB(wide ? 28 : 18, 12, wide ? 28 : 18, 34),
                children: [
                  JarvisGlassCard(
                    borderRadius: 30,
                    padding: EdgeInsets.all(wide ? 26 : 21),
                    child: Stack(
                      children: [
                        Positioned(
                          right: -24, top: -32,
                          child: Container(
                            width: 150, height: 150,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0xFF9D7BFF).withOpacity(.13),
                            ),
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 54, height: 54,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(19),
                                    gradient: const LinearGradient(
                                      colors: [Color(0xFFB99AFF), Color(0xFF6F55D9)],
                                      begin: Alignment.topLeft, end: Alignment.bottomRight),
                                    boxShadow: [BoxShadow(
                                      color: const Color(0xFF9B78FF).withOpacity(.28),
                                      blurRadius: 22, spreadRadius: 1)],
                                  ),
                                  child: Center(child: Text(
                                    name.trim().isEmpty ? 'J' : name.trim()[0].toUpperCase(),
                                    style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w900))),
                                ),
                                const SizedBox(width: 14),
                                Expanded(child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text('YOUR CREATIVE SPACE',
                                      style: TextStyle(fontSize: 10, letterSpacing: 2,
                                        color: Color(0xFFCDBBFF), fontWeight: FontWeight.w800)),
                                    const SizedBox(height: 5),
                                    Text('Namaste, $firstName',
                                      maxLines: 1, overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                        fontWeight: FontWeight.w900)),
                                  ],
                                )),
                                Icon(isArtist ? Icons.mic_external_on_rounded : Icons.movie_filter_rounded,
                                  size: 27, color: const Color(0xFFD8C5FF)),
                              ],
                            ),
                            const SizedBox(height: 22),
                            Text(
                              isArtist ? 'Your talent deserves the spotlight.' : 'Discover talent. Bring stories to life.',
                              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w800, height: 1.15),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              isArtist ? 'Find your next opportunity and build your creative identity.'
                                : 'Connect with the right artists and move your next project forward.',
                              style: const TextStyle(color: Colors.white70, height: 1.45),
                            ),
                            const SizedBox(height: 20),
                            Row(children: [
                              Expanded(child: _HeroPill(
                                icon: isArtist ? Icons.stars_rounded : Icons.campaign_rounded,
                                label: isArtist ? 'ARTIST SPACE' : 'HIRER SPACE')),
                              const SizedBox(width: 9),
                              Expanded(child: _HeroPill(
                                icon: Icons.notifications_active_outlined,
                                label: _unreadNotifications == 0 ? 'ALL CAUGHT UP' : '$_unreadNotifications NEW')),
                            ]),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 26),
                  const _WorkspaceHeading(title: 'QUICK ACCESS', subtitle: 'Your everyday tools, all in one place'),
                  const SizedBox(height: 13),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: actions.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: wide ? 4 : 2,
                      crossAxisSpacing: 11,
                      mainAxisSpacing: 11,
                      childAspectRatio: wide ? 1.05 : 1.02,
                    ),
                    itemBuilder: (context, index) => _WorkspaceActionCard(action: actions[index]),
                  ),
                  const SizedBox(height: 26),
                  const _WorkspaceHeading(title: 'YOUR WORKSPACE', subtitle: 'More tools to manage your journey'),
                  const SizedBox(height: 12),
                  if (isArtist) ...[
                    _WorkspaceListTile(
                      icon: Icons.assignment_turned_in_outlined,
                      title: 'My Applications',
                      subtitle: 'Track submitted applications and audition status',
                      onTap: () => _open(const MyApplicationsScreen())),
                    _WorkspaceListTile(
                      icon: Icons.event_available_outlined,
                      title: 'My Availability',
                      subtitle: 'Keep your availability and schedule updated',
                      onTap: () => _open(const ArtistAvailabilityScreen())),
                    _WorkspaceListTile(
                      icon: Icons.fact_check_outlined,
                      title: 'Image Review & Appeals',
                      subtitle: 'Check portfolio photo review status',
                      onTap: () => _open(const ImageReviewStatusScreen())),
                    _WorkspaceListTile(
                      icon: Icons.theater_comedy_outlined,
                      title: 'AI Audition Preparation',
                      subtitle: 'Get a practice plan and self-review tips',
                      onTap: () => _open(const AiAuditionPreparationScreen())),
                  ],
                  JarvisGlassCard(
                    margin: const EdgeInsets.only(top: 14),
                    padding: const EdgeInsets.all(17),
                    borderRadius: 22,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 42, height: 42,
                          decoration: BoxDecoration(
                            color: const Color(0xFF8DE8CC).withOpacity(.12),
                            borderRadius: BorderRadius.circular(14)),
                          child: const Icon(Icons.shield_moon_outlined,
                            color: Color(0xFF8DE8CC))),
                        const SizedBox(width: 13),
                        const Expanded(child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Create with confidence', style: TextStyle(fontWeight: FontWeight.w800)),
                            SizedBox(height: 5),
                            Text('Chat inside project applications. Never share OTPs, passwords or private account details.',
                              style: TextStyle(color: Colors.white70, height: 1.4, fontSize: 12)),
                          ],
                        )),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Center(child: Text('JARVIS ENTERTAINMENT  •  CREATE  •  CONNECT  •  COLLABORATE',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white38, fontSize: 9,
                      letterSpacing: 1.15, fontWeight: FontWeight.w700))),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _WorkspaceAction {
  const _WorkspaceAction({
    required this.icon, required this.title, required this.subtitle,
    required this.tint, required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final Color tint;
  final VoidCallback onTap;
}

class _WorkspaceActionCard extends StatelessWidget {
  const _WorkspaceActionCard({required this.action});
  final _WorkspaceAction action;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      borderRadius: BorderRadius.circular(23),
      onTap: action.onTap,
      child: JarvisGlassCard(
        margin: EdgeInsets.zero,
        padding: const EdgeInsets.all(15),
        borderRadius: 23,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 43, height: 43,
              decoration: BoxDecoration(
                color: action.tint.withOpacity(.14),
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: action.tint.withOpacity(.28))),
              child: Icon(action.icon, color: action.tint, size: 23)),
            const Spacer(),
            Text(action.title, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
            const SizedBox(height: 5),
            Text(action.subtitle, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white60, fontSize: 10.5, height: 1.3)),
          ],
        ),
      ),
    ),
  );
}

class _WorkspaceHeading extends StatelessWidget {
  const _WorkspaceHeading({required this.title, required this.subtitle});
  final String title;
  final String subtitle;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: const TextStyle(
        fontSize: 11, letterSpacing: 1.7, fontWeight: FontWeight.w900,
        color: Color(0xFFD5C5FF))),
      const SizedBox(height: 4),
      Text(subtitle, style: const TextStyle(color: Colors.white60, fontSize: 12)),
    ],
  );
}

class _HeroPill extends StatelessWidget {
  const _HeroPill({required this.icon, required this.label});
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
    decoration: BoxDecoration(
      color: Colors.white.withOpacity(.07),
      borderRadius: BorderRadius.circular(15),
      border: Border.all(color: Colors.white.withOpacity(.13))),
    child: Row(children: [
      Icon(icon, size: 15, color: const Color(0xFFD8C5FF)),
      const SizedBox(width: 7),
      Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 9, letterSpacing: .7, fontWeight: FontWeight.w800))),
    ]),
  );
}

class _GlassIconButton extends StatelessWidget {
  const _GlassIconButton({required this.icon, required this.onTap, this.badge = false});
  final IconData icon;
  final VoidCallback onTap;
  final bool badge;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: JarvisGlassCard(
      margin: EdgeInsets.zero,
      padding: EdgeInsets.zero,
      borderRadius: 14,
      child: IconButton(
        visualDensity: VisualDensity.compact,
        tooltip: 'Notifications',
        onPressed: onTap,
        icon: Stack(clipBehavior: Clip.none, children: [
          Icon(icon, size: 20),
          if (badge) Positioned(right: -2, top: -2,
            child: Container(width: 8, height: 8,
              decoration: const BoxDecoration(
                color: Color(0xFFFF83BD), shape: BoxShape.circle))),
        ]),
      ),
    ),
  );
}

class _WorkspaceListTile extends StatelessWidget {
  const _WorkspaceListTile({
    required this.icon, required this.title, required this.subtitle, required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 9),
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(19),
        onTap: onTap,
        child: JarvisGlassCard(
          margin: EdgeInsets.zero,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          borderRadius: 19,
          child: Row(children: [
            Container(width: 39, height: 39,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(.08),
                borderRadius: BorderRadius.circular(13)),
              child: Icon(icon, color: const Color(0xFFD8C5FF), size: 20)),
            const SizedBox(width: 12),
            Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                const SizedBox(height: 3),
                Text(subtitle, style: const TextStyle(color: Colors.white60, fontSize: 10.5)),
              ],
            )),
            const Icon(Icons.chevron_right_rounded, color: Colors.white54),
          ]),
        ),
      ),
    ),
  );
}


class AiAuditionPreparationScreen extends StatefulWidget {
  const AiAuditionPreparationScreen({super.key});

  @override
  State<AiAuditionPreparationScreen> createState() =>
      _AiAuditionPreparationScreenState();
}

class _AiAuditionPreparationScreenState
    extends State<AiAuditionPreparationScreen> {
  final _api = ApiService();
  final _storage = AuthStorage();
  final _formKey = GlobalKey<FormState>();
  final _role = TextEditingController();
  final _script = TextEditingController();

  static const _categories = [
    'Acting', 'Singing', 'Dancing', 'Modelling', 'Voice Over', 'Anchoring',
    'Other',
  ];
  static const _formats = ['Self-tape', 'Live audition', 'Dance video', 'Voice recording'];
  static const _levels = ['Beginner', 'Intermediate', 'Experienced', 'Professional'];

  String _category = 'Acting';
  String _format = 'Self-tape';
  String? _level;
  Map<String, dynamic>? _result;
  bool _loading = false;
  bool _allowExternalAi = false;
  String? _error;

  @override
  void dispose() {
    _role.dispose();
    _script.dispose();
    super.dispose();
  }

  String _guideText() {
    final result = _result ?? <String, dynamic>{};
    final lines = <String>[
      'JARVIS ENTERTAINMENT — AUDITION PREPARATION',
      '',
      'Role: ${_role.text.trim()}',
      'Category: $_category',
      'Format: $_format',
      if (_level != null) 'Experience: $_level',
      '',
      'ROLE BREAKDOWN',
      result['role_understanding']?.toString() ?? '',
    ];
    void addSection(String title, dynamic value) {
      if (value is List) {
        final items = value.whereType<String>().where((item) => item.trim().isNotEmpty);
        if (items.isNotEmpty) {
          lines.addAll(['', title, ...items.map((item) => '• $item')]);
        }
      }
    }
    addSection('PREPARATION PLAN', result['preparation_plan']);
    addSection('PRACTICE PROMPTS', result['practice_prompts']);
    addSection('PERFORMANCE TIPS', result['performance_tips']);
    addSection('SELF-REVIEW CHECKLIST', result['self_review_checklist']);
    lines.addAll([
      '',
      'Guidance only — not an audition score or selection prediction.',
    ]);
    return lines.join('\\n');
  }

  Future<void> _copyGuide() async {
    await Clipboard.setData(ClipboardData(text: _guideText()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Preparation guide copied to clipboard.')),
    );
  }

  Future<void> _prepare() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
      _result = null;
    });
    try {
      final token = await _storage.readToken();
      if (token == null) {
        throw ApiException('Session expire ho gaya. Dobara login karein.');
      }
      final result = await _api.prepareAiAudition(
        token: token,
        roleName: _role.text.trim(),
        category: _category,
        scriptExcerpt: _script.text.trim(),
        auditionFormat: _format,
        experienceLevel: _level,
        allowExternalAi: _allowExternalAi,
      );
      if (mounted) setState(() => _result = result);
    } catch (e) {
      if (mounted) {
        setState(() => _error = e is ApiException
            ? e.message
            : 'Preparation guide generate nahi ho paayi. Dobara try karein.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _section({
    required String title,
    required String subtitle,
    required dynamic value,
    required IconData icon,
    required int number,
  }) {
    final items = value is List
        ? value.whereType<String>().where((item) => item.trim().isNotEmpty).toList()
        : <String>[];
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: JarvisGlassCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: const Color(0xFF9B7BFF).withOpacity(.18),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white24),
                  ),
                  child: Icon(icon, color: const Color(0xFFD8C5FF), size: 20),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 15)),
                      const SizedBox(height: 2),
                      Text(subtitle, style: const TextStyle(
                        color: Colors.white60, fontSize: 11)),
                    ],
                  ),
                ),
                Text(number.toString().padLeft(2, '0'),
                  style: const TextStyle(color: Colors.white38,
                    fontWeight: FontWeight.w700)),
              ],
            ),
            const SizedBox(height: 13),
            ...items.asMap().entries.map((entry) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 4),
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: Color(0xFFB69AFF), shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(entry.value,
                    style: const TextStyle(height: 1.45, color: Colors.white))),
                ],
              ),
            )),
          ],
        ),
      ),
    );
  }

  Widget _label(String text, {String? helper}) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        Expanded(child: Text(text, style: const TextStyle(
          fontWeight: FontWeight.w700, fontSize: 13))),
        if (helper != null)
          Text(helper, style: const TextStyle(color: Colors.white54, fontSize: 11)),
      ],
    ),
  );

  Widget _choiceChips({
    required List<String> choices,
    required String selected,
    required ValueChanged<String> onSelected,
  }) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: choices.map((choice) {
      final active = choice == selected;
      return ChoiceChip(
        label: Text(choice),
        selected: active,
        onSelected: (_) => setState(() => onSelected(choice)),
        selectedColor: const Color(0xFF8060D8).withOpacity(.55),
        backgroundColor: Colors.white.withOpacity(.055),
        side: BorderSide(
          color: active ? const Color(0xFFC9B6FF) : Colors.white24),
        labelStyle: TextStyle(
          color: active ? Colors.white : Colors.white70,
          fontWeight: active ? FontWeight.w700 : FontWeight.w500,
          fontSize: 12,
        ),
        showCheckmark: false,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
      );
    }).toList(),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Audition Studio'),
        actions: [
          IconButton(
            tooltip: 'Clear form',
            onPressed: _loading ? null : () {
              _formKey.currentState?.reset();
              _role.clear();
              _script.clear();
              setState(() {
                _category = 'Acting';
                _format = 'Self-tape';
                _level = null;
                _allowExternalAi = false;
                _result = null;
                _error = null;
              });
            },
            icon: const Icon(Icons.restart_alt_rounded),
          ),
        ],
      ),
      body: JarvisGlassBackdrop(
        child: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          const Color(0xFF6847B8).withOpacity(.72),
                          const Color(0xFF29234A).withOpacity(.82),
                          const Color(0xFF172B43).withOpacity(.78),
                        ],
                      ),
                      border: Border.all(color: Colors.white.withOpacity(.2)),
                      boxShadow: [
                        BoxShadow(color: const Color(0xFF8060D8).withOpacity(.16),
                          blurRadius: 28, offset: const Offset(0, 12)),
                      ],
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          right: -10,
                          top: -12,
                          child: Icon(Icons.theater_comedy_rounded,
                            size: 104, color: Colors.white.withOpacity(.07)),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(.12),
                                borderRadius: BorderRadius.circular(30),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.auto_awesome, size: 14,
                                    color: Color(0xFFE4D8FF)),
                                  SizedBox(width: 6),
                                  Text('JARVIS AI • ARTIST TOOLKIT',
                                    style: TextStyle(fontSize: 10,
                                      letterSpacing: 1.1,
                                      fontWeight: FontWeight.w800)),
                                ],
                              ),
                            ),
                            const SizedBox(height: 17),
                            const Text('Own the\nAudition.',
                              style: TextStyle(fontSize: 30,
                                height: 1.05, fontWeight: FontWeight.w900,
                                letterSpacing: -.6)),
                            const SizedBox(height: 9),
                            const Text(
                              'Apne role ko samjhein, focused practice karein aur camera ke saamne confidence laayein.',
                              style: TextStyle(color: Colors.white70,
                                height: 1.45, fontSize: 13)),
                            const SizedBox(height: 17),
                            const Wrap(
                              spacing: 7,
                              runSpacing: 7,
                              children: [
                                _AuditionHeroTag(icon: Icons.menu_book_outlined, text: 'Role breakdown'),
                                _AuditionHeroTag(icon: Icons.fitness_center, text: 'Practice plan'),
                                _AuditionHeroTag(icon: Icons.fact_check_outlined, text: 'Self review'),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 17),
                  Row(
                    children: [
                      Expanded(child: Text('Build your practice guide',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800, fontSize: 19))),
                      const Text('PREPARE • PRACTISE • REVIEW',
                        style: TextStyle(color: Color(0xFFCDBBFF),
                          fontSize: 9, letterSpacing: .6,
                          fontWeight: FontWeight.w800)),
                    ],
                  ),
                  const SizedBox(height: 5),
                  const Text('Audition ki basic details bharein. JARVIS aapke liye preparation guide banayega.',
                    style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.4)),
                  const SizedBox(height: 13),
                  Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        JarvisGlassCard(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _label('01  ROLE DETAILS', helper: 'Required'),
                              TextFormField(
                                controller: _role,
                                textCapitalization: TextCapitalization.words,
                                decoration: const InputDecoration(
                                  prefixIcon: Icon(Icons.person_outline),
                                  labelText: 'Role / character name',
                                  hintText: 'e.g. A young detective',
                                ),
                                validator: (v) => v == null || v.trim().length < 2
                                  ? 'Role ya character ka naam likhein' : null,
                              ),
                              const SizedBox(height: 17),
                              _label('PERFORMANCE CATEGORY'),
                              _choiceChips(
                                choices: _categories,
                                selected: _category,
                                onSelected: (value) => _category = value,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 11),
                        JarvisGlassCard(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _label('02  YOUR SCRIPT / SCENE', helper: 'Required'),
                              const Text(
                                'Scene ka relevant hissa paste karein. Private contact details include na karein.',
                                style: TextStyle(color: Colors.white60,
                                  fontSize: 11, height: 1.4)),
                              const SizedBox(height: 11),
                              TextFormField(
                                controller: _script,
                                minLines: 5,
                                maxLines: 9,
                                maxLength: 2000,
                                textCapitalization: TextCapitalization.sentences,
                                decoration: const InputDecoration(
                                  alignLabelWithHint: true,
                                  hintText: 'Yahan apna dialogue ya audition scene paste karein...',
                                  prefixIcon: Padding(
                                    padding: EdgeInsets.only(bottom: 94),
                                    child: Icon(Icons.description_outlined),
                                  ),
                                ),
                                validator: (v) => v == null || v.trim().length < 10
                                  ? 'Kam se kam 10 characters ka scene likhein' : null,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 11),
                        JarvisGlassCard(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          child: CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            value: _allowExternalAi,
                            onChanged: _loading ? null : (value) => setState(
                              () => _allowExternalAi = value ?? false),
                            title: const Text('Allow external AI for this request',
                              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                            subtitle: const Text(
                              'Optional. If enabled, this script excerpt and audition details may be sent to the configured AI provider. Off by default; local guidance remains available.',
                              style: TextStyle(color: Colors.white60, fontSize: 11, height: 1.35)),
                            controlAffinity: ListTileControlAffinity.leading,
                            activeColor: const Color(0xFFB69AFF),
                          ),
                        ),
                        const SizedBox(height: 11),
                        JarvisGlassCard(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _label('03  AUDITION FORMAT'),
                              _choiceChips(
                                choices: _formats,
                                selected: _format,
                                onSelected: (value) => _format = value,
                              ),
                              const SizedBox(height: 18),
                              _label('EXPERIENCE LEVEL', helper: 'Optional'),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: _levels.map((level) {
                                  final active = _level == level;
                                  return ChoiceChip(
                                    label: Text(level),
                                    selected: active,
                                    onSelected: (_) => setState(() =>
                                      _level = active ? null : level),
                                    selectedColor: const Color(0xFF8060D8).withOpacity(.55),
                                    backgroundColor: Colors.white.withOpacity(.055),
                                    side: BorderSide(color: active
                                      ? const Color(0xFFC9B6FF) : Colors.white24),
                                    labelStyle: TextStyle(fontSize: 12,
                                      color: active ? Colors.white : Colors.white70),
                                    showCheckmark: false,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(13)),
                                  );
                                }).toList(),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 15),
                        if (_error != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: JarvisGlassCard(
                              child: Row(
                                children: [
                                  const Icon(Icons.error_outline,
                                    color: Colors.orangeAccent),
                                  const SizedBox(width: 10),
                                  Expanded(child: Text(_error!)),
                                ],
                              ),
                            ),
                          ),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 17),
                              backgroundColor: const Color(0xFF8060D8),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16)),
                            ),
                            onPressed: _loading ? null : _prepare,
                            icon: _loading
                              ? const SizedBox(width: 18, height: 18,
                                  child: CircularProgressIndicator(strokeWidth: 2))
                              : const Icon(Icons.auto_awesome),
                            label: Text(_loading
                              ? 'BUILDING YOUR GUIDE...'
                              : 'GENERATE MY AUDITION GUIDE',
                              style: const TextStyle(fontWeight: FontWeight.w800,
                                letterSpacing: .5)),
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Center(
                          child: Text('Provider enabled hone par sanitized script excerpt configured AI service ko process ke liye bheja ja sakta hai. Sensitive details na daalein.',
                            style: TextStyle(color: Colors.white54, fontSize: 10)),
                        ),
                      ],
                    ),
                  ),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: _result == null
                      ? const SizedBox.shrink()
                      : Column(
                          key: const ValueKey('audition-result'),
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 24),
                            Row(
                              children: [
                                Expanded(child: Text('Your preparation guide',
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w800))),
                                IconButton(
                                  tooltip: 'Copy preparation guide',
                                  onPressed: _copyGuide,
                                  icon: const Icon(Icons.copy_rounded,
                                    color: Color(0xFF8DE8CC)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            JarvisGlassCard(
                              padding: const EdgeInsets.all(17),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('ROLE BREAKDOWN',
                                    style: TextStyle(color: Color(0xFFD8C5FF),
                                      fontSize: 10, letterSpacing: 1.2,
                                      fontWeight: FontWeight.w800)),
                                  const SizedBox(height: 9),
                                  Text(
                                    (_result!['role_understanding']?.toString().trim().isNotEmpty ?? false)
                                      ? _result!['role_understanding'].toString()
                                      : 'Role details ke basis par preparation guide taiyar hai. Neeche diye gaye plan aur prompts se practice shuru karein.',
                                    style: const TextStyle(fontSize: 14, height: 1.5),
                                  ),
                                  const SizedBox(height: 12),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(.07),
                                      borderRadius: BorderRadius.circular(10)),
                                    child: Text(
                                      _result!['provider_enhanced'] == true
                                        ? '✦  AI-ASSISTED GUIDE'
                                        : '◈  JARVIS PRACTICE GUIDE',
                                      style: const TextStyle(fontSize: 10,
                                        color: Colors.white70,
                                        fontWeight: FontWeight.w700)),
                                  ),
                                ],
                              ),
                            ),
                            _section(
                              title: 'Preparation plan',
                              subtitle: 'A clear path to get ready',
                              value: _result!['preparation_plan'],
                              icon: Icons.route_outlined,
                              number: 1,
                            ),
                            _section(
                              title: 'Practice prompts',
                              subtitle: 'Questions to explore your character',
                              value: _result!['practice_prompts'],
                              icon: Icons.record_voice_over_outlined,
                              number: 2,
                            ),
                            _section(
                              title: 'Performance tips',
                              subtitle: 'Make every choice intentional',
                              value: _result!['performance_tips'],
                              icon: Icons.lightbulb_outline,
                              number: 3,
                            ),
                            _section(
                              title: 'Self-review checklist',
                              subtitle: 'Review your take before submission',
                              value: _result!['self_review_checklist'],
                              icon: Icons.fact_check_outlined,
                              number: 4,
                            ),
                            const SizedBox(height: 12),
                            const JarvisGlassCard(
                              child: ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(Icons.shield_outlined,
                                  color: Color(0xFF8DE8CC)),
                                title: Text('You stay in control'),
                                subtitle: Text(
                                  'Yeh preparation support hai, audition score ya selection prediction nahi. Final performance aur casting decision insaan hi karte hain.',
                                  style: TextStyle(color: Colors.white70,
                                    height: 1.4)),
                              ),
                            ),
                          ],
                        ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AuditionHeroTag extends StatelessWidget {
  const _AuditionHeroTag({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
    decoration: BoxDecoration(
      color: Colors.white.withOpacity(.10),
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: Colors.white.withOpacity(.12)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: const Color(0xFFE4D8FF)),
        const SizedBox(width: 5),
        Text(text, style: const TextStyle(fontSize: 10,
          color: Colors.white, fontWeight: FontWeight.w600)),
      ],
    ),
  );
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
  bool _allowExternalAi = false;
  String? _error;
  List<String> _tips = [];
  List<Map<String, dynamic>> _recommendations = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final token = await _storage.readToken();
      if (token == null) throw ApiException('Session expire ho gaya. Dobara login karein.');
      final coach = await _api.getAiProfileCoaching(
        token, allowExternalAi: _allowExternalAi);
      final rawTips = coach['tips'];
      final tips = rawTips is List
          ? rawTips.whereType<String>().map((e) => e.trim()).where((e) => e.isNotEmpty).toList()
          : <String>[];
      final recommendations = widget.isArtist
          ? await _api.getAiRecommendations(token)
          : <Map<String, dynamic>>[];
      if (!mounted) return;
      setState(() {
        _tips = tips;
        _recommendations = recommendations;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() { _error = e.message; _loading = false; });
    } catch (_) {
      if (mounted) setState(() {
        _error = 'AI Assistant abhi load nahi ho paaya. Internet connection check karke dobara try karein.';
        _loading = false;
      });
    }
  }

  Widget _errorState() => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: JarvisGlassCard(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined, size: 38),
            const SizedBox(height: 12),
            const Text('AI Assistant load nahi ho paaya',
              style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(_error ?? 'Please try again.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('JARVIS AI Assistant'),
      actions: [
        IconButton(
          tooltip: 'Refresh insights',
          onPressed: _loading ? null : _load,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: JarvisGlassBackdrop(
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _errorState()
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    children: [
                      JarvisGlassCard(
                        padding: const EdgeInsets.all(17),
                        borderRadius: 22,
                        child: Row(
                          children: [
                            Container(
                              width: 51,
                              height: 51,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [Color(0xFF7957C8), Color(0xFF237D83)],
                                ),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: Colors.white.withOpacity(.22)),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFF9B78FF).withOpacity(.20),
                                    blurRadius: 16,
                                  ),
                                ],
                              ),
                              child: const Icon(Icons.auto_awesome_rounded,
                                color: Colors.white, size: 26),
                            ),
                            const SizedBox(width: 13),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('JARVIS AI Insights',
                                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w800)),
                                  const SizedBox(height: 5),
                                  const Text(
                                    'Smart recommendations to support your decisions. You remain in control.',
                                    style: TextStyle(color: Colors.white70, height: 1.35),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      JarvisGlassCard(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        child: CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: _allowExternalAi,
                          onChanged: (value) => setState(() {
                            _allowExternalAi = value ?? false;
                          }),
                          title: const Text('Allow external AI enhancement',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                          subtitle: const Text(
                            'Optional. Only minimized profile details are sent to the configured provider. Off by default.',
                            style: TextStyle(color: Colors.white60, fontSize: 11, height: 1.35)),
                          controlAffinity: ListTileControlAffinity.leading,
                          activeColor: const Color(0xFFB69AFF),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text('Profile Improvement Tips',
                        style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 8),
                      if (_tips.isEmpty)
                        const JarvisGlassCard(
                          child: ListTile(
                            leading: Icon(Icons.check_circle_outline),
                            title: Text('No new profile tips right now.'),
                            subtitle: Text('Keep your profile and portfolio up to date.'),
                          ),
                        )
                      else
                        ..._tips.map((tip) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: JarvisGlassCard(
                            child: ListTile(
                              leading: const Icon(Icons.lightbulb_outline),
                              title: Text(tip),
                            ),
                          ),
                        )),
                      if (widget.isArtist) ...[
                        const SizedBox(height: 12),
                        Text('Recommended Casting',
                          style: Theme.of(context).textTheme.titleLarge),
                        const SizedBox(height: 8),
                        if (_recommendations.isEmpty)
                          const JarvisGlassCard(
                            child: ListTile(
                              leading: Icon(Icons.search_off),
                              title: Text('No matching open casting projects yet.'),
                              subtitle: Text('Complete your profile and check again later.'),
                            ),
                          ),
                        ..._recommendations.map((item) {
                          final rawProject = item['project'];
                          final project = rawProject is Map
                              ? Map<String, dynamic>.from(rawProject)
                              : <String, dynamic>{};
                          final score = item['match_score'] ?? 0;
                          final rawReasons = item['reasons'];
                          final reasons = rawReasons is List
                              ? rawReasons.map((e) => e.toString()).join(' ')
                              : '';
                          final category = project['category']?.toString() ?? '';
                          final city = project['city']?.toString() ?? '';
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: JarvisGlassCard(
                              child: ListTile(
                                leading: CircleAvatar(child: Text('$score')),
                                title: Text(project['title']?.toString() ?? 'Casting'),
                                subtitle: Text(
                                  [category, city, reasons]
                                      .where((value) => value.isNotEmpty)
                                      .join(' • '),
                                ),
                                isThreeLine: true,
                              ),
                            ),
                          );
                        }),
                      ],
                      const SizedBox(height: 16),
                      const JarvisGlassCard(
                        child: ListTile(
                          leading: Icon(Icons.info_outline),
                          title: Text('Suggestions, not decisions'),
                          subtitle: Text(
                            'Current casting matching is an explainable rule-based version. Scores are not guarantees. Artists and hirers must review opportunities and make every application or hiring decision themselves.',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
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
  List<Map<String, dynamic>> _riskSignals = [];
  List<Map<String, dynamic>> _castingReviewReports = [];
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
      final riskSignals = await _api.getAdminRiskSignals(token);
      final castingReviewReports = await _api.getAdminCastingReviewReports(token);
      final photoVerifications = await _api.getPendingPhotoVerifications(token);
      final imageReviews = await _api.getAdminImageReviews(token, status: 'all');
      final managedUsers = await _api.getAdminUsers(token);
      final accountActions = await _api.getAdminAccountActions(token);
      if (!mounted) return;
      setState(() {
        _overview = overview;
        _reports = reports;
        _riskSignals = riskSignals;
        _castingReviewReports = castingReviewReports;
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

  Future<void> _decideCastingReviewReport(
    Map<String, dynamic> report,
    String decision,
  ) async {
    if (_actionBusy) return;
    final noteController = TextEditingController();
    final note = await showDialog<String?>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(decision == 'hide' ? 'Hide casting review' : 'Dismiss review report'),
        content: TextField(
          controller: noteController,
          maxLength: 500,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Admin note (optional)'),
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
      await _api.decideAdminCastingReviewReport(
        token: await _token(),
        reportId: report['id'] as int,
        decision: decision,
        adminNote: note,
      );
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(decision == 'hide'
            ? 'Casting review public profile se hide kar di gayi.'
            : 'Review report dismiss kar di gayi.'),
        ));
      }
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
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
    await PushNotificationService.instance.stop();
    await _storage.clearToken();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(context,
      MaterialPageRoute(builder: (_) => const WelcomeScreen()), (_) => false);
  }

  Widget _stat(String label, dynamic value, IconData icon) => Expanded(
    child: JarvisGlassCard(
      padding: const EdgeInsets.all(14),
      borderRadius: 18,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 37,
            height: 37,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0x665F48A8), Color(0x3327D7C4)],
              ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withOpacity(.14)),
            ),
            child: Icon(icon, size: 20, color: const Color(0xFFD8C5FF)),
          ),
          const SizedBox(height: 12),
          Text('$value',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
            )),
          const SizedBox(height: 2),
          Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Colors.white70,
          )),
        ],
      ),
    ),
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
    body: JarvisGlassBackdrop(
      child: _loading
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
                JarvisGlassCard(
                  padding: const EdgeInsets.all(18),
                  borderRadius: 22,
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: const Color(0x3327D7C4),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: const Icon(Icons.admin_panel_settings_outlined, size: 26),
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Admin workspace',
                              style: Theme.of(context).textTheme.titleLarge),
                            const SizedBox(height: 3),
                            Text('Platform health, safety reviews aur account controls',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white70)),
                          ],
                        ),
                      ),
                      const Icon(Icons.shield_outlined, color: Color(0xFF9BE7D9)),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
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
                Text('Fraud Risk Signals • Human Review',
                  style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                const JarvisGlassCard(
                  child: ListTile(
                    leading: Icon(Icons.info_outline, color: Color(0xFF9BE7D9)),
                    title: Text('Review hints only — not proof'),
                    subtitle: Text(
                      'Signals are based on multiple independent pending reports. Review the original evidence; no account action is automatic.',
                    ),
                  ),
                ),
                if (_riskSignals.isEmpty)
                  const JarvisGlassCard(child: ListTile(
                    leading: Icon(Icons.verified_user_outlined),
                    title: Text('No repeated-report signals'),
                    subtitle: Text('Abhi kisi account par multiple independent pending reports ka signal nahi hai.'),
                  )),
                ..._riskSignals.map((signal) => JarvisGlassCard(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          signal['full_name']?.toString() ?? 'Account #${signal['user_id']}',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 6),
                        Text('Pending reports: ${signal['pending_report_count']} • Independent reporters: ${signal['distinct_reporters']}'),
                        Text('Different messages: ${signal['distinct_messages']}'),
                        const SizedBox(height: 8),
                        Text(
                          (signal['reason_counts'] as Map? ?? {}).entries
                            .map((entry) => '${entry.key}: ${entry.value}')
                            .join(' • '),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          signal['notice']?.toString() ?? 'Reports are unverified allegations.',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                )),
                const SizedBox(height: 20),
                Text('Pending Message Reports', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                if (_reports.isEmpty)
                  const JarvisGlassCard(child: ListTile(
                    leading: Icon(Icons.check_circle_outline),
                    title: Text('No pending reports'),
                    subtitle: Text('Abhi review ke liye koi message report nahi hai.'),
                  )),
                ..._reports.map((report) => JarvisGlassCard(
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
                Text('Casting Review Reports',
                  style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                if (_castingReviewReports.isEmpty)
                  const JarvisGlassCard(child: ListTile(
                    leading: Icon(Icons.rate_review_outlined),
                    title: Text('No pending casting review reports'),
                    subtitle: Text('Reported casting reviews yahan Admin review ke liye aayenge.'),
                  )),
                ..._castingReviewReports.map((report) => JarvisGlassCard(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Review #${report['review_id']} • ${report['reason']}',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 6),
                        Text('Rating: ${report['rating']} / 5 • Reporter #${report['reporter_user_id']}'),
                        if ((report['comment'] as String? ?? '').isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text('"${report['comment']}"'),
                        ],
                        if ((report['details'] as String? ?? '').isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text('Report details: ${report['details']}'),
                        ],
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          children: [
                            OutlinedButton(
                              onPressed: _actionBusy ? null
                                : () => _decideCastingReviewReport(report, 'dismiss'),
                              child: const Text('DISMISS REPORT'),
                            ),
                            FilledButton(
                              onPressed: _actionBusy || report['review_status'] == 'hidden'
                                ? null
                                : () => _decideCastingReviewReport(report, 'hide'),
                              child: const Text('HIDE REVIEW'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                )),
                const SizedBox(height: 20),
                Text('Pending Photo Verifications',
                  style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                if (_photoVerifications.isEmpty)
                  const JarvisGlassCard(child: ListTile(
                    leading: Icon(Icons.verified_outlined),
                    title: Text('No pending photo verifications'),
                    subtitle: Text('Abhi koi photo verification review ke liye pending nahi hai.'),
                  )),
                ..._photoVerifications.map((verification) => JarvisGlassCard(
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
                  const JarvisGlassCard(child: ListTile(
                    leading: Icon(Icons.verified_outlined),
                    title: Text('No pending image reviews'),
                  )),
                ..._imageReviews.map((review) => JarvisGlassCard(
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
                  const JarvisGlassCard(child: ListTile(
                    leading: Icon(Icons.people_outline),
                    title: Text('No artist or hirer accounts found'),
                  )),
                ..._managedUsers.map((managedUser) => JarvisGlassCard(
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
                  const JarvisGlassCard(child: ListTile(
                    leading: Icon(Icons.history),
                    title: Text('No account actions recorded yet'),
                  )),
                ..._accountActions.map((action) => JarvisGlassCard(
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
                const JarvisGlassCard(child: ListTile(
                  leading: Icon(Icons.info_outline),
                  title: Text('Moderation safety'),
                  subtitle: Text('Report review se account suspend ya message delete nahi hota. Aise actions ke liye audited moderation workflow alag se banega.'),
                )),
              ],
            ),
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
        JarvisGlassCard(
          padding: const EdgeInsets.all(17),
          borderRadius: 21,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0x665F48A8), Color(0x3327D7C4)],
                    ),
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: Colors.white.withOpacity(.16)),
                  ),
                  child: const Icon(Icons.person_outline_rounded,
                    color: Color(0xFFD8C5FF), size: 25),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(details['full_name']?.toString() ?? 'Member',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800)),
                      const SizedBox(height: 3),
                      Text(details['is_active'] == true ? 'ACTIVE ACCOUNT' : 'SUSPENDED ACCOUNT',
                        style: TextStyle(
                          fontSize: 10, letterSpacing: .8, fontWeight: FontWeight.w800,
                          color: details['is_active'] == true
                              ? const Color(0xFF9BE7D9) : const Color(0xFFFFC58A),
                        )),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 15),
            _row(context, 'User ID', details['id']),
            _row(context, 'Role', details['role']),
            _row(context, 'Account', details['is_active'] == true ? 'Active' : 'Suspended'),
            ...profile.entries.map((entry) => _row(context,
              entry.key.replaceAll('_', ' '), entry.value)),
          ]),
        ),
        const SizedBox(height: 12),
        Text('Photo Verification', style: Theme.of(context).textTheme.titleLarge),
        JarvisGlassCard(child: Padding(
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
          const JarvisGlassCard(child: ListTile(title: Text('No portfolio items'))),
        ...portfolio.map((item) => JarvisGlassCard(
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
        const JarvisGlassCard(child: ListTile(
          leading: Icon(Icons.lock_outline),
          title: Text('Admin-only information'),
          subtitle: Text('Contact details are intentionally hidden. Private portfolio metadata is visible only to authorized admins.'),
        )),
      ]),
    );
  }
}


Future<void> _confirmCastingAndReview(
  BuildContext context,
  ApiService api,
  AuthStorage storage,
  int applicationId,
) async {
  try {
    final token = await storage.readToken();
    if (token == null) throw ApiException('Session nahi mila. Dobara login karein.');
    final completion = await api.confirmCastingCompletion(
      token: token,
      applicationId: applicationId,
    );
    if (completion['reviewed_by_current_user'] == true) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('You have already reviewed this engagement.')),
        );
      }
      return;
    }
    if (completion['completed'] != true) {
      final message = completion['hirer_confirmed'] == true
          ? 'Aapki completion confirmation save ho gayi. Doosre participant ki confirmation ka intezar hai.'
          : 'Aapki completion confirmation save ho gayi. Doosre participant ki confirmation ke baad review de sakenge.';
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
      return;
    }

    final comment = TextEditingController();
    var rating = 5;
    final payload = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Rate this casting engagement'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('$rating / 5 stars', style: Theme.of(context).textTheme.titleMedium),
              Slider(
                value: rating.toDouble(),
                min: 1,
                max: 5,
                divisions: 4,
                label: '$rating',
                onChanged: (value) => setDialogState(() => rating = value.round()),
              ),
              TextField(
                controller: comment,
                maxLength: 1000,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Review (optional)',
                  hintText: 'Share your experience',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('LATER'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, {
                'rating': rating,
                'comment': comment.text,
              }),
              child: const Text('SUBMIT REVIEW'),
            ),
          ],
        ),
      ),
    );
    comment.dispose();
    if (payload == null) return;
    await api.createCastingReview(
      token: token,
      applicationId: applicationId,
      rating: payload['rating'] as int,
      comment: payload['comment'] as String,
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Your review has been submitted.')),
      );
    }
  } on ApiException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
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
                padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
                borderRadius: 22,
                child: Row(
                  children: [
                    Container(
                      width: 45,
                      height: 45,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(15),
                        gradient: const LinearGradient(
                          colors: [Color(0xFFB99AFF), Color(0xFF6952C9)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: const Icon(Icons.theater_comedy_rounded,
                        color: Colors.white, size: 23),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Opportunities made for your talent',
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w900)),
                          const SizedBox(height: 4),
                          const Text('Search casting briefs and find your next role.',
                            style: TextStyle(color: Colors.white70, fontSize: 11, height: 1.3)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                      decoration: BoxDecoration(
                        color: const Color(0xFF8DE8CC).withOpacity(.12),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF8DE8CC).withOpacity(.25)),
                      ),
                      child: Text('${_projects.length}',
                        style: const TextStyle(color: Color(0xFF8DE8CC),
                          fontWeight: FontWeight.w900, fontSize: 13)),
                    ),
                  ],
                ),
              ),
            ),
          if (widget.isArtist)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
              child: JarvisGlassCard(
                padding: const EdgeInsets.all(15),
                borderRadius: 22,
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
                        labelText: 'Search casting briefs',
                        hintText: 'Title, role, city, skills or audition details',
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
                borderRadius: 22,
                child: Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: const Color(0xFFB28AFF).withOpacity(.17),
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
                                borderRadius: 22,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          width: 44,
                                          height: 44,
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(14),
                                            gradient: const LinearGradient(
                                              colors: [Color(0x665F48A8), Color(0x3327D7C4)],
                                            ),
                                            border: Border.all(color: Colors.white.withOpacity(.14)),
                                          ),
                                          child: const Icon(Icons.movie_creation_outlined,
                                            color: Color(0xFFD8C5FF)),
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
                                      SizedBox(
                                        width: double.infinity,
                                        child: FilledButton.icon(
                                          onPressed: closed ? null : () => _apply(p),
                                          icon: const Icon(Icons.send_rounded),
                                          label: Text(closed ? 'APPLICATIONS CLOSED' : 'APPLY NOW'),
                                        ),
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
      color: Colors.white.withOpacity(.07),
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: Colors.white.withOpacity(.15)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: accent),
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
  Widget build(BuildContext context) {
    final shortlisted = _applications.where((a) => a['status'] == 'shortlisted').length;
    final selected = _applications.where((a) => a['status'] == 'selected').length;
    return Scaffold(
      appBar: AppBar(
        title: Text('Applicants: ${widget.projectTitle}'),
        actions: [
          IconButton(
            tooltip: 'Refresh applicants',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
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
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.cloud_off_outlined, size: 40),
                        const SizedBox(height: 12),
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 16),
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
                    padding: const EdgeInsets.all(28),
                    child: JarvisGlassCard(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.group_outlined, size: 48),
                          const SizedBox(height: 12),
                          Text(
                            'Abhi koi application nahi aayi',
                            style: Theme.of(context).textTheme.titleMedium,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Naye artist applications aane par yahan dikhengi.',
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                  children: [
                    JarvisGlassCard(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Applicant overview', style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              _ApplicantStat(label: 'TOTAL', value: _applications.length.toString(), icon: Icons.groups_outlined),
                              _ApplicantStat(label: 'SHORTLISTED', value: shortlisted.toString(), icon: Icons.star_outline),
                              _ApplicantStat(label: 'SELECTED', value: selected.toString(), icon: Icons.check_circle_outline),
                            ],
                          ),
                          if (_aiMatches.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                const Icon(Icons.auto_awesome, size: 18),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    '${_aiMatches.length} AI matching suggestion${_aiMatches.length == 1 ? '' : 's'} available',
                                    style: Theme.of(context).textTheme.bodySmall,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'AI scores are decision-support signals only. Review each artist yourself before making a selection.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    ..._applications.map((a) {
                      final current = a['status'] as String? ?? 'submitted';
                      final matchingRows = _aiMatches.where((m) => m['application_id'] == a['id']).toList();
                      final match = matchingRows.isEmpty ? null : matchingRows.first;
                      final artistName = a['artist_name'] as String? ?? 'Artist';
                      final audition = a['audition'] is Map ? Map<String, dynamic>.from(a['audition'] as Map) : null;
                      final auditionScheduled = audition?['status'] == 'scheduled';
                      final statusColor = current == 'selected'
                          ? Colors.green
                          : current == 'rejected' || current == 'withdrawn'
                              ? Theme.of(context).colorScheme.error
                              : Theme.of(context).colorScheme.primary;
                      return JarvisGlassCard(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CircleAvatar(
                                  radius: 24,
                                  backgroundColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
                                  child: Text(
                                    artistName.trim().isEmpty ? 'A' : artistName.trim().substring(0, 1).toUpperCase(),
                                    style: Theme.of(context).textTheme.titleMedium,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(artistName, style: Theme.of(context).textTheme.titleMedium),
                                      const SizedBox(height: 3),
                                      Text('Application #${a['id']}', style: Theme.of(context).textTheme.bodySmall),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: statusColor.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(color: statusColor.withValues(alpha: 0.3)),
                                  ),
                                  child: Text(current.replaceAll('_', ' ').toUpperCase(),
                                    style: Theme.of(context).textTheme.labelSmall?.copyWith(color: statusColor)),
                                ),
                              ],
                            ),
                            if ((a['message'] as String? ?? '').trim().isNotEmpty) ...[
                              const SizedBox(height: 14),
                              Text('Message from artist', style: Theme.of(context).textTheme.labelMedium),
                              const SizedBox(height: 4),
                              Text(a['message'] as String),
                            ],
                            if (match != null) ...[
                              const SizedBox(height: 14),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.07),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.18)),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(Icons.auto_awesome, size: 18),
                                        const SizedBox(width: 8),
                                        Expanded(child: Text('AI match: ${match['match_score']} / 100',
                                          style: Theme.of(context).textTheme.titleSmall)),
                                      ],
                                    ),
                                    const SizedBox(height: 5),
                                    Text((match['reasons'] as List? ?? []).join(' ')),
                                    const SizedBox(height: 5),
                                    Text('Suggestion only — final decision aapka hai.',
                                      style: Theme.of(context).textTheme.bodySmall),
                                  ],
                                ),
                              ),
                            ],
                            if (audition != null) ...[
                              const SizedBox(height: 12),
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                dense: true,
                                leading: Icon(auditionScheduled ? Icons.event_available : Icons.event_busy),
                                title: Text(auditionScheduled ? 'Audition scheduled' : 'Audition ${audition['status'] ?? 'update'}'),
                                subtitle: Text([
                                  audition['scheduled_at'] is String
                                    ? (DateTime.tryParse(audition['scheduled_at'] as String)?.toLocal().toString() ?? '')
                                    : 'Audition details available',
                                  if (audition['status'] == 'accepted') 'Artist accepted',
                                  if (audition['status'] == 'declined') 'Artist declined',
                                ].where((part) => part.trim().isNotEmpty).join(' • ')),
                              ),
                            ],
                            const SizedBox(height: 12),
                            if (current == 'submitted' || current == 'shortlisted')
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  OutlinedButton.icon(
                                    onPressed: () => _manageAudition(a),
                                    icon: const Icon(Icons.event_available),
                                    label: Text(auditionScheduled ? 'MANAGE AUDITION' : 'SCHEDULE AUDITION'),
                                  ),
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
                            else if (current == 'selected')
                              OutlinedButton.icon(
                                onPressed: () => _confirmCastingAndReview(
                                  context, _api, _storage, a['id'] as int,
                                ),
                                icon: const Icon(Icons.task_alt),
                                label: const Text('CONFIRM COMPLETION / REVIEW'),
                              )
                            else
                              Text(
                                current == 'withdrawn'
                                  ? 'Artist ne yeh application withdraw kar di hai.'
                                  : 'Is application par final decision ho chuka hai.',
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
                                    title: artistName,
                                  ),
                                )),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
      ),
    );
  }
}

class _ApplicantStat extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  const _ApplicantStat({required this.label, required this.value, required this.icon});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          const Color(0xFF9B78FF).withOpacity(.13),
          const Color(0xFF27D7C4).withOpacity(.055),
        ],
      ),
      borderRadius: BorderRadius.circular(15),
      border: Border.all(color: Colors.white.withOpacity(.16)),
      boxShadow: [
        BoxShadow(
          color: const Color(0xFF9B78FF).withOpacity(.06),
          blurRadius: 12,
        ),
      ],
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(.08),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 17, color: const Color(0xFFD8C5FF)),
        ),
        const SizedBox(width: 9),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: Theme.of(context).textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800)),
            Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Colors.white60, letterSpacing: .45)),
          ],
        ),
      ],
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

  Future<void> _respondToAudition(Map<String, dynamic> item, String response) async {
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
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(response == 'accepted'
            ? 'Audition invitation accepted.'
            : 'Audition invitation declined.')),
        );
      }
    } catch (e) {
      if (mounted) {
        final message = e is ApiException ? e.message : 'Audition response save nahi hua.';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
    }
  }

  String _auditionSummary(dynamic value) {
    if (value is! Map) return '';
    final audition = Map<String, dynamic>.from(value);
    if (audition['status'] == 'cancelled') return '\nAudition: CANCELLED';
    final response = audition['status'] == 'accepted'
        ? 'ACCEPTED'
        : audition['status'] == 'declined' ? 'DECLINED' : 'AWAITING RESPONSE';
    final date = DateTime.tryParse(audition['scheduled_at'] as String? ?? '');
    final dateText = date == null ? '' : MaterialLocalizations.of(context).formatFullDate(date.toLocal());
    final mode = (audition['mode'] ?? '').toString().toUpperCase();
    final place = audition['mode'] == 'online' ? (audition['meeting_url'] ?? '').toString() : (audition['location'] ?? '').toString();
    final instructions = (audition['instructions'] ?? '').toString();
    return '\nAUDITION INVITATION • $response\n$dateText • $mode\n$place' + (instructions.isEmpty ? '' : '\nInstructions: $instructions');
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
      actions: [
        IconButton(
          tooltip: 'Refresh applications',
          onPressed: _loading ? null : _load,
          icon: const Icon(Icons.refresh),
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
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.cloud_off_outlined, size: 38),
                      const SizedBox(height: 12),
                      Text(_error!, textAlign: TextAlign.center),
                      const SizedBox(height: 16),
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
                  padding: const EdgeInsets.all(28),
                  child: JarvisGlassCard(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.assignment_outlined, size: 46),
                        const SizedBox(height: 12),
                        Text(
                          'Abhi koi application nahi hai',
                          style: Theme.of(context).textTheme.titleMedium,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Casting opportunities explore karke apna pehla application bhejein.',
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                children: [
                  JarvisGlassCard(
                    padding: const EdgeInsets.all(18),
                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0x665F48A8), Color(0x3327D7C4)],
                            ),
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(color: Colors.white.withOpacity(.15)),
                          ),
                          child: const Icon(Icons.work_history_outlined,
                            size: 25, color: Color(0xFFD8C5FF)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Your casting journey',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 3),
                              Text('${_applications.length} application${_applications.length == 1 ? '' : 's'} submitted'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  ..._applications.map((item) {
                    final status = (item['status'] as String? ?? 'submitted').toLowerCase();
                    final statusLabel = status.replaceAll('_', ' ').toUpperCase();
                    final projectTitle = item['project_title'] as String? ?? 'Casting project';
                    final category = (item['project_category'] ?? 'Talent').toString();
                    final city = (item['project_city'] ?? '').toString();
                    final message = (item['message'] ?? '').toString();
                    final canWithdraw = status == 'submitted' || status == 'shortlisted';
                    final isSelected = status == 'selected';
                    return JarvisGlassCard(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 46,
                                height: 46,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [Color(0x665F48A8), Color(0x3327D7C4)],
                                  ),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: Colors.white.withOpacity(.14)),
                                ),
                                child: const Icon(Icons.movie_creation_outlined,
                                  color: Color(0xFFD8C5FF)),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      projectTitle,
                                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text([category, city].where((v) => v.trim().isNotEmpty).join(' • ')),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                                decoration: BoxDecoration(
                                  color: isSelected
                                    ? Colors.green.withValues(alpha: 0.14)
                                    : Theme.of(context).colorScheme.primary.withValues(alpha: 0.10),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: isSelected ? Colors.green.withValues(alpha: 0.35) : Theme.of(context).colorScheme.outline.withValues(alpha: 0.25),
                                  ),
                                ),
                                child: Text(statusLabel, style: Theme.of(context).textTheme.labelSmall),
                              ),
                              if (item['audition'] is Map)
                                const Chip(
                                  avatar: Icon(Icons.event_available, size: 16),
                                  label: Text('AUDITION UPDATE'),
                                  visualDensity: VisualDensity.compact,
                                ),
                            ],
                          ),
                          if (message.trim().isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Text(message),
                          ],
                          if (_auditionSummary(item['audition']).trim().isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.55),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Text(_auditionSummary(item['audition']).trim()),
                            ),
                          ],
                          if (item['audition'] is Map && (item['audition'] as Map)['status'] == 'scheduled') ...[
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              children: [
                                FilledButton.icon(
                                  onPressed: () => _respondToAudition(item, 'accepted'),
                                  icon: const Icon(Icons.check_circle_outline),
                                  label: const Text('ACCEPT AUDITION'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => _respondToAudition(item, 'declined'),
                                  icon: const Icon(Icons.close),
                                  label: const Text('DECLINE'),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (isSelected)
                                FilledButton.tonalIcon(
                                  onPressed: () => _confirmCastingAndReview(
                                    context, _api, _storage, item['id'] as int,
                                  ),
                                  icon: const Icon(Icons.task_alt),
                                  label: const Text('COMPLETE & REVIEW'),
                                ),
                              if (status != 'withdrawn')
                                OutlinedButton.icon(
                                  onPressed: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => CastingChatScreen(
                                        applicationId: item['id'] as int,
                                        title: projectTitle,
                                      ),
                                    ),
                                  ),
                                  icon: const Icon(Icons.lock_outline),
                                  label: const Text('SECURE CHAT'),
                                ),
                              if (canWithdraw)
                                TextButton.icon(
                                  onPressed: () => _withdraw(item),
                                  icon: const Icon(Icons.undo),
                                  label: const Text('WITHDRAW'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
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
  bool _coaching = false;
  bool _allowExternalAi = false;

  @override
  void dispose() {
    _title.dispose(); _category.dispose(); _description.dispose();
    _city.dispose(); _compensation.dispose(); _audition.dispose();
    super.dispose();
  }

  Future<void> _coachBrief() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _coaching = true);
    try {
      final token = await _storage.readToken();
      if (token == null) throw ApiException('Session nahi mila. Dobara login karein.');
      final result = await _api.coachCastingBrief(
        token: token,
        title: _title.text.trim(),
        category: _category.text.trim(),
        description: _description.text.trim(),
        city: _city.text.trim(),
        compensation: _compensation.text.trim(),
        auditionDetails: _audition.text.trim(),
        allowExternalAi: _allowExternalAi,
      );
      if (!mounted) return;
      final suggestedTitle = result['suggested_title'];
      final improvedDescription = result['improved_description'];
      if (suggestedTitle is String && suggestedTitle.trim().isNotEmpty) {
        _title.text = suggestedTitle;
      }
      if (improvedDescription is String && improvedDescription.trim().isNotEmpty) {
        _description.text = improvedDescription;
      }
      final checklist = result['checklist'] is List
          ? (result['checklist'] as List).whereType<String>().toList()
          : <String>[];
      final fairness = result['fairness_notes'] is List
          ? (result['fairness_notes'] as List).whereType<String>().toList()
          : <String>[];
      final notes = [...checklist, ...fairness];
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(result['provider_enhanced'] == true
          ? 'AI draft improve hua. Publish karne se pehle review karein.'
          : 'Local drafting suggestions apply kiye gaye.'),
      ));
      if (notes.isNotEmpty) {
        await showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Review before publishing'),
            content: SizedBox(
              width: 420,
              child: ListView(
                shrinkWrap: true,
                children: notes.map((note) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text('• $note'),
                )).toList(),
              ),
            ),
            actions: [TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('GOT IT'),
            )],
          ),
        );
      }
    } on ApiException catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Casting brief coach abhi available nahi hai.')));
    } finally {
      if (mounted) setState(() => _coaching = false);
    }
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
    body: JarvisGlassBackdrop(
      child: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 30),
          children: [
            JarvisGlassCard(
              padding: const EdgeInsets.all(18),
              borderRadius: 23,
              child: Row(
                children: [
                  Container(
                    width: 49,
                    height: 49,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(15),
                      color: const Color(0xFFB28AFF).withOpacity(.18),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: const Icon(Icons.movie_creation_outlined,
                      color: Color(0xFFE0D2FF), size: 25),
                  ),
                  const SizedBox(width: 13),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Create a casting opportunity',
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                        SizedBox(height: 4),
                        Text('Share the role details so artists can discover and apply.',
                          style: TextStyle(color: Colors.white70, height: 1.35)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            JarvisGlassCard(
              padding: const EdgeInsets.all(17),
              borderRadius: 22,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('PROJECT DETAILS',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      letterSpacing: 1.3, fontWeight: FontWeight.w800,
                      color: Colors.white70)),
                  const SizedBox(height: 14),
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
                  const SizedBox(height: 4),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _allowExternalAi,
                    onChanged: (_saving || _coaching) ? null : (value) =>
                      setState(() => _allowExternalAi = value ?? false),
                    title: const Text('Allow external AI for this draft',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                    subtitle: const Text(
                      'Optional. Your draft text may be sent to the configured provider. Off by default; local suggestions are available.',
                      style: TextStyle(color: Colors.white60, fontSize: 11, height: 1.35)),
                    controlAffinity: ListTileControlAffinity.leading,
                    activeColor: const Color(0xFFB69AFF),
                  ),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: (_saving || _coaching) ? null : _coachBrief,
                      icon: _coaching
                        ? const SizedBox(width: 16, height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.auto_awesome_rounded),
                      label: Text(_coaching ? 'IMPROVING DRAFT...' : 'IMPROVE WITH JARVIS AI'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: (_saving || _coaching) ? null : _save,
                      icon: _saving
                        ? const SizedBox(width: 17, height: 17,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.publish_rounded),
                      label: Text(_saving ? 'PUBLISHING...' : 'PUBLISH PROJECT'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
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
  Widget build(BuildContext context) => JarvisGlassCard(
    margin: const EdgeInsets.only(bottom: 11),
    borderRadius: 21,
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(21),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 15),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0x665F48A8), Color(0x3327D7C4)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white.withOpacity(.22)),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF9B78FF).withOpacity(.12),
                      blurRadius: 14,
                    ),
                  ],
                ),
                child: Icon(icon, size: 25, color: const Color(0xFFE7DCFF)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: .1,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.white70,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(.07),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white.withOpacity(.13)),
                ),
                child: const Icon(Icons.arrow_forward_rounded,
                  size: 17, color: Colors.white70),
              ),
            ],
          ),
        ),
      ),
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
  final _picker = ImagePicker();
  XFile? _selectedProfilePhoto;
  Uint8List? _selectedProfilePhotoBytes;
  String? _profilePhotoUrl;
  String? _profilePhotoToken;
  bool _loading = true;
  bool _saving = false;
  bool _profilePublic = true;
  bool _isVerified = false;
  int _followersCount = 0;
  int _fansCount = 0;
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
      _isVerified = user['is_verified'] as bool? ?? false;
      _name.text = user['full_name'] as String? ?? '';
      _email = user['email'] as String?;
      _phone.text = user['phone'] as String? ?? '';
      if (widget.isArtist) {
        _category.text = data['category'] as String? ?? '';
        _city.text = data['city'] as String? ?? '';
        final details = await _api.getArtistProfileDetails(token);
        final visibility = await _api.getArtistProfileVisibility(token);
        final social = await _api.getArtistSocialStats(token, user['id'] as int);
        _profilePublic = visibility['is_public'] as bool? ?? true;
        _followersCount = social['followers_count'] as int? ?? 0;
        _fansCount = social['fans_count'] as int? ?? 0;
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
            'Photo safety review mein bhej di gayi hai. Approval ke baad profile photo set karein.',
          );
        }
        final uploadId = uploaded['upload_id'] as int;
        final photo = await _api.updateProfilePhoto(
          token: token,
          uploadId: uploadId,
        );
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

  String get _profileInitials {
    final parts = _name.text.trim().split(RegExp(r'\s+')).where((part) => part.isNotEmpty).toList();
    if (parts.isEmpty) return 'J';
    return parts.take(2).map((part) => part[0].toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.isArtist ? 'My Artist Profile' : 'Organization Profile';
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
                padding: const EdgeInsets.all(20),
                children: [
                  JarvisGlassCard(
                    padding: const EdgeInsets.all(18),
                    borderRadius: 24,
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const LinearGradient(
                              colors: [Color(0xFFB89AFF), Color(0xFF39C6B7)],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF9B78FF).withOpacity(.22),
                                blurRadius: 15,
                              ),
                            ],
                          ),
                          child: CircleAvatar(
                          radius: 34,
                          backgroundColor: const Color(0xFF9A70FF),
                          backgroundImage: _selectedProfilePhotoBytes == null &&
                                  _profilePhotoUrl != null &&
                                  _profilePhotoToken != null
                              ? NetworkImage(
                                  '${ApiService.baseUrl}${_profilePhotoUrl!}',
                                  headers: {'Authorization': 'Bearer $_profilePhotoToken'},
                                )
                              : null,
                          child: _selectedProfilePhotoBytes != null
                              ? ClipOval(
                                  child: Image.memory(
                                    _selectedProfilePhotoBytes!,
                                    width: 68,
                                    height: 68,
                                    fit: BoxFit.cover,
                                  ),
                                )
                              : _profilePhotoUrl == null
                                  ? Text(
                                      _profileInitials,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 21,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    )
                                  : null,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _name.text.isEmpty ? title : _name.text,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                widget.isArtist
                                  ? [_category.text, _city.text].where((v) => v.trim().isNotEmpty).join(' • ')
                                  : (_organization.text.isEmpty ? 'Hirer account' : _organization.text),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: Colors.white70,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: _profilePublic && widget.isArtist
                                    ? const Color(0xFF36C99A).withOpacity(.18)
                                    : Colors.white.withOpacity(.10),
                                  borderRadius: BorderRadius.circular(30),
                                  border: Border.all(color: Colors.white24),
                                ),
                                child: Text(
                                  widget.isArtist
                                    ? (_profilePublic ? 'PUBLIC PROFILE' : 'PRIVATE PROFILE')
                                    : 'HIRER PROFILE',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    letterSpacing: 1,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (widget.isArtist && _isVerified) ...[
                                const SizedBox(height: 7),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: const [
                                    Icon(Icons.verified, color: Color(0xFF55D6B0), size: 16),
                                    SizedBox(width: 5),
                                    Text(
                                      'VERIFIED ARTIST',
                                      style: TextStyle(
                                        color: Color(0xFF8DE8CC),
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: .7,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                        const Icon(Icons.edit_outlined, color: Colors.white70),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: _saving ? null : _chooseProfilePhoto,
                        icon: const Icon(Icons.add_a_photo_outlined),
                        label: Text(_profilePhotoUrl == null
                            ? 'Add profile photo'
                            : 'Change profile photo'),
                      ),
                    ),
                  ),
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
                                _averageRating == null
                                    ? 'No ratings yet'
                                    : _averageRating!.toStringAsFixed(1),
                                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '$_reviewCount completed engagement review${_reviewCount == 1 ? '' : 's'}',
                                style: const TextStyle(color: Colors.white70, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        if (_averageRating != null)
                          Text(
                            '★ ${_averageRating!.toStringAsFixed(1)}',
                            style: const TextStyle(
                              color: Color(0xFFFFD166),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (widget.isArtist) ...[
                    const SizedBox(height: 12),
                    JarvisGlassCard(
                      padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  '$_followersCount',
                                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                const Text('Followers', style: TextStyle(color: Colors.white70)),
                              ],
                            ),
                          ),
                          Container(width: 1, height: 42, color: Colors.white24),
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  '$_fansCount',
                                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                const Text('Artist Fans', style: TextStyle(color: Colors.white70)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (widget.isArtist) ...[
                    const SizedBox(height: 14),
                    JarvisGlassCard(
                      padding: const EdgeInsets.all(17),
                      borderRadius: 22,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            const Icon(Icons.auto_awesome_rounded,
                              color: Color(0xFFD8C5FF), size: 18),
                            const SizedBox(width: 8),
                            const Text('ABOUT YOUR TALENT',
                              style: TextStyle(fontSize: 10, letterSpacing: 1.5,
                                fontWeight: FontWeight.w900, color: Color(0xFFD8C5FF))),
                          ]),
                          const SizedBox(height: 10),
                          Text(
                            _bio.text.trim().isEmpty
                              ? 'Your introduction will appear here. Add a short bio to help hirers understand your talent and experience.'
                              : _bio.text.trim(),
                            style: const TextStyle(color: Colors.white70, height: 1.5),
                          ),
                          if (_skills.text.trim().isNotEmpty) ...[
                            const SizedBox(height: 13),
                            Wrap(
                              spacing: 7,
                              runSpacing: 7,
                              children: _skills.text.split(',')
                                .map((skill) => skill.trim())
                                .where((skill) => skill.isNotEmpty)
                                .take(8)
                                .map((skill) => Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFB99AFF).withOpacity(.13),
                                    borderRadius: BorderRadius.circular(30),
                                    border: Border.all(color: Colors.white24),
                                  ),
                                  child: Text(skill, style: const TextStyle(
                                    fontSize: 10, fontWeight: FontWeight.w700)),
                                )).toList(),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: Text('Profile information',
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w900)),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(.07),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(color: Colors.white.withOpacity(.14)),
                        ),
                        child: const Text('EDIT MODE',
                          style: TextStyle(fontSize: 9, letterSpacing: 1,
                            color: Color(0xFFD8C5FF), fontWeight: FontWeight.w900)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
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
              borderRadius: 22,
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
                                borderRadius: 22,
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
                                                Row(
                                                  children: [
                                                    Expanded(
                                                      child: Text(
                                                        artist,
                                                        maxLines: 1,
                                                        overflow: TextOverflow.ellipsis,
                                                        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                                                      ),
                                                    ),
                                                    if (item['is_verified'] == true) ...[
                                                      const SizedBox(width: 5),
                                                      const Icon(Icons.verified_rounded,
                                                        color: Color(0xFF8DE8CC), size: 17),
                                                    ],
                                                  ],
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
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                                        decoration: BoxDecoration(
                                          color: Colors.white.withOpacity(.045),
                                          borderRadius: BorderRadius.circular(13),
                                          border: Border.all(color: Colors.white.withOpacity(.10)),
                                        ),
                                        child: Row(
                                          children: [
                                            const Icon(Icons.visibility_outlined,
                                              size: 16, color: Color(0xFFD8C5FF)),
                                            const SizedBox(width: 7),
                                            const Expanded(
                                              child: Text('Explore portfolio and artist details',
                                                style: TextStyle(fontSize: 11, color: Colors.white70)),
                                            ),
                                            const Icon(Icons.arrow_forward_rounded,
                                              size: 16, color: Colors.white60),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 5),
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
      color: Colors.white.withOpacity(.07),
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: Colors.white.withOpacity(.15)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: const Color(0xFFD8C5FF)),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 10, color: Colors.white70, fontWeight: FontWeight.w700)),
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
  Map<String, dynamic>? _social;
  bool _socialBusy = false;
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
      Map<String, dynamic>? ratings;
      try {
        ratings = await _api.getUserRatingSummary(widget.artistUserId);
      } on ApiException {
        // Public profile remains available if the optional ratings request fails.
      }
      Map<String, dynamic>? social;
      try {
        social = await _api.getArtistSocialStats(_token!, widget.artistUserId);
      } on ApiException {
        // Profile details remain available if optional social stats fail.
      }
      if (mounted) {
        setState(() {
          _profile = profile;
          _ratings = ratings;
          _social = social;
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

  Future<void> _toggleFollow() async {
    if (_socialBusy || _token == null || _social == null) return;
    setState(() => _socialBusy = true);
    try {
      final updated = _social!['is_following'] == true
          ? await _api.unfollowArtist(_token!, widget.artistUserId)
          : await _api.followArtist(_token!, widget.artistUserId);
      if (mounted) setState(() => _social = updated);
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    } finally {
      if (mounted) setState(() => _socialBusy = false);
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

  Widget _section(String title, String value, IconData icon) {
    if (value.trim().isEmpty) return const SizedBox.shrink();
    return JarvisGlassCard(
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
    final ratingAverage = (_ratings?['average_rating'] as num?)?.toDouble();
    final ratingCount = _ratings?['review_count'] as int? ?? 0;
    final followersCount = _social?['followers_count'] as int? ?? 0;
    final fansCount = _social?['fans_count'] as int? ?? 0;
    final isFollowing = _social?['is_following'] == true;
    final profilePhotoPath = profile?['profile_photo_url'] as String?;
    final profilePhotoUrl = profilePhotoPath == null
        ? null
        : Uri.parse(ApiService.baseUrl).resolve(profilePhotoPath).toString();
    final reviews = _ratings?['reviews'] is List
        ? List<Map<String, dynamic>>.from(
            (_ratings!['reviews'] as List).map(
              (item) => Map<String, dynamic>.from(item as Map),
            ),
          )
        : <Map<String, dynamic>>[];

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
                        JarvisGlassCard(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CircleAvatar(
                                  radius: 38,
                                  backgroundColor: const Color(0xFF9A70FF),
                                  backgroundImage: profilePhotoUrl == null
                                      ? null
                                      : NetworkImage(
                                          profilePhotoUrl,
                                          headers: _imageHeaders(profilePhotoUrl),
                                        ),
                                  child: profilePhotoUrl == null
                                      ? const Icon(Icons.person, size: 38)
                                      : null,
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        name,
                                        style: Theme.of(context).textTheme.headlineSmall,
                                      ),
                                    ),
                                    if (profile['is_verified'] == true)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 9,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF36C99A).withOpacity(.16),
                                          borderRadius: BorderRadius.circular(20),
                                          border: Border.all(
                                            color: const Color(0xFF36C99A).withOpacity(.55),
                                          ),
                                        ),
                                        child: const Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.verified_rounded,
                                              color: Color(0xFF36C99A),
                                              size: 15,
                                            ),
                                            SizedBox(width: 4),
                                            Text(
                                              'PHOTO VERIFIED',
                                              style: TextStyle(
                                                color: Color(0xFF72E0B8),
                                                fontSize: 9,
                                                fontWeight: FontWeight.w800,
                                                letterSpacing: .4,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(category + (city.isEmpty ? '' : ' • ' + city)),
                                const SizedBox(height: 14),
                                if (_social != null)
                                  Wrap(
                                    spacing: 24,
                                    runSpacing: 12,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    children: [
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text('$followersCount', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                                          const Text('Followers', style: TextStyle(color: Colors.white70, fontSize: 11)),
                                        ],
                                      ),
                                      Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text('$fansCount', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                                          const Text('Artist Fans', style: TextStyle(color: Colors.white70, fontSize: 11)),
                                        ],
                                      ),
                                      OutlinedButton.icon(
                                        onPressed: _socialBusy ? null : _toggleFollow,
                                        icon: _socialBusy
                                            ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                                            : Icon(isFollowing ? Icons.check : Icons.person_add_alt_1, size: 16),
                                        label: Text(isFollowing ? 'FOLLOWING' : 'FOLLOW'),
                                      ),
                                    ],
                                  ),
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
                                          color: Colors.white.withOpacity(.06),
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
                          return JarvisGlassCard(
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
                  return JarvisGlassCard(
                    padding: const EdgeInsets.all(15),
                    margin: const EdgeInsets.only(bottom: 10),
                    borderRadius: 19,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: const Color(0x335F48A8),
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(color: Colors.white.withOpacity(.14)),
                            ),
                            child: const Icon(Icons.image_search_outlined,
                              color: Color(0xFFD8C5FF)),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Text('Image #${review['id']}',
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800)),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                            decoration: BoxDecoration(
                              color: status == 'approved'
                                  ? const Color(0x3327D7C4)
                                  : const Color(0x33FFB36B),
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Text(status.replaceAll('_', ' ').toUpperCase(),
                              style: const TextStyle(fontSize: 9, letterSpacing: .5,
                                fontWeight: FontWeight.w800)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (categories.isNotEmpty) Text('Detected: $categories'),
                      if ((review['review_note'] as String? ?? '').isNotEmpty)
                        Text("Admin note: ${review['review_note']}"),
                      if (review['appeal_status'] != null)
                        Text("Appeal: ${review['appeal_status']}"),
                      if ((review['appeal_review_note'] as String? ?? '').isNotEmpty)
                        Text("Appeal note: ${review['appeal_review_note']}"),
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
                  );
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
    if (type != 'photo' || url.isEmpty) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(item['title'] as String? ?? 'Portfolio work'),
          content: SelectableText(url.isEmpty ? 'Media link available nahi hai.' : url),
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
    final headers = _imageHeaders(url);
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
                      item['title'] as String? ?? 'Portfolio photo',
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
                  headers: headers,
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
          color: Colors.white.withOpacity(.07),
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
            color: Colors.white.withOpacity(.07),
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
                          borderRadius: 22,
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
                              final columns = constraints.maxWidth >= 1120
                                  ? 4
                                  : constraints.maxWidth >= 680
                                      ? 3
                                      : 2;
                              final cardAspectRatio = columns == 4 ? .88 : .76;
                              return GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: visibleItems.length,
                                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: columns,
                                  crossAxisSpacing: 10,
                                  mainAxisSpacing: 10,
                                  childAspectRatio: cardAspectRatio,
                                ),
                                itemBuilder: (context, index) {
                                  final item = visibleItems[index];
                                  final type = item['media_type'] as String? ?? 'photo';
                                  final title = item['title'] as String? ?? 'Untitled';
                                  final description = item['description'] as String? ?? '';
                                  final isPublic = item['is_public'] == true;
                                  return JarvisGlassCard(
                                    padding: const EdgeInsets.all(10),
                                    borderRadius: 18,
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
                                                    color: Colors.black.withOpacity(.55),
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
    body: JarvisGlassBackdrop(
      child: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 30),
          children: [
            JarvisGlassCard(
              padding: const EdgeInsets.all(18),
              borderRadius: 23,
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(15),
                      color: const Color(0xFFB28AFF).withOpacity(.18),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: const Icon(Icons.add_photo_alternate_outlined,
                      color: Color(0xFFE0D2FF), size: 25),
                  ),
                  const SizedBox(width: 13),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Showcase your talent',
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                        SizedBox(height: 4),
                        Text('Add a photo, video or showreel to your creative portfolio.',
                          style: TextStyle(color: Colors.white70, height: 1.35)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            JarvisGlassCard(
              padding: const EdgeInsets.all(17),
              borderRadius: 22,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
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
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _saving ? null : _save,
                      icon: _saving
                          ? const SizedBox(width: 17, height: 17,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.cloud_upload_outlined),
                      label: Text(_saving ? 'SAVING...' : 'SAVE PORTFOLIO ITEM'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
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
                borderRadius: 16,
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
                  borderRadius: 14,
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
                                        borderRadius: 18,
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
                  borderRadius: 24,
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
      actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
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
                          const Icon(Icons.event_available, color: Color(0xFFD8C5FF)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Apni availability set karein',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Casting teams ko batayein ki aap kis din available hain ya busy. Aapki dates private rahengi jab tak availability sharing feature enable na ho.',
                        style: TextStyle(color: Colors.white70),
                      ),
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
                      borderRadius: 18,
                      child: Text('${_entries.length} dates'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_error != null)
                  JarvisGlassCard(
                    child: Row(
                      children: [
                        const Icon(Icons.cloud_off_outlined, color: Colors.orangeAccent),
                        const SizedBox(width: 10),
                        Expanded(child: Text(_error!)),
                        IconButton(
                          tooltip: 'Retry',
                          onPressed: _load,
                          icon: const Icon(Icons.refresh),
                        ),
                      ],
                    ),
                  ),
                if (_entries.isEmpty && _error == null)
                  JarvisGlassCard(
                    padding: const EdgeInsets.all(22),
                    child: const Column(
                      children: [
                        Icon(Icons.calendar_month_outlined, size: 36, color: Color(0xFFD8C5FF)),
                        SizedBox(height: 10),
                        Text('Abhi koi date save nahi hai.'),
                      ],
                    ),
                  ),
                ..._entries.map((item) {
                  final available = item['status'] == 'available';
                  return JarvisGlassCard(
                    margin: const EdgeInsets.only(bottom: 9),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    borderRadius: 18,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Container(
                        width: 43,
                        height: 43,
                        decoration: BoxDecoration(
                          color: available
                              ? const Color(0x3327D7C4)
                              : const Color(0x33FFB36B),
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(
                            color: available
                                ? const Color(0x5527D7C4)
                                : const Color(0x55FFB36B),
                          ),
                        ),
                        child: Icon(
                          available ? Icons.event_available : Icons.event_busy,
                          color: available ? const Color(0xFF9BE7D9) : const Color(0xFFFFC58A),
                        ),
                      ),
                      title: Text(item['available_date'] as String? ?? '',
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          (available ? 'Available' : 'Busy / Unavailable') +
                          ((item['note'] as String?)?.isNotEmpty == true ? '\n${item['note']}' : ''),
                        ),
                      ),
                      isThreeLine: (item['note'] as String?)?.isNotEmpty == true,
                      trailing: IconButton(
                        tooltip: 'Remove date',
                        onPressed: () => _delete(item),
                        icon: const Icon(Icons.delete_outline, color: Colors.white70),
                      ),
                    ),
                  );
                }),
              ],
            ),
    ),
  );
}
