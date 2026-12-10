import 'package:flutter/material.dart';

import '../../services/ecodiet_api.dart';
import '../../services/review_service.dart';
import '../../widgets/profile_avatar.dart';
import '../home/home_controller.dart';
import '../profile/public_profile_editor.dart';

const _green = Color(0xFF2F6B3F);
const _dark = Color(0xFF1F2E1F);
const _star = Color(0xFFE0A526);

/// « 4,5 » : moyenne à la française.
String formatRating(double value) => value.toStringAsFixed(1).replaceAll('.', ',');

/// Étoiles pleines, demi et vides pour une moyenne de 0 à 5.
class RatingStars extends StatelessWidget {
  const RatingStars({super.key, required this.value, this.size = 18});

  final double value;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            value >= i - 0.25
                ? Icons.star_rounded
                : value >= i - 0.75
                    ? Icons.star_half_rounded
                    : Icons.star_outline_rounded,
            size: size,
            color: _star,
          ),
      ],
    );
  }
}

/// Avis d'une recette : moyenne, sa propre note, commentaires.
class RecipeReviewsSection extends StatefulWidget {
  const RecipeReviewsSection({
    super.key,
    required this.recetteId,
    this.authorId,
    this.desktop = false,
  });

  final String recetteId;

  /// Auteur de la recette : il ne la note pas, et peut supprimer les
  /// commentaires de sa page.
  final String? authorId;
  final bool desktop;

  @override
  State<RecipeReviewsSection> createState() => _RecipeReviewsSectionState();
}

class _RecipeReviewsSectionState extends State<RecipeReviewsSection> {
  final _api = EcoDietApi();
  final _input = TextEditingController();

  RatingSummary _summary = const RatingSummary();
  int? _myRating;
  List<RecipeComment> _comments = const [];
  Set<int> _reported = const {};
  bool _loading = true;
  bool _busy = false;
  String? _error;

