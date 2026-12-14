import 'package:flutter/material.dart';

import '../../services/ecodiet_api.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_text_field.dart';

/// Page ouverte depuis le lien reçu par e-mail (`#/reset_password?token=…`).
class ResetPasswordPage extends StatefulWidget {
  const ResetPasswordPage({super.key, required this.token, this.api});

  final String token;
  final EcoDietApi? api;

  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _saving = false;
  bool _done = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    // « Entrée » pendant l'attente : déjà envoyé.
    if (_saving) return;
    // Espaces de début et de fin retirés, comme à l'inscription et à la
    // connexion.
    final password = _password.text.trim();
    if (password.length < 8) {
      setState(() => _error = 'Au moins 8 caractères.');
      return;
    }
    if (password != _confirm.text.trim()) {
      setState(() => _error = 'Les deux mots de passe sont différents.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final error = await (widget.api ?? EcoDietApi())
        .confirmPasswordReset(widget.token, password);
    if (!mounted) return;
    setState(() {
      _saving = false;
      _done = error == null;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.beige,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text('Nouveau mot de passe',
                        style: AppTextStyles.largeTitle),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  ..._content(),
                  const SizedBox(height: AppSpacing.s),
                  AppButton.quiet(
                      label: 'Retour à la connexion',
                      onPressed: () =>
                          Navigator.pushReplacementNamed(context, '/login')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _content() {
    if (widget.token.isEmpty) {
      return [
        Text(
            'Ce lien est incomplet. Refais une demande depuis l\'écran '
            'de connexion.',
            style: AppTextStyles.body),
      ];
    }
    if (_done) {
      return [
        Text('Mot de passe enregistré. Tu peux te connecter.',
            style: AppTextStyles.body),
      ];
    }
    return [
      AppTextField(
          controller: _password,
          label: 'Nouveau mot de passe',
          obscureText: true),
      const SizedBox(height: AppSpacing.l),
      AppTextField(
          controller: _confirm,
          label: 'Confirmer le mot de passe',
          error: _error,
          obscureText: true,
          onSubmitted: (_) => _save()),
      const SizedBox(height: AppSpacing.xl),
      AppButton.primary(
          label: _saving ? 'Enregistrement…' : 'Enregistrer',
          onPressed: _saving ? null : _save),
    ];
  }
}
