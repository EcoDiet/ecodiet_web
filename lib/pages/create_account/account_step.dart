import 'package:flutter/material.dart';

import '../../utils/app_colors.dart';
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
    return OnboardingStepBody(
      children: [
        Row(
          children: [
            Expanded(child: _nameField('Prénom', 'Jean', firstNameField)),
            const SizedBox(width: 12),
            Expanded(child: _nameField('Nom', 'Dupont', lastNameField)),
          ],
        ),
        const SizedBox(height: 12),
        const OnboardingLabel(text: 'E-mail'),
        TextField(
          controller: emailField,
          decoration: onboardingFieldDecoration(
            'jean@exemple.com',
            prefixIcon: _fieldIcon(Icons.mail_outline),
          ),
          keyboardType: TextInputType.emailAddress,
        ),
        const SizedBox(height: 12),
        const OnboardingLabel(text: 'Pseudo'),
        TextField(
          controller: pseudoField,
          decoration: onboardingFieldDecoration(
            'Ex : jean_du_94',
            prefixIcon: _fieldIcon(Icons.alternate_email),
          ),
        ),
        if (pseudoError != null ||
            isCheckingPseudo ||
            isPseudoAvailable != null) ...[
          const SizedBox(height: 6),
          _PseudoStatus(
            error: pseudoError,
            isChecking: isCheckingPseudo,
            isAvailable: isPseudoAvailable ?? false,
          ),
        ],
        const SizedBox(height: 12),
        const OnboardingLabel(text: 'Mot de passe'),
        _passwordField(
          field: passwordField,
          hint: '8 caractères minimum',
          obscure: obscurePassword,
          onToggle: onTogglePassword,
        ),
        const SizedBox(height: 12),
        const OnboardingLabel(text: 'Confirmer le mot de passe'),
        _passwordField(
          field: confirmField,
          hint: 'Répète le mot de passe',
          obscure: obscureConfirm,
          onToggle: onToggleConfirm,
        ),
        const SizedBox(height: 8),
        PasswordStrengthIndicator(controller: passwordField),
        const SizedBox(height: 24),
        OnboardingPrimaryButton(label: 'Continuer', onPressed: onContinue),
        const SizedBox(height: 16),
        _LoginLink(onTap: onLogin),
        const SizedBox(height: 8),
      ],
    );
  }

  static Widget _nameField(
      String label, String hint, TextEditingController field) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OnboardingLabel(text: label),
        TextField(
          controller: field,
          decoration: onboardingFieldDecoration(hint),
          textCapitalization: TextCapitalization.words,
        ),
      ],
    );
  }

  static Widget _passwordField({
    required TextEditingController field,
    required String hint,
    required bool obscure,
    required VoidCallback onToggle,
  }) {
    return TextField(
      controller: field,
      obscureText: obscure,
      decoration: onboardingFieldDecoration(
        hint,
        prefixIcon: _fieldIcon(Icons.lock_outline),
        suffixIcon: IconButton(
          onPressed: onToggle,
          icon: _fieldIcon(obscure
              ? Icons.visibility_outlined
              : Icons.visibility_off_outlined),
        ),
      ),
    );
  }

  static Widget _fieldIcon(IconData icon) =>
      Icon(icon, size: 18, color: Colors.grey[400]);
}

/// Format refusé ou résultat de la vérification du pseudo, sous le champ.
class _PseudoStatus extends StatelessWidget {
  final String? error;
  final bool isChecking;
  final bool isAvailable;

  const _PseudoStatus({
    required this.error,
    required this.isChecking,
    required this.isAvailable,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (isChecking) ...[
          const SizedBox(
            width: 12,
            height: 12,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            error ??
                (isChecking
                    ? 'Verification du pseudo...'
                    : isAvailable
                        ? 'Pseudo disponible'
                        : 'Pseudo déjà utilisé'),
            style: TextStyle(
              fontSize: 12,
              color: isAvailable ? AppColors.green : const Color(0xFFB3261E),
            ),
          ),
        ),
      ],
    );
  }
}

/// « Déjà un compte ? Se connecter ».
class _LoginLink extends StatelessWidget {
  final VoidCallback onTap;

  const _LoginLink({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text('Déjà un compte ? ',
            style: TextStyle(color: Colors.grey[600], fontSize: 13)),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(4),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Text(
              'Se connecter',
              style: TextStyle(
                color: AppColors.green,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
