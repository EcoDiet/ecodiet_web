import 'dart:convert';
import 'dart:typed_data';

import 'package:eco_diet_v0/models/recipe_draft.dart';
import 'package:eco_diet_v0/services/recipe_publisher.dart';
import 'package:eco_diet_v0/services/social_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthClientOptions, AuthFlowType, SupabaseClient;

// Envoi de photo : publication d'une recette et photo de profil suivent la
// même règle (format, poids, chemin, envoi, retrait en cas d'échec).

const _url = 'https://projet.supabase.test';
const _uid = '11111111-2222-3333-4444-555555555555';

String _jwt() {
  String part(Object v) =>
      base64Url.encode(utf8.encode(jsonEncode(v))).replaceAll('=', '');
  return '${part({'alg': 'HS256', 'typ': 'JWT'})}.${part({
        'sub': _uid,
        'role': 'authenticated',
        'exp': 4102444800,
      })}.signature';
}

http.Response _json(int status, Object body) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

final _jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3]);
final _png = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 1, 2, 3]);
final _gif = Uint8List.fromList([0x47, 0x49, 0x46, 0x38, 1, 2, 3]);
final _tooHeavy = Uint8List(5 * 1024 * 1024 + 1)
  ..setAll(0, [0xFF, 0xD8, 0xFF, 0xE0]);

RecipeDraft _draft(Uint8List photo) => RecipeDraft(
      title: 'Curry',
      photo: photo,
      durationMinutes: 30,
      dishTypeId: 5,
      dietId: 3,
      ingredients: const ['200 g de lentilles'],
      steps: const ['Cuire'],
      portions: 4,
    );

/// Corps d'un envoi (multipart : type de l'image et durée de cache y sont).
String _part(http.Request r) => latin1.decode(r.bodyBytes, allowInvalid: true);

