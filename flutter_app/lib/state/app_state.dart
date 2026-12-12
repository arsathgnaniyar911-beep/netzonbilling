import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../models/models.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';

class AppNotification {
  final String message;
  final bool isError;
  const AppNotification(this.message, {this.isError = false});
}

class AppState extends ChangeNotifier {
  final AuthService authService;
  final FirestoreService firestoreService;

  User? _user;
  bool _authReady = false;
  bool _authBusy = false;
  String? _authError;
  String? _firebaseInitError;

  bool _isOnline = true;
  bool _splashDone = false;

  AppTab _activeTab = AppTab.dashboard;
  final List<AppTab> _tabHistory = [AppTab.dashboard];

  int newInvoiceSignal = 0;
  int addExpenseSignal = 0;
  int recordPaymentSignal = 0;

  BusinessSettings? _settings;
  List<Customer> _customers = const [];
  List<Invoice> _invoices = const [];
  List<JobCosting> _jobCostings = const [];
  List<Expense> _expenses = const [];
  List<Payment> _payments = const [];
  bool _dataLoading = false;

  StreamSubscription<User?>? _authSub;
  StreamSubscription<List<ConnectivityResult>>? _connSub;
  final List<StreamSubscription<dynamic>> _dataSubs = [];

  final StreamController<AppNotification> _notificationsController =
      StreamController<AppNotification>.broadcast();

  AppState({
    required this.authService,
    required this.firestoreService,
    String? firebaseInitError,
  }) : _firebaseInitError = firebaseInitError;

  User? get user => _user;
  bool get isAuthorized => AuthService.isAuthorizedUser(_user);
  bool get authReady => _authReady;
  bool get authBusy => _authBusy;
  String? get authError => _authError;
  String? get firebaseInitError => _firebaseInitError;
  bool get isOnline => _isOnline;
  bool get splashDone => _splashDone;
  AppTab get activeTab => _activeTab;
  bool get canPopTabHistory => _tabHistory.length > 1;

  BusinessSettings get settings =>
      _settings ?? BusinessSettings.defaults(_user?.uid ?? '', _user?.email);
  BusinessSettings? get rawSettings => _settings;
  List<Customer> get customers => _customers;
  List<Invoice> get invoices => _invoices;
  List<JobCosting> get jobCostings => _jobCostings;
  List<Expense> get expenses => _expenses;
  List<Payment> get payments => _payments;
  bool get dataLoading => _dataLoading;

  Stream<AppNotification> get notifications => _notificationsController.stream;

  void start() {
    _initConnectivity();
    if (_firebaseInitError != null) {
      _authReady = true;
      notifyListeners();
      return;
    }

    _authSub = authService.authStateChanges().listen((u) async {
      if (u != null && !AuthService.isAuthorizedUser(u)) {
        await authService.signOutUser();
        _user = null;
        _authError = unauthorizedAccessMessage;
        _authReady = true;
        _clearData();
        notifyListeners();
        return;
      }

      final previousUid = _user?.uid;
      _user = u;
      _authReady = true;

      if (u == null) {
        _clearData();
      } else if (u.uid != previousUid) {
        _authError = null;
        await _attachDataListeners(u);
      }
      notifyListeners();
    });
  }

  Future<void> _initConnectivity() async {
    try {
      final results = await Connectivity().checkConnectivity();
      _isOnline = !results.every((r) => r == ConnectivityResult.none);
      notifyListeners();
      _connSub = Connectivity().onConnectivityChanged.listen((results) {
        final next = !results.every((r) => r == ConnectivityResult.none);
        if (next != _isOnline) {
          _isOnline = next;
          notifyListeners();
        }
      });
    } catch (_) {
      _isOnline = true;
    }
  }

