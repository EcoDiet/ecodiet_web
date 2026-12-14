import 'package:flutter/material.dart';

import '../../models/public_profile.dart';
import '../../services/ecodiet_api.dart';
import '../../services/social_service.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_style.dart';
import '../../utils/text_labels.dart' show countLabel;
import '../../widgets/account/open_user_profile.dart';
import '../../widgets/account/profile_avatar.dart';
import '../../widgets/account/public_profile_editor.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_card.dart';
import '../../widgets/app_empty_state.dart';

/// Profil public sur sa page profil : pseudo, photo, bio et compteurs, ou
/// l'invitation à choisir un pseudo. N'apparaît pas sans compte Supabase.
class PublicProfileCard extends StatefulWidget {
  const PublicProfileCard({super.key});

  @override
  State<PublicProfileCard> createState() => _PublicProfileCardState();
}

class _PublicProfileCardState extends State<PublicProfileCard> {
  final _social = EcoDietApi().social;
  PublicProfile? _profile;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    SocialService.changes.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    SocialService.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final social = _social;
    if (social == null) return;
    try {
      final profile = await social.myProfile();
      if (mounted) {
        setState(() {
          _profile = profile;
          _loading = false;
          _error = null;
        });
      }
    } on SocialException catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.message;
        });
      }
    }
  }

  void _retry() {
    setState(() {
      _loading = true;
      _error = null;
    });
    _load();
  }

  Future<void> _edit() => showPublicProfileEditor(context, current: _profile);

  @override
  Widget build(BuildContext context) {
    if (_social == null) return const SizedBox.shrink();
    if (_error case final error?) {
      return AppEmptyState(
          icon: Icons.cloud_off_rounded, title: error, onRetry: _retry);
    }
    final profile = _profile;
    return SizedBox(
      width: double.infinity,
      child: AppCard(
        child: _loading
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.s),
                  child: CircularProgressIndicator(),
                ),
              )
            : profile == null
                ? _invitation()
                : _summary(profile),
      ),
    );
  }

  Widget _invitation() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Ton profil public', style: AppTextStyles.sectionTitle),
        const SizedBox(height: AppSpacing.xs),
        Text(
            'Choisis un pseudo pour publier tes recettes, être suivi et suivre d\'autres membres.',
            style: AppTextStyles.body),
        const SizedBox(height: AppSpacing.l),
        AppButton.primary(label: 'Choisir mon pseudo', onPressed: _edit),
      ],
    );
  }

  Widget _summary(PublicProfile p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            ProfileAvatar(pseudo: p.pseudo, photo: p.photo, radius: 32),
            const SizedBox(width: AppSpacing.l),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('@${p.pseudo}',
                      style: AppTextStyles.sectionTitle
                          .copyWith(color: AppColors.green)),
                  Text(
                    '${countLabel(p.recipeCount, 'recette')} · '
                    '${countLabel(p.followerCount, 'abonné')} · '
                    '${countLabel(p.followingCount, 'abonnement')}',
                    style: AppTextStyles.detail,
                  ),
                ],
              ),
            ),
          ],
        ),
        if (p.bio.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.m),
          Text(p.bio,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.body),
        ],
        const SizedBox(height: AppSpacing.m),
        Wrap(
          spacing: AppSpacing.s,
          runSpacing: AppSpacing.s,
          children: [
            AppButton.secondary(
                label: 'Modifier mon profil',
                icon: Icons.edit_outlined,
                onPressed: _edit),
            AppButton.quiet(
              label: 'Voir mon profil public',
              onPressed: () => openUserProfile(context, p.userId),
            ),
          ],
        ),
      ],
    );
  }
}
