import 'package:flutter/material.dart';

import '../../services/ecodiet_api.dart';
import '../../services/social_service.dart';
import '../../widgets/profile_avatar.dart';
import 'public_profile_editor.dart';
import '../../utils/app_colors.dart';

const _green = AppColors.green;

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

  Future<void> _edit() => showPublicProfileEditor(context, current: _profile);

  @override
  Widget build(BuildContext context) {
    if (_social == null) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: _loading
          ? const Center(
              child: Padding(
              padding: EdgeInsets.all(8),
              child: CircularProgressIndicator(),
            ))
          : _error != null
              ? Text(_error!, style: TextStyle(color: Colors.grey[700]))
              : _profile == null
                  ? _invitation()
                  : _summary(_profile!),
    );
  }

  Widget _invitation() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.alternate_email_rounded, color: _green, size: 32),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Ton profil public',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  SizedBox(height: 4),
                  Text(
                      'Choisis un pseudo pour publier tes recettes, être suivi et suivre d\'autres membres.'),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _green),
            onPressed: _edit,
            child: const Text('Choisir mon pseudo'),
          ),
        ),
      ],
    );
  }

  Widget _summary(PublicProfile p) {
    String plural(int n, String word) => '$n $word${n > 1 ? 's' : ''}';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ProfileAvatar(pseudo: p.pseudo, photo: p.photo, radius: 32),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('@${p.pseudo}',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 17,
                      color: _green)),
              const SizedBox(height: 2),
              Text(
                '${plural(p.recipeCount, 'recette')} · '
                '${plural(p.followerCount, 'abonné')} · '
                '${plural(p.followingCount, 'abonnement')}',
                style: TextStyle(fontSize: 13, color: Colors.grey[700]),
              ),
              if (p.bio.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(p.bio, maxLines: 3, overflow: TextOverflow.ellipsis),
              ],
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  OutlinedButton.icon(
                    onPressed: _edit,
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('Modifier mon profil'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pushNamed(context, '/user',
                        arguments: {'id': p.userId}),
                    child: const Text('Voir mon profil public'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
