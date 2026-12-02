import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'api.dart';
import 'models.dart';
import 'session.dart';
import 'social_auth.dart';
import 'theme.dart';
import 'widgets.dart';

/// Écran de connexion commun (client / livreur). L'inscription n'est proposée qu'aux clients.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.expectedRole, required this.subtitle, this.allowRegister = false});
  final Role expectedRole;
  final String subtitle;
  final bool allowRegister;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  bool _register = false;
  bool _hidden = true;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    final password = _password.text;
    if (email.isEmpty || password.isEmpty) {
      setState(() => _error = 'Saisissez votre adresse email et votre mot de passe.');
      return;
    }
    if (_register) {
      if (_name.text.trim().isEmpty) return setState(() => _error = 'Indiquez votre nom complet.');
      if (!email.contains('@')) return setState(() => _error = 'Adresse email invalide.');
      if (password.length < 8) return setState(() => _error = 'Le mot de passe doit contenir au moins 8 caractères.');
    }
    final api = context.read<WasalliApi>();
    final session = context.read<Session>();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = _register
          ? await api.register(email: email, password: password, fullName: _name.text.trim(), phone: _phone.text.trim())
          : await api.login(email, password);
      if (r.role != widget.expectedRole) {
        setState(() => _error = widget.expectedRole == Role.CLIENT ? "Ce compte n'est pas un compte client." : "Ce compte n'est pas un compte livreur.");
      } else {
        await session.save(r);
      }
    } catch (e) {
      setState(() => _error = errorMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _socialLogin(SocialProvider provider) async {
    final api = context.read<WasalliApi>();
    final session = context.read<Session>();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final credential = await SocialAuth.signIn(provider);
      if (credential == null || !mounted) return;
      final response = await api.socialLogin(
        role: widget.expectedRole,
        provider: provider,
        credential: credential,
      );
      if (response.role != widget.expectedRole) {
        setState(() => _error = widget.expectedRole == Role.CLIENT
            ? "Ce compte n'est pas un compte client."
            : "Ce compte n'est pas un compte livreur.");
      } else {
        await session.save(response);
      }
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const SizedBox(height: 16),
                const Center(child: WasalliLogo(large: true)),
                const SizedBox(height: 12),
                Text(widget.subtitle, textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 15)),
                const SizedBox(height: 28),
                Text(_register ? 'Créer un compte' : 'Connexion', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 16),
                if (_error != null) ...[Banner2(_error!, tone: Tone.danger), const SizedBox(height: 12)],
                if (_register) ...[
                  TextField(controller: _name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Nom complet', prefixIcon: Icon(Icons.person_outline_rounded))),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(labelText: 'Adresse email', prefixIcon: Icon(Icons.mail_outline_rounded)),
                ),
                const SizedBox(height: 12),
                if (_register) ...[
                  TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Téléphone (facultatif)', prefixIcon: Icon(Icons.phone_outlined))),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: _password,
                  obscureText: _hidden,
                  autofillHints: const [AutofillHints.password],
                  onSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: _register ? 'Mot de passe (8 caractères minimum)' : 'Mot de passe',
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    suffixIcon: IconButton(
                      tooltip: _hidden ? 'Afficher le mot de passe' : 'Masquer le mot de passe',
                      icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                      onPressed: () => setState(() => _hidden = !_hidden),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                LoadingButton(label: _register ? 'Créer mon compte' : 'Se connecter', loading: _loading, onPressed: _submit),
                const SizedBox(height: 18),
                Row(children: [
                  const Expanded(child: Divider()),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      'ou continuer avec',
                      style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12),
                    ),
                  ),
                  const Expanded(child: Divider()),
                ]),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _loading ? null : () => _socialLogin(SocialProvider.GOOGLE),
                      icon: const Text('G', style: TextStyle(fontWeight: FontWeight.w800, color: Brand.danger)),
                      label: const Text('Google'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _loading ? null : () => _socialLogin(SocialProvider.FACEBOOK),
                      icon: const Icon(Icons.facebook_rounded, color: Color(0xFF1877F2)),
                      label: const Text('Facebook'),
                    ),
                  ),
                ]),
                if (widget.allowRegister) ...[
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => setState(() {
                      _register = !_register;
                      _error = null;
                    }),
                    child: Text(_register ? "J'ai déjà un compte" : 'Pas encore de compte ? Créer un compte'),
                  ),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
