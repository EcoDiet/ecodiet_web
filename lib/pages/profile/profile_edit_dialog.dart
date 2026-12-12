import 'package:flutter/material.dart';

import '../../utils/app_style.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_dialog.dart';
import '../../widgets/app_text_field.dart';
import '../create_account/onboarding_options.dart';
import '../create_account/onboarding_widgets.dart';
import 'profile_controller.dart' show ProfileEdit;

/// Boîte « Modifier le profil » : prénom, nom, régime et allergies, avec les
/// mêmes choix qu'à l'inscription. Sans `preferencesKnown`, seuls
/// prénom et nom sont proposés. Retourne `null` si l'utilisateur annule.
Future<ProfileEdit?> showProfileEditDialog(
  BuildContext context,
  ProfileEdit initial,
) {
  return showDialog<ProfileEdit>(
    context: context,
    builder: (_) => _ProfileEditDialog(initial: initial),
  );
}

class _ProfileEditDialog extends StatefulWidget {
  const _ProfileEditDialog({required this.initial});

  final ProfileEdit initial;

  @override
  State<_ProfileEditDialog> createState() => _ProfileEditDialogState();
}

class _ProfileEditDialogState extends State<_ProfileEditDialog> {
  late final _firstName = TextEditingController(text: widget.initial.firstName);
  late final _lastName = TextEditingController(text: widget.initial.lastName);
  late String? _diet = widget.initial.diet;
  late final Set<String> _allergies = {...widget.initial.allergies};

  @override
  void dispose() {
    _firstName.dispose();
    _lastName.dispose();
    super.dispose();
  }

  void _save() {
    Navigator.pop<ProfileEdit>(context, (
      firstName: _firstName.text.trim(),
      lastName: _lastName.text.trim(),
      diet: _diet,
      allergies: _allergies,
      preferencesKnown: widget.initial.preferencesKnown,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: 'Mes informations',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  controller: _firstName,
                  label: 'Prénom',
                  textCapitalization: TextCapitalization.words,
                ),
              ),
              const SizedBox(width: AppSpacing.m),
              Expanded(
                child: AppTextField(
                  controller: _lastName,
                  label: 'Nom',
                  textCapitalization: TextCapitalization.words,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.l),
          if (widget.initial.preferencesKnown) ...[
            _choices('Régime alimentaire', [
              for (final option in dietOptions)
                DietChip(
                  option: option,
                  selected: _diet == option.value,
                  // Un second appui désélectionne : aucun régime.
                  onTap: () => setState(() =>
                      _diet = _diet == option.value ? null : option.value),
                ),
            ]),
            const SizedBox(height: AppSpacing.l),
            _choices('Allergies et intolérances', [
              for (final option in allergyOptions)
                AllergyChip(
                  option: option,
                  selected: _allergies.contains(option.value),
                  onTap: () => setState(() {
                    if (!_allergies.remove(option.value)) {
                      _allergies.add(option.value);
                    }
                  }),
                ),
            ]),
          ] else
            Text(
              'Régime et allergies non chargés : '
              'ils ne seront pas modifiés.',
              style: AppTextStyles.detail,
            ),
        ],
      ),
      actions: [
        AppButton.quiet(
            label: 'Annuler', onPressed: () => Navigator.pop(context)),
        AppButton.primary(label: 'Enregistrer', onPressed: _save),
      ],
    );
  }

  Widget _choices(String label, List<Widget> chips) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyles.label),
        const SizedBox(height: AppSpacing.s),
        Wrap(
          spacing: AppSpacing.s,
          runSpacing: AppSpacing.s,
          children: chips,
        ),
      ],
    );
  }
}
