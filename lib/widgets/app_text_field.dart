import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../utils/app_colors.dart';
import '../utils/app_style.dart';

/// Aspect des champs de saisie. À employer seul pour un champ sans libellé
/// propre, dans une ligne de formulaire ; sinon, prendre [AppTextField].
InputDecoration appFieldDecoration({
  String? hint,
  String? helper,
  String? error,
  String? prefix,
  String? suffix,
  Widget? trailing,
  bool busy = false,
  bool counter = true,
}) {
  return InputDecoration(
    hintText: hint,
    hintStyle: AppTextStyles.body.copyWith(color: AppColors.muted),
    // Le texte fixe (« @ », « min ») se voit aussi avant la saisie.
    floatingLabelBehavior: FloatingLabelBehavior.always,
    prefixText: prefix,
    prefixStyle: AppTextStyles.body,
    suffixText: suffix,
    suffixStyle: AppTextStyles.detail,
    suffixIcon: busy
        ? const Padding(
            padding: EdgeInsets.all(AppSpacing.m),
            child: SizedBox.square(
              dimension: AppSizes.smallIcon,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          )
        : trailing,
    helperText: helper,
    helperMaxLines: 4,
    helperStyle: AppTextStyles.detail,
    // Annoncée aux lecteurs d'écran dès qu'elle apparaît.
    error: error == null
        ? null
        : Semantics(
            liveRegion: true,
            child: Text(error,
                style: AppTextStyles.detail.copyWith(color: AppColors.error)),
          ),
    counterText: counter ? null : '',
    counterStyle: AppTextStyles.detail,
    filled: true,
    fillColor: Colors.white,
    // Sur ordinateur, Material dessinerait sinon un cadre plus petit.
    visualDensity: VisualDensity.standard,
    constraints: const BoxConstraints(minHeight: AppSizes.field),
    contentPadding:
        const EdgeInsets.symmetric(horizontal: 14, vertical: AppSpacing.m),
    enabledBorder: AppBorders.field,
    focusedBorder: AppBorders.focusedField,
    errorBorder: AppBorders.errorField,
    focusedErrorBorder: AppBorders.errorField,
  );
}

/// Champ de saisie blanc à bordure fine, avec son libellé au-dessus.
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.helper,
    this.error,
    this.prefix,
    this.trailing,
    this.busy = false,
    this.maxLength,
    this.minLines,
    this.maxLines = 1,
    this.autofocus = false,
    this.autocorrect = true,
    this.obscureText = false,
    this.keyboardType,
    this.inputFormatters,
    this.autofillHints = const [],
    this.onSubmitted,
    this.textCapitalization = TextCapitalization.none,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;

  /// Explication sous le champ ; [error] prend sa place, en rouge.
  final String? helper;
  final String? error;

  /// Texte fixe avant la saisie (« @ »).
  final String? prefix;

  /// Bouton à droite, dans le champ (« Afficher » le mot de passe).
  final Widget? trailing;

  /// Vérification en cours : un rond d'attente à droite.
  final bool busy;

  /// Limite de caractères, avec un compteur sous le champ.
  final int? maxLength;
  final int? minLines;
  final int maxLines;
  final bool autofocus;
  final bool autocorrect;

  /// Saisie masquée (mot de passe).
  final bool obscureText;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;

  /// `null` coupe le remplissage automatique. Nécessaire quand le champ change
  /// pendant la saisie (mot de passe affiché puis masqué) : sinon, dans un
  /// navigateur, les lettres tapées ensuite se perdent.
  final Iterable<String>? autofillHints;
  final ValueChanged<String>? onSubmitted;
  final TextCapitalization textCapitalization;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Lu avec le champ, pas une deuxième fois à part.
        ExcludeSemantics(child: Text(label, style: AppTextStyles.label)),
        const SizedBox(height: AppSpacing.xs),
        Semantics(
          label: label,
          child: TextField(
            controller: controller,
            autofocus: autofocus,
            autocorrect: autocorrect,
            obscureText: obscureText,
            keyboardType: keyboardType,
            inputFormatters: inputFormatters,
            autofillHints: autofillHints,
            onSubmitted: onSubmitted,
            maxLength: maxLength,
            minLines: minLines,
            maxLines: maxLines,
            textCapitalization: textCapitalization,
            style: AppTextStyles.body,
            decoration: appFieldDecoration(
              hint: hint,
              helper: helper,
              error: error,
              prefix: prefix,
              trailing: trailing,
              busy: busy,
            ),
          ),
        ),
      ],
    );
  }
}
