import 'package:flutter/material.dart';

import '../../utils/app_colors.dart';
import '../../widgets/choice_widgets.dart';

// Briques du formulaire « Nouvelle recette » : titre de page, sections,
// champs, pastilles et étapes. Affichage seul.

/// Trait entre deux sections et au-dessus de la barre du bas.
const publishLineColor = Color(0xFFECE4D3);

/// Cartes blanches de la page : aperçu, scores et formulaire.
final publishCardDecoration = BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(14),
  border: Border.all(color: const Color(0xFFE2D8C4)),
);

/// Aspect commun des champs de texte.
InputDecoration publishFieldDecoration({String? hint, String? suffix}) =>
    InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: Colors.grey[400], fontSize: 14),
      suffixText: suffix,
      isDense: true,
      filled: true,
      fillColor: Colors.white,
      hoverColor: const Color(0xFFFBF8F2),
      counterText: '',
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.beigeBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AppColors.green, width: 1.5),
      ),
    );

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
      padding: const EdgeInsets.only(top: 10, bottom: 12),
      child: Row(
        children: [
          if (onBack != null)
            IconButton(
              tooltip: 'Retour',
              icon: const Icon(Icons.arrow_back_rounded,
                  color: AppColors.mutedOlive),
              onPressed: onBack,
            ),
          const SizedBox(width: 4),
          const Flexible(
            child: Text(
              'Nouvelle recette',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: AppColors.text,
                letterSpacing: -0.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// La carte du formulaire, en sections séparées par un trait.
class PublishFormCard extends StatelessWidget {
  const PublishFormCard({super.key, required this.sections});

  /// Contenu de chaque section, de haut en bas.
  final List<List<Widget>> sections;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: publishCardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, section) in sections.indexed) ...[
            if (i > 0) const Divider(height: 1, color: publishLineColor),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: section,
              ),
            ),
          ],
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
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.mutedOlive,
            ),
          ),
          if (hint != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(hint!,
                  style: TextStyle(fontSize: 12, color: Colors.grey[600])),
            ),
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
    // texte, pour que les deux restent alignés quelle que soit la police.
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.beigeBorder),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          _button(Icons.remove_rounded, 'Une portion de moins', fewer),
          Expanded(
            child: TextField(
              controller: field,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              onChanged: (_) => onTyped(),
              style: const TextStyle(fontWeight: FontWeight.w600),
              // 11 + 1 px de bordure = les 12 px du champ « Durée ».
              decoration: const InputDecoration(
                isDense: true,
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(vertical: 11),
              ),
            ),
          ),
          _button(Icons.add_rounded, 'Une portion de plus', more),
        ],
      ),
    );
  }

  Widget _button(IconData icon, String tooltip, int? value) => IconButton(
        tooltip: tooltip,
        visualDensity: VisualDensity.compact,
        icon: Icon(icon, size: 18),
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
      spacing: 6,
      runSpacing: 6,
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
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 10),
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
                color: AppColors.green, shape: BoxShape.circle),
            child: Text(
              '$number',
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: field,
              minLines: 2,
              maxLines: 6,
              maxLength: 1000,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => onTyped(),
              decoration: publishFieldDecoration(
                  hint: number == 1
                      ? 'Ex. Rincer les lentilles, puis…'
                      : 'Étape $number'),
            ),
          ),
          IconButton(
            tooltip: 'Retirer cette étape',
            icon: const Icon(Icons.close_rounded, size: 18),
            color: AppColors.mutedOlive,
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
      child: TextButton.icon(
        onPressed: onPressed,
        style: TextButton.styleFrom(foregroundColor: AppColors.green),
        icon: const Icon(Icons.add_rounded, size: 18),
        label: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      ),
    );
  }
}
