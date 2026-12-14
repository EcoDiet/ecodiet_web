import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthClientOptions, AuthFlowType, SupabaseClient;

// Faux Supabase, sans réseau : chaque test donne lui-même ses réponses.
// Pour une page entière avec un compte connecté : `FakeAccount`.

const fakeSupabaseUrl = 'https://projet.supabase.test';

http.Response jsonResponse(int status, Object? body) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

/// Compte tel que Supabase le décrit.
Map<String, dynamic> fakeAuthUser(String id, String email) => {
      'id': id,
      'aud': 'authenticated',
      'role': 'authenticated',
      'email': email,
      'app_metadata': {'provider': 'email'},
      'user_metadata': <String, Object>{},
      'created_at': '2026-12-09T10:00:00Z',
    };

const _expiry = 4102444800; // 2100

/// Faux jeton d'accès du compte [id], au format JWT (l'app n'en vérifie pas la
/// signature).
String fakeJwt(String id) {
  String part(Object v) =>
      base64Url.encode(utf8.encode(jsonEncode(v))).replaceAll('=', '');
  return '${part({'alg': 'HS256', 'typ': 'JWT'})}.${part({
        'sub': id,
        'role': 'authenticated',
        'exp': _expiry,
      })}.signature';
}

/// Réponse de Supabase à une connexion réussie de [user] ([fakeAuthUser]).
Map<String, dynamic> fakeSession(Map<String, dynamic> user) => {
      'access_token': fakeJwt(user['id'] as String),
      'token_type': 'bearer',
      'expires_in': 3600,
      'expires_at': _expiry,
      'refresh_token': 'jeton-de-renouvellement',
      'user': user,
    };

/// Client qui répond [answer]. La requête accompagne la réponse : Supabase la
/// lit en cas d'erreur.
http.Client fakeHttpClient(
        FutureOr<http.Response> Function(http.Request) answer) =>
    MockClient((request) async {
      final r = await answer(request);
      return http.Response.bytes(r.bodyBytes, r.statusCode,
          headers: r.headers, request: request);
    });

SupabaseClient fakeSupabaseClient(
        FutureOr<http.Response> Function(http.Request) answer) =>
    SupabaseClient(
      fakeSupabaseUrl,
      'cle-publique',
      httpClient: fakeHttpClient(answer),
      authOptions: const AuthClientOptions(
        autoRefreshToken: false,
        authFlowType: AuthFlowType.implicit,
      ),
    );
