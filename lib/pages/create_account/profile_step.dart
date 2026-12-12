import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../utils/app_colors.dart';
import 'onboarding_widgets.dart';

/// Étape 2 : genre, date de naissance, taille et poids ; tout est facultatif.
class ProfileStep extends StatelessWidget {
  final String? gender;
  final DateTime? birthDate;
  final TextEditingController heightField;
  final TextEditingController weightField;
  final TextEditingController targetWeightField;
  final ValueChanged<String> onGender;
  final VoidCallback onPickBirthDate;
  final VoidCallback onContinue;

  const ProfileStep({
    super.key,
    required this.gender,
    required this.birthDate,
    required this.heightField,
    required this.weightField,
    required this.targetWeightField,
    required this.onGender,
    required this.onPickBirthDate,
    required this.onContinue,
  });

  @override
  Widget build(BuildContext context) {
    return OnboardingStepBody(
      children: [
        const OnboardingIntro(
            text: 'Ces informations nous permettent de personnaliser tes '
                'recettes.'),
        const SizedBox(height: 20),
        const OnboardingLabel(text: 'Genre'),
        Row(
          children: [
            _genderChip('Homme', Icons.male_outlined, 'male'),
            const SizedBox(width: 8),
            _genderChip('Femme', Icons.female_outlined, 'female'),
            const SizedBox(width: 8),
            _genderChip('Autre', Icons.person_outline, 'other'),
          ],
        ),
        const SizedBox(height: 16),
        const OnboardingLabel(text: 'Date de naissance'),
        _BirthDateField(date: birthDate, onTap: onPickBirthDate),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const OnboardingLabel(text: 'Taille (cm)'),
                  TextField(
                    controller: heightField,
                    decoration: onboardingFieldDecoration('Ex : 170'),
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const OnboardingLabel(text: 'Poids actuel (kg)'),
                  _weightField(weightField, 'Ex : 68'),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        const OnboardingLabel(text: 'Poids cible (kg)'),
        _weightField(targetWeightField, 'Ex : 65'),
        const SizedBox(height: 28),
        OnboardingPrimaryButton(label: 'Continuer', onPressed: onContinue),
      ],
    );
  }

  Widget _genderChip(String label, IconData icon, String value) => GenderChip(
        label: label,
        icon: icon,
        selected: gender == value,
        onTap: () => onGender(value),
      );

  static Widget _weightField(TextEditingController field, String hint) =>
      TextField(
        controller: field,
        decoration: onboardingFieldDecoration(hint),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
      );
}

/// Date choisie, ou « JJ/MM/AAAA » ; un appui ouvre le calendrier.
class _BirthDateField extends StatelessWidget {
  final DateTime? date;
  final VoidCallback onTap;

  const _BirthDateField({required this.date, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final label = switch (date) {
      final date? => '${date.day.toString().padLeft(2, '0')}/'
          '${date.month.toString().padLeft(2, '0')}/${date.year}',
      null => null,
    };
    return Semantics(
      label: label != null
          ? 'Date de naissance : $label'
          : 'Date de naissance, sélectionner une date',
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          height: 50,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: Row(
            children: [
              Icon(Icons.calendar_today_outlined,
                  size: 18, color: Colors.grey[700]),
              const SizedBox(width: 10),
              Text(
                label ?? 'JJ/MM/AAAA',
                style: TextStyle(
                  fontSize: 14,
                  color: label != null ? AppColors.text : Colors.grey[400],
                ),
              ),
              const Spacer(),
              Icon(Icons.keyboard_arrow_down, color: Colors.grey[400]),
            ],
          ),
        ),
      ),
    );
  }
}
