import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/theme/audiva_theme.dart';
import '../data/supabase_social_service.dart';

class SocialAccess extends StatefulWidget {
  const SocialAccess({super.key, required this.palette, required this.builder});
  final AudivaPalette palette;
  final Widget Function(SupabaseSocialService service) builder;
  @override
  State<SocialAccess> createState() => _SocialAccessState();
}

class _SocialAccessState extends State<SocialAccess> {
  final _email = TextEditingController(), _password = TextEditingController();
  bool _busy = false, _create = false;
  String _error = '';
  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!SupabaseMobile.configured)
      return _notice(
        SupabaseMobile.error.isEmpty
            ? 'Configuration Supabase manquante'
            : 'Supabase indisponible',
        SupabaseMobile.error.isEmpty
            ? 'La configuration mobile Supabase est introuvable.'
            : SupabaseMobile.error,
      );
    final client = SupabaseMobile.client!;
    if (client.auth.currentUser != null)
      return widget.builder(SupabaseSocialService(client));
    return StreamBuilder<AuthState>(
      stream: client.auth.onAuthStateChange,
      builder: (context, snapshot) {
        if (client.auth.currentUser != null)
          return widget.builder(SupabaseSocialService(client));
        final p = widget.palette;
        return ListView(
          padding: const EdgeInsets.all(22),
          children: [
            const SizedBox(height: 30),
            Icon(CupertinoIcons.person_2, size: 46, color: p.accent),
            const SizedBox(height: 14),
            Text(
              'Votre cercle Audiva',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: p.text,
                fontSize: 23,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Connectez-vous avec votre compte Audiva pour retrouver vos amis, messages et notifications sur cet appareil.',
              textAlign: TextAlign.center,
              style: TextStyle(color: p.muted, fontSize: 12, height: 1.5),
            ),
            const SizedBox(height: 25),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Adresse e-mail'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _password,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Mot de passe'),
            ),
            if (_error.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  _error,
                  style: TextStyle(
                    color: p.apple ? Colors.red.shade700 : Colors.redAccent,
                  ),
                ),
              ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(
                _busy
                    ? 'Connexion…'
                    : _create
                    ? 'Créer un compte Audiva'
                    : 'Se connecter',
              ),
            ),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => setState(() {
                      _create = !_create;
                      _error = '';
                    }),
              child: Text(_create ? 'J’ai déjà un compte' : 'Créer un compte'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _submit() async {
    final email = _email.text.trim(), password = _password.text;
    if (email.isEmpty || password.length < 6) {
      setState(
        () => _error =
            'Saisissez une adresse et un mot de passe d’au moins 6 caractères.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      final auth = SupabaseMobile.client!.auth;
      if (_create) {
        final response = await auth.signUp(email: email, password: password);
        if (response.session == null && mounted)
          setState(
            () => _error =
                'Vérifiez votre e-mail pour confirmer la création du compte.',
          );
      } else {
        await auth.signInWithPassword(email: email, password: password);
      }
    } on AuthException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted)
        setState(
          () => _error =
              'Connexion impossible. Vérifiez votre réseau puis réessayez.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _notice(String title, String description) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(CupertinoIcons.cloud, color: widget.palette.accent, size: 42),
          const SizedBox(height: 13),
          Text(
            title,
            style: TextStyle(
              color: widget.palette.text,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            description,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: widget.palette.muted,
              fontSize: 11,
              height: 1.5,
            ),
          ),
        ],
      ),
    ),
  );
}
