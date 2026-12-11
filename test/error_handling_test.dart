import 'dart:convert';
import 'dart:io';

import 'package:eco_diet_v0/services/photo_storage.dart';
import 'package:eco_diet_v0/services/review_service.dart';
import 'package:eco_diet_v0/services/social_service.dart';
import 'package:eco_diet_v0/services/supabase_account.dart';
import 'package:eco_diet_v0/services/supabase_catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:logger/logger.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthClientOptions, AuthFlowType, SupabaseClient;

// Section « Erreurs » de CLAUDE.md : aucune erreur ne se perd en silence, et
// les traces ne contiennent pas de donnée personnelle.

/// Lignes de `lib/` qui contiennent [pattern], sous la forme `fichier:ligne`.
List<String> _linesWith(RegExp pattern) => [
      for (final file in Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart')))
        for (final (i, line) in file.readAsLinesSync().indexed)
          if (pattern.hasMatch(line)) '${file.path}:${i + 1}: ${line.trim()}',
    ];

http.Response _json(int status, Object body) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

SupabaseClient _client(http.Response Function(http.Request) answer) =>
    SupabaseClient(
      'https://projet.supabase.test',
      'cle-publique',
      // La requête accompagne la réponse : Supabase la lit en cas d'erreur.
      httpClient: MockClient((request) async {
        final r = answer(request);
        return http.Response.bytes(r.bodyBytes, r.statusCode,
            headers: r.headers, request: request);
      }),
      authOptions: const AuthClientOptions(
          autoRefreshToken: false, authFlowType: AuthFlowType.implicit),
    );

void main() {
  group('code de lib/', () {
    test('une erreur attrapée garde son nom : jamais « catch (_) »', () {
      expect(_linesWith(RegExp(r'\bcatch \(_')), isEmpty);
    });

    test('sans type précis, l\'erreur et la pile : « catch (error, stack) »',
        () {
      // `on SocialException catch (e)` reste permis : la page affiche le
      // message, l'erreur d'origine est déjà tracée par le service.
      final all = _linesWith(RegExp(r'\bcatch \('));
      expect(
        all.where((l) =>
            !l.contains('catch (error, stack)') &&
            !RegExp(r'\bon [\w.]+ catch \(').hasMatch(l)),
        isEmpty,
      );
    });

    test('ni « catchError » ni « onError » qui ignore l\'erreur', () {
      // Seule exception : la file des favoris, où l'appelant reçoit l'erreur.
      expect(
        _linesWith(RegExp(r'(\bcatchError\(|\bonError: ?)\(_'))
            .where((l) => !l.contains('_commitQueue = result.then(')),
        isEmpty,
      );
    });

    test('les traces passent par appLog, pas par debugPrint', () {
      expect(_linesWith(RegExp(r'\bdebugPrint\(')), isEmpty);
    });
  });

  group('traces', () {
    late List<LogEvent> traces;
    void listen(LogEvent event) => traces.add(event);

    setUp(() {
      traces = [];
      Logger.addLogListener(listen);
    });
    tearDown(() => Logger.removeLogListener(listen));

    /// Une seule trace, avec l'erreur et la pile.
    LogEvent single() {
      final trace = traces.single;
      expect(trace.level, Level.warning);
      expect(trace.error, isNotNull);
      expect(trace.stackTrace, isNotNull);
      return trace;
    }

    test('photo non retirée : rien n\'est interrompu, mais c\'est tracé',
        () async {
      final client = _client((_) => _json(500, {'message': 'panne'}));
      await PhotoStorage(client).removeQuietly('utilisateurs/x/a.jpg');
      single();
    });

    test('avis illisibles : message pour la personne, trace de la cause',
        () async {
      final service = ReviewService(
          _client((_) => _json(500, {'message': 'panne interne'})));
      await expectLater(
        service.comments('1'),
        throwsA(isA<ReviewException>().having((e) => e.message, 'message',
            'Commentaires indisponibles : vérifie ta connexion.')),
      );
      expect('${single().error}', contains('panne interne'));
    });

    test('catalogue refusé par le serveur : le statut est tracé', () async {
      final catalog = SupabaseCatalog(
        url: 'https://projet.supabase.test',
        anonKey: 'cle-publique',
        client: MockClient((_) async => _json(503, {'message': 'panne'})),
      );
      expect(await catalog.quizRows(), isNull);
      expect(traces.single.message, contains('503'));
    });

    test('déjà abonné : réussi, donc sans trace', () async {
      final social = SocialService(
          _client((_) => _json(409, {'code': '23505', 'message': 'doublon'})));
      await social.follow('autre');
      expect(traces, isEmpty);
    });

    // Le service de connexion répète parfois dans ses messages ce qu'il a
    // reçu ou envoyé : seuls le code et le statut vont dans la trace.
    for (final (name, answer, expected) in [
      (
        'adresse refusée',
        _json(400, {
          'code': 'email_address_invalid',
          'error_code': 'email_address_invalid',
          'msg': 'Email address "ana@exemple.fr" is invalid',
        }),
        'email_address_invalid',
      ),
      (
        'réponse illisible',
        http.Response('{"access_token":"jeton-secret', 200),
        'pas de réponse exploitable',
      ),
      ('panne', http.Response('ana@exemple.fr secret-123', 500), '500'),
    ]) {
      test('connexion, $name : ni e-mail, ni mot de passe, ni jeton', () async {
        final account = SupabaseAccount(_client((_) => answer));
        final actions = <Future<Object?> Function()>[
          () => account.signIn(email: 'ana@exemple.fr', password: 'secret-123'),
          () => account.signUp(
              email: 'ana@exemple.fr',
              password: 'secret-123',
              metadata: const {'nom': 'Martin'}),
          () => account
              .requestPasswordReset('ana@exemple.fr')
              .then<Object?>((_) => null),
          () => account
              .confirmPasswordReset('jeton-secret', 'secret-123')
              .then<Object?>((_) => null),
        ];
        for (final action in actions) {
          traces.clear();
          await expectLater(action(), throwsA(isA<AccountException>()));
          final trace = single();
          final text = '${trace.message} ${trace.error}';
          expect(text, contains(expected));
          for (final secret in ['ana@', 'secret', 'Martin']) {
            expect(text, isNot(contains(secret)));
          }
        }
      });
    }
  });
}
