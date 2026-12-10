import 'package:flutter/material.dart';

import '../models/recette.dart';
import '../services/ecodiet_api.dart';
import '../services/social_service.dart';
import '../widgets/cover_network_image.dart';
import '../widgets/profile_avatar.dart';
import 'profile/public_profile_editor.dart';

const _green = Color(0xFF2F6B3F);
const _background = Color(0xFFF5ECD9);

/// Profil public d'un membre : photo, pseudo, bio, compteurs, ses recettes,
/// et le bouton « S'abonner ».
class UserProfilePage extends StatefulWidget {
  const UserProfilePage({super.key, required this.userId});

  final String? userId;

  @override
  State<UserProfilePage> createState() => _UserProfilePageState();
}

class _UserProfilePageState extends State<UserProfilePage> {
  final _api = EcoDietApi();
  PublicProfile? _profile;
  List<RecettePreview> _recipes = const [];
  bool _following = false;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  bool get _isMe =>
      widget.userId != null && widget.userId == _api.supabaseUserId;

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
    final social = _api.social;
    final id = widget.userId;
    if (social == null || id == null) {
      setState(() {
        _loading = false;
        _error = social == null
            ? 'Connecte-toi pour voir les profils.'
            : 'Profil introuvable.';
      });
      return;
    }
    try {
      final results = await Future.wait([
        social.profileById(id),
        _api.getRecipesByAuthor(id),
        if (!_isMe) social.isFollowing(id),
      ]);
      if (!mounted) return;
      setState(() {
        _profile = results[0] as PublicProfile?;
        _recipes = results[1] as List<RecettePreview>;
        _following = !_isMe && results[2] as bool;
        _loading = false;
        _error = _profile == null
            ? "Ce membre n'a pas encore de profil public."
            : null;
      });
    } on SocialException catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Profil indisponible : vérifie ta connexion.';
        });
      }
    }
  }

  Future<void> _toggleFollow() async {
    final social = _api.social;
    final profile = _profile;
    if (social == null || profile == null) return;
    if (!_following &&
        !await ensurePublicProfile(context,
            reason: "Pour t'abonner, choisis d'abord ton pseudo : "
                "c'est lui que verra @${profile.pseudo}.")) {
      return;
    }
    setState(() => _busy = true);
    try {
      if (_following) {
        await social.unfollow(profile.userId);
      } else {
        await social.follow(profile.userId);
      }
      // SocialService.changes recharge la page (compteurs et bouton).
    } on SocialException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showList({required bool followers}) async {
    final social = _api.social;
    final profile = _profile;
    if (social == null || profile == null) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => _ProfileListSheet(
        title: followers ? 'Abonnés' : 'Abonnements',
        load: followers
            ? social.followers(profile.userId)
            : social.following(profile.userId),
        emptyText: followers
            ? 'Personne ne suit encore @${profile.pseudo}.'
            : '@${profile.pseudo} ne suit encore personne.',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = _profile;
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _background,
        elevation: 0,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(profile == null ? 'Profil' : '@${profile.pseudo}',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
            if (profile?.official ?? false) ...[
              const SizedBox(width: 6),
              const OfficialBadge(size: 20),
            ],
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : profile == null
              ? Center(
                  child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(_error ?? 'Profil introuvable.',
                      textAlign: TextAlign.center),
                ))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                    children: [
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 900),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _header(profile),
                              const SizedBox(height: 24),
                              _recipesGrid(profile),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }

  Widget _header(PublicProfile p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            ProfileAvatar(pseudo: p.pseudo, photo: p.photo, radius: 42),
            const SizedBox(width: 16),
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _stat(p.recipeCount, 'recette', null),
                  _stat(p.followerCount, 'abonné',
                      () => _showList(followers: true)),
                  _stat(p.followingCount, 'abonnement',
                      () => _showList(followers: false)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text('@${p.pseudo}',
            style: const TextStyle(
                fontSize: 18, fontWeight: FontWeight.bold, color: _green)),
        if (p.bio.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(p.bio, style: const TextStyle(height: 1.4)),
        ],
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: _isMe
              ? OutlinedButton.icon(
                  onPressed: () => showPublicProfileEditor(context, current: p),
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Modifier mon profil'),
                )
              : _following
                  ? OutlinedButton.icon(
                      onPressed: _busy ? null : _toggleFollow,
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: const Text('Abonné'),
                    )
                  : FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: _green),
                      onPressed: _busy ? null : _toggleFollow,
                      icon: const Icon(Icons.person_add_alt_1_rounded,
                          size: 18),
                      label: const Text("S'abonner"),
                    ),
        ),
      ],
    );
  }

  Widget _stat(int count, String word, VoidCallback? onTap) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Column(
          children: [
            Text('$count',
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            Text('$word${count > 1 ? 's' : ''}',
                style: TextStyle(fontSize: 13, color: Colors.grey[700])),
          ],
        ),
      ),
    );
  }

  Widget _recipesGrid(PublicProfile p) {
    if (_recipes.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Center(
          child: Text(
            _isMe
                ? "Tu n'as encore publié aucune recette."
                : "@${p.pseudo} n'a encore publié aucune recette.",
            style: TextStyle(color: Colors.grey[700]),
          ),
        ),
      );
    }
    return LayoutBuilder(builder: (context, constraints) {
      final columns = (constraints.maxWidth / 220).floor().clamp(2, 4);
      return GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: _recipes.length,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 0.82,
        ),
        itemBuilder: (context, i) => _RecipeTile(recipe: _recipes[i]),
      );
    });
  }
}

class _RecipeTile extends StatelessWidget {
  const _RecipeTile({required this.recipe});

  final RecettePreview recipe;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.pushNamed(context, '/recipe',
            arguments: {'id': recipe.recetteId, 'title': recipe.titre}),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: SizedBox(
                width: double.infinity,
                child: CoverNetworkImage(imageUrl: recetteImageUrl(recipe.photo)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                recipe.titre,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Liste d'abonnés ou d'abonnements, dans un panneau du bas.
class _ProfileListSheet extends StatelessWidget {
  const _ProfileListSheet({
    required this.title,
    required this.load,
    required this.emptyText,
  });

  final String title;
  final Future<List<PublicProfile>> load;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
            minWidth: double.infinity,
            maxHeight: MediaQuery.sizeOf(context).height * 0.7),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Flexible(
              child: FutureBuilder<List<PublicProfile>>(
                future: load,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text('${snapshot.error}'),
                    );
                  }
                  final list = snapshot.data;
                  if (list == null) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: CircularProgressIndicator(),
                    );
                  }
                  if (list.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(emptyText),
                    );
                  }
                  return ListView.builder(
                    shrinkWrap: true,
                    itemCount: list.length,
                    itemBuilder: (context, i) {
                      final p = list[i];
                      return ListTile(
                        leading: ProfileAvatar(pseudo: p.pseudo, photo: p.photo),
                        title: Text('@${p.pseudo}'),
                        onTap: () {
                          final navigator = Navigator.of(context);
                          navigator.pop();
                          navigator.pushNamed('/user',
                              arguments: {'id': p.userId});
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
