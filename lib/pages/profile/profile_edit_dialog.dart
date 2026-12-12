import 'package:flutter/material.dart';

import '../create_account/onboarding_options.dart';
import '../create_account/onboarding_widgets.dart';
import 'profile_controller.dart' show ProfileEdit;
import '../../utils/app_colors.dart';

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
    return AlertDialog(
      title: const Text('Mes informations'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _firstName,
                      decoration: const InputDecoration(labelText: 'Prénom'),
                      textCapitalization: TextCapitalization.words,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _lastName,
                      decoration: const InputDecoration(labelText: 'Nom'),
                      textCapitalization: TextCapitalization.words,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              if (widget.initial.preferencesKnown) ...[
                const OnboardingLabel(text: 'Régime alimentaire'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final option in dietOptions)
                      DietChip(
                        option: option,
                        selected: _diet == option.value,
                        // Un second appui désélectionne : aucun régime.
                        onTap: () => setState(() => _diet =
                            _diet == option.value ? null : option.value),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                const OnboardingLabel(text: 'Allergies et intolérances'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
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
                  ],
                ),
              ] else
                const Text(
                  'Régime et allergies non chargés : '
                  'ils ne seront pas modifiés.',
                  style: TextStyle(fontSize: 13, color: AppColors.muted),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _save,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.green,
          ),
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}
