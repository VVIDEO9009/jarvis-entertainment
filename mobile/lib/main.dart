import 'dart:async';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import 'api_service.dart';
import 'auth_storage.dart';
import 'push_notification_service.dart';
import 'wallet_screen.dart';
import 'glass_ui.dart';


final GlobalKey<NavigatorState> jarvisNavigatorKey = GlobalKey<NavigatorState>();
bool? _currentUserIsArtist;
bool _pendingNotificationTap = false;
int? _pendingNotificationId;

void _openNotificationInbox([RemoteMessage? message]) {
  final notificationId = int.tryParse(
    message?.data['notification_id']?.toString() ?? '',
  );
  final navigator = jarvisNavigatorKey.currentState;
  if (_currentUserIsArtist == null || navigator == null) {
    _pendingNotificationTap = true;
    _pendingNotificationId = notificationId;
    return;
  }
  navigator.push(MaterialPageRoute(
    builder: (_) => NotificationScreen(
      isArtist: _currentUserIsArtist,
      notificationId: notificationId,
    ),
  ));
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
        onPressed: () => _openNotificationInbox(message),
      ),
    ),
  );
}

void main() => runApp(const JarvisEntertainmentApp());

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
      dividerColor: Colors.white24,
      useMaterial3: true,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: Colors.white.withValues(alpha: .085),
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.black.withValues(alpha: .18),
        elevation: 0,
        margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.white24),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: Colors.white70,
        textColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          foregroundColor: Colors.white,
          backgroundColor: const Color(0xFF875BFF),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white.withValues(alpha: .08),
        hintStyle: TextStyle(color: Colors.white60),
        labelStyle: TextStyle(color: Colors.white70),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(15)),
          borderSide: BorderSide(color: Colors.white24),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(15)),
          borderSide: BorderSide(color: Color(0xFFFF8CCF), width: 1.4),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(15)),
          borderSide: BorderSide(color: Colors.redAccent),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(15)),
          borderSide: BorderSide(color: Colors.redAccent),
        ),
      ),
    ),
    builder: (context, child) => _GlobalFrostedBackdrop(
      child: child ?? const SizedBox.shrink(),
    ),
    home: const AuthEntryScreen(),
  );
}

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) => _AuthBackdrop(
    child: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: _FrostedPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton(
                      onPressed: () => Navigator.maybePop(context),
                      icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Icon(Icons.person_add_alt_1_rounded, size: 46, color: Color(0xFFFF8BCF)),
                  const SizedBox(height: 14),
                  const Text('Create Your Account',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: Colors.white)),
                  const SizedBox(height: 8),
                  Text('Choose how you want to use JARVIS ENTERTAINMENT',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white.withValues(alpha: .75))),
                  const SizedBox(height: 30),
                  _GradientAuthButton(
                    label: 'I AM AN ARTIST',
                    onPressed: () => _openRegistration(context, 'artist'),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity, height: 54,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(color: Colors.white.withValues(alpha: .5)),
                        backgroundColor: Colors.white.withValues(alpha: .07),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      onPressed: () => _openRegistration(context, 'hirer'),
                      child: const Text('I WANT TO HIRE ARTISTS',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Wrap(
                    alignment: WrapAlignment.center,
                    children: [
                      Text('Already have an account? ',
                        style: TextStyle(color: Colors.white.withValues(alpha: .75))),
                      GestureDetector(
                        onTap: () => Navigator.push(context,
                          MaterialPageRoute(builder: (_) => const LoginScreen())),
                        child: const Text('Sign In',
                          style: TextStyle(color: Color(0xFFFFA4D9), fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                ],
              ),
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
  bool _obscurePassword = true;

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

  void _openPasswordReset() {
    Navigator.push(context, MaterialPageRoute(builder: (_) => PasswordResetScreen(initialEmail: _email.text.trim())));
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
      unawaited(PushNotificationService.instance.start(
        onNotificationTap: _openNotificationInbox,
        onForegroundMessage: _showForegroundNotification,
      ));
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
  Widget build(BuildContext context) => _AuthBackdrop(
    child: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: _FrostedPanel(
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: IconButton(
                        onPressed: () => Navigator.maybePop(context),
                        icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Icon(Icons.movie_filter_rounded, size: 46, color: Color(0xFFFF79C8)),
                    const SizedBox(height: 12),
                    const Text('Welcome Back',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 27, fontWeight: FontWeight.w700, color: Colors.white)),
                    const SizedBox(height: 7),
                    Text('Sign in to continue your journey',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white.withValues(alpha: .76))),
                    const SizedBox(height: 30),
                    const _AuthLabel('Email Address'),
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      style: const TextStyle(color: Colors.white),
                      validator: (v) => v == null || !v.contains('@')
                        ? 'Valid email address enter karein' : null,
                      decoration: _glassInput('Enter your email', Icons.mail_outline),
                    ),
                    const SizedBox(height: 18),
                    const _AuthLabel('Password'),
                    TextFormField(
                      controller: _password,
                      obscureText: _obscurePassword,
                      style: const TextStyle(color: Colors.white),
                      validator: (v) => v == null || v.isEmpty
                        ? 'Password zaroori hai' : null,
                      decoration: _glassInput('Enter your password', Icons.lock_outline).copyWith(
                        suffixIcon: IconButton(
                          onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                          icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility,
                            color: Colors.white70),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _loading ? null : _openPasswordReset,
                        child: const Text('Forgot Password?', style: TextStyle(color: Color(0xFFFFA4D9))),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _GradientAuthButton(
                      label: _loading ? 'PLEASE WAIT...' : 'SIGN IN',
                      onPressed: _loading ? null : _login,
                    ),
                    TextButton(onPressed: _loading ? null : _resendVerification, child: const Text('Email verify nahi hua? Resend code', style: TextStyle(color: Color(0xFFFFA4D9)))),
                    const SizedBox(height: 24),
                    Row(children: [
                      Expanded(child: Divider(color: Colors.white.withValues(alpha: .25))),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text('OR', style: TextStyle(color: Colors.white.withValues(alpha: .65))),
                      ),
                      Expanded(child: Divider(color: Colors.white.withValues(alpha: .25))),
                    ]),
                    const SizedBox(height: 18),
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      _SocialStub(icon: Icons.g_mobiledata, label: 'Google'),
                      const SizedBox(width: 12),
                      _SocialStub(icon: Icons.facebook, label: 'Facebook'),
                      const SizedBox(width: 12),
                      _SocialStub(icon: Icons.camera_alt_outlined, label: 'Instagram'),
                    ]),
                    const SizedBox(height: 22),
                    Wrap(
                      alignment: WrapAlignment.center,
                      children: [
                        Text("Don't have an account? ", style: TextStyle(color: Colors.white.withValues(alpha: .75))),
                        GestureDetector(
                          onTap: () => Navigator.push(context,
                            MaterialPageRoute(builder: (_) => const WelcomeScreen())),
                          child: const Text('Sign Up', style: TextStyle(
                            color: Color(0xFFFFA4D9), fontWeight: FontWeight.w700)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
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
      unawaited(PushNotificationService.instance.start(
        onNotificationTap: _openNotificationInbox,
        onForegroundMessage: _showForegroundNotification,
      ));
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

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key, this.isArtist, this.notificationId});
  final bool? isArtist;
  final int? notificationId;

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  final _api = ApiService();
  final _storage = AuthStorage();
  List<Map<String, dynamic>> _notifications = [];
  bool _loading = true;
  String? _error;
  bool _initialNotificationOpened = false;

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
      final targetId = widget.notificationId;
      if (targetId != null && !_initialNotificationOpened) {
        Map<String, dynamic>? target;
        for (final row in rows) {
          if (int.tryParse(row['id']?.toString() ?? '') == targetId) {
            target = row;
            break;
          }
        }
        _initialNotificationOpened = true;
        if (target != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _openNotification(target!);
          });
        }
      }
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

  Future<void> _openNotification(Map<String, dynamic> notification) async {
    await _markRead(notification);
    if (!mounted) return;

    final relatedId = notification['related_id'] as int?;
    final relatedType = notification['related_type']?.toString();
    final kind = notification['kind']?.toString();
    Widget? destination;

    if (kind == 'message' && relatedId != null) {
      destination = CastingChatScreen(
        applicationId: relatedId,
        title: notification['title']?.toString() ?? 'Casting chat',
      );
    } else if (relatedType == 'casting_project' &&
        relatedId != null && widget.isArtist == false) {
      destination = CastingApplicantsScreen(
        projectId: relatedId,
        projectTitle: notification['title']?.toString() ?? 'Casting project',
      );
    } else if (relatedType == 'casting_application' && widget.isArtist == true) {
      destination = const MyApplicationsScreen();
    } else if (relatedType == 'casting_application' && widget.isArtist == false) {
      destination = const CastingProjectsScreen(isArtist: false);
    }

    if (destination != null) {
      await Navigator.push(context, MaterialPageRoute(builder: (_) => destination!));
    } else if (relatedId != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Related section dashboard se open karein.')),
      );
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
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              child: ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: CircleAvatar(
                                  backgroundColor: isRead
                                      ? Colors.white12
                                      : Theme.of(context).colorScheme.primary.withValues(alpha: 0.22),
                                  child: Icon(
                                    isRead ? Icons.notifications_none : Icons.notifications_active,
                                    color: isRead ? Colors.white70 : const Color(0xFFD8C5FF),
                                  ),
                                ),
                                title: Text(
                                  item['title']?.toString() ?? 'Notification',
                                  style: TextStyle(
                                    fontWeight: isRead ? FontWeight.normal : FontWeight.bold,
                                  ),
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
                                onTap: () => _openNotification(item),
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
  bool _isAdmin = false;
  int _unreadNotifications = 0;

  @override
  void initState() {
    super.initState();
    _currentUserIsArtist = widget.user['role'] == 'artist';
    if (_pendingNotificationTap) {
      _pendingNotificationTap = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          final pendingId = _pendingNotificationId;
          _pendingNotificationId = null;
          jarvisNavigatorKey.currentState?.push(MaterialPageRoute(
            builder: (_) => NotificationScreen(
              isArtist: _currentUserIsArtist,
              notificationId: pendingId,
            ),
          ));
        }
      });
    }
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
      // Keep the dashboard usable if notifications are temporarily unavailable.
    }
  }

  Future<void> _openNotifications() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => NotificationScreen(isArtist: widget.user['role'] == 'artist')));
    await _loadUnreadNotifications();
  }

  Future<void> _checkAdmin() async {
    final token = await AuthStorage().readToken();
    if (token == null) return;
    final allowed = await ApiService().isAdmin(token);
    if (!mounted || !allowed) return;
    setState(() => _isAdmin = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_isAdmin) return const AdminDashboardScreen();

    final role = widget.user['role'] as String? ?? 'user';
    final isArtist = role == 'artist';
    final name = widget.user['full_name'] as String? ?? 'Member';
    return Scaffold(
      appBar: AppBar(
        title: Text(isArtist ? 'Artist Dashboard' : 'Hirer Dashboard'),
        actions: [
          IconButton(
            tooltip: 'Notifications',
            onPressed: _openNotifications,
            icon: Stack(clipBehavior: Clip.none, children: [
              const Icon(Icons.notifications_none),
              if (_unreadNotifications > 0) Positioned(right: -2, top: -2, child: Container(width: 9, height: 9, decoration: BoxDecoration(color: Theme.of(context).colorScheme.error, shape: BoxShape.circle))),
            ]),
          ),
          IconButton(
            tooltip: 'Logout',
            onPressed: () async {
              await PushNotificationService.instance.stop();
              _currentUserIsArtist = null;
              _pendingNotificationTap = false;
              _pendingNotificationId = null;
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
          _FrostedPanel(
            child: Row(
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      colors: [Color(0xFFB86BFF), Color(0xFF6657FF)],
                    ),
                    border: Border.all(color: Colors.white38),
                  ),
                  child: Icon(
                    isArtist ? Icons.person : Icons.business_center_outlined,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('NAMASTE',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: const Color(0xFFFFA5DA),
                          letterSpacing: 1.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(name,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Colors.white, fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(isArtist ? 'Artist workspace' : 'Hirer workspace',
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.auto_awesome, color: Color(0xFFFFA5DA)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            isArtist
              ? 'Apni talent profile ko taiyar karein aur naye opportunities dekhein.'
              : 'Artists discover karein aur apne casting projects manage karein.',
            style: const TextStyle(color: Colors.white70, height: 1.4),
          ),
          const SizedBox(height: 20),
          _DashboardTile(
            icon: Icons.person_outline,
            title: isArtist ? 'My Artist Profile' : 'Organization Profile',
            subtitle: 'Profile details aur information',
            onTap: () => Navigator.push(context, MaterialPageRoute(
              builder: (_) => ProfileScreen(isArtist: isArtist))),
          ),
          _DashboardTile(
            icon: Icons.account_balance_wallet_outlined,
            title: 'My Wallet',
            subtitle: 'Balance aur transaction history dekhein',
            onTap: () => Navigator.push(context, MaterialPageRoute(
              builder: (_) => const WalletScreen())),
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
  const AiAssistantScreen({
    super.key,
    required this.isArtist,
    this.api,
    this.storage,
  });
  final bool isArtist;
  final ApiService? api;
  final AuthStorage? storage;
  @override
  State<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends State<AiAssistantScreen> {
  late final ApiService _api = widget.api ?? ApiService();
  late final AuthStorage _storage = widget.storage ?? AuthStorage();
  final _auditionBrief = TextEditingController();
  bool _loading = true;
  bool _preparingAudition = false;
  String? _error;
  String? _recommendationError;
  String? _auditionError;
  String _auditionFormat = 'online';
  int _durationMinutes = 10;
  List<String> _tips = [];
  List<Map<String, dynamic>> _recommendations = [];
  Map<String, dynamic>? _auditionPlan;
  final Set<String> _checkedAuditionItems = <String>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _auditionBrief.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; _recommendationError = null; });
    try {
      final token = await _storage.readToken();
      if (token == null) throw ApiException('Please login again.');
      final coach = await _api.getAiProfileCoaching(token);
      final tips = (coach['tips'] as List? ?? []).map((e) => e.toString()).toList();
      var recommendations = <Map<String, dynamic>>[];
      String? recommendationError;
      if (widget.isArtist) {
        try {
          recommendations = await _api.getAiRecommendations(token);
        } on ApiException {
          recommendationError = 'Recommendations temporarily unavailable. Local profile tips are still available.';
        }
      }
      if (!mounted) return;
      setState(() {
        _tips = tips;
        _recommendations = recommendations;
        _recommendationError = recommendationError;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() { _error = e.message; _loading = false; });
    } catch (_) {
      if (mounted) setState(() { _error = 'AI Assistant abhi load nahi ho paaya.'; _loading = false; });
    }
  }

  Future<void> _prepareAudition() async {
    if (_preparingAudition) return;
    setState(() { _preparingAudition = true; _auditionError = null; _auditionPlan = null; });
    try {
      final token = await _storage.readToken();
      if (token == null) throw ApiException('Please login again.');
      final result = await _api.prepareAiAudition(
        token,
        auditionBrief: _auditionBrief.text,
        auditionFormat: _auditionFormat,
        durationMinutes: _durationMinutes,
      );
      if (!mounted) return;
      setState(() {
        _auditionPlan = result;
        _checkedAuditionItems.clear();
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _auditionError = e.message);
    } catch (_) {
      if (mounted) setState(() => _auditionError = 'Audition plan abhi generate nahi ho paaya.');
    } finally {
      if (mounted) setState(() => _preparingAudition = false);
    }
  }

  Widget _auditionPlanView() {
    final plan = _auditionPlan!;
    final focusTips = (plan['focus_tips'] as List? ?? []).map((e) => e.toString());
    final checklist = (plan['checklist'] as List? ?? []).map((e) => e.toString());
    final practicePlan = (plan['practice_plan'] as List? ?? [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Your preparation plan', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            ...focusTips.map((tip) => ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.lightbulb_outline),
              title: Text(tip),
            )),
            const Divider(),
            Text('Practice schedule', style: Theme.of(context).textTheme.titleMedium),
            ...practicePlan.map((stage) => ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(stage['stage']?.toString() ?? 'Practice'),
              trailing: Text('${stage['minutes'] ?? 0} min'),
            )),
            const Divider(),
            Text('Audition checklist', style: Theme.of(context).textTheme.titleMedium),
            ...checklist.map((item) => CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _checkedAuditionItems.contains(item),
              onChanged: (checked) => setState(() {
                if (checked == true) {
                  _checkedAuditionItems.add(item);
                } else {
                  _checkedAuditionItems.remove(item);
                }
              }),
              title: Text(item),
              controlAffinity: ListTileControlAffinity.leading,
            )),
            if (plan['notice'] is String) ...[
              const SizedBox(height: 8),
              Text(plan['notice'].toString(), style: Theme.of(context).textTheme.bodySmall),
            ],
          ],
        ),
      ),
    );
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
                if (_recommendationError != null)
                  Card(child: ListTile(
                    leading: const Icon(Icons.info_outline),
                    title: Text(_recommendationError!),
                  )),
                if (_recommendations.isEmpty && _recommendationError == null)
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
                const SizedBox(height: 16),
                Text('AI Audition Preparation',
                  style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                TextField(
                  controller: _auditionBrief,
                  maxLength: 1200,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Audition brief (optional)',
                    hintText: 'Paste the audition requirements or performance brief',
                    border: OutlineInputBorder(),
                  ),
                ),
                DropdownButtonFormField<String>(
                  initialValue: _auditionFormat,
                  decoration: const InputDecoration(labelText: 'Audition format'),
                  items: const [
                    DropdownMenuItem(value: 'online', child: Text('Online')),
                    DropdownMenuItem(value: 'offline', child: Text('In person')),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _auditionFormat = value);
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: _durationMinutes,
                  decoration: const InputDecoration(labelText: 'Practice time'),
                  items: [5, 10, 15, 20, 30].map((minutes) =>
                    DropdownMenuItem(value: minutes, child: Text('$minutes minutes'))
                  ).toList(),
                  onChanged: (value) {
                    if (value != null) setState(() => _durationMinutes = value);
                  },
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _preparingAudition ? null : _prepareAudition,
                  icon: _preparingAudition
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.auto_awesome),
                  label: Text(_preparingAudition ? 'Preparing...' : 'Prepare audition plan'),
                ),
                if (_auditionError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(_auditionError!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  ),
                if (_auditionPlan != null) ...[
                  const SizedBox(height: 12),
                  _auditionPlanView(),
                ],
              ],
              const SizedBox(height: 12),
              const Text('AI matching is advisory only. Scores are suggestions, not guarantees or automatic selection decisions. Audition preparation is a practice aid, not a performance assessment.'),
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
  List<Map<String, dynamic>> _castingReviewReports = [];
  List<Map<String, dynamic>> _photoVerifications = [];
  List<Map<String, dynamic>> _imageReviews = [];
  List<Map<String, dynamic>> _managedUsers = [];
  List<Map<String, dynamic>> _accountActions = [];
  List<Map<String, dynamic>> _hirerVerifications = [];
  List<Map<String, dynamic>> _projectReports = [];
  bool _trustLoading = true;
  String? _hirerVerificationError;
  String? _projectReportsError;
  String? _castingReviewReportsError;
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

  Future<void> _loadTrustSafety() async {
    if (mounted) {
      setState(() {
        _trustLoading = true;
        _hirerVerificationError = null;
        _projectReportsError = null;
        _castingReviewReportsError = null;
      });
    }
    try {
      final token = await _token();
      // Load each moderation queue independently. A single unavailable endpoint
      // must not hide the other Trust & Safety queues.
      try {
        final rows = await _api.getAdminHirerVerifications(token);
        if (mounted) setState(() => _hirerVerifications = rows);
      } catch (_) {
        if (mounted) setState(() => _hirerVerificationError = 'Hirer verification queue unavailable.');
      }
      try {
        final rows = await _api.getAdminCastingProjectReports(token);
        if (mounted) setState(() => _projectReports = rows);
      } catch (_) {
        if (mounted) setState(() => _projectReportsError = 'Casting project reports unavailable.');
      }
      try {
        final rows = await _api.getAdminCastingReviewReports(token);
        if (mounted) setState(() => _castingReviewReports = rows);
      } catch (_) {
        if (mounted) setState(() => _castingReviewReportsError = 'Casting review reports unavailable.');
      }
    } catch (e) {
      final message = e is ApiException ? e.message : 'Trust safety review load nahi hua.';
      if (mounted) setState(() {
        _hirerVerificationError = message;
        _projectReportsError = message;
        _castingReviewReportsError = message;
      });
    } finally {
      if (mounted) setState(() => _trustLoading = false);
    }
  }

  Future<void> _reviewTrustItem({required int id, required bool verification, required String decision}) async {
    if (_actionBusy) return;
    final noteController = TextEditingController();
    final note = await showDialog<String?>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(verification
          ? (decision == 'approved' ? 'Approve hirer organization' : 'Reject hirer verification')
          : (decision == 'resolved' ? 'Resolve project report' : 'Dismiss project report')),
        content: TextField(
          controller: noteController, maxLength: 500, maxLines: 3,
          decoration: const InputDecoration(labelText: 'Admin review note (optional)'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('CANCEL')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, noteController.text.trim()), child: const Text('CONFIRM')),
        ],
      ),
    );
    noteController.dispose();
    if (note == null || !mounted) return;
    setState(() => _actionBusy = true);
    try {
      if (verification) {
        await _api.reviewAdminHirerVerification(
          token: await _token(), verificationId: id, decision: decision, reviewNote: note);
      } else {
        await _api.reviewAdminCastingProjectReport(
          token: await _token(), reportId: id, decision: decision, reviewNote: note);
      }
      await _loadTrustSafety();
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _actionBusy = false);
    }
  }

  Future<void> _load() async {
    _loadTrustSafety();
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final token = await _token();
      final results = await Future.wait<dynamic>([
        _api.getAdminOverview(token),
        _api.getAdminMessageReports(token),
        _api.getPendingPhotoVerifications(token),
        _api.getAdminImageReviews(token, status: 'all'),
        _api.getAdminUsers(token),
        _api.getAdminAccountActions(token),
        _api.getAdminCastingReviewReports(token),
      ]);
      final overview = results[0] as Map<String, dynamic>;
      final reports = results[1] as List<Map<String, dynamic>>;
      final photoVerifications = results[2] as List<Map<String, dynamic>>;
      final imageReviews = results[3] as List<Map<String, dynamic>>;
      final managedUsers = results[4] as List<Map<String, dynamic>>;
      final accountActions = results[5] as List<Map<String, dynamic>>;
      final castingReviewReports = results[6] as List<Map<String, dynamic>>;
      if (!mounted) return;
      setState(() {
        _overview = overview;
        _reports = reports;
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
                Text('Hirer Organization Verification',
                  style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                if (_trustLoading)
                  const JarvisGlassCard(child: ListTile(
                    leading: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                    title: Text('Loading trust and safety reviews...'),
                  ))
                else if (_hirerVerificationError != null)
                  JarvisGlassCard(child: ListTile(
                    leading: const Icon(Icons.warning_amber_outlined),
                    title: const Text('Hirer verification queue unavailable'),
                    subtitle: Text(_hirerVerificationError!),
                    trailing: TextButton(onPressed: _loadTrustSafety, child: const Text('RETRY')),
                  ))
                else if (_hirerVerifications.isEmpty)
                  const JarvisGlassCard(child: ListTile(
                    leading: Icon(Icons.verified_user_outlined),
                    title: Text('No pending hirer verifications'),
                  )),
                ..._hirerVerifications.map((verification) => JarvisGlassCard(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(verification['organization_name']?.toString() ?? 'Organization',
                        style: Theme.of(context).textTheme.titleMedium),
                      Text('${verification['organization_type']} • Hirer #${verification['hirer_user_id']}'),
                      Text(verification['website_url']?.toString() ?? ''),
                      Text('Public reference: ${verification['public_reference'] ?? ''}'),
                      if ((verification['review_note'] as String? ?? '').isNotEmpty)
                        Text('Previous note: ${verification['review_note']}'),
                      const SizedBox(height: 8),
                      Wrap(spacing: 8, children: [
                        OutlinedButton(
                          onPressed: _actionBusy ? null : () => _reviewTrustItem(
                            id: verification['id'] as int, verification: true, decision: 'rejected'),
                          child: const Text('REJECT')),
                        FilledButton(
                          onPressed: _actionBusy ? null : () => _reviewTrustItem(
                            id: verification['id'] as int, verification: true, decision: 'approved'),
                          child: const Text('APPROVE')),
                      ]),
                    ]),
                  ),
                )),
                const SizedBox(height: 20),
                Text('Casting Project Safety Reports',
                  style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                if (_trustLoading)
                  const JarvisGlassCard(child: ListTile(title: Text('Loading project reports...')))
                else if (_projectReportsError != null)
                  JarvisGlassCard(child: ListTile(
                    leading: const Icon(Icons.warning_amber_outlined),
                    title: const Text('Project reports unavailable'),
                    subtitle: Text(_projectReportsError!),
                    trailing: TextButton(onPressed: _loadTrustSafety, child: const Text('RETRY')),
                  ))
                else if (_projectReports.isEmpty)
                  const JarvisGlassCard(child: ListTile(
                    leading: Icon(Icons.flag_outlined),
                    title: Text('No pending casting project reports'),
                  )),
                ..._projectReports.map((report) => JarvisGlassCard(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(report['project_title']?.toString() ?? 'Casting project',
                        style: Theme.of(context).textTheme.titleMedium),
                      Text('Reporter: ${report['reporter_name']} • ${report['reason']}'),
                      if ((report['details'] as String? ?? '').isNotEmpty)
                        Text('Details: ${report['details']}'),
                      const SizedBox(height: 8),
                      Wrap(spacing: 8, children: [
                        OutlinedButton(
                          onPressed: _actionBusy ? null : () => _reviewTrustItem(
                            id: report['id'] as int, verification: false, decision: 'dismissed'),
                          child: const Text('DISMISS')),
                        FilledButton(
                          onPressed: _actionBusy ? null : () => _reviewTrustItem(
                            id: report['id'] as int, verification: false, decision: 'resolved'),
                          child: const Text('RESOLVE')),
                      ]),
                    ]),
                  ),
                )),
                const SizedBox(height: 20),
                Text('Casting Review Reports',
                  style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                if (_trustLoading)
                  const JarvisGlassCard(child: ListTile(title: Text('Loading casting review reports...')))
                else if (_castingReviewReportsError != null)
                  JarvisGlassCard(child: ListTile(
                    leading: const Icon(Icons.warning_amber_outlined),
                    title: const Text('Casting review reports unavailable'),
                    subtitle: Text(_castingReviewReportsError!),
                    trailing: TextButton(onPressed: _loadTrustSafety, child: const Text('RETRY')),
                  ))
                else if (_castingReviewReports.isEmpty)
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
              value: reason,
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
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
              child: JarvisGlassCard(
                padding: const EdgeInsets.all(15),
                borderRadius: BorderRadius.circular(22),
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
                        labelText: 'Project title',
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
                borderRadius: BorderRadius.circular(22),
                child: Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: const Color(0xFFB28AFF).withValues(alpha: .17),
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
      color: Colors.white.withValues(alpha: .07),
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: Colors.white.withValues(alpha: .15)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: accent),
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
                        if (current == 'selected')
                          Align(
                            alignment: Alignment.centerLeft,
                            child: OutlinedButton.icon(
                              icon: const Icon(Icons.task_alt),
                              label: const Text('CONFIRM COMPLETION / REVIEW'),
                              onPressed: () => _confirmCastingAndReview(
                                context, ApiService(), AuthStorage(), a['id'] as int,
                              ),
                            ),
                          ),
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
    final responseStatus = audition['status'] == 'accepted'
      ? 'ACCEPTED' : audition['status'] == 'declined' ? 'DECLINED' : 'AWAITING RESPONSE';
    final date = DateTime.tryParse(audition['scheduled_at'] as String? ?? '');
    final dateText = date == null ? '' : MaterialLocalizations.of(context).formatFullDate(date.toLocal());
    final mode = (audition['mode'] ?? '').toString().toUpperCase();
    final place = audition['mode'] == 'online' ? (audition['meeting_url'] ?? '').toString() : (audition['location'] ?? '').toString();
    final instructions = (audition['instructions'] ?? '').toString();
    return '\nAUDITION INVITATION • $responseStatus\n$dateText • $mode\n$place' + (instructions.isEmpty ? '' : '\nInstructions: $instructions');
  }

  Future<void> _respondToAudition(
    Map<String, dynamic> item, String response,
  ) async {
    final accepted = response == 'accepted';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(accepted ? 'Accept audition invitation?' : 'Decline audition invitation?'),
        content: Text(accepted
          ? 'Confirm that you can attend this audition. The hirer will be notified.'
          : 'Confirm that you cannot attend this audition. The hirer will be notified.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('CANCEL'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(accepted ? 'ACCEPT' : 'DECLINE'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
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
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(accepted
          ? 'Audition accepted. Hirer ko notify kar diya gaya hai.'
          : 'Audition declined. Hirer ko notify kar diya gaya hai.')),
      );
    } catch (e) {
      if (mounted) {
        final message = e is ApiException ? e.message : 'Audition response submit nahi ho paaya.';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
      }
    }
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
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Applications'),
        actions: [
          IconButton(
            tooltip: 'Refresh applications',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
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
                : _applications.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: JarvisGlassCard(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.assignment_outlined, size: 44),
                                const SizedBox(height: 12),
                                Text('Abhi koi application nahi hai',
                                    style: theme.textTheme.titleMedium),
                                const SizedBox(height: 6),
                                Text(
                                  'Jab aap kisi casting project ke liye apply karenge, '
                                  'uska status yahan dikhega.',
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    : LayoutBuilder(
                        builder: (context, constraints) {
                          final wide = constraints.maxWidth >= 720;
                          return ListView.builder(
                            padding: EdgeInsets.all(wide ? 22 : 12),
                            itemCount: _applications.length,
                            itemBuilder: (context, index) {
                              final item = _applications[index];
                              final status = item['status'] as String? ?? 'submitted';
                              final audition = item['audition'];
                              final auditionPending =
                                  audition is Map && audition['status'] == 'scheduled';
                              final title = item['project_title'] as String? ??
                                  'Casting project';
                              final category =
                                  (item['project_category'] ?? 'Talent').toString();
                              final city = (item['project_city'] ?? '').toString();
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: JarvisGlassCard(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Icon(Icons.assignment_outlined, size: 24),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(title,
                                                    style: theme.textTheme.titleMedium),
                                                const SizedBox(height: 4),
                                                Text(
                                                  [category, city]
                                                      .where((v) => v.isNotEmpty)
                                                      .join(' • '),
                                                  style: theme.textTheme.bodySmall,
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 10, vertical: 6),
                                            decoration: BoxDecoration(
                                              color: Colors.white.withValues(alpha: .10),
                                              borderRadius: BorderRadius.circular(30),
                                              border: Border.all(color: Colors.white24),
                                            ),
                                            child: Text(status.toUpperCase(),
                                                style: theme.textTheme.labelSmall),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        (item['message'] ?? '').toString(),
                                        style: theme.textTheme.bodyMedium,
                                      ),
                                      if (audition is Map) ...[
                                        const SizedBox(height: 8),
                                        Text(
                                          _auditionSummary(audition),
                                          style: theme.textTheme.bodySmall,
                                        ),
                                      ],
                                      const SizedBox(height: 12),
                                      Wrap(
                                        spacing: 4,
                                        runSpacing: 4,
                                        alignment: WrapAlignment.end,
                                        children: [
                                          if (auditionPending)
                                            IconButton(
                                              tooltip: 'Accept audition invitation',
                                              icon: const Icon(Icons.check_circle_outline),
                                              onPressed: () =>
                                                  _respondToAudition(item, 'accepted'),
                                            ),
                                          if (auditionPending)
                                            IconButton(
                                              tooltip: 'Decline audition invitation',
                                              icon: const Icon(Icons.cancel_outlined),
                                              onPressed: () =>
                                                  _respondToAudition(item, 'declined'),
                                            ),
                                          if (status == 'selected')
                                            IconButton(
                                              tooltip: 'Confirm completion and review',
                                              icon: const Icon(Icons.task_alt),
                                              onPressed: () => _confirmCastingAndReview(
                                                context, _api, _storage,
                                                item['id'] as int,
                                              ),
                                            ),
                                          if (status == 'submitted' ||
                                              status == 'shortlisted')
                                            IconButton(
                                              tooltip: 'Withdraw application',
                                              icon: const Icon(Icons.undo),
                                              onPressed: () => _withdraw(item),
                                            ),
                                          if (status != 'withdrawn')
                                            IconButton(
                                              tooltip: 'Open secure casting chat',
                                              icon: const Icon(Icons.lock_outline),
                                              onPressed: () => Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (_) => CastingChatScreen(
                                                    applicationId: item['id'] as int,
                                                    title: title,
                                                  ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),
      ),
    );
  }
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
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(15),
                gradient: const LinearGradient(
                  colors: [Color(0xFF9C63FF), Color(0xFF5D56D9)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(color: Colors.white24),
              ),
              child: Icon(icon, color: Colors.white, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                    style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(subtitle,
                    style: const TextStyle(
                      color: Colors.white70, fontSize: 12, height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.arrow_forward_ios_rounded,
              color: Color(0xFFFFA5DA), size: 16),
          ],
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

    if (type == 'video' || type == 'showreel') {
      final uri = Uri.tryParse(url);
      if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Invalid video URL.')),
        );
        return;
      }

      final controller = VideoPlayerController.networkUrl(
        uri,
        httpHeaders: _imageHeaders(url) ?? const <String, String>{},
      );
      try {
        await controller.initialize();
        if (!mounted) return;
        await showDialog<void>(
          context: context,
          builder: (dialogContext) => StatefulBuilder(
            builder: (dialogContext, setDialogState) => Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.all(12),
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
                            style: Theme.of(dialogContext).textTheme.titleMedium,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close video preview',
                          onPressed: () => Navigator.pop(dialogContext),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: AspectRatio(
                        aspectRatio: controller.value.aspectRatio > 0
                            ? controller.value.aspectRatio
                            : 16 / 9,
                        child: VideoPlayer(controller),
                      ),
                    ),
                    const SizedBox(height: 8),
                    IconButton.filled(
                      tooltip: controller.value.isPlaying ? 'Pause video' : 'Play video',
                      onPressed: () {
                        setDialogState(() {
                          if (controller.value.isPlaying) {
                            controller.pause();
                          } else {
                            controller.play();
                          }
                        });
                      },
                      icon: Icon(
                        controller.value.isPlaying ? Icons.pause : Icons.play_arrow,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      } catch (_) {
        if (mounted) {
          await showDialog<void>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: const Text('Video preview unavailable'),
              content: const Text(
                'Video load nahi ho paaya. Link ya network access check karein.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('CLOSE'),
                ),
              ],
            ),
          );
        }
      } finally {
        await controller.dispose();
      }
      return;
    }

    if (type != 'photo') {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(title),
          content: SelectableText(url),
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

class AuthEntryScreen extends StatelessWidget {
  const AuthEntryScreen({super.key});

  @override
  Widget build(BuildContext context) => _AuthBackdrop(
    child: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: _FrostedPanel(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 18),
                  Container(
                    width: 82, height: 82,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(colors: [Color(0xFFFF75C8), Color(0xFF875BFF)]),
                      boxShadow: [BoxShadow(color: const Color(0xFFFF75C8).withValues(alpha: .35), blurRadius: 28)],
                    ),
                    child: const Icon(Icons.movie_creation_rounded, color: Colors.white, size: 42),
                  ),
                  const SizedBox(height: 22),
                  const Text('JARVIS ENTERTAINMENT',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 23, letterSpacing: 1.1, fontWeight: FontWeight.w800, color: Colors.white)),
                  const SizedBox(height: 10),
                  Text('Talent meets opportunity.',
                    style: TextStyle(color: Colors.white.withValues(alpha: .75), fontSize: 15)),
                  const SizedBox(height: 34),
                  _GradientAuthButton(
                    label: 'CREATE ACCOUNT',
                    onPressed: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const WelcomeScreen())),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity, height: 54,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(color: Colors.white.withValues(alpha: .55)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        backgroundColor: Colors.white.withValues(alpha: .07),
                      ),
                      onPressed: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const LoginScreen())),
                      child: const Text('SIGN IN', style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: 1)),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text('A creative space for artists and hirers',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white.withValues(alpha: .58), fontSize: 12)),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _GlobalFrostedBackdrop extends StatelessWidget {
  const _GlobalFrostedBackdrop({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF100D25), Color(0xFF27204C), Color(0xFF120F22)],
          ),
        ),
      ),
      const Positioned(
        top: -105,
        right: -85,
        child: _GlowOrb(size: 280, color: Color(0xFF8C4DFF)),
      ),
      const Positioned(
        bottom: 20,
        left: -105,
        child: _GlowOrb(size: 270, color: Color(0xFFE34DAF)),
      ),
      const Positioned(
        top: 270,
        left: 65,
        child: _GlowOrb(size: 110, color: Color(0xFF4F9CFF)),
      ),
      child,
    ],
  );
}

