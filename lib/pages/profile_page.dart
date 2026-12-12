import 'package:flutter/material.dart';

import '../models/user.dart' show UserFolder;
import '../utils/app_colors.dart';
import '../utils/app_style.dart';
import '../utils/responsive.dart';
import '../utils/text_labels.dart' show countLabel, notSavedMessage;
import '../widgets/app_message.dart';
import '../widgets/app_navigation.dart';
import '../widgets/app_pill.dart';
import 'profile/folder_dialogs.dart';
import 'profile/folders_section.dart';
import 'profile/goal_picker.dart';
import 'profile/my_recipes_section.dart';
import 'profile/preferences_section.dart';
import 'profile/profile_controller.dart';
import 'profile/profile_edit_dialog.dart';
import 'profile/profile_header.dart';
import 'profile/public_profile_card.dart';
import 'taste/taste_entry.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, this.controller});

  /// Injectable pour les tests ; sinon créé et libéré par la page.
  final ProfileController? controller;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late final ProfileController _c = widget.controller ?? ProfileController();

  @override
  void initState() {
    super.initState();
    _c.addListener(_onChanged);
    _c.load();
  }

  @override
  void dispose() {
    _c.removeListener(_onChanged);
    if (widget.controller == null) _c.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  /// Envoi refusé : la liste a été relue, on le dit.
  void _report(bool saved) {
    if (saved || !mounted) return;
    showAppMessage(context, notSavedMessage);
  }

  Future<void> _createFolder() async {
    final input = await showFolderDialog(
      context,
      title: 'Créer un nouveau dossier',
      confirmLabel: 'Créer',
      hint: 'Ex: Mes recettes rapides',
    );
    if (input != null) {
      _report(await _c.createFolder(input.label, input.color.toARGB32()));
    }
  }

  Future<void> _editFolder(UserFolder folder) async {
    final input = await showFolderDialog(
      context,
      title: 'Modifier le dossier',
      confirmLabel: 'Enregistrer',
      initialLabel: folder.label,
      initialColor: folder.color,
    );
    if (input != null) {
      _report(
          await _c.updateFolder(folder, input.label, input.color.toARGB32()));
    }
  }

  Future<void> _deleteFolder(UserFolder folder) async {
    if (await confirmDeleteFolder(context, folder)) {
      _report(await _c.deleteFolder(folder));
    }
  }

  /// Au retour d'un dossier, les favoris et les contenus ont pu changer
  /// (retrait dans le dossier, favori basculé sur une recette) : on recharge.
  Future<void> _openFolder(UserFolder folder) async {
    await openFolder(context, folder);
    if (mounted) await _c.load();
  }

  Future<void> _swipeTastes() async {
    final saved = await openTasteSwipe(context);
    if (saved && mounted) _c.markTasteProfileSaved();
  }

  Future<void> _editProfile() async {
    final initial = _c.currentEdit;
    final edit = await showProfileEditDialog(context, initial);
    if (edit == null) return;
    final saved = await _c.saveProfile(edit, initial: initial);
    if (!mounted) return;
    showAppMessage(
        context,
        saved
            ? 'Profil enregistré.'
            : 'Enregistrement impossible : connecte-toi pour modifier ton profil.');
  }

  Future<void> _logout() async {
    await _c.logout();
    currentTab.value = 0;
    if (!mounted) return;
    Navigator.pushReplacementNamed(context, '/login');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.beige,
      body: isDesktop(context) ? _desktopLayout() : _mobileLayout(),
    );
  }

  /// Une seule colonne ; le bandeau passe sous la barre d'état.
  Widget _mobileLayout() {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
      child: Column(
        children: [
          ProfileHeader(
            avatar: _c.avatar,
            name: _c.displayName,
            onEdit: _editProfile,
            edgeToEdge: true,
          ),
          const Padding(
            padding: EdgeInsets.all(AppSpacing.l),
            child: PublicProfileCard(),
          ),
          const SizedBox(height: AppSpacing.s),
          const MyRecipesSection(sideMargin: AppSpacing.l),
          const SizedBox(height: AppSpacing.xl),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.l),
            child: Column(
              children: [
                FoldersSection(
                  compact: true,
                  folders: _c.folders,
                  onCreate: _createFolder,
                  onEdit: _editFolder,
                  onOpen: _openFolder,
                  onDelete: _deleteFolder,
                ),
                const SizedBox(height: AppSpacing.xl),
                _preferences(unavailable: _c.preferencesUnavailable),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Dossiers et préférences côte à côte.
  Widget _desktopLayout() {
    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.xxl),
            child: Column(
              children: [
                ProfileHeader(
                  avatar: _c.avatar,
                  name: _c.displayName,
                  email: _c.displayEmail,
                  pills: [
                    AppPill.orange(
                        icon: Icons.favorite_rounded,
                        label: countLabel(_c.favoriteCount, 'favori')),
                    AppPill.orange(
                        icon: Icons.folder_rounded,
                        label: countLabel(_c.folders.length, 'dossier')),
                    AppPill(icon: Icons.eco_rounded, label: _c.profileTag),
                  ],
                  onEdit: _editProfile,
                ),
                const SizedBox(height: AppSpacing.xl),
                const PublicProfileCard(),
                const SizedBox(height: AppSpacing.xl),
                const MyRecipesSection(),
                const SizedBox(height: AppSpacing.xl),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 5,
                      child: FoldersSection(
                        folders: _c.folders,
                        onCreate: _createFolder,
                        onEdit: _editFolder,
                        onOpen: _openFolder,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xl),
                    Expanded(
                      flex: 4,
                      // Préférences illisibles : dit par la pastille du haut.
                      child: _preferences(unavailable: false),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _preferences({required bool unavailable}) {
    return PreferencesSection(
      preferences: _c.displayPreferences,
      unavailable: unavailable,
      onEdit: _editProfile,
      onLogout: _logout,
      extra: [
        if (canChooseGoal) const GoalTile(),
        TasteEntryTile(hasProfile: _c.hasTasteProfile, onTap: _swipeTastes),
      ],
    );
  }
}
