import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../models/public_profile.dart';
import '../../rules/pseudo.dart';
import '../../services/ecodiet_api.dart';
import '../../services/social_service.dart';
import '../../utils/app_colors.dart';
import '../../utils/app_log.dart';
import '../../utils/app_style.dart';
import '../app_button.dart';
import '../app_dialog.dart';
import '../app_message.dart';
import '../app_text_field.dart';
import 'profile_avatar.dart';

/// Vérifie que la personne connectée a un profil public ; sinon propose de
/// le créer, avec [reason] en tête. Vrai si elle en a un à la fin.
Future<bool> ensurePublicProfile(BuildContext context,
    {required String reason}) async {
  final social = EcoDietApi().social;
  if (social == null) return false;
  try {
    if (await social.myProfile() != null) return true;
  } on SocialException catch (e) {
    if (context.mounted) showAppMessage(context, e.message);
    return false;
  }
  if (!context.mounted) return false;
  return showPublicProfileEditor(context, intro: reason);
}

/// Boîte « Mon profil public » : photo, pseudo, bio. Vrai si enregistré.
Future<bool> showPublicProfileEditor(BuildContext context,
    {PublicProfile? current, String? intro}) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => _PublicProfileEditor(current: current, intro: intro),
  );
  return saved ?? false;
}

class _PublicProfileEditor extends StatefulWidget {
  const _PublicProfileEditor({this.current, this.intro});

  final PublicProfile? current;
  final String? intro;

  @override
  State<_PublicProfileEditor> createState() => _PublicProfileEditorState();
}

class _PublicProfileEditorState extends State<_PublicProfileEditor> {
  final _social = EcoDietApi().social;
  late final _pseudo = TextEditingController(text: widget.current?.pseudo);
  late final _bio = TextEditingController(text: widget.current?.bio);
  Uint8List? _newPhoto;
  bool _removePhoto = false;

  Timer? _debounce;
  String? _pseudoMessage;
  bool _pseudoTaken = false;
  bool _checking = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _pseudo.addListener(_onPseudoChanged);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _pseudo.dispose();
    _bio.dispose();
    super.dispose();
  }

  bool _isCurrentPseudo(String p) =>
      widget.current != null &&
      p.toLowerCase() == widget.current!.pseudo.toLowerCase();

  void _onPseudoChanged() {
    _debounce?.cancel();
    final p = _pseudo.text.trim();
    final formatError = p.isEmpty ? null : pseudoFormatError(p);
    setState(() {
      _pseudoMessage = formatError;
      _pseudoTaken = false;
      _checking = false;
    });
    if (p.isEmpty || formatError != null || _isCurrentPseudo(p)) return;
    _debounce = Timer(const Duration(milliseconds: 450), () async {
      final social = _social;
      if (social == null) return;
      setState(() => _checking = true);
      bool available;
      try {
        available = await social.isPseudoAvailable(p);
      } catch (error, stack) {
        available = true; // En cas de doute, la base tranchera.
        appLog.w('Disponibilité du pseudo non vérifiée',
            error: error, stackTrace: stack);
      }
      if (!mounted || _pseudo.text.trim() != p) return;
      setState(() {
        _checking = false;
        _pseudoTaken = !available;
        _pseudoMessage = available ? null : 'Ce pseudo est déjà pris.';
      });
    });
  }

  Future<void> _pickPhoto() async {
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 600,
        maxHeight: 600,
        imageQuality: 85,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _newPhoto = bytes;
        _removePhoto = false;
        _error = null;
      });
    } catch (error, stack) {
      appLog.w('Photo de profil non lue', error: error, stackTrace: stack);
      if (mounted) setState(() => _error = 'Impossible de lire cette photo.');
    }
  }

  Future<void> _save() async {
    final social = _social;
    if (social == null) return;
    final pseudo = _pseudo.text.trim();
    final formatError = pseudoFormatError(pseudo);
    if (formatError != null || _pseudoTaken) {
      setState(() => _error = formatError ?? 'Ce pseudo est déjà pris.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await social.saveProfile(
        pseudo: pseudo,
        bio: _bio.text,
        currentPhoto: widget.current?.photo,
        newPhoto: _newPhoto,
        removePhoto: _removePhoto,
      );
      // Le pseudo apparaît sur les recettes : le catalogue est à relire.
      EcoDietApi().invalidateCatalogCache();
      if (mounted) Navigator.pop(context, true);
    } on SocialException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _avatar() {
    final photo = _newPhoto;
    if (photo != null) {
      return CircleAvatar(radius: 44, backgroundImage: MemoryImage(photo));
    }
    return ProfileAvatar(
      pseudo: _pseudo.text.trim().isEmpty ? '?' : _pseudo.text.trim(),
      photo: _removePhoto ? null : widget.current?.photo,
      radius: 44,
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasPhoto =
        _newPhoto != null || (!_removePhoto && widget.current?.photo != null);
    return AppDialog(
      title: widget.current == null
          ? 'Créer mon profil public'
          : 'Modifier mon profil public',
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.intro case final intro?) ...[
            Text(intro, style: AppTextStyles.body),
            const SizedBox(height: AppSpacing.l),
          ],
          Center(child: _avatar()),
          const SizedBox(height: AppSpacing.s),
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              AppButton.quiet(
                  label: hasPhoto ? 'Changer la photo' : 'Ajouter une photo',
                  icon: Icons.photo_camera_outlined,
                  onPressed: _saving ? null : _pickPhoto),
              if (hasPhoto)
                AppButton.quiet(
                    label: 'Retirer',
                    onPressed: _saving
                        ? null
                        : () => setState(() {
                              _newPhoto = null;
                              _removePhoto = true;
                            })),
            ],
          ),
          const SizedBox(height: AppSpacing.m),
          AppTextField(
            controller: _pseudo,
            label: 'Pseudo',
            prefix: '@',
            maxLength: 30,
            autocorrect: false,
            helper: 'Visible par tous : lettres sans accent, chiffres, point '
                'et tiret bas.',
            error: _pseudoMessage,
            busy: _checking,
          ),
          const SizedBox(height: AppSpacing.m),
          AppTextField(
            controller: _bio,
            label: 'Bio (facultatif)',
            hint: 'Ce que tu aimes cuisiner, ta région…',
            maxLength: maxBioLength,
            minLines: 2,
            maxLines: 3,
          ),
          if (_error case final error?) ...[
            const SizedBox(height: AppSpacing.m),
            Semantics(
              liveRegion: true,
              child: Text(error,
                  style: AppTextStyles.detail.copyWith(color: AppColors.error)),
            ),
          ],
        ],
      ),
      actions: [
        AppButton.quiet(
            label: 'Annuler',
            onPressed: _saving ? null : () => Navigator.pop(context, false)),
        AppButton.primary(
            label: _saving ? 'Enregistrement…' : 'Enregistrer',
            onPressed: _saving ? null : _save),
      ],
    );
  }
}
