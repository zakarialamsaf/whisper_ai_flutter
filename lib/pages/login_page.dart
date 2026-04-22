import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../theme/app_theme.dart';
import '../services/auth_service.dart';

class LoginPage extends StatefulWidget {
  final AuthService auth;
  const LoginPage({super.key, required this.auth});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  // Mode: login, register, forgot-email, forgot-code, forgot-done
  String _mode = 'login';

  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();

  bool _obscurePass = true;
  bool _obscureNewPass = true;
  bool _loading = false;
  String? _error;
  String? _success;
  String _resetEmail = '';

  Future<void> _login() async {
    setState(() { _loading = true; _error = null; });
    final err = await widget.auth.login(
      _emailCtrl.text.trim(),
      _passwordCtrl.text,
    );
    if (mounted) {
      setState(() { _loading = false; _error = err; });
    }
  }

  Future<void> _register() async {
    setState(() { _loading = true; _error = null; });
    final err = await widget.auth.register(
      _emailCtrl.text.trim(),
      _passwordCtrl.text,
      _nameCtrl.text.trim(),
    );
    if (mounted) {
      setState(() { _loading = false; _error = err; });
    }
  }

  Future<void> _sendResetCode() async {
    setState(() { _loading = true; _error = null; });
    _resetEmail = _emailCtrl.text.trim();
    final err = await widget.auth.sendResetCode(_resetEmail);
    if (mounted) {
      setState(() {
        _loading = false;
        if (err != null) {
          _error = err;
        } else {
          _mode = 'forgot-code';
          _success = 'Code sent to $_resetEmail';
        }
      });
    }
  }

  Future<void> _verifyAndReset() async {
    setState(() { _loading = true; _error = null; });
    final err = await widget.auth.verifyCodeAndReset(
      _resetEmail,
      _codeCtrl.text.trim(),
      _newPassCtrl.text,
    );
    if (mounted) {
      setState(() {
        _loading = false;
        if (err != null) {
          _error = err;
        } else {
          _mode = 'forgot-done';
        }
      });
    }
  }

  void _switchMode(String mode) {
    setState(() {
      _mode = mode;
      _error = null;
      _success = null;
    });
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    _newPassCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Logo
                  Center(
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: AppColors.bgAccentBlue,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(LucideIcons.mic, color: AppColors.accentBlue, size: 28),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'WhisperAI',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _mode == 'login'
                        ? 'Sign in to your account'
                        : _mode == 'register'
                            ? 'Create a new account'
                            : _mode == 'forgot-done'
                                ? 'Password reset successful!'
                                : 'Reset your password',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 14, color: AppColors.textTertiary),
                  ),
                  const SizedBox(height: 32),

                  // Card
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: AppColors.bgSecondary,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.borderPrimary),
                    ),
                    child: _buildForm(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildForm() {
    switch (_mode) {
      case 'register':
        return _buildRegisterForm();
      case 'forgot-email':
        return _buildForgotEmailForm();
      case 'forgot-code':
        return _buildForgotCodeForm();
      case 'forgot-done':
        return _buildForgotDone();
      default:
        return _buildLoginForm();
    }
  }

  Widget _buildLoginForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildTextField(
          controller: _emailCtrl,
          label: 'Email',
          hint: 'you@example.com',
          icon: LucideIcons.mail,
          keyboardType: TextInputType.emailAddress,
        ),
        const SizedBox(height: 16),
        _buildTextField(
          controller: _passwordCtrl,
          label: 'Password',
          hint: 'Enter your password',
          icon: LucideIcons.lock,
          obscure: _obscurePass,
          suffixIcon: IconButton(
            icon: Icon(
              _obscurePass ? LucideIcons.eyeOff : LucideIcons.eye,
              size: 16,
              color: AppColors.textTertiary,
            ),
            onPressed: () => setState(() => _obscurePass = !_obscurePass),
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: GestureDetector(
            onTap: () => _switchMode('forgot-email'),
            child: const Text(
              'Forgot password?',
              style: TextStyle(fontSize: 12, color: AppColors.accentBlue),
            ),
          ),
        ),
        const SizedBox(height: 20),
        if (_error != null) _buildError(),
        _buildButton('Sign In', _login),
        const SizedBox(height: 16),
        _buildSwitchLink('Don\'t have an account?', 'Sign Up', 'register'),
      ],
    );
  }

  Widget _buildRegisterForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildTextField(
          controller: _nameCtrl,
          label: 'Full Name',
          hint: 'Your full name',
          icon: LucideIcons.user,
        ),
        const SizedBox(height: 16),
        _buildTextField(
          controller: _emailCtrl,
          label: 'Email',
          hint: 'you@example.com',
          icon: LucideIcons.mail,
          keyboardType: TextInputType.emailAddress,
        ),
        const SizedBox(height: 16),
        _buildTextField(
          controller: _passwordCtrl,
          label: 'Password',
          hint: 'Create a password',
          icon: LucideIcons.lock,
          obscure: _obscurePass,
          suffixIcon: IconButton(
            icon: Icon(
              _obscurePass ? LucideIcons.eyeOff : LucideIcons.eye,
              size: 16,
              color: AppColors.textTertiary,
            ),
            onPressed: () => setState(() => _obscurePass = !_obscurePass),
          ),
        ),
        const SizedBox(height: 20),
        if (_error != null) _buildError(),
        _buildButton('Create Account', _register),
        const SizedBox(height: 16),
        _buildSwitchLink('Already have an account?', 'Sign In', 'login'),
      ],
    );
  }

  Widget _buildForgotEmailForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Enter your email address and we\'ll send you a 6-digit reset code.',
          style: TextStyle(fontSize: 13, color: AppColors.textTertiary),
        ),
        const SizedBox(height: 20),
        _buildTextField(
          controller: _emailCtrl,
          label: 'Email',
          hint: 'you@example.com',
          icon: LucideIcons.mail,
          keyboardType: TextInputType.emailAddress,
        ),
        const SizedBox(height: 20),
        if (_error != null) _buildError(),
        _buildButton('Send Reset Code', _sendResetCode),
        const SizedBox(height: 16),
        _buildSwitchLink('Remember your password?', 'Sign In', 'login'),
      ],
    );
  }

  Widget _buildForgotCodeForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_success != null)
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: AppColors.bgSuccess,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.success.withOpacity(0.3)),
            ),
            child: Row(
              children: [
                const Icon(LucideIcons.checkCircle, size: 16, color: AppColors.success),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _success!,
                    style: const TextStyle(fontSize: 12, color: AppColors.success),
                  ),
                ),
              ],
            ),
          ),
        _buildTextField(
          controller: _codeCtrl,
          label: '6-Digit Code',
          hint: '000000',
          icon: LucideIcons.keyRound,
          keyboardType: TextInputType.number,
          maxLength: 6,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w600,
            letterSpacing: 12,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 16),
        _buildTextField(
          controller: _newPassCtrl,
          label: 'New Password',
          hint: 'Enter new password',
          icon: LucideIcons.lock,
          obscure: _obscureNewPass,
          suffixIcon: IconButton(
            icon: Icon(
              _obscureNewPass ? LucideIcons.eyeOff : LucideIcons.eye,
              size: 16,
              color: AppColors.textTertiary,
            ),
            onPressed: () => setState(() => _obscureNewPass = !_obscureNewPass),
          ),
        ),
        const SizedBox(height: 20),
        if (_error != null) _buildError(),
        _buildButton('Reset Password', _verifyAndReset),
        const SizedBox(height: 12),
        Center(
          child: GestureDetector(
            onTap: _sendResetCode,
            child: const Text(
              'Didn\'t receive it? Resend code',
              style: TextStyle(fontSize: 12, color: AppColors.accentBlue),
            ),
          ),
        ),
        const SizedBox(height: 12),
        _buildSwitchLink('', 'Back to Sign In', 'login'),
      ],
    );
  }

  Widget _buildForgotDone() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.bgSuccess,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.success.withOpacity(0.3)),
          ),
          child: const Column(
            children: [
              Icon(LucideIcons.checkCircle2, size: 48, color: AppColors.success),
              SizedBox(height: 12),
              Text(
                'Password Reset Successfully!',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppColors.success,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'You can now sign in with your new password.',
                style: TextStyle(fontSize: 13, color: AppColors.textTertiary),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        _buildButton('Sign In Now', () => _switchMode('login')),
      ],
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    bool obscure = false,
    Widget? suffixIcon,
    TextInputType? keyboardType,
    int? maxLength,
    TextStyle? style,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: AppColors.textTertiary,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          obscureText: obscure,
          keyboardType: keyboardType,
          maxLength: maxLength,
          style: style ?? const TextStyle(fontSize: 14, color: AppColors.textPrimary),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(color: AppColors.textMuted, fontSize: 14),
            prefixIcon: Icon(icon, size: 16, color: AppColors.textTertiary),
            suffixIcon: suffixIcon,
            counterText: '',
            filled: true,
            fillColor: AppColors.bgPrimary,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: AppColors.borderSecondary),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: AppColors.borderSecondary),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: AppColors.accentBlue, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildButton(String label, VoidCallback onPressed) {
    return SizedBox(
      height: 46,
      child: ElevatedButton(
        onPressed: _loading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.buttonBlue,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppColors.buttonBlue.withOpacity(0.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          elevation: 0,
        ),
        child: _loading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Text(
                label,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
      ),
    );
  }

  Widget _buildError() {
    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: AppColors.bgError,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.error.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          const Icon(LucideIcons.alertTriangle, size: 16, color: AppColors.error),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _error!,
              style: const TextStyle(fontSize: 12, color: AppColors.error),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSwitchLink(String prefix, String action, String mode) {
    return Center(
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (prefix.isNotEmpty)
            Text(
              '$prefix ',
              style: const TextStyle(fontSize: 13, color: AppColors.textTertiary),
            ),
          GestureDetector(
            onTap: () => _switchMode(mode),
            child: Text(
              action,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.accentBlue,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