class _AuthBackdrop extends StatelessWidget {
  const _AuthBackdrop({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft, end: Alignment.bottomRight,
            colors: [Color(0xFF100D25), Color(0xFF27204C), Color(0xFF120F22)],
          ),
        )),
        Positioned(top: -100, right: -75, child: _GlowOrb(size: 270, color: Color(0xFF8C4DFF))),
        Positioned(bottom: 35, left: -100, child: _GlowOrb(size: 260, color: Color(0xFFE34DAF))),
        Positioned(top: 260, left: 80, child: _GlowOrb(size: 100, color: Color(0xFF4F9CFF))),
        child,
      ],
    ),
  );
}

class _GlowOrb extends StatelessWidget {
  const _GlowOrb({required this.size, required this.color});
  final double size;
  final Color color;
  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(
      width: size, height: size,
      decoration: BoxDecoration(shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: color.withValues(alpha: .32), blurRadius: 85, spreadRadius: 18)]),
    ),
  );
}

class _FrostedPanel extends StatelessWidget {
  const _FrostedPanel({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(28),
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
      child: Container(
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 26),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .105),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: Colors.white.withValues(alpha: .23)),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .18), blurRadius: 35, offset: const Offset(0, 18))],
        ),
        child: child,
      ),
    ),
  );
}

