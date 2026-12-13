import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show FlutterAuthClientOptions, Supabase;
import 'app/app_routes.dart';
import 'app/app_theme.dart';
import 'pages/login/reset_password_page.dart';
import 'services/carbon_calculator.dart';
import 'services/nutrition_calculator.dart';
import 'services/ecodiet_api.dart';
import 'services/season_calendar.dart';
import 'services/supabase_settings.dart';
import 'utils/app_log.dart';
import 'widgets/app_navigation.dart';
import 'utils/app_colors.dart';

/// Adresse demandée au lancement (ex. `/reset_password?token=…`), lue avant
/// que l'écran de chargement ne remette l'adresse du navigateur à `/`.
String _launchRoute = '/';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  _launchRoute = WidgetsBinding.instance.platformDispatcher.defaultRouteName;
  runApp(const BootstrapApp());
}

class BootstrapApp extends StatefulWidget {
  const BootstrapApp({super.key});

  @override
  State<BootstrapApp> createState() => _BootstrapAppState();
}

class _BootstrapAppState extends State<BootstrapApp> {
  late final Future<void> _startup =
      _initialize().catchError(_traceStartupError);

  /// Garde une trace, puis laisse l'écran d'erreur s'afficher.
  Never _traceStartupError(Object error, StackTrace stack) {
    appLog.e('Erreur au démarrage', error: error, stackTrace: stack);
    Error.throwWithStackTrace(error, stack);
  }

  Future<void> _initialize() async {
    final api = EcoDietApi();

    // Catalogue, photos, comptes et données du compte viennent de Supabase,
    // la seule source de données de l'app.
    final settings = SupabaseSettings.compiled;
    if (settings == null) {
      throw StateError(
        'Configuration manquante : SUPABASE_URL et SUPABASE_ANON_KEY sont '
        'nécessaires.',
      );
    }
    // La session est gardée dans le navigateur et renouvelée seule. Les
    // liens des e-mails sont traités par l'app elle-même (route
    // /reset_password), pas lus automatiquement dans l'adresse.
    await Supabase.initialize(
      url: settings.url,
      publishableKey: settings.anonKey,
      authOptions: const FlutterAuthClientOptions(detectSessionInUri: false),
    );
    api.configureSupabase(
      url: settings.url,
      anonKey: settings.anonKey,
      accountClient: Supabase.instance.client,
    );
    appLog.i('Données : Supabase (debug: $kDebugMode)');

    // Calendrier de saison et impact carbone des ingrédients : sans eux, les
    // cartes n'ont simplement pas de badge.
    try {
      await SeasonCalendar.load();
    } catch (error, stack) {
      appLog.w('Calendrier de saison non chargé',
          error: error, stackTrace: stack);
    }
    try {
      await CarbonCalculator.load();
    } catch (error, stack) {
      appLog.w('Impact carbone non chargé', error: error, stackTrace: stack);
    }
    try {
      await NutritionCalculator.load();
    } catch (error, stack) {
      appLog.w('Valeurs nutritionnelles non chargées',
          error: error, stackTrace: stack);
    }

    // Restaure la session utilisateur si elle existe ; sinon l'app s'ouvre
    // sans compte.
    try {
      await api.restoreSession().timeout(const Duration(seconds: 5));
    } catch (error, stack) {
      appLog.w('Session non restaurée au démarrage',
          error: error, stackTrace: stack);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _startup,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _ErrorApp(
              'Erreur au démarrage d\'EcoDiet : ${snapshot.error}');
        }
        if (snapshot.connectionState == ConnectionState.done) {
          return const MyApp();
        }
        return const MaterialApp(
          home: Scaffold(
            backgroundColor: AppColors.beige,
            body: Center(
              child: CircularProgressIndicator(color: AppColors.green),
            ),
          ),
        );
      },
    );
  }
}

class _ErrorApp extends StatelessWidget {
  final String message;
  const _ErrorApp(this.message);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: Center(
          child: Text(message),
        ),
      ),
    );
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final api = EcoDietApi();
    return MaterialApp(
      title: 'EcoDiet',
      navigatorKey: appNavigatorKey,
      navigatorObservers: [appPageTracker],
      // Sur ordinateur, barre de navigation fixe à gauche de toutes les
      // pages (lib/widgets/app_navigation.dart).
      builder: (context, child) =>
          AppFrame(child: child ?? const SizedBox.shrink()),
      theme: buildAppTheme(),
      initialRoute: _launchRoute != '/'
          ? _launchRoute
          : (api.isLoggedIn ? '/home' : '/login'),
      // L'adresse du navigateur prime : un lien `#/reset_password?token=…`
      // ouvre directement la page du nouveau mot de passe.
      onGenerateInitialRoutes: (initialRoute) {
        final uri = Uri.parse(initialRoute);
        if (uri.path == '/reset_password') {
          return [
            MaterialPageRoute(
              settings: const RouteSettings(name: '/reset_password'),
              builder: (_) =>
                  ResetPasswordPage(token: uri.queryParameters['token'] ?? ''),
            ),
          ];
        }
        final fallback = api.isLoggedIn ? '/home' : '/login';
        final name = directRoutes.contains(uri.path) ? uri.path : fallback;
        return [
          MaterialPageRoute(
            settings: RouteSettings(name: name),
            builder: appRoutes[name]!,
          ),
        ];
      },
      routes: appRoutes,
    );
  }
}