  Future<void> _attachDataListeners(User user) async {
    _cancelDataSubs();
    _dataLoading = true;
    notifyListeners();

    try {
      await firestoreService.testFirestoreConnection();
      final ensured = await firestoreService.ensureBusinessSettings(
        user.uid,
        user.email,
      );
      _settings = ensured;
    } catch (e) {
      debugPrint('Settings bootstrap warning: $e');
    }

    _dataSubs.add(
      firestoreService.subscribeToSettings(user.uid).listen(
        (s) {
          if (s != null) {
            _settings = s;
            notifyListeners();
          }
        },
        onError: (e) => debugPrint('Settings stream error: $e'),
      ),
    );
    _dataSubs.add(
      firestoreService.subscribeToCustomers(user.uid).listen(
        (list) {
          _customers = list;
          _dataLoading = false;
          notifyListeners();
        },
        onError: (e) => debugPrint('Customers stream error: $e'),
      ),
    );
    _dataSubs.add(
      firestoreService.subscribeToInvoices(user.uid).listen(
        (list) {
          _invoices = list;
          _dataLoading = false;
          notifyListeners();
        },
        onError: (e) => debugPrint('Invoices stream error: $e'),
      ),
    );
    _dataSubs.add(
      firestoreService.subscribeToJobCostings(user.uid).listen(
        (list) {
          _jobCostings = list;
          notifyListeners();
        },
        onError: (e) => debugPrint('JobCostings stream error: $e'),
      ),
    );
    _dataSubs.add(
      firestoreService.subscribeToExpenses(user.uid).listen(
        (list) {
          _expenses = list;
          notifyListeners();
        },
        onError: (e) => debugPrint('Expenses stream error: $e'),
      ),
    );
    _dataSubs.add(
      firestoreService.subscribeToPayments(user.uid).listen(
        (list) {
          _payments = list;
          notifyListeners();
        },
        onError: (e) => debugPrint('Payments stream error: $e'),
      ),
    );
  }

  void _cancelDataSubs() {
    for (final s in _dataSubs) {
      s.cancel();
    }
    _dataSubs.clear();
  }

  void _clearData() {
    _cancelDataSubs();
    _settings = null;
    _customers = const [];
    _invoices = const [];
    _jobCostings = const [];
    _expenses = const [];
    _payments = const [];
    _dataLoading = false;
    _activeTab = AppTab.dashboard;
    _tabHistory
      ..clear()
      ..add(AppTab.dashboard);
  }

  void markSplashDone() {
    if (_splashDone) return;
    _splashDone = true;
    notifyListeners();
  }

  void navigateTo(AppTab tab) {
    if (_activeTab == tab) return;
    _activeTab = tab;
    if (_tabHistory.isEmpty || _tabHistory.last != tab) {
      _tabHistory.add(tab);
      if (_tabHistory.length > 20) {
        _tabHistory.removeAt(0);
      }
    }
    notifyListeners();
  }

  bool popTab() {
    if (_tabHistory.length <= 1) return false;
    _tabHistory.removeLast();
    _activeTab = _tabHistory.last;
    notifyListeners();
    return true;
  }

  void triggerNewInvoice() {
    newInvoiceSignal++;
    navigateTo(AppTab.invoices);
  }

  void triggerRecordPayment() {
    recordPaymentSignal++;
    navigateTo(AppTab.payments);
  }

  void triggerAddExpense() {
    addExpenseSignal++;
    navigateTo(AppTab.expenses);
  }

  Future<void> signInWithGoogle() async {
    if (_firebaseInitError != null) {
      _authError = _firebaseInitError;
      notifyListeners();
      return;
    }
    _authBusy = true;
    _authError = null;
    notifyListeners();
    try {
      await authService.signInWithGoogle();
    } catch (e) {
      final msg = AuthService.formatFirebaseAuthError(e);
      if (msg.isNotEmpty) {
        _authError = msg;
      }
    } finally {
      _authBusy = false;
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    try {
      await authService.signOutUser();
      _authError = null;
    } catch (e) {
      notify(AuthService.formatFirebaseAuthError(e), isError: true);
    }
  }

  void notify(String message, {bool isError = false}) {
    _notificationsController.add(AppNotification(message, isError: isError));
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _connSub?.cancel();
    _cancelDataSubs();
    _notificationsController.close();
    super.dispose();
  }
}
