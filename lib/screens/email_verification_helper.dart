import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

/// Helper class to manage email verification with better UX
/// Simplified for Firebase Free Tier - No Dynamic Links needed!
class EmailVerificationHelper {
  /// Send verification email (simple version for free tier)
  static Future<void> sendVerificationEmail(User user) async {
    try {
      await user.sendEmailVerification();
    } catch (e) {
      print('Error sending verification email: $e');
      rethrow;
    }
  }

  /// Check if user's email is verified
  static Future<bool> isEmailVerified() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return false;

    // Reload user data to get latest verification status
    await user.reload();
    final refreshedUser = FirebaseAuth.instance.currentUser;

    return refreshedUser?.emailVerified ?? false;
  }

  /// Show verification dialog with options
  static void showVerificationDialog(
    BuildContext context, {
    required VoidCallback onVerified,
    required VoidCallback onResend,
  }) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) =>
          EmailVerificationDialog(onVerified: onVerified, onResend: onResend),
    );
  }
}

/// Dialog widget for email verification
class EmailVerificationDialog extends StatefulWidget {
  final VoidCallback onVerified;
  final VoidCallback onResend;

  const EmailVerificationDialog({
    super.key,
    required this.onVerified,
    required this.onResend,
  });

  @override
  State<EmailVerificationDialog> createState() =>
      _EmailVerificationDialogState();
}

class _EmailVerificationDialogState extends State<EmailVerificationDialog> {
  bool _isChecking = false;
  bool _canResend = true;
  int _resendCooldown = 0;

  static const Color primaryOrange = Color(0xFFFF9B44);
  static const Color primaryTeal = Color(0xFF2DD4BF);
  static const Color darkBg = Color(0xFF1E293B);
  static const Color cardBg = Color(0xFF334155);

  Future<void> _checkVerification() async {
    setState(() {
      _isChecking = true;
    });

    final isVerified = await EmailVerificationHelper.isEmailVerified();

    if (!mounted) return;

    setState(() {
      _isChecking = false;
    });

    if (isVerified) {
      Navigator.of(context).pop();
      widget.onVerified();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Email not verified yet. Please check your inbox.',
          ),
          backgroundColor: primaryOrange,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _resendEmail() async {
    if (!_canResend) return;

    setState(() {
      _canResend = false;
      _resendCooldown = 60;
    });

    widget.onResend();

    // Cooldown timer
    for (int i = 60; i > 0; i--) {
      await Future.delayed(const Duration(seconds: 1));
      if (!mounted) return;
      setState(() {
        _resendCooldown = i - 1;
      });
    }

    if (mounted) {
      setState(() {
        _canResend = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Dialog(
      backgroundColor: cardBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: primaryTeal.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.mark_email_unread_rounded,
                size: 48,
                color: primaryTeal,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Verify Your Email',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'We sent a verification link to:',
              style: TextStyle(
                fontSize: 14,
                color: Colors.white.withValues(alpha: 0.7),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: darkBg.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                user?.email ?? '',
                style: const TextStyle(
                  fontSize: 14,
                  color: primaryTeal,
                  fontWeight: FontWeight.w600,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: primaryOrange.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: primaryOrange.withValues(alpha: 0.3)),
              ),
              child: Column(
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.info_outline_rounded,
                        color: primaryOrange,
                        size: 20,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Check your spam folder',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'If you don\'t see the email, check your spam or junk folder.',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.7),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isChecking ? null : _checkVerification,
                icon: _isChecking
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
                        ),
                      )
                    : const Icon(Icons.check_circle_rounded),
                label: Text(_isChecking ? 'Checking...' : 'I\'ve Verified'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryTeal,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: _canResend ? _resendEmail : null,
              icon: Icon(
                Icons.refresh_rounded,
                color: _canResend ? primaryOrange : Colors.grey,
              ),
              label: Text(
                _canResend ? 'Resend Email' : 'Resend in ${_resendCooldown}s',
                style: TextStyle(
                  color: _canResend ? primaryOrange : Colors.grey,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: Text(
                'I\'ll verify later',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.5)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Instructions widget to show in app
class EmailVerificationInstructions extends StatelessWidget {
  static const Color primaryOrange = Color(0xFFFF9B44);
  static const Color primaryTeal = Color(0xFF2DD4BF);

  const EmailVerificationInstructions({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: primaryTeal.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: primaryTeal.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.tips_and_updates_rounded,
                color: primaryTeal,
                size: 20,
              ),
              SizedBox(width: 8),
              Text(
                'Verification Tips',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildTip('Check your inbox and spam folder'),
          _buildTip('Click the verification link within 1 hour'),
          _buildTip('Mark firebase emails as "Not Spam"'),
          _buildTip('Request a new link if it expired'),
        ],
      ),
    );
  }

  Widget _buildTip(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('• ', style: TextStyle(color: primaryTeal, fontSize: 12)),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.7),
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
