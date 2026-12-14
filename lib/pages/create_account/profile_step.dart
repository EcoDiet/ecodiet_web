import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../../widgets/account/account_choices.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_text_field.dart';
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
        Text(
            'Ces informations nous permettent de personnaliser tes '
            'recettes.',
            style: AppTextStyles.detail),
        const SizedBox(height: AppSpacing.l),
        Text('Genre', style: AppTextStyles.label),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.s,
          runSpacing: AppSpacing.s,
          children: [
            for (final (label, icon, value) in const [
              ('Homme', Icons.male_outlined, 'male'),
              ('Femme', Icons.female_outlined, 'female'),
              ('Autre', Icons.person_outline, 'other'),
            ])
              GenderChip(
                label: label,
                icon: icon,
                selected: gender == value,
                onTap: () => onGender(value),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.l),
        ExcludeSemantics(
            child: Text('Date de naissance', style: AppTextStyles.label)),
        const SizedBox(height: AppSpacing.xs),
        _BirthDateField(date: birthDate, onTap: onPickBirthDate),
        const SizedBox(height: AppSpacing.l),
        Row(
          // Un libellé sur deux lignes ne décale pas les champs.
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: AppTextField(
                controller: heightField,
                label: 'Taille (cm)',
                hint: 'Ex : 170',
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              ),
            ),
            const SizedBox(width: AppSpacing.m),
            Expanded(
                child: _weight('Poids actuel (kg)', 'Ex : 68', weightField)),
          ],
        ),
        const SizedBox(height: AppSpacing.l),
        _weight('Poids cible (kg)', 'Ex : 65', targetWeightField),
        const SizedBox(height: AppSpacing.xl),
        AppButton.primary(label: 'Continuer', onPressed: onContinue),
      ],
    );
  }

  static Widget _weight(
          String label, String hint, TextEditingController field) =>
      AppTextField(
        controller: field,
        label: label,
        hint: hint,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
      );
}

/// Date choisie, ou « JJ/MM/AAAA » ; un appui ouvre le calendrier.
class _BirthDateField extends StatelessWidget {
  const _BirthDateField({required this.date, required this.onTap});

  final DateTime? date;
  final VoidCallback onTap;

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
      child: Material(
        color: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: AppRadius.field,
          side: BorderSide(color: AppColors.fieldBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ExcludeSemantics(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppSizes.field),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: AppSpacing.s),
                child: Row(
                  children: [
                    const Icon(Icons.calendar_today_outlined,
                        size: AppSizes.smallIcon, color: AppColors.muted),
                    const SizedBox(width: AppSpacing.s),
                    Expanded(
                      child: Text(
                        label ?? 'JJ/MM/AAAA',
                        style: label != null
                            ? AppTextStyles.body
                            : AppTextStyles.body
                                .copyWith(color: AppColors.muted),
                      ),
                    ),
                    const Icon(Icons.keyboard_arrow_down_rounded,
                        size: AppSizes.icon, color: AppColors.muted),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
