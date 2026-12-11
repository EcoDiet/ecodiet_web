import 'package:supabase_flutter/supabase_flutter.dart';

import '../utils/app_log.dart';
import 'supabase_catalog.dart' show supabaseMaxRows;
import 'supabase_client_x.dart';

/// Échec d'une opération de compte, avec un message prêt à afficher.
class AccountException implements Exception {
  const AccountException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Ce qu'une erreur de connexion, d'inscription ou de mot de passe laisse dans
/// les journaux. Son texte peut répéter l'e-mail saisi ou un jeton (« Email
/// address "…" is invalid », réponse illisible) : on n'en garde que le code et
/// le statut.
Object authErrorForLog(Object error) => switch (error) {
      AuthRetryableFetchException(statusCode: null) =>
        'AuthException (pas de réponse exploitable)',
      AuthException(:final code, :final statusCode) =>
        'AuthException (code : $code, statut : $statusCode)',
      FormatException() => 'FormatException (contenu masqué)',
      _ => error,
    };

/// Résultat d'une inscription réussie.
class SignUpOutcome {
  const SignUpOutcome({required this.userId, required this.needsConfirmation});

  /// Identifiant du nouveau compte (UUID de Supabase Auth).
  final String userId;

  /// Vrai si la personne doit d'abord cliquer sur le lien reçu par e-mail.
  final bool needsConfirmation;
}

/// Comptes et données du compte dans Supabase : Supabase Auth pour
/// l'inscription, la connexion et le mot de passe oublié ; tables
/// `utilisateurs` (profil) et `user_state` (favoris, dossiers, préférences).
///
/// La sécurité repose sur la base : chaque requête part avec le jeton de la
/// personne connectée, et la RLS ne lui laisse voir que ses propres lignes.
class SupabaseAccount {
  SupabaseAccount(this._client);

  final SupabaseClient _client;

  GoTrueClient get _auth => _client.auth;

  /// Identifiant de la personne connectée, ou `null`.
  String? get userId => _client.signedInUserId;

  /// E-mail de la personne connectée, ou `null`.
  String? get email => userId == null ? null : _auth.currentUser?.email;

  /// Crée le compte. Les champs de [metadata] (nom, pseudo, régime…) sont
  /// recopiés dans `utilisateurs` par la base (fonction `handle_new_user`).
  /// Comme avant, l'inscription ne connecte pas : l'app passe ensuite par
  /// l'écran de connexion.
  Future<SignUpOutcome> signUp({
    required String email,
    required String password,
    required Map<String, dynamic> metadata,
    String? redirectTo,
  }) async {
    final AuthResponse response;
    try {
      response = await _auth.signUp(
        email: email,
        password: password,
        data: metadata,
        emailRedirectTo: redirectTo,
      );
    } on AuthException catch (error, stack) {
      appLog.w('Inscription refusée',
          error: authErrorForLog(error), stackTrace: stack);
      throw AccountException(_message(error, 'Inscription impossible.'));
    }
    final user = response.user;
    if (user == null) throw const AccountException('Inscription impossible.');
    // E-mail déjà inscrit : pour ne pas révéler qui a un compte, Supabase
    // répond comme pour un nouveau compte, mais sans identité rattachée.
    if (user.identities != null && user.identities!.isEmpty) {
      throw const AccountException('Cet e-mail est déjà inscrit.');
    }
    final needsConfirmation = response.session == null;
    if (!needsConfirmation) await _auth.signOut();
    return SignUpOutcome(userId: user.id, needsConfirmation: needsConfirmation);
  }

  /// Connecte la personne et renvoie son identifiant.
  Future<String> signIn(
      {required String email, required String password}) async {
    try {
      final response =
          await _auth.signInWithPassword(email: email, password: password);
      final id = response.user?.id;
      if (id == null) {
        throw const AccountException(
            'Erreur lors de la connexion : identifiants invalides.');
      }
      return id;
    } on AuthException catch (error, stack) {
      appLog.w('Connexion refusée',
          error: authErrorForLog(error), stackTrace: stack);
      throw AccountException(_message(
          error, 'Erreur lors de la connexion : identifiants invalides.'));
    }
  }

  /// Déconnecte cet appareil (la session des autres appareils reste ouverte).
  Future<void> signOut() => _auth.signOut();

  /// Envoie le lien de réinitialisation. Supabase répond pareil que le compte
  /// existe ou non.
  Future<void> requestPasswordReset(String email, {String? redirectTo}) async {
    try {
      await _auth.resetPasswordForEmail(email, redirectTo: redirectTo);
    } on AuthException catch (error, stack) {
      appLog.w('Lien de réinitialisation refusé',
          error: authErrorForLog(error), stackTrace: stack);
      throw AccountException(
          _message(error, 'Demande impossible pour le moment.'));
    }
  }

  /// Enregistre le nouveau mot de passe à partir du jeton du lien reçu par
  /// e-mail, puis déconnecte : la personne se reconnecte normalement.
  Future<void> confirmPasswordReset(String tokenHash, String password) async {
    try {
      await _auth.verifyOTP(type: OtpType.recovery, tokenHash: tokenHash);
      await _auth.updateUser(UserAttributes(password: password));
    } on AuthException catch (error, stack) {
      appLog.w('Nouveau mot de passe refusé',
          error: authErrorForLog(error), stackTrace: stack);
      throw AccountException(_message(error, 'Lien invalide ou expiré.'));
    } finally {
      if (_auth.currentSession != null) await _auth.signOut();
    }
  }