void main() {
  late List<http.Request> requests;
  late Map<String, http.Response Function(http.Request)> routes;
  late SupabaseClient client;

  Iterable<http.Request> storage(String method) => requests.where(
      (r) => r.method == method && r.url.path.startsWith('/storage/v1/object'));

  setUp(() async {
    requests = [];
    routes = {
      'POST /auth/v1/token': (_) => _json(200, {
            'access_token': _jwt(),
            'token_type': 'bearer',
            'expires_in': 3600,
            'expires_at': 4102444800,
            'refresh_token': 'r',
            'user': {
              'id': _uid,
              'aud': 'authenticated',
              'role': 'authenticated',
              'email': 'ana@exemple.fr',
              'app_metadata': {'provider': 'email'},
              'user_metadata': <String, Object>{},
              'created_at': '2026-12-09T10:00:00Z',
            },
          }),
      'DELETE /storage/v1/object/recettes': (_) => _json(200, <Object>[]),
    };
    client = SupabaseClient(
      _url,
      'cle-publique',
      httpClient: MockClient((request) async {
        requests.add(request);
        var handler = routes['${request.method} ${request.url.path}'];
        if (handler == null &&
            request.method == 'POST' &&
            request.url.path.startsWith('/storage/v1/object/recettes/')) {
          handler = routes['POST photo'];
        }
        final response =
            handler?.call(request) ?? _json(404, {'message': 'inattendu'});
        return http.Response.bytes(response.bodyBytes, response.statusCode,
            headers: response.headers, request: request);
      }),
      authOptions: const AuthClientOptions(
        autoRefreshToken: false,
        authFlowType: AuthFlowType.implicit,
      ),
    );
    await client.auth
        .signInWithPassword(email: 'ana@exemple.fr', password: 'secret');
    routes['POST photo'] = (_) => _json(200, {'Key': 'ok'});
    requests.clear();
  });

  tearDown(() => client.dispose());

  final hex32 = RegExp(r'^[0-9a-f]{32}$');

  group('publication d\'une recette', () {
    test('photo envoyée sous utilisateurs/<id>/, puis recette publiée',
        () async {
      routes['POST /rest/v1/rpc/publier_recette'] = (_) => _json(200, 'r42');

      expect(await RecipePublisher(client).publish(_draft(_jpeg)), 'r42');

      final upload = storage('POST').single;
      final path =
          upload.url.path.replaceFirst('/storage/v1/object/recettes/', '');
      expect(path, startsWith('utilisateurs/$_uid/'));
      expect(path.split('/').last.split('.').first, matches(hex32));
      expect(path, endsWith('.jpg'));
      expect(_part(upload), contains('content-type: image/jpeg'));
      expect(_part(upload), contains('name="cacheControl"\r\n\r\n2592000'));
      expect(upload.headers['x-upsert'], 'false');
      final rpc = requests
          .singleWhere((r) => r.url.path == '/rest/v1/rpc/publier_recette');
      expect(jsonDecode(rpc.body)['p_photo'], path);
    });

    test('format ou poids refusés : rien n\'est envoyé', () async {
      for (final (photo, message) in [
        (
          _gif,
          'Format de photo non pris en charge : choisis une photo JPEG, PNG '
              'ou WebP.'
        ),
        (_tooHeavy, 'Photo trop lourde : 5 Mo au plus.'),
      ]) {
        await expectLater(
            RecipePublisher(client).publish(_draft(photo)),
            throwsA(isA<PublishException>()
                .having((e) => e.message, 'message', message)));
      }
      expect(requests, isEmpty);
    });

    test('envoi de la photo refusé : message avec la raison', () async {
      routes['POST photo'] = (_) => _json(400, {
            'statusCode': '400',
            'error': 'Bad Request',
            'message': 'quota dépassé'
          });
      await expectLater(
          RecipePublisher(client).publish(_draft(_jpeg)),
          throwsA(isA<PublishException>().having((e) => e.message, 'message',
              'Envoi de la photo impossible (quota dépassé).')));
    });

    test('publication refusée : la photo envoyée est retirée', () async {
      routes['POST /rest/v1/rpc/publier_recette'] =
          (_) => _json(400, {'message': 'Titre trop court.', 'code': 'P0001'});
      await expectLater(
          RecipePublisher(client).publish(_draft(_jpeg)),
          throwsA(isA<PublishException>()
              .having((e) => e.message, 'message', 'Titre trop court.')));
      final sent = storage('POST')
          .single
          .url
          .path
          .replaceFirst('/storage/v1/object/recettes/', '');
      expect(jsonDecode(storage('DELETE').single.body)['prefixes'], [sent]);
    });
  });

  group('photo de profil', () {
    test('envoyée sous utilisateurs/<id>/profil/, l\'ancienne retirée',
        () async {
      routes['POST /rest/v1/rpc/definir_profil'] =
          (_) => http.Response('', 204);
      const old = 'utilisateurs/$_uid/profil/ancienne.jpg';

      await SocialService(client).saveProfile(
          pseudo: ' ana ', bio: '', currentPhoto: old, newPhoto: _png);

      final upload = storage('POST').single;
      final path =
          upload.url.path.replaceFirst('/storage/v1/object/recettes/', '');
      expect(path, startsWith('utilisateurs/$_uid/profil/'));
      expect(path.split('/').last.split('.').first, matches(hex32));
      expect(path, endsWith('.png'));
      expect(_part(upload), contains('content-type: image/png'));
      expect(_part(upload), contains('name="cacheControl"\r\n\r\n2592000'));
      expect(upload.headers['x-upsert'], 'false');
      final rpc = requests
          .singleWhere((r) => r.url.path == '/rest/v1/rpc/definir_profil');
      expect(jsonDecode(rpc.body), {
        'p_pseudo': 'ana',
        'p_bio': '',
        'p_photo': path,
      });
      expect(jsonDecode(storage('DELETE').single.body)['prefixes'], [old]);
    });

    test('format ou poids refusés : rien n\'est envoyé', () async {
      for (final (photo, message) in [
        (
          _gif,
          'Format de photo non pris en charge : choisis une photo JPEG, PNG '
              'ou WebP.'
        ),
        (_tooHeavy, 'Photo trop lourde : 5 Mo au plus.'),
      ]) {
        await expectLater(
            SocialService(client)
                .saveProfile(pseudo: 'ana', bio: '', newPhoto: photo),
            throwsA(isA<SocialException>()
                .having((e) => e.message, 'message', message)));
      }
      expect(requests, isEmpty);
    });

    test('envoi de la photo refusé : message de connexion', () async {
      routes['POST photo'] = (_) => _json(400, {
            'statusCode': '400',
            'error': 'Bad Request',
            'message': 'quota dépassé'
          });
      await expectLater(
          SocialService(client)
              .saveProfile(pseudo: 'ana', bio: '', newPhoto: _jpeg),
          throwsA(isA<SocialException>().having((e) => e.message, 'message',
              'Envoi de la photo impossible : vérifie ta connexion.')));
    });

    test('profil refusé : la photo envoyée est retirée', () async {
      routes['POST /rest/v1/rpc/definir_profil'] =
          (_) => _json(400, {'message': 'Pseudo déjà pris.', 'code': 'P0001'});
      await expectLater(
          SocialService(client)
              .saveProfile(pseudo: 'ana', bio: '', newPhoto: _jpeg),
          throwsA(isA<SocialException>()
              .having((e) => e.message, 'message', 'Pseudo déjà pris.')));
      final sent = storage('POST')
          .single
          .url
          .path
          .replaceFirst('/storage/v1/object/recettes/', '');
      expect(jsonDecode(storage('DELETE').single.body)['prefixes'], [sent]);
    });
  });
}
