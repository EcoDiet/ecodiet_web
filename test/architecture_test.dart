import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Rangement du code, d'après docs/ROADMAP.md : qui a le droit d'importer quoi,
// et des chemins justes dans la documentation. Ces tests lisent les fichiers,
// ils n'exécutent pas l'app.
//
// Chaque exception actuelle est écrite dans une liste. Le test échoue aussi
// quand une exception ne sert plus : les listes ne peuvent que raccourcir. Ne
// rien y ajouter sans l'accord de l'utilisateur.

const _package = 'package:eco_diet_v0/';

/// Contenu de chaque fichier Dart de `lib/`, rangé par chemin.
final Map<String, String> _code = {
  for (final path in _filesIn('lib'))
    if (path.endsWith('.dart')) path: File(path).readAsStringSync(),
};

List<String> _filesIn(String folder, {bool recursive = true}) => [
      for (final file in Directory(folder).listSync(recursive: recursive))
        if (file is File) file.path.replaceFirst('./', ''),
    ]..sort();

/// Un fichier de `lib/` et ce qu'il importe, réexporte ou inclut (`part`).
typedef _Link = ({String from, String to});

/// [_Link.to] : chemin `lib/…` dans le projet, sinon `package:…` ou `dart:…`.
final List<_Link> _links = [
  for (final MapEntry(key: from, value: text) in _code.entries)
    for (final directive in _directive.allMatches(text))
      // Un import conditionnel cite plusieurs fichiers.
      for (final quoted in _quoted.allMatches(directive[0]!))
        (from: from, to: _resolve(from, quoted[1]!)),
];

// « part of » désigne le fichier qui inclut : ce n'est pas un lien de plus.
final _directive =
    RegExp(r'^\s*(?:import|export|part(?!\s+of\b))\s[^;]*;', multiLine: true);
final _quoted = RegExp('["\']([^"\']+)["\']');

String _resolve(String from, String uri) {
  if (uri.startsWith(_package)) return 'lib/${uri.substring(_package.length)}';
  if (uri.contains(':')) return uri;
  return Uri.parse('/$from').resolve(uri).path.substring(1);
}

bool _isIn(String path, List<String> folders) =>
    folders.any((folder) => path.startsWith('lib/$folder/'));

/// « lib/pages/home/quiz_card.dart » → « pages/home/quiz_card ».
String _short(String path) =>
    path.replaceFirst('lib/', '').replaceFirst('.dart', '');

Set<String> _shortLinks(Iterable<_Link> links) =>
    {for (final link in links) '${_short(link.from)} → ${_short(link.to)}'};

/// [found] : ce qui ne respecte pas la règle, aux [exceptions] près.
void _expectOnly(Set<String> found, Set<String> exceptions) {
  expect(found.difference(exceptions), isEmpty,
      reason: 'La règle n\'est pas respectée : corriger le code ou le texte, '
          'sans ajouter d\'exception.');
  expect(exceptions.difference(found), isEmpty,
      reason: 'Ces exceptions ne servent plus : les retirer de la liste.');
}

