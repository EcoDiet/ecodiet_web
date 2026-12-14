import 'package:flutter/material.dart';

import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../../widgets/account/password_field.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_text_field.dart';
import 'onboarding_widgets.dart';
import 'password_strength.dart';

/// Étape 1 : nom, e-mail, pseudo et mot de passe.
class AccountStep extends StatelessWidget {
  final TextEditingController firstNameField;
  final TextEditingController lastNameField;
  final TextEditingController emailField;
  final TextEditingController pseudoField;
  final TextEditingController passwordField;
  final TextEditingController confirmField;

  /// Mauvais format du pseudo, ou `null`.
  final String? pseudoError;
  final bool isCheckingPseudo;

  /// `null` tant que le pseudo n'a pas été vérifié.
  final bool? isPseudoAvailable;
  final bool obscurePassword;
  final bool obscureConfirm;
  final VoidCallback onTogglePassword;
  final VoidCallback onToggleConfirm;
  final VoidCallback onContinue;
  final VoidCallback onLogin;

  const AccountStep({
    super.key,
    required this.firstNameField,
    required this.lastNameField,
    required this.emailField,
    required this.pseudoField,
    required this.passwordField,
    required this.confirmField,
    required this.pseudoError,
    required this.isCheckingPseudo,
    required this.isPseudoAvailable,
    required this.obscurePassword,
    required this.obscureConfirm,
    required this.onTogglePassword,
    required this.onToggleConfirm,
    required this.onContinue,
    required this.onLogin,
  });

  @override
  Widget build(BuildContext context) {
    final isTaken = isPseudoAvailable == false && !isCheckingPseudo;
    return OnboardingStepBody(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _nameField('Prénom', 'Jean', firstNameField)),
            const SizedBox(width: AppSpacing.m),
            Expanded(child: _nameField('Nom', 'Dupont', lastNameField)),
          ],
        ),
        const SizedBox(height: AppSpacing.m),
        AppTextField(
          controller: emailField,
          label: 'E-mail',
          hint: 'jean@exemple.com',
          keyboardType: TextInputType.emailAddress,
          autofillHints: null,
        ),
        const SizedBox(height: AppSpacing.m),
        AppTextField(
          controller: pseudoField,
          label: 'Pseudo',
          hint: 'jean_du_94',
          prefix: '@',
          autofillHints: null,
          busy: isCheckingPseudo,
          helper: isCheckingPseudo ? 'Vérification du pseudo…' : null,
          error: pseudoError ?? (isTaken ? 'Pseudo déjà utilisé' : null),
        ),
        if (pseudoError == null &&
            isPseudoAvailable == true &&
            !isCheckingPseudo) ...[
          const SizedBox(height: AppSpacing.xs),
          Semantics(
            liveRegion: true,
            child: Text('Pseudo disponible',
                style: AppTextStyles.label.copyWith(color: AppColors.green)),
          ),
        ],
        const SizedBox(height: AppSpacing.m),
        PasswordField(
          controller: passwordField,
          label: 'Mot de passe',
          hint: '8 caractères minimum',
          obscure: obscurePassword,
          onToggle: onTogglePassword,
        ),
        const SizedBox(height: AppSpacing.m),
        PasswordField(
          controller: confirmField,
          label: 'Confirmer le mot de passe',
          hint: 'Répète le mot de passe',
          obscure: obscureConfirm,
          onToggle: onToggleConfirm,
        ),
        const SizedBox(height: AppSpacing.s),
        PasswordStrengthIndicator(controller: passwordField),
        const SizedBox(height: AppSpacing.xl),
        AppButton.primary(label: 'Continuer', onPressed: onContinue),
        const SizedBox(height: AppSpacing.s),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('Déjà un compte\u00a0?', style: AppTextStyles.body),
            AppButton.quiet(label: 'Se connecter', onPressed: onLogin),
          ],
        ),
      ],
    );
  }

  static Widget _nameField(
          String label, String hint, TextEditingController field) =>
      AppTextField(
        controller: field,
        label: label,
        hint: hint,
        autofillHints: null,
        textCapitalization: TextCapitalization.words,
      );
}
