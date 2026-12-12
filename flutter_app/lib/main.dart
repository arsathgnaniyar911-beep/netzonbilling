import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'firebase_options.dart';
import 'models/models.dart';
import 'screens/calculator_screen.dart';
import 'screens/customers_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/expenses_screen.dart';
import 'screens/invoices_screen.dart';
import 'screens/monthly_pnl_screen.dart';
import 'screens/payments_screen.dart';
import 'screens/reports_screen.dart';
import 'screens/settings_screen.dart';
import 'services/auth_service.dart';
import 'services/firestore_service.dart';
import 'state/app_state.dart';
import 'theme/netzone_theme.dart';
import 'widgets/app_shell.dart';
import 'widgets/auth_screen.dart';
import 'widgets/intro_splash.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  String? firebaseInitError;
  try {
    if (!kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android &&
        !DefaultFirebaseOptions.hasConfiguredAndroidOptions) {
      // Automatically reads android/app/google-services.json when present
      await Firebase.initializeApp();
    } else {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }

    final db = FirebaseFirestore.instanceFor(
      app: Firebase.app(),
      databaseId: DefaultFirebaseOptions.firestoreDatabaseId,
    );
    db.settings = const Settings(persistenceEnabled: true);
  } catch (e) {
    firebaseInitError =
        'Firebase initialization failed. Ensure google-services.json is placed in android/app/ (error: $e).';
    debugPrint(firebaseInitError);
  }

  final appState = AppState(
    authService: AuthService(),
    firestoreService: FirestoreService(),
    firebaseInitError: firebaseInitError,
  )..start();

  runApp(NetzoneApp(appState: appState));
}

class NetzoneApp extends StatefulWidget {
  final AppState appState;

  const NetzoneApp({super.key, required this.appState});

  @override
  State<NetzoneApp> createState() => _NetzoneAppState();
}

class _NetzoneAppState extends State<NetzoneApp> {
  final GlobalKey<ScaffoldMessengerState> _messengerKey =
      GlobalKey<ScaffoldMessengerState>();
  StreamSubscription<AppNotification>? _notifSub;

  @override
  void initState() {
    super.initState();
    _notifSub = widget.appState.notifications.listen((n) {
      _messengerKey.currentState?.showSnackBar(
        SnackBar(
          content: Text(n.message),
          backgroundColor: n.isError
              ? NetzoneColors.statusError
              : NetzoneColors.navyPrimary,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
        ),
      );
    });
  }

  @override
  void dispose() {
    _notifSub?.cancel();
    super.dispose();
  }

  Widget _buildActiveScreen(AppState app) {
    switch (app.activeTab) {
      case AppTab.dashboard:
        return DashboardScreen(appState: app);
      case AppTab.invoices:
        return InvoicesScreen(appState: app);
      case AppTab.customers:
        return CustomersScreen(appState: app);
      case AppTab.payments:
        return PaymentsScreen(appState: app);
      case AppTab.calculator:
        return CalculatorScreen(appState: app);
      case AppTab.expenses:
        return ExpensesScreen(appState: app);
      case AppTab.pnl:
        return MonthlyPnLScreen(appState: app);
      case AppTab.reports:
        return ReportsScreen(appState: app);
      case AppTab.settings:
        return SettingsScreen(appState: app);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.appState,
      builder: (context, _) {
        final app = widget.appState;

        Widget homeContent;
        if (!app.authReady) {
          homeContent = const Scaffold(
            backgroundColor: NetzoneColors.navyPrimary,
            body: Center(
              child: CircularProgressIndicator(color: Colors.white),
            ),
          );
        } else if (!app.isAuthorized) {
          homeContent = AuthScreen(appState: app);
        } else {
          homeContent = AppShell(
            appState: app,
            child: _buildActiveScreen(app),
          );
        }

        return MaterialApp(
          title: 'Netzone Business Manager',
          debugShowCheckedModeBanner: false,
          scaffoldMessengerKey: _messengerKey,
          theme: NetzoneTheme.buildTheme(),
          home: Stack(
            children: [
              homeContent,
              if (!app.splashDone)
                Positioned.fill(
                  child: IntroSplash(
                    logoWhiteUrl: app.rawSettings?.logoWhiteUrl,
                    onFinished: app.markSplashDone,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
