import 'package:flutter/material.dart';

import '../../models/home_models.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_card.dart';
import '../../widgets/cover_network_image.dart';

/// Carte d'un quiz : son image ou son icône, son titre et « Jouer ».
class QuizCard extends StatelessWidget {
  const QuizCard({super.key, required this.quiz});

  final QuizPreview quiz;

  @override
  Widget build(BuildContext context) {
    void open() => Navigator.pushNamed(context, '/quiz', arguments: {
          'id': quiz.id,
          'title': quiz.title,
          'description': quiz.description,
        });
    return Semantics(
      label: 'Quiz : ${quiz.title}',
      button: true,
      child: AppCard(
        padding: const EdgeInsets.all(AppSpacing.m),
        onTap: open,
        child: Row(
          children: [
            ClipRRect(
              borderRadius: AppRadius.field,
              child: SizedBox.square(dimension: 56, child: _picture()),
            ),
            const SizedBox(width: AppSpacing.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(quiz.title, style: AppTextStyles.bodyStrong),
                  Text(
                    quiz.description,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.detail,
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.m),
            // La carte entière ouvre déjà le quiz : un seul bouton pour les
            // lecteurs d'écran et le clavier.
            ExcludeFocus(
                child: ExcludeSemantics(
                    child: AppButton.primary(label: 'Jouer', onPressed: open))),
          ],
        ),
      ),
    );
  }

  Widget _picture() => switch (quiz.imageUrl) {
        null => ColoredBox(
            color: AppColors.greenTint,
            child: Icon(quiz.icon, size: 28, color: AppColors.green),
          ),
        final url => CoverNetworkImage(imageUrl: url),
      };
}