  ReviewService? get _service => _api.reviews;
  String? get _me => _service?.userId;
  bool get _isMyRecipe => widget.authorId != null && widget.authorId == _me;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final service = _service;
    if (service == null) return;
    try {
      final results = await Future.wait([
        service.summary(widget.recetteId),
        service.myRating(widget.recetteId),
        service.comments(widget.recetteId),
      ]);
      final comments = results[2] as List<RecipeComment>;
      final reported = await service.myReports(comments.map((c) => c.id));
      if (!mounted) return;
      setState(() {
        _summary = results[0] as RatingSummary;
        _myRating = results[1] as int?;
        _comments = comments;
        _reported = reported;
        _loading = false;
        _error = null;
      });
    } on ReviewException catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.message;
        });
      }
    }
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  /// Les cartes affichent la moyenne : le catalogue en cache sera relu.
  /// Appelé avant l'écriture, pour qu'un rechargement déclenché par
  /// [ReviewService.changes] ne relise pas l'ancien cache.
  void _catalogChanged() {
    _api.invalidateCatalogCache();
    HomeController.invalidateCache();
  }

  Future<void> _rate(int value) async {
    final service = _service;
    if (service == null || _busy) return;
    if (_me == null) {
      _toast('Connecte-toi pour noter cette recette.');
      return;
    }
    // Toucher sa note actuelle la retire.
    final note = value == _myRating ? null : value;
    setState(() => _busy = true);
    try {
      _catalogChanged();
      await service.rate(widget.recetteId, note);
      final summary = await service.summary(widget.recetteId);
      if (!mounted) return;
      setState(() {
        _myRating = note;
        _summary = summary;
      });
    } on ReviewException catch (e) {
      if (mounted) _toast(e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _send() async {
    final service = _service;
    final text = _input.text.trim();
    if (service == null || _busy || text.isEmpty) return;
    final ok = await ensurePublicProfile(context,
        reason: 'Choisis un pseudo : il signera tes commentaires.');
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      _catalogChanged();
      await service.addComment(widget.recetteId, text);
      _input.clear();
      await _load();
    } on ReviewException catch (e) {
      if (mounted) _toast(e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(RecipeComment comment) async {
    final service = _service;
    if (service == null) return;
    final mine = comment.authorId == _me;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer le commentaire\u00a0?'),
        content: Text(mine
            ? 'Ton commentaire sera supprimé définitivement.'
            : 'Le commentaire de @${comment.authorPseudo} sera supprimé '
                'définitivement de ta recette.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Supprimer')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      _catalogChanged();
      await service.deleteComment(comment.id);
      await _load();
    } on ReviewException catch (e) {
      if (mounted) _toast(e.message);
    }
  }

  Future<void> _report(RecipeComment comment) async {
    final service = _service;
    if (service == null) return;
    final reason = await showDialog<ReportReason>(
      context: context,
      builder: (_) => _ReportDialog(pseudo: comment.authorPseudo),
    );
    if (reason == null || !mounted) return;
    try {
      await service.report(comment.id, reason);
      if (!mounted) return;
      setState(() => _reported = {..._reported, comment.id});
      _toast('Merci : le commentaire est signalé. '
          'Il est masqué après trois signalements.');
    } on ReviewException catch (e) {
      if (mounted) _toast(e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_service == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Avis',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: widget.desktop ? _green : _dark,
          ),
        ),
        const SizedBox(height: 10),
        if (_loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Center(
                child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2))),
          )
        else if (_error != null)
          Text(_error!, style: TextStyle(color: Colors.grey[700]))
        else ...[
          _averageRow(),
          const SizedBox(height: 8),
          _myRatingRow(),
          const SizedBox(height: 20),
          Text(
            'Commentaires (${_comments.where((c) => !c.hidden).length})',
            style: const TextStyle(
                fontSize: 15, fontWeight: FontWeight.w600, color: _dark),
          ),
          const SizedBox(height: 8),
          _composer(),
          const SizedBox(height: 8),
          if (_comments.isEmpty)
            Text('Aucun commentaire pour le moment.',
                style: TextStyle(color: Colors.grey[700]))
          else
            for (final c in _comments) _commentTile(c),
        ],
      ],
    );
  }

  Widget _averageRow() {
    final average = _summary.average;
    if (average == null) {
      return Text('Pas encore de note.',
          style: TextStyle(color: Colors.grey[700]));
    }
    final count = _summary.ratingCount;
    return Row(children: [
      RatingStars(value: average, size: 22),
      const SizedBox(width: 8),
      Text(formatRating(average),
          style: const TextStyle(
              fontSize: 16, fontWeight: FontWeight.bold, color: _dark)),
      const SizedBox(width: 6),
      Text('· $count note${count > 1 ? 's' : ''}',
          style: TextStyle(color: Colors.grey[700])),
    ]);
  }

  Widget _myRatingRow() {
    if (_isMyRecipe) {
      return Text(
        "C'est ta recette : les autres membres la notent et la commentent.",
        style: TextStyle(color: Colors.grey[700]),
      );
    }
    final rating = _myRating ?? 0;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(_me == null ? 'Noter :' : 'Ta note :',
            style: const TextStyle(color: _dark)),
        const SizedBox(width: 4),
        for (var i = 1; i <= 5; i++)
          IconButton(
            onPressed: _busy ? null : () => _rate(i),
            tooltip: i == _myRating
                ? 'Retirer ma note'
                : '$i étoile${i > 1 ? 's' : ''}',
            visualDensity: VisualDensity.compact,
            icon: Icon(
              i <= rating ? Icons.star_rounded : Icons.star_outline_rounded,
              color: _star,
              size: 28,
            ),
          ),
        if (_myRating != null)
          Text('touche ta note pour la retirer',
              style: TextStyle(fontSize: 12, color: Colors.grey[600])),
      ],
    );
  }

  Widget _composer() {
    if (_me == null) {
      return Row(children: [
        Expanded(
          child: Text('Connecte-toi pour noter et commenter.',
              style: TextStyle(color: Colors.grey[700])),
        ),
        TextButton(
          onPressed: () => Navigator.pushNamed(context, '/login'),
          child: const Text('Se connecter'),
        ),
      ]);
    }
    return TextField(
      controller: _input,
      minLines: 1,
      maxLines: 5,
      maxLength: maxCommentLength,
      textInputAction: TextInputAction.newline,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        hintText: 'Ajoute un commentaire…',
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        suffixIcon: IconButton(
          tooltip: 'Publier le commentaire',
          onPressed: _busy || _input.text.trim().isEmpty ? null : _send,
          icon: _busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : Icon(Icons.send_rounded,
                  color: _input.text.trim().isEmpty
                      ? Colors.grey[400]
                      : _green),
        ),
      ),
    );
  }

  Widget _commentTile(RecipeComment c) {
    final mine = c.authorId == _me;
    final canDelete = mine || _isMyRecipe;
    final canReport = _me != null && !mine;
    final reported = _reported.contains(c.id);
    void openProfile() =>
        Navigator.pushNamed(context, '/user', arguments: {'id': c.authorId});
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: openProfile,
            customBorder: const CircleBorder(),
            child: ProfileAvatar(
                pseudo: c.authorPseudo, photo: c.authorPhoto, radius: 16),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  children: [
                    InkWell(
                      onTap: openProfile,
                      child: Text('@${c.authorPseudo}',
                          style: const TextStyle(
                              fontWeight: FontWeight.w600, color: _green)),
                    ),
                    Text(relativeDate(c.createdAt),
                        style:
                            TextStyle(fontSize: 12, color: Colors.grey[600])),
                  ],
                ),
                const SizedBox(height: 2),
                Text(c.text,
                    style: const TextStyle(
                        fontSize: 14, height: 1.35, color: _dark)),
                if (c.hidden)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'Masqué après plusieurs signalements : toi seul le vois.',
                      style: TextStyle(
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                          color: Colors.red[800]),
                    ),
                  ),
              ],
            ),
          ),
          if (canDelete || canReport)
            PopupMenuButton<String>(
              tooltip: 'Options du commentaire',
              icon: Icon(Icons.more_vert, size: 20, color: Colors.grey[700]),
              onSelected: (action) =>
                  action == 'supprimer' ? _delete(c) : _report(c),
              itemBuilder: (_) => [
                if (canDelete)
                  const PopupMenuItem(
                      value: 'supprimer', child: Text('Supprimer')),
                if (canReport)
                  PopupMenuItem(
                    value: 'signaler',
                    enabled: !reported,
                    child: Text(reported ? 'Déjà signalé' : 'Signaler'),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Choix du motif d'un signalement.
class _ReportDialog extends StatefulWidget {
  const _ReportDialog({required this.pseudo});
  final String pseudo;

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  ReportReason? _reason;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Signaler ce commentaire'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Pourquoi signales-tu le commentaire de @${widget.pseudo} ?'),
          const SizedBox(height: 8),
          RadioGroup<ReportReason>(
            groupValue: _reason,
            onChanged: (r) => setState(() => _reason = r),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final r in ReportReason.values)
                  RadioListTile<ReportReason>(
                    value: r,
                    title: Text(r.label),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler')),
        FilledButton(
          onPressed:
              _reason == null ? null : () => Navigator.pop(context, _reason),
          child: const Text('Signaler'),
        ),
      ],
    );
  }
}