void main() {
  group('code de lib/', () {
    test('chaque lien entre fichiers mène à un fichier lu', () {
      // Sans cela, les règles ci-dessous pourraient passer sans rien contrôler.
      final internal = _links.where((l) => !l.to.contains(':'));
      expect(internal, isNotEmpty);
      expect(_shortLinks(internal.where((l) => !_code.containsKey(l.to))),
          isEmpty);
    });

    test('1. services, règles, modèles, outils et pièces : ni page, ni app/',
        () {
      _expectOnly(
        _shortLinks(_links.where((l) =>
            _isIn(
                l.from, ['services', 'rules', 'models', 'utils', 'widgets']) &&
            _isIn(l.to, ['pages', 'app']))),
        {},
      );
      // Une page n'importe pas ce qui l'assemble : elle lit l'onglet affiché
      // dans utils/current_tab.
      _expectOnly(
        _shortLinks(_links
            .where((l) => _isIn(l.from, ['pages']) && _isIn(l.to, ['app']))),
        {},
      );
    });

    test('2. les modèles n\'importent pas l\'accès aux données', () {
      _expectOnly(
        _shortLinks(_links.where((l) =>
            _isIn(l.from, ['models']) &&
            l.to == 'lib/services/ecodiet_api.dart')),
        {},
      );
    });

    test('3. Supabase reste dans les services et le démarrage', () {
      final instance = RegExp(r'\bSupabase\s*\.\s*instance\b');
      final comment = RegExp(r'^\s*//.*$', multiLine: true);
      _expectOnly({
        for (final MapEntry(key: path, value: text) in _code.entries)
          if (path != 'lib/main.dart' &&
              instance.hasMatch(text.replaceAll(comment, '')))
            _short(path),
      }, {});
      _expectOnly(
        _shortLinks(_links.where((l) =>
            l.to.startsWith('package:supabase') &&
            l.from != 'lib/main.dart' &&
            !_isIn(l.from, ['services']))),
        {},
      );
    });

    test('4. aucun contrôleur n\'importe une page', () {
      _expectOnly(
        _shortLinks(_links.where(_isControllerToPage)),
        {},
      );
    });

    test('5. aucun cycle d\'imports', () {
      // L'API vide les favoris à la déconnexion ; les favoris s'enregistrent
      // par l'API. Cycle gardé exprès (docs/ROADMAP.md, « Décisions »).
      _expectOnly(
        _cycles(),
        {'services/ecodiet_api ↔ services/favorites_service'},
      );
    });

    test('6. liens entre dossiers d\'écrans : seulement ceux déjà admis', () {
      // Un contrôleur qui importe une page relève de la règle 4.
      _expectOnly(
        _shortLinks(_links.where((l) =>
            _screen(l.from) != null &&
            _screen(l.to) != null &&
            _screen(l.from) != _screen(l.to) &&
            !_isControllerToPage(l))),
        {
          'pages/create_account/taste_step → pages/taste/taste_summary',
          'pages/create_account/taste_step → pages/taste/taste_swipe_deck',
          'pages/home/home_page → pages/taste/taste_entry',
          'pages/profile/profile_controller → pages/home/home_controller',
          'pages/profile/profile_page → pages/taste/taste_entry',
        },
      );
    });

    test('8. toute page est dans le dossier de son écran', () {
      _expectOnly({
        for (final path in _code.keys)
          if (path.startsWith('lib/pages/') && path.split('/').length < 4)
            _short(path),
      }, {});
    });

    test('9. les règles n\'importent ni service, ni page, ni pièce', () {
      _expectOnly(
        _shortLinks(_links.where((l) =>
            _isIn(l.from, ['rules']) &&
            _isIn(l.to, ['services', 'pages', 'widgets']))),
        {},
      );
    });

    test('10. pièces partagées : deux seulement accèdent aux données', () {
      // Les autres n'appellent ni l'API ni un service.
      _expectOnly(
        _shortLinks(_links.where(
            (l) => _isIn(l.from, ['widgets']) && _isIn(l.to, ['services']))),
        {
          'widgets/account/goal_picker → services/ecodiet_api',
          'widgets/account/public_profile_editor → services/ecodiet_api',
          'widgets/account/public_profile_editor → services/social_service',
        },
      );
    });

    test('11. ces écrans lisent les données par leur contrôleur seulement', () {
      // Écrans de l'étape 5 (docs/ROADMAP.md) : y ajouter user_profile, puis
      // quiz, quand ils reçoivent leur contrôleur.
      const screens = {'feed'};
      for (final screen in screens) {
        expect(_code.keys,
            contains('lib/pages/$screen/${screen}_controller.dart'));
      }
      _expectOnly(
        _shortLinks(_links.where((l) =>
            screens.contains(_screen(l.from)) &&
            !l.from.endsWith('_controller.dart') &&
            l.to == 'lib/services/ecodiet_api.dart')),
        {},
      );
    });
  });

  test('7. liens et chemins cités dans la documentation : tous existants', () {
    expect(_docs, contains('CLAUDE.md'));
    expect(_docs, contains('docs/ROADMAP.md'));
    _expectOnly(
      {
        for (final doc in _docs)
          for (final cited in _missingPaths(doc)) '$doc : $cited',
      },
      {
        // Réglages personnels, jamais dans Git.
        'CLAUDE.md : .claude/beta.env',
        // Prévus par le chantier, pas encore créés.
        'docs/ROADMAP.md : docs/ARCHITECTURE.md',
      },
    );
  });
}

bool _isControllerToPage(_Link link) =>
    link.from.endsWith('_controller.dart') && link.to.endsWith('_page.dart');

/// Dossier d'écran d'un fichier : « home » pour `pages/home/…`, `null` hors de
/// `pages/`.
String? _screen(String path) {
  const pages = 'lib/pages/';
  if (!path.startsWith(pages)) return null;
  return path.substring(pages.length).split('/').first;
}