  /// Vrai si personne n'utilise encore ce pseudo.
  Future<bool> isPseudoAvailable(String pseudo) =>
      _client.isPseudoAvailable(pseudo);

  /// Profil de la personne connectée (ligne `utilisateurs`), ou `null`.
  Future<Map<String, dynamic>?> profile() async {
    final id = userId;
    if (id == null) return null;
    return _client
        .from('utilisateurs')
        .select('nom, prenom, pseudo, regime, allergies, objectif')
        .eq('user_id', id)
        .maybeSingle();
  }

  /// Met à jour quelques colonnes du profil de la personne connectée.
  Future<void> updateProfile(Map<String, dynamic> values) async {
    final id = userId;
    if (id == null || values.isEmpty) return;
    await _client.from('utilisateurs').update(values).eq('user_id', id);
  }

  /// Document des données du compte ; vide si rien n'est encore enregistré.
  Future<Map<String, dynamic>> readState() async {
    final id = userId;
    if (id == null) throw const AccountException('Non connecté');
    final row = await _client
        .from('user_state')
        .select('state')
        .eq('user_id', id)
        .maybeSingle();
    final state = row?['state'];
    return state is Map ? Map<String, dynamic>.from(state) : {};
  }

  /// Remplace le document des données du compte.
  Future<void> writeState(Map<String, dynamic> state) async {
    final id = userId;
    if (id == null) throw const AccountException('Non connecté');
    await _client.from('user_state').upsert({'user_id': id, 'state': state});
  }

  /// Dernier vote de la personne connectée pour chaque recette swipée
  /// (vue `v_user_swipe_courant`), lu par pages : une ligne par recette, la
  /// liste grandit avec le catalogue.
  Future<List<Map<String, dynamic>>> readSwipes() async {
    final id = userId;
    if (id == null) throw const AccountException('Non connecté');
    final all = <Map<String, dynamic>>[];
    while (true) {
      final rows = await _client
          .from('v_user_swipe_courant')
          .select('recette_id, verdict, poids, voted_at')
          .eq('user_id', id)
          .order('recette_id', ascending: true)
          .range(all.length, all.length + supabaseMaxRows - 1);
      all.addAll([for (final row in rows) Map<String, dynamic>.from(row)]);
      if (rows.length < supabaseMaxRows) return all;
    }
  }

  /// Enregistre des votes (`recette_id`, `verdict`, `poids`, `voted_at`).
  /// Un vote déjà reçu (même recette, même instant) est ignoré : l'app peut
  /// renvoyer tout son historique sans créer de doublon.
  Future<void> writeSwipes(
    List<Map<String, dynamic>> votes, {
    required String source,
  }) async {
    final id = userId;
    if (id == null) throw const AccountException('Non connecté');
    if (votes.isEmpty) return;
    await _client.from('user_swipe').upsert(
      [
        for (final vote in votes) {...vote, 'user_id': id, 'source': source},
      ],
      onConflict: 'user_id,recette_id,voted_at',
      ignoreDuplicates: true,
    );
  }

  /// Enregistre le score d'un quiz terminé par la personne connectée.
  Future<void> saveQuizScore(int quizId, int score, int totalQuestions) async {
    final id = userId;
    if (id == null) throw const AccountException('Non connecté');
    await _client.from('user_quiz_score').insert({
      'user_id': id,
      'quiz_id': quizId,
      'score': score,
      'total_questions': totalQuestions,
    });
  }

  /// Message en français pour les erreurs connues de Supabase Auth.
  static String _message(AuthException e, String fallback) {
    switch (e.code) {
      case 'invalid_credentials':
        return 'Erreur lors de la connexion : identifiants invalides.';
      case 'email_not_confirmed':
        return 'Adresse e-mail pas encore confirmée : clique sur le lien '
            'reçu par e-mail, puis reconnecte-toi.';
      case 'user_already_exists':
      case 'email_exists':
        return 'Cet e-mail est déjà inscrit.';
      case 'weak_password':
        return 'Mot de passe trop faible : choisis-en un plus long.';
      case 'same_password':
        return 'Choisis un mot de passe différent de l\'ancien.';
      case 'email_address_invalid':
        return 'Adresse e-mail refusée.';
      case 'otp_expired':
        return 'Lien invalide ou expiré.';
      case 'signup_disabled':
        return 'Les inscriptions sont fermées pour le moment.';
      case 'over_email_send_rate_limit':
      case 'over_request_rate_limit':
        return 'Trop de demandes : réessaie dans quelques minutes.';
      case 'unexpected_failure':
        // La base a refusé le profil : en pratique, un pseudo déjà pris.
        return 'Inscription impossible : ce pseudo est peut-être déjà pris.';
    }
    if (e is AuthRetryableFetchException) {
      // Erreur 500 : Supabase ne transmet pas de code, seulement le texte.
      if (e.message.contains('Database error saving new user')) {
        return _message(
            const AuthException('', code: 'unexpected_failure'), fallback);
      }
      return 'Service injoignable : vérifie ta connexion.';
    }
    return fallback;
  }
}
