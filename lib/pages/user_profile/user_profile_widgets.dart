import 'package:flutter/material.dart';

import '../../models/public_profile.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../../utils/text_labels.dart' show countLabel;
import '../../widgets/account/open_user_profile.dart';
import '../../widgets/account/profile_avatar.dart';
import '../../widgets/app_card.dart';

/// Haut de la page : bandeau vert, photo qui le chevauche, pseudo, bio et
/// compteurs. [action] (« S'abonner ») est à côté de la photo s'il y a la
/// place, et dessous sinon.
class UserProfileHeader extends StatelessWidget {
  const UserProfileHeader({
    super.key,
    required this.profile,
    required this.action,
    required this.onShowFollowers,
    required this.onShowFollowing,
  });

  final PublicProfile profile;
  final Widget action;
  final VoidCallback onShowFollowers;
  final VoidCallback onShowFollowing;

  /// Hauteur du bandeau, et part recouverte par la photo.
  static const double _bandHeight = 88;
  static const double _overlap = 32;

  /// En dessous, le bouton passe sous les compteurs.
  static const double _wideCard = 560;

  /// Au-delà, les lignes de la bio se liraient mal.
  static const double _bioWidth = 620;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: Stack(
        children: [
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: _bandHeight,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [AppColors.darkGreen, AppColors.green],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.l,
                _bandHeight - _overlap, AppSpacing.l, AppSpacing.l),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= _wideCard;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [_avatar(), if (wide) action],
                    ),
                    const SizedBox(height: AppSpacing.m),
                    ..._identity(),
                    const SizedBox(height: AppSpacing.s),
                    _counts(),
                    if (!wide) ...[
                      const SizedBox(height: AppSpacing.m),
                      action,
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// Photo cerclée de blanc. Répète le pseudo : inutile aux lecteurs d'écran.
  Widget _avatar() {
    return ExcludeSemantics(
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.xs),
        decoration:
            const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
        child: ProfileAvatar(
            pseudo: profile.pseudo, photo: profile.photo, radius: 40),
      ),
    );
  }

  List<Widget> _identity() {
    return [
      Row(
        children: [
          Flexible(
            child: Semantics(
              header: true,
              child: Text('@${profile.pseudo}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.largeTitle),
            ),
          ),
          if (profile.official) ...[
            const SizedBox(width: AppSpacing.s),
            const OfficialBadge(size: AppSizes.icon),
          ],
        ],
      ),
      if (profile.official)
        Text("Compte officiel d'EcoDiet",
            style: AppTextStyles.label.copyWith(color: AppColors.green)),
      if (profile.bio.isNotEmpty) ...[
        const SizedBox(height: AppSpacing.s),
        Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _bioWidth),
            child: Text(profile.bio, style: AppTextStyles.body),
          ),
        ),
      ],
    ];
  }

  Widget _counts() {
    return Wrap(
      spacing: AppSpacing.l,
      children: [
        _Count(count: profile.recipeCount, word: 'recette'),
        _Count(
            count: profile.followerCount,
            word: 'abonné',
            onTap: onShowFollowers),
        _Count(
            count: profile.followingCount,
            word: 'abonnement',
            onTap: onShowFollowing),
      ],
    );
  }
}

/// « 2 abonnés » ; ouvre la liste si [onTap] est donné.
class _Count extends StatelessWidget {
  const _Count({required this.count, required this.word, this.onTap});

  final int count;
  final String word;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final label = countLabel(count, word);
    return Semantics(
      button: onTap != null,
      child: InkWell(
        borderRadius: AppRadius.bar,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSizes.touchTarget),
          child: Align(
            widthFactor: 1,
            heightFactor: 1,
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: '$count', style: AppTextStyles.bodyStrong),
                TextSpan(
                    text: label.substring('$count'.length),
                    style: AppTextStyles.body.copyWith(color: AppColors.muted)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Contenu du panneau « Abonnés » ou « Abonnements ».
class ProfileList extends StatelessWidget {
  const ProfileList({super.key, required this.load, required this.emptyText});

  final Future<List<PublicProfile>> load;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<PublicProfile>>(
      future: load,
      builder: (context, snapshot) {
        if (snapshot.hasError) return _message('${snapshot.error}');
        final list = snapshot.data;
        if (list == null) {
          return const Padding(
            padding: EdgeInsets.all(AppSpacing.xl),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (list.isEmpty) return _message(emptyText);
        // Construite au fil du défilement : une longue liste ne charge pas
        // toutes ses photos d'un coup.
        return ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.6),
          child: ListView.builder(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            itemCount: list.length,
            itemBuilder: (context, i) => _row(context, list[i]),
          ),
        );
      },
    );
  }

  Widget _message(String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.l),
        child: Text(text, style: AppTextStyles.body),
      );

  Widget _row(BuildContext context, PublicProfile profile) {
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          borderRadius: AppRadius.field,
          onTap: () {
            Navigator.pop(context);
            openUserProfile(context, profile.userId);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.s),
            child: Row(
              children: [
                ExcludeSemantics(
                  child: ProfileAvatar(
                      pseudo: profile.pseudo, photo: profile.photo),
                ),
                const SizedBox(width: AppSpacing.m),
                Expanded(
                  child: Text('@${profile.pseudo}',
                      style: AppTextStyles.bodyStrong),
                ),
                const Icon(Icons.chevron_right,
                    size: AppSizes.icon, color: AppColors.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
