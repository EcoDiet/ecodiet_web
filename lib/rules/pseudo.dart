/// Même règle que la base (migration 20261209180000) : 3 à 30 caractères,
/// lettres sans accent, chiffres, point et tiret bas.
final pseudoPattern = RegExp(r'^[A-Za-z0-9_.]{3,30}$');

/// Message à afficher si [pseudo] n'a pas le bon format, `null` sinon.
String? pseudoFormatError(String pseudo) {
  final p = pseudo.trim();
  if (p.isEmpty) return 'Choisis un pseudo.';
  if (p.length < 3) return '3 caractères au moins.';
  if (p.length > 30) return '30 caractères au plus.';
  if (!pseudoPattern.hasMatch(p)) {
    return 'Lettres sans accent, chiffres, point ou tiret bas, sans espace.';
  }
  return null;
}
