import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/constants.dart';
import '../providers/providers.dart';
import '../widgets/brand_navigation.dart';

/// Phone/password authentication screen with guest access.
///
/// On mobile the card fills the screen; on wide web canvases the brand hero
/// and login card are laid out in a centered column.
class AuthScreen extends ConsumerWidget {
  const AuthScreen({
    super.key,
    this.redirectTo,
    this.initialRole = 'student',
  });

  final String? redirectTo;
  final String initialRole;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<AuthState>(authNotifierProvider, (_, next) {
      if (next.user != null && context.mounted) {
        context.go(redirectTo ?? '/');
      }
    });
    final authState = ref.watch(authNotifierProvider);
    final notifier = ref.read(authNotifierProvider.notifier);
    final hasDesktopHeader = MediaQuery.sizeOf(context).width >= 1024;

    return Scaffold(
      appBar: DesktopHeaderSpacer(visible: hasDesktopHeader),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Column(
                  children: [
                    Image.asset(
                      'assets/biddyan_logo.png',
                      height: 150,
                      fit: BoxFit.contain,
                    ),
                    const Text(
                      '',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppConstants.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'একাডেমিক, এডমিশন, বিসিএস ও চাকরির পরীক্ষার আধুনিক প্রস্তুতি',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    color: AppConstants.mutedText,
                  ),
                ),
                const SizedBox(height: 28),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: _AccountForm(
                      authState: authState,
                      notifier: notifier,
                      initialRole: initialRole,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: notifier.continueAsGuest,
                  icon: const Icon(Icons.visibility_outlined),
                  label: const Text('Guest হিসেবে প্রবেশ করুন'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
class _AccountForm extends StatefulWidget {
  const _AccountForm({
    required this.authState,
    required this.notifier,
    required this.initialRole,
  });

  final AuthState authState;
  final AuthNotifier notifier;
  final String initialRole;

  @override
  State<_AccountForm> createState() => _AccountFormState();
}

class _AccountFormState extends State<_AccountForm> {
  final _phoneCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  late bool _loginMode;
  bool _obscurePassword = true;
  late String _role;

  @override
  void initState() {
    super.initState();
    _role = widget.initialRole;
    _loginMode = _role == 'admin';
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authState = widget.authState;
    if (authState.isLoading) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    final errorText = authState.errorMessage;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'আপনি কীভাবে প্রবেশ করবেন?',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _RoleButton(
                label: 'Student',
                subtitle: 'শিক্ষার্থী',
                icon: Icons.school_outlined,
                selected: _role == 'student',
                onTap: () => setState(() => _role = 'student'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _RoleButton(
                label: 'Admin',
                subtitle: 'অ্যাডমিন',
                icon: Icons.admin_panel_settings_outlined,
                selected: _role == 'admin',
                onTap: () => setState(() {
                  _role = 'admin';
                  _loginMode = true;
                }),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (errorText != null) ...[
          _ErrorBanner(text: errorText),
          const SizedBox(height: 12),
        ],
        TextField(
          controller: _phoneCtrl,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'মোবাইল নম্বর',
            hintText: '01XXXXXXXXX',
            prefixIcon: Icon(Icons.phone_android),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _passwordCtrl,
          obscureText: _obscurePassword,
          decoration: InputDecoration(
            labelText: 'Password',
            prefixIcon: Icon(Icons.lock_outline),
            suffixIcon: IconButton(
              tooltip: _obscurePassword ? 'Password দেখুন' : 'Password লুকান',
              icon: Icon(
                _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
              ),
              onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 52,
          child: FilledButton.icon(
            icon: Icon(_loginMode ? Icons.login : Icons.person_add_alt_1),
          onPressed: _submit,
            label: Text(_loginMode ? 'লগইন করুন' : 'Account খুলুন'),
          ),
        ),
        TextButton(
          onPressed: () => setState(() => _loginMode = !_loginMode),
          child: Text(_loginMode
              ? 'নতুন account খুলুন'
              : 'আগের account-এ লগইন করুন'),
        ),
      ],
    );
  }

  Future<void> _submit() async {
    final phone = _phoneCtrl.text.trim();
    final password = _passwordCtrl.text;
    if (phone.length < 11 || password.length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('সঠিক নম্বর এবং কমপক্ষে ৪ অক্ষরের password দিন')),
      );
      return;
    }
    if (_loginMode) {
      await widget.notifier.login(phone, password, role: _role);
    } else {
      await widget.notifier.register(phone, password, role: _role);
    }
  }
}

class _RoleButton extends StatelessWidget {
  const _RoleButton({
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AppConstants.primary.withValues(alpha: 0.1)
          : AppConstants.background,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? AppConstants.primary
                  : const Color(0xFFE2E8F0),
              width: selected ? 1.8 : 1,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                color: selected ? AppConstants.primary : AppConstants.mutedText,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(subtitle,
                        style: const TextStyle(
                            color: AppConstants.mutedText, fontSize: 12)),
                  ],
                ),
              ),
              if (selected)
                const Icon(Icons.check_circle,
                    color: AppConstants.primary, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFEE2E2),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: Color(0xFFB91C1C), size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: Color(0xFFB91C1C), fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}