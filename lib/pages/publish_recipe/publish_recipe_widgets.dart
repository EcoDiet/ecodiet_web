import 'package:flutter/material.dart';

import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_pill.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/choice_widgets.dart';

// Briques du formulaire « Nouvelle recette » : titre de page, champs,
// pastilles et étapes. Affichage seul.

/// Contenu centré, à la même largeur du titre à la barre du bas.
class PublishContentWidth extends StatelessWidget {
  const PublishContentWidth({
    super.key,
    required this.horizontalPadding,
    required this.child,
  });

  final double horizontalPadding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 1100 + 2 * horizontalPadding),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
          child: child,
        ),
      ),
    );
  }
}

class PublishHeader extends StatelessWidget {
  const PublishHeader({super.key, required this.onBack});

  /// `null` : pas de page précédente, donc pas de flèche.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.m),
      child: Row(
        children: [
          if (onBack case final onBack?) ...[
            AppBackButton(onPressed: onBack),
            const SizedBox(width: AppSpacing.s),
          ],
          Flexible(
            child: Semantics(
              header: true,
              child: Text('Nouvelle recette',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.largeTitle),
            ),
          ),
        ],
      ),
    );
  }
}

/// Nom d'un champ, avec une aide facultative dessous.
class PublishFieldLabel extends StatelessWidget {
  const PublishFieldLabel(this.text, {super.key, this.hint});

  final String text;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.s),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text, style: AppTextStyles.label),
          if (hint case final hint?) Text(hint, style: AppTextStyles.detail),
        ],
      ),
    );
  }
}

/// − 4 + : le nombre reste modifiable au clavier.
class PortionsStepper extends StatelessWidget {
  const PortionsStepper({
    super.key,
    required this.field,
    required this.fewer,
    required this.more,
    required this.onSet,
    required this.onTyped,
  });

  final TextEditingController field;

  /// Valeurs des boutons « − » et « + » ; `null` : bouton inactif.
  final int? fewer;
  final int? more;
  final ValueChanged<int> onSet;
  final VoidCallback onTyped;

  @override
  Widget build(BuildContext context) {
    // Pas de hauteur fixe : comme le champ « Durée », la hauteur vient du
    // texte, pour que les deux restent alignés même agrandis.
    return Container(
      constraints: const BoxConstraints(minHeight: AppSizes.field),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.fromBorderSide(AppBorders.field.borderSide),
        borderRadius: AppRadius.field,
      ),
      child: Row(
        children: [
          _button(Icons.remove_rounded, 'Une portion de moins', fewer),
          Expanded(
            child: Semantics(
              label: 'Portions',
              child: TextField(
                controller: field,
                textAlign: TextAlign.center,
                keyboardType: TextInputType.number,
                onChanged: (_) => onTyped(),
                style: AppTextStyles.bodyStrong,
                // 11 + 1 px de bordure = les 12 px du champ « Durée ».
                decoration: const InputDecoration(
                  isDense: true,
                  // Comme les autres champs, même sur ordinateur.
                  visualDensity: VisualDensity.standard,
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(vertical: 11),
                ),
              ),
            ),
          ),
          _button(Icons.add_rounded, 'Une portion de plus', more),
        ],
      ),
    );
  }

  Widget _button(IconData icon, String tooltip, int? value) => AppIconButton(
        icon: icon,
        tooltip: tooltip,
        color: AppColors.green,
        onPressed: value == null ? null : () => onSet(value),
      );
}

/// Pastilles à cocher ; [onToggle] décide si un ou plusieurs choix restent.
class PublishChoices extends StatelessWidget {
  const PublishChoices({
    super.key,
    required this.choices,
    required this.selected,
    required this.onToggle,
  });

  /// Identifiant et libellé de chaque choix.
  final List<(int, String)> choices;
  final Set<int> selected;
  final ValueChanged<int> onToggle;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.s,
      runSpacing: AppSpacing.s,
      children: [
        for (final (id, label) in choices)
          ToggleChip(
            label: label,
            selected: selected.contains(id),
            onTap: () => onToggle(id),
          ),
      ],
    );
  }
}

/// Une étape numérotée.
class StepRow extends StatelessWidget {
  const StepRow({
    super.key,
    required this.number,
    required this.field,
    required this.onTyped,
    required this.onRemove,
  });

  /// À partir de 1.
  final int number;
  final TextEditingController field;
  final VoidCallback onTyped;

  /// `null` pour la dernière étape restante, qu'on ne peut pas retirer.
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.m),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.m),
            // Place de deux chiffres : les champs restent alignés.
            child: SizedBox(
              width: MediaQuery.textScalerOf(context).scale(18) + 20,
              child: Align(
                alignment: Alignment.centerLeft,
                child: AppPill.strong(label: '$number'),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.s),
          Expanded(
            child: Semantics(
              label: 'Étape $number',
              child: TextField(
                controller: field,
                minLines: 2,
                maxLines: 6,
                maxLength: 1000,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => onTyped(),
                style: AppTextStyles.body,
                decoration: appFieldDecoration(
                    counter: false,
                    hint: number == 1
                        ? 'Ex. Rincer les lentilles, puis…'
                        : 'Étape $number'),
              ),
            ),
          ),
          AppIconButton(
            icon: Icons.close_rounded,
            tooltip: 'Retirer cette étape',
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}

/// « + Ajouter un ingrédient », « + Ajouter une étape ».
class AddRowButton extends StatelessWidget {
  const AddRowButton({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: AppButton.quiet(
          label: label, icon: Icons.add_rounded, onPressed: onPressed),
    );
  }
}
