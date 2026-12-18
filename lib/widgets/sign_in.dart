import 'package:flutter/material.dart';

import '../app_state.dart';
import '../data/store.dart';
import 'common.dart';

/// The public demo account. It is fictional and exists so visitors can try
/// the app; it is also listed in the README.
const String demoEmail = 'pharmacist.demo@example.com';
const String demoPassword = 'password';

/// Asks for a staff email and password. Returns true once signed in.
Future<bool> showSignIn(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => const _SignInDialog(),
  );
  return ok ?? false;
}

class _SignInDialog extends StatefulWidget {
  const _SignInDialog();

  @override
  State<_SignInDialog> createState() => _SignInDialogState();
}

class _SignInDialogState extends State<_SignInDialog> {
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _useDemo() {
    setState(() {
      _email.text = demoEmail;
      _password.text = demoPassword;
      _error = null;
    });
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await store.signIn(_email.text, _password.text);
    } on StoreException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
      });
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DialogShell(
      title: 'Staff sign-in',
      subtitle: 'Anyone can look around. Changing the data needs a staff account.',
      maxWidth: 440,
      actions: [
        OutlinedButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: Text(_busy ? 'Signing in…' : 'Sign in'),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Demo login',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: scheme.primary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const SelectableText('Login ID: $demoEmail'),
                      const SelectableText('Password: $demoPassword'),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: _busy ? null : _useDemo,
                  child: const Text('Use it'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _email,
            autofocus: true,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.username],
            textInputAction: TextInputAction.next,
            decoration: fieldDecoration(
              context,
              label: 'Email',
              icon: Icons.mail_outline,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _password,
            obscureText: true,
            autofillHints: const [AutofillHints.password],
            onSubmitted: (v) => _submit(),
            decoration: fieldDecoration(
              context,
              label: 'Password',
              icon: Icons.lock_outline,
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: TextStyle(color: scheme.error)),
          ],
        ],
      ),
    );
  }
}
