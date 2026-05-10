import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../translations.dart';

enum _ForgotPasswordStep { email, reset }

class ForgotPasswordScreen extends StatefulWidget {
  final String role;
  final String initialEmail;

  const ForgotPasswordScreen({
    super.key,
    required this.role,
    this.initialEmail = '',
  });

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _emailFormKey = GlobalKey<FormState>();
  final _resetFormKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _resetCodeController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  _ForgotPasswordStep _step = _ForgotPasswordStep.email;
  bool _isSubmitting = false;
  bool _obscureNewPassword = true;
  bool _obscureConfirmPassword = true;
  String? _verifiedEmail;

  @override
  void initState() {
    super.initState();
    _emailController.text = widget.initialEmail;
  }

  @override
  void dispose() {
    _emailController.dispose();
    _resetCodeController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Color get _themeColor {
    if (widget.role == 'farmer') return const Color(0xFF4A6D41);
    if (widget.role == 'store') return Colors.blue.shade800;
    return Colors.orange.shade800;
  }

  Future<DocumentSnapshot<Map<String, dynamic>>?> _findUserByEmail(
    String email,
  ) async {
    final users = FirebaseFirestore.instance.collection('users');
    final directDoc = await users.doc(email).get();
    if (directDoc.exists) return directDoc;

    final query = await users.where('email', isEqualTo: email).limit(1).get();
    if (query.docs.isEmpty) return null;
    return query.docs.first;
  }

  Future<void> _verifyAndSendResetEmail() async {
    if (!_emailFormKey.currentState!.validate()) return;

    final email = _emailController.text.trim();
    setState(() => _isSubmitting = true);

    try {
      final userDoc = await _findUserByEmail(email);
      if (userDoc == null || !userDoc.exists) {
        _showError('No account found for this email id.');
        return;
      }

      final data = userDoc.data();
      final registeredRole = data?['role']?.toString();
      if (registeredRole != null && registeredRole != widget.role) {
        _showError(
          'This email is registered as $registeredRole. Please choose the correct login type.',
        );
        return;
      }

      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      await _clearOldSavedPassword(email);

      if (!mounted) return;
      setState(() {
        _verifiedEmail = email;
        _step = _ForgotPasswordStep.reset;
      });
      _showSuccess('Password reset email sent to $email.');
    } on FirebaseAuthException catch (e) {
      _showError(_friendlyAuthError(e));
    } catch (e) {
      _showError('Could not send reset email. Please try again.');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _resendResetEmail() async {
    final email = _verifiedEmail ?? _emailController.text.trim();
    if (email.isEmpty) return;

    setState(() => _isSubmitting = true);
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (!mounted) return;
      _showSuccess('Reset email sent again.');
    } on FirebaseAuthException catch (e) {
      _showError(_friendlyAuthError(e));
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _setNewPassword() async {
    if (!_resetFormKey.currentState!.validate()) return;

    final email = _verifiedEmail ?? _emailController.text.trim();
    final resetCode = _extractResetCode(_resetCodeController.text);
    final newPassword = _newPasswordController.text.trim();

    setState(() => _isSubmitting = true);
    try {
      final resetEmail = await FirebaseAuth.instance.verifyPasswordResetCode(
        resetCode,
      );
      if (resetEmail.toLowerCase() != email.toLowerCase()) {
        _showError('This reset code does not match the verified email id.');
        return;
      }

      await FirebaseAuth.instance.confirmPasswordReset(
        code: resetCode,
        newPassword: newPassword,
      );

      await _clearOldSavedPassword(email);
      await FirebaseAuth.instance.signOut();

      if (!mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          title: const Text('Password changed'),
          content: const Text(
            'Your password has been changed successfully. Please login with the new password.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        ),
      );

      if (!mounted) return;
      Navigator.pop(context, email);
    } on FirebaseAuthException catch (e) {
      _showError(_friendlyAuthError(e));
    } catch (e) {
      _showError('Could not change password. Please try again.');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _returnToLoginAfterExternalReset() async {
    final email = _verifiedEmail ?? _emailController.text.trim();
    await _clearOldSavedPassword(email);
    if (!mounted) return;
    Navigator.pop(context, email);
  }

  Future<void> _clearOldSavedPassword(String email) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('saved_email', email);
    await prefs.remove('saved_password');
  }

  String _extractResetCode(String input) {
    final trimmed = input.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri != null) {
      final directCode = uri.queryParameters['oobCode'];
      if (directCode != null && directCode.isNotEmpty) return directCode;

      for (final key in ['link', 'continueUrl', 'deep_link_id']) {
        final nestedLink = uri.queryParameters[key];
        if (nestedLink == null || nestedLink.isEmpty) continue;
        final nestedUri = Uri.tryParse(nestedLink);
        final nestedCode = nestedUri?.queryParameters['oobCode'];
        if (nestedCode != null && nestedCode.isNotEmpty) return nestedCode;
      }
    }

    final match = RegExp(r'oobCode=([^&\s]+)').firstMatch(trimmed);
    if (match != null) return Uri.decodeComponent(match.group(1)!);

    return trimmed;
  }

  String _friendlyAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'Please enter a valid email id.';
      case 'user-not-found':
        return 'No account found for this email id.';
      case 'invalid-action-code':
      case 'expired-action-code':
        return 'The reset code is invalid or expired. Please resend the email.';
      case 'weak-password':
        return 'Password should be at least 6 characters.';
      case 'network-request-failed':
        return 'Please check your internet connection and try again.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a little and try again.';
      default:
        return e.message ?? 'Something went wrong. Please try again.';
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  void _showSuccess(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: _themeColor),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: _themeColor),
        title: Text(
          AppTranslations.translate(context, 'forgot_password_title'),
          style: TextStyle(color: _themeColor, fontWeight: FontWeight.bold),
        ),
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.all(25),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: _step == _ForgotPasswordStep.email
                  ? _buildEmailStep()
                  : _buildResetStep(),
            ),
          ),
          if (_isSubmitting)
            Container(
              color: Colors.black.withValues(alpha: 0.15),
              child: const Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }

  Widget _buildEmailStep() {
    return Form(
      key: _emailFormKey,
      child: Column(
        key: const ValueKey('email-step'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(Icons.mark_email_read_rounded, size: 92, color: _themeColor),
          const SizedBox(height: 24),
          Text(
            AppTranslations.translate(context, 'forgot_password_heading'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Text(
            AppTranslations.translate(context, 'forgot_password_instruction'),
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade700, height: 1.4),
          ),
          const SizedBox(height: 32),
          TextFormField(
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            validator: (value) {
              final email = value?.trim() ?? '';
              if (email.isEmpty) return 'Please enter your email id.';
              if (!email.contains('@') || !email.contains('.')) {
                return 'Please enter a valid email id.';
              }
              return null;
            },
            onFieldSubmitted: (_) =>
                _isSubmitting ? null : _verifyAndSendResetEmail(),
            decoration: InputDecoration(
              labelText: AppTranslations.translate(context, 'email'),
              prefixIcon: Icon(Icons.email, color: _themeColor),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: _isSubmitting ? null : _verifyAndSendResetEmail,
            style: ElevatedButton.styleFrom(
              backgroundColor: _themeColor,
              minimumSize: const Size(double.infinity, 56),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'VERIFY & SEND RESET EMAIL',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResetStep() {
    final email = _verifiedEmail ?? _emailController.text.trim();

    return Form(
      key: _resetFormKey,
      child: Column(
        key: const ValueKey('reset-step'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(Icons.lock_reset_rounded, size: 92, color: _themeColor),
          const SizedBox(height: 24),
          Text(
            'Check your email',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Text(
            'We verified $email and sent a secure reset email. Paste the reset link or code here, then set your new password.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade700, height: 1.4),
          ),
          const SizedBox(height: 28),
          TextFormField(
            controller: _resetCodeController,
            textInputAction: TextInputAction.next,
            validator: (value) {
              if ((value ?? '').trim().isEmpty) {
                return 'Please paste the reset link or code.';
              }
              return null;
            },
            decoration: InputDecoration(
              labelText: 'OTP / reset link code',
              prefixIcon: Icon(Icons.password, color: _themeColor),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _newPasswordController,
            obscureText: _obscureNewPassword,
            textInputAction: TextInputAction.next,
            validator: (value) {
              final password = value?.trim() ?? '';
              if (password.isEmpty) return 'Please enter a new password.';
              if (password.length < 6) {
                return 'Password should be at least 6 characters.';
              }
              return null;
            },
            decoration: InputDecoration(
              labelText: 'New password',
              prefixIcon: Icon(Icons.lock, color: _themeColor),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureNewPassword ? Icons.visibility_off : Icons.visibility,
                ),
                onPressed: () =>
                    setState(() => _obscureNewPassword = !_obscureNewPassword),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _confirmPasswordController,
            obscureText: _obscureConfirmPassword,
            textInputAction: TextInputAction.done,
            validator: (value) {
              if ((value ?? '').trim() != _newPasswordController.text.trim()) {
                return 'Passwords do not match.';
              }
              return null;
            },
            onFieldSubmitted: (_) => _isSubmitting ? null : _setNewPassword(),
            decoration: InputDecoration(
              labelText: 'Confirm new password',
              prefixIcon: Icon(Icons.lock_outline, color: _themeColor),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscureConfirmPassword
                      ? Icons.visibility_off
                      : Icons.visibility,
                ),
                onPressed: () => setState(
                  () => _obscureConfirmPassword = !_obscureConfirmPassword,
                ),
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: _isSubmitting ? null : _setNewPassword,
            style: ElevatedButton.styleFrom(
              backgroundColor: _themeColor,
              minimumSize: const Size(double.infinity, 56),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'SET NEW PASSWORD',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: _isSubmitting ? null : _returnToLoginAfterExternalReset,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(double.infinity, 52),
              side: BorderSide(color: _themeColor),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              'I changed password from email',
              style: TextStyle(color: _themeColor, fontWeight: FontWeight.bold),
            ),
          ),
          TextButton(
            onPressed: _isSubmitting ? null : _resendResetEmail,
            child: Text(
              'Resend reset email',
              style: TextStyle(color: _themeColor),
            ),
          ),
          TextButton.icon(
            onPressed: _isSubmitting
                ? null
                : () => setState(() => _step = _ForgotPasswordStep.email),
            icon: const Icon(Icons.edit),
            label: const Text('Change email id'),
          ),
        ],
      ),
    );
  }
}