/// Groupes de fichiers qui s'importent en boucle, sous la forme « a ↔ b ».
Set<String> _cycles() {
  final imports = <String, Set<String>>{};
  for (final link in _links) {
    if (_code.containsKey(link.to)) (imports[link.from] ??= {}).add(link.to);
  }

  /// Tout ce qu'on atteint depuis [start] en suivant les imports.
  Set<String> reachedFrom(String start) {
    final reached = <String>{};
    final pending = [...?imports[start]];
    while (pending.isNotEmpty) {
      final file = pending.removeLast();
      if (reached.add(file)) pending.addAll(imports[file] ?? const {});
    }
    return reached;
  }

  final reached = {for (final file in _code.keys) file: reachedFrom(file)};
  return {
    for (final file in _code.keys)
      if (reached[file]!.contains(file))
        // `_code` est trié : un même groupe s'écrit toujours pareil.
        [
          for (final other in _code.keys)
            if (reached[file]!.contains(other) &&
                reached[other]!.contains(file))
              _short(other),
        ].join(' ↔ '),
  };
}

/// Documentation à jour ; les archives racontent le passé.
final List<String> _docs = [
  for (final path in [
    ..._filesIn('.', recursive: false),
    ..._filesIn('docs'),
    ..._filesIn('supabase'),
  ])
    if (path.endsWith('.md') && !path.startsWith('docs/archives/')) path,
];

/// Dossiers où chercher un fichier cité. `android/` et `ios/` ne sont pas
/// cités en détail, et se remplissent de fichiers produits par les outils.
const _folders = [
  '.github',
  'assets',
  'docs',
  'lib',
  'scripts',
  'supabase',
  'test',
  'web',
];

/// Fichiers et dossiers du projet, ces derniers avec « / » à la fin.
final Set<String> _project = () {
  final files = [
    ..._filesIn('.', recursive: false),
    // Sans les sous-dossiers : `.claude/` peut contenir des copies du projet.
    ..._filesIn('.claude', recursive: false),
    for (final folder in _folders) ..._filesIn(folder),
  ];
  return {
    for (final file in files)
      // Absent d'une copie neuve du projet : le résultat doit être le même
      // sur tous les ordinateurs.
      if (file != '.claude/beta.env') ...[
        file,
        for (final slash in '/'.allMatches(file)) file.substring(0, slash.end),
      ],
  };
}();

final _markdownLink = RegExp(r'\]\(([^)\s]+)\)');
final _webAddress = RegExp(r'\w+://\S+');
final _citedPath = RegExp(r'[\w.*<>/-]+');
final _fileName =
    RegExp(r'\.(dart|py|sh|md|sql|ya?ml|jsonc?|html|xml|txt|png|env)$');

/// Liens et chemins de [doc] qui ne mènent nulle part :
/// - liens `[texte](chemin)`, à partir du dossier de [doc] ;
/// - chemins complets (`lib/pages/quiz/quiz_page.dart`), à partir de la racine ;
/// - noms courts (`quiz_page.dart`, `quiz/demo.sql`), n'importe où. Pas dans
///   ROADMAP.md, qui nomme aussi les fichiers d'avant et d'après le chantier.
///
/// `*` et `<nom>` valent n'importe quel nom.
Set<String> _missingPaths(String doc) {
  final text = File(doc).readAsStringSync();
  final missing = <String>{};

  for (final match in _markdownLink.allMatches(text)) {
    final target = match[1]!.split('#').first;
    if (target.isEmpty || target.contains(':')) continue;
    final path = Uri.parse('/$doc').resolve(target).path.substring(1);
    if (!_project.contains(path) && !_project.contains('$path/')) {
      missing.add(target);
    }
  }

  final prose =
      text.replaceAll(_markdownLink, ']').replaceAll(_webAddress, ' ');
  for (final match in _citedPath.allMatches(prose)) {
    // Point de fin de phrase.
    final cited = match[0]!.replaceFirst(RegExp(r'\.+$'), '');
    final complete =
        [..._folders, '.claude'].any((f) => cited.startsWith('$f/'));
    final short = doc != 'docs/ROADMAP.md' && _fileName.hasMatch(cited);
    if (!complete && !short) continue;
    final name =
        cited.split(RegExp(r'\*|<\w+>')).map(RegExp.escape).join('[^/]+');
    final pattern = RegExp('${complete ? '^' : '(^|/)'}$name/?\$');
    if (!_project.any(pattern.hasMatch)) missing.add(cited);
  }
  return missing;
}
