import 'package:email_validator/email_validator.dart';
import 'package:flutter/material.dart';

import '../../services/ecodiet_api.dart';
import '../../utils/app_style.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_dialog.dart';
import '../../widgets/app_text_field.dart';

/// « Mot de passe oublié ? » : demande d'un lien de réinitialisation.
Future<void> showPasswordResetDialog(
  BuildContext context, {
  String initialEmail = '',
  EcoDietApi? api,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _PasswordResetDialog(
      initialEmail: initialEmail,
      api: api ?? EcoDietApi(),
    ),
  );
}

class _PasswordResetDialog extends StatefulWidget {
  const _PasswordResetDialog({required this.initialEmail, required this.api});

  final String initialEmail;
  final EcoDietApi api;

  @override
  State<_PasswordResetDialog> createState() => _PasswordResetDialogState();
}

class _PasswordResetDialogState extends State<_PasswordResetDialog> {
  late final _email = TextEditingController(text: widget.initialEmail);
  bool _sending = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    // « Entrée » pendant l'attente : déjà envoyé.
    if (_sending) return;
    final email = _email.text.trim();
    if (!EmailValidator.validate(email)) {
      setState(() => _error = 'Saisis une adresse e-mail valide.');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    final error = await widget.api.requestPasswordReset(email);
    if (!mounted) return;
    setState(() {
      _sending = false;
      _sent = error == null;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: 'Mot de passe oublié',
      content: _sent
          ? const Text(
              'Si un compte existe pour cette adresse, un e-mail vient de '
              'partir avec un lien valable une heure. Pense à vérifier les '
              'courriers indésirables.',
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Indique ton adresse : tu recevras un lien pour choisir '
                  'un nouveau mot de passe.',
                ),
                const SizedBox(height: AppSpacing.l),
                AppTextField(
                  controller: _email,
                  label: 'E-mail',
                  error: _error,
                  autofocus: true,
                  keyboardType: TextInputType.emailAddress,
                  onSubmitted: (_) => _send(),
                ),
              ],
            ),
      actions: _sent
          ? [
              AppButton.primary(
                  label: 'OK', onPressed: () => Navigator.pop(context)),
            ]
          : [
              AppButton.quiet(
                  label: 'Annuler', onPressed: () => Navigator.pop(context)),
              AppButton.primary(
                  label: _sending ? 'Envoi…' : 'Envoyer le lien',
                  onPressed: _sending ? null : _send),
            ],
    );
  }
}
