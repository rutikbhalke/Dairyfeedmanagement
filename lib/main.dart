import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'firebase_options.dart';
import 'repositories/dairy_repository.dart';
import 'repositories/firestore_dairy_repository.dart';
import 'repositories/in_memory_dairy_repository.dart';
import 'screens/app_shell.dart';
import 'services/auth_service.dart';
import 'services/preferences_service.dart';
import 'state/app_state.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  late DairyRepository repository;
  FirestoreDairyRepository? firestoreRepo;
  String? startupSyncError;

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    firestoreRepo = FirestoreDairyRepository(
      clockProvider: DateTime.now,
    );
    await firestoreRepo.initialize();
    repository = firestoreRepo;
  } catch (error) {
    debugPrint('Firebase/Firestore initialization fallback: $error');
    startupSyncError = 'Firebase sync error: $error';
    repository = InMemoryDairyRepository(clockProvider: DateTime.now);
  }

  final appState = AppState(
    repository: repository,
    preferences: SharedPreferencesService(),
    authService: firestoreRepo != null
        ? FirebaseAuthService()
        : InMemoryAuthService(),
    clockProvider: DateTime.now,
  );
  if (firestoreRepo != null) {
    firestoreRepo.onSnapshotChanged = appState.handleRemoteSnapshotUpdate;
    firestoreRepo.onSyncError = appState.reportSyncError;
  }
  if (startupSyncError != null) {
    appState.reportSyncError(startupSyncError);
  }
  await appState.loadPreferences();
  runApp(DairyFeedApp(appState: appState));
}

class DairyFeedApp extends StatelessWidget {
  const DairyFeedApp({
    super.key,
    required this.appState,
  });

  final AppState appState;

  factory DairyFeedApp.inMemory({
    DairyRepository? repository,
    PreferencesService? preferences,
  }) {
    final state = AppState(
      repository: repository ?? InMemoryDairyRepository(),
      preferences: preferences ?? SharedPreferencesService(),
    );
    return DairyFeedApp(appState: state);
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<AppState>.value(
      value: appState,
      child: Consumer<AppState>(
        builder: (context, state, _) {
          AppTheme.activePreset = state.themePreset;
          return MaterialApp(
            title: state.strings.appTitle,
            debugShowCheckedModeBanner: false,
            themeMode: state.themeMode,
            theme: AppTheme.lightTheme(state.themePreset),
            darkTheme: AppTheme.darkTheme(state.themePreset),
            locale: Locale(state.language.code),
            supportedLocales: const [
              Locale('en'),
              Locale('mr'),
            ],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            builder: (context, child) => _MobileViewportFrame(
              child: child ?? const SizedBox.shrink(),
            ),
            home: const AppShell(),
          );
        },
      ),
    );
  }
}

/// Constrains wide desktop/browser viewports to a centered mobile-app frame
/// while rendering full-bleed on mobile-sized screens.
class _MobileViewportFrame extends StatelessWidget {
  const _MobileViewportFrame({required this.child});

  final Widget child;

  static const double _maxMobileWidth = 430;
  static const double _breakpointWidth = 520;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth <= _breakpointWidth) {
          return child;
        }

        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;
        final frameColors = AppTheme.outerFrameColors(
          theme.brightness,
          context.watch<AppState>().themePreset,
        );
        final outerBg = frameColors.background;
        final borderColor = frameColors.border;
        final frameWidth = constraints.maxWidth < _maxMobileWidth
            ? constraints.maxWidth
            : _maxMobileWidth;
        final mediaQuery = MediaQuery.of(context);

        return ColoredBox(
          color: outerBg,
          child: Center(
            child: Container(
              width: frameWidth,
              height: constraints.maxHeight,
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor,
                border: Border.symmetric(
                  vertical: BorderSide(color: borderColor, width: 1),
                ),
                boxShadow: [
                  BoxShadow(
                    color:
                        Colors.black.withValues(alpha: isDark ? 0.45 : 0.08),
                    blurRadius: 28,
                    spreadRadius: 2,
                  ),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: MediaQuery(
                data: mediaQuery.copyWith(
                  size: Size(frameWidth, constraints.maxHeight),
                ),
                child: child,
              ),
            ),
          ),
        );
      },
    );
  }
}