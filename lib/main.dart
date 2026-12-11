import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show FlutterAuthClientOptions, Supabase;
import 'pages/login_page.dart';
import 'pages/login/reset_password_page.dart';
import 'pages/create_account_page.dart';
import 'pages/feed_page.dart';
import 'pages/home_page.dart';
import 'pages/recipe_infos_page.dart';
import 'pages/profile_page.dart';
import 'pages/quiz_page.dart';
import 'pages/folder_page.dart';
import 'pages/taste_swipe_page.dart';
import 'pages/publish_recipe_page.dart';
import 'pages/user_profile_page.dart';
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
    final baseTextTheme = GoogleFonts.interTextTheme();
    final titleTextTheme = GoogleFonts.montserratTextTheme();

    final mainTextTheme = baseTextTheme.copyWith(
      displayLarge: titleTextTheme.displayLarge,
      displayMedium: titleTextTheme.displayMedium,
      displaySmall: titleTextTheme.displaySmall,
      headlineLarge: titleTextTheme.headlineLarge,
      headlineMedium: titleTextTheme.headlineMedium,
      headlineSmall: titleTextTheme.headlineSmall,
      titleLarge: titleTextTheme.titleLarge,
      titleMedium: titleTextTheme.titleMedium,
      titleSmall: titleTextTheme.titleSmall,
    );

    final api = EcoDietApi();
    return MaterialApp(
      title: 'EcoDiet',
      navigatorKey: appNavigatorKey,
      navigatorObservers: [appPageTracker],
      // Sur ordinateur, barre de navigation fixe à gauche de toutes les
      // pages (lib/widgets/app_navigation.dart).
      builder: (context, child) =>
          AppFrame(child: child ?? const SizedBox.shrink()),
      theme: ThemeData(
        textTheme: mainTextTheme,
        scaffoldBackgroundColor: AppColors.beige,
        colorScheme: const ColorScheme.light(
          primary: AppColors.green,
          secondary: AppColors.orange,
        ),
        appBarTheme: AppBarTheme(
          backgroundColor: AppColors.beige,
          iconTheme: const IconThemeData(color: AppColors.orange),
          titleTextStyle: GoogleFonts.montserrat(
            color: AppColors.text,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
          elevation: 0,
        ),
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: AppColors.lightGreen),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: AppColors.lightGreen, width: 2),
          ),
          prefixIconColor: AppColors.orange,
        ),
      ),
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
        final name = _directRoutes.contains(uri.path) ? uri.path : fallback;
        return [
          MaterialPageRoute(
            settings: RouteSettings(name: name),
            builder: _routes[name]!,
          ),
        ];
      },
      routes: _routes,
    );
  }
}

/// Toutes les pages de l'app, par adresse.
final Map<String, WidgetBuilder> _routes = {
  '/login': (context) => const LoginPage(),
  '/create_account': (context) => const CreateAccountPage(),
  '/home': (context) => const MyHomePage(),
  '/profile': (context) => const ProfilePage(),
  '/taste': (context) => const TasteSwipePage(),
  '/publish': (context) => const PublishRecipePage(),
  '/user': (context) {
    final args =
        ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>?;
    return UserProfilePage(userId: args?['id'] as String?);
  },
  '/recipe': (context) {
    final args =
        ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>?;
    return RecipeInfosPage(
      id: args?['id'] as String?,
      title: args?['title'] as String?,
      description: args?['description'] as String?,
    );
  },
  '/quiz': (context) {
    final args =
        ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>?;
    return QuizPage(
      id: args?['id'] as String?,
      title: args?['title'] as String?,
      description: args?['description'] as String?,
    );
  },
  '/folder': (context) {
    final args =
        ModalRoute.of(context)!.settings.arguments as Map<String, dynamic>?;
    return FolderPage(
      id: args?['id'] as String?,
      label: args?['label'] as String?,
      color: args?['color'] as Color?,
    );
  },
};

/// Pages qu'on peut ouvrir directement depuis l'adresse du navigateur (les
/// autres attendent des arguments).
const _directRoutes = {
  '/login',
  '/create_account',
  '/home',
  '/profile',
  '/taste'
};

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key});

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  /// Onglet affiché, partagé avec la barre compacte des autres pages.
  int get selectedIndex => currentTab.value;

  @override
  void initState() {
    super.initState();
    currentTab.addListener(_onTabChanged);
  }

  @override
  void dispose() {
    currentTab.removeListener(_onTabChanged);
    super.dispose();
  }

  void _onTabChanged() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final Widget page = switch (selectedIndex) {
      0 => const HomePage(),
      1 => const FeedPage(),
      2 => const FolderPage(
          id: 'favorites',
          label: 'Favoris',
          color: AppColors.orangeDark,
          showBackButton: false,
        ),
      _ => const ProfilePage(),
    };

    // La barre de navigation (à gauche sur ordinateur, en bas sur téléphone)
    // est dans le cadre de l'app (AppFrame) : fixe d'une page à l'autre.
    return Scaffold(body: page);
  }
}
