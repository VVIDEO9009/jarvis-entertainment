part of '../main.dart';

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


