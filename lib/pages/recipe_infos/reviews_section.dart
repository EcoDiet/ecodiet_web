import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/review.dart';
import '../../services/review_service.dart';
import '../../utils/app_style.dart';
import '../../widgets/account/public_profile_editor.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_empty_state.dart';
import '../../widgets/app_list_card.dart';
import '../../widgets/app_message.dart';
import '../../widgets/app_message_field.dart';
import '../../widgets/section_title.dart';
import 'review_dialogs.dart';
import 'review_widgets.dart';
import 'reviews_controller.dart';

/// Avis d'une recette : moyenne, sa propre note, commentaires. Rien si l'app
/// n'a pas de service d'avis.
class RecipeReviewsSection extends StatefulWidget {
  const RecipeReviewsSection(
      {super.key, required this.recipeId, this.authorId});

  final String recipeId;
  final String? authorId;

  @override
  State<RecipeReviewsSection> createState() => _RecipeReviewsSectionState();
}

class _RecipeReviewsSectionState extends State<RecipeReviewsSection> {
  late final _c =
      ReviewsController(recipeId: widget.recipeId, authorId: widget.authorId);
  final _input = TextEditingController();

  @override
  void initState() {
    super.initState();
    _c.load();
  }

  /// Appelé aussi quand la fiche revient à l'écran, après « Se connecter ».
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ModalRoute.isCurrentOf(context) ?? true) {
      unawaited(_c.refreshAccount());
    }
  }

  @override
  void dispose() {
    _c.dispose();
    _input.dispose();
    super.dispose();
  }

  void _say(String message) {
    if (mounted) showAppMessage(context, message);
  }

  Future<void> _rate(int value) async {
    final error = await _c.rate(value);
    if (error != null) _say(error);
  }

  Future<void> _send() async {
    final ready = await ensurePublicProfile(context,
        reason: 'Choisis un pseudo : il signera tes commentaires.');
    // Relu ici : un second appui a pu envoyer le texte entre-temps.
    final text = _input.text.trim();
    if (!ready || !mounted || _c.isBusy || text.isEmpty) return;
    final error = await _c.comment(text, onSent: () {
      if (mounted) _input.clear();
    });
    if (error != null) _say(error);
  }

  Future<void> _delete(RecipeComment comment) async {
    final confirmed =
        await confirmDeleteComment(context, comment, mine: _c.isMine(comment));
    if (!confirmed || !mounted) return;
    final error = await _c.delete(comment);
    if (error != null) _say(error);
  }

  Future<void> _report(RecipeComment comment) async {
    final reason = await askReportReason(context, comment);
    if (reason == null || !mounted) return;
    final error = await _c.report(comment, reason);
    _say(error ??
        'Merci : le commentaire est signalé. '
            'Il est masqué après trois signalements.');
  }

  @override
  Widget build(BuildContext context) {
    if (!_c.isAvailable) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.m,
        children: [
          const SectionTitle('Avis'),
          if (_c.isLoading)
            const Center(child: CircularProgressIndicator())
          else if (_c.error case final error?)
            AppEmptyState(
                icon: Icons.cloud_off_rounded, title: error, onRetry: _c.retry)
          else ...[
            RatingCard(
              summary: _c.summary,
              myRating: _c.myRating,
              isLoggedIn: _c.isLoggedIn,
              isMyRecipe: _c.isMyRecipe,
              onRate: _c.isBusy ? null : _rate,
            ),
            ..._comments(),
          ],
        ],
      ),
    );
  }

  List<Widget> _comments() {
    return [
      SectionTitle('Commentaires (${_c.visibleCommentCount})'),
      if (_c.isLoggedIn)
        AppMessageField(
          controller: _input,
          hint: 'Ajoute un commentaire…',
          sendTooltip: 'Publier le commentaire',
          maxLength: maxCommentLength,
          busy: _c.isBusy,
          onSend: _send,
        )
      else
        Row(
          children: [
            Expanded(
              child: Text('Connecte-toi pour noter et commenter.',
                  style: AppTextStyles.body),
            ),
            AppButton.quiet(
              label: 'Se connecter',
              onPressed: () => Navigator.pushNamed(context, '/login'),
            ),
          ],
        ),
      if (_c.comments.isEmpty)
        Text('Aucun commentaire pour le moment.', style: AppTextStyles.detail)
      else
        AppListCard(children: [
          for (final comment in _c.comments)
            CommentTile(
              comment: comment,
              isReported: _c.isReported(comment),
              onDelete: _c.canDelete(comment) ? () => _delete(comment) : null,
              onReport: _c.canReport(comment) ? () => _report(comment) : null,
            ),
        ]),
    ];
  }
}