class _AuthLabel extends StatelessWidget {
  const _AuthLabel(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
  );
}

InputDecoration _glassInput(String hint, IconData icon) => InputDecoration(
  hintText: hint,
  hintStyle: TextStyle(color: Colors.white.withValues(alpha: .55)),
  prefixIcon: Icon(icon, color: Colors.white70),
  filled: true,
  fillColor: Colors.white.withValues(alpha: .09),
  enabledBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(15),
    borderSide: BorderSide(color: Colors.white.withValues(alpha: .20)),
  ),
  focusedBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(15),
    borderSide: const BorderSide(color: Color(0xFFFF8CCF), width: 1.4),
  ),
  errorBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(15),
    borderSide: const BorderSide(color: Colors.redAccent),
  ),
  focusedErrorBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(15),
    borderSide: const BorderSide(color: Colors.redAccent),
  ),
);

class _GradientAuthButton extends StatelessWidget {
  const _GradientAuthButton({required this.label, required this.onPressed});
  final String label;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity, height: 54,
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFFEC62B6), Color(0xFF875BFF)]),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: const Color(0xFFDE55B4).withValues(alpha: .3), blurRadius: 18, offset: const Offset(0, 8))],
      ),
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent, disabledBackgroundColor: Colors.white24,
          shadowColor: Colors.transparent, foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1)),
      ),
    ),
  );
}

class _SocialStub extends StatelessWidget {
  const _SocialStub({required this.icon, required this.label});
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) => Tooltip(
    message: '$label sign-in integration coming later',
    child: Container(
      width: 48, height: 48,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: .18)),
      ),
      child: Icon(icon, color: Colors.white, size: 27),
    ),
  );
}

