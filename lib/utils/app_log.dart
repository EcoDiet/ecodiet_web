import 'package:logger/logger.dart';

/// Journaux affichés aussi hors du mode debug quand l'app est lancée avec
/// `--dart-define=APP_LOG=true` (lancement local, voir `.claude/launch.json`).
/// Le site publié ne le passe pas : il reste muet.
const _forceLogs = bool.fromEnvironment('APP_LOG');

/// Journal de l'app (console du navigateur), un seul pour tous les fichiers.
/// Affiché en mode debug, ou partout avec `APP_LOG=true` (sans les traces).
final Logger appLog = Logger(
  filter: _forceLogs ? ProductionFilter() : DevelopmentFilter(),
  level: _forceLogs ? Level.debug : null,
);
