import { useCallback, useEffect, useRef, useState } from 'react';
import { App as CapacitorApp } from '@capacitor/app';
import { Capacitor } from '@capacitor/core';
import { onIdTokenChanged, type User } from 'firebase/auth';
import {
  auth,
  completeGoogleRedirectSignIn,
  formatFirebaseAuthError,
  isAuthorizedUser,
  isExpiredSessionError,
  isNetworkFirebaseError,
  signOutUser,
  testFirestoreConnection,
  UNAUTHORIZED_ACCESS_MESSAGE,
} from './firebase';
import {
  defaultSettingsForUser,
  ensureBusinessSettings,
  subscribeToCollection,
  subscribeToSettings,
} from './services/firestoreService';
import type {
  AppTab,
  BusinessSettings,
  Customer,
  Expense,
  Invoice,
  JobCosting,
  Payment,
} from './types';
import { AuthScreen } from './components/AuthScreen';
import { IntroSplash } from './components/IntroSplash';
import { Layout } from './components/Layout';
import { OfflineBanner } from './components/OfflineBanner';
import { useBrandLogos } from './hooks/useBrandLogos';
import { Dashboard } from './components/Dashboard';
import { Customers } from './components/Customers';
import { Invoices } from './components/Invoices';
import { MaterialCalculator } from './components/MaterialCalculator';
import { Expenses } from './components/Expenses';
import { Payments } from './components/Payments';
import { MonthlyPnL } from './components/MonthlyPnL';
import { MonthEndReports } from './components/MonthEndReports';
import { SettingsView } from './components/SettingsView';


export default function App() {
  const [user, setUser] = useState<User | null>(null);
  const [authReady, setAuthReady] = useState(false);
  const [authError, setAuthError] = useState<string | null>(null);
  const [introVisible, setIntroVisible] = useState(true);

  const [offlineWarning, setOfflineWarning] = useState(false);

  const [activeTab, setActiveTab] = useState<AppTab>('dashboard');
  const tabHistoryRef = useRef<AppTab[]>([]);
  const [newInvoiceSignal, setNewInvoiceSignal] = useState(0);
  const [addExpenseSignal, setAddExpenseSignal] = useState(0);
  const [recordPaymentSignal, setRecordPaymentSignal] = useState(0);
  const [settings, setSettings] = useState<BusinessSettings | null>(null);
  const { whiteLogoSrc: introWhiteLogoSrc } = useBrandLogos(settings);
  const [customers, setCustomers] = useState<Customer[]>([]);
  const [invoices, setInvoices] = useState<Invoice[]>([]);
  const [jobCostings, setJobCostings] = useState<JobCosting[]>([]);
  const [expenses, setExpenses] = useState<Expense[]>([]);
  const [payments, setPayments] = useState<Payment[]>([]);

  const [toast, setToast] = useState<{
    message: string;
    type: 'success' | 'error';
  } | null>(null);

  const notify = useCallback((message: string, type: 'success' | 'error' = 'success') => {
    setToast({ message, type });
  }, []);

  const clearWorkspaceData = useCallback(() => {
    setSettings(null);
    setCustomers([]);
    setInvoices([]);
    setJobCostings([]);
    setExpenses([]);
    setPayments([]);
  }, []);

  const navigateToTab = useCallback((nextTab: AppTab) => {
    setActiveTab((prevTab) => {
      if (prevTab !== nextTab) {
        const stack = tabHistoryRef.current;
        if (stack[stack.length - 1] !== prevTab) {
          stack.push(prevTab);
          if (stack.length > 20) stack.shift();
        }
      }
      return nextTab;
    });
  }, []);

  const handleSignOut = useCallback(async () => {
    setUser(null);
    tabHistoryRef.current = [];
    clearWorkspaceData();
    await signOutUser();
  }, [clearWorkspaceData]);

  useEffect(() => {
    if (!toast) return;
    const t = setTimeout(() => setToast(null), 4000);
    return () => clearTimeout(t);
  }, [toast]);

  const checkFirestoreStatus = useCallback(async () => {
    const res = await testFirestoreConnection();
    setOfflineWarning(res.offline);
  }, []);

  // Verify Firestore connectivity on boot & automatically re-check when internet returns
  useEffect(() => {
    void checkFirestoreStatus();
    const handleOnline = () => {
      void checkFirestoreStatus();
    };
    const handleOffline = () => {
      setOfflineWarning(true);
    };
    window.addEventListener('online', handleOnline);
    window.addEventListener('offline', handleOffline);
    return () => {
      window.removeEventListener('online', handleOnline);
      window.removeEventListener('offline', handleOffline);
    };
  }, [checkFirestoreStatus]);

  // Complete any pending Google Sign-In redirect (used on Android/Capacitor fallback)
  useEffect(() => {
    completeGoogleRedirectSignIn()
      .then(async (redirectUser) => {
        if (redirectUser && !isAuthorizedUser(redirectUser)) {
          setAuthError(UNAUTHORIZED_ACCESS_MESSAGE);
          await signOutUser().catch(() => undefined);
        }
      })
      .catch((err) => {
        setAuthError(formatFirebaseAuthError(err));
      });
  }, []);

  // Listen to Firebase Auth & ID Token state and restrict access to authorized accounts
  useEffect(() => {
    const unsub = onIdTokenChanged(
      auth,
      async (u) => {
        if (!u) {
          setUser(null);
          clearWorkspaceData();
          setAuthReady(true);
          return;
        }

        if (!isAuthorizedUser(u)) {
          setUser(null);
          clearWorkspaceData();
          setAuthError(UNAUTHORIZED_ACCESS_MESSAGE);
          setAuthReady(true);
          try {
            await signOutUser();
          } catch {
            // Ignore sign-out cleanup error
          }
          return;
        }

        setAuthError(null);
        setUser(u);
        setAuthReady(true);
      },
      (err) => {
        setUser(null);
        clearWorkspaceData();
        setAuthError(formatFirebaseAuthError(err));
        setAuthReady(true);
      }
    );
    return () => unsub();
  }, [clearWorkspaceData]);

  // Android hardware back-button behavior (Capacitor)
  useEffect(() => {
    if (!Capacitor.isNativePlatform()) return;

    const listenerPromise = CapacitorApp.addListener('backButton', () => {
      // 1. Close open modal, preview sheet, or mobile drawer first
      const openDialog = document.querySelector('[role="dialog"]');
      if (openDialog) {
        window.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape' }));
        const closeBtn = openDialog.querySelector<HTMLButtonElement>(
          'button[aria-label^="Close"], button[aria-label="Cancel"]'
        );
        closeBtn?.click();
        return;
      }

      // 2. Navigate back through visited tabs before exiting
      if (tabHistoryRef.current.length > 0) {
        const previousTab = tabHistoryRef.current.pop();
        if (previousTab) {
          setActiveTab(previousTab);
          return;
        }
      }

      if (activeTab !== 'dashboard') {
        setActiveTab('dashboard');
        return;
      }

      void CapacitorApp.exitApp();
    });

    return () => {
      void listenerPromise.then((handle) => handle.remove());
    };
  }, [activeTab]);

  // Protect direct URL entry (e.g. /dashboard, /invoices) when unauthenticated or unauthorized
  useEffect(() => {
    if (authReady && (!user || !isAuthorizedUser(user))) {
      if (window.location.pathname !== '/') {
        window.history.replaceState(null, '', '/');
      }
    }
  }, [authReady, user]);

  // Attach Firestore real-time listeners only for an authenticated, authorized Google user
  useEffect(() => {
    if (!authReady || !user || !isAuthorizedUser(user)) return;
    let active = true;

    const initial = defaultSettingsForUser(user.uid, user.email);
    setSettings(initial);

    ensureBusinessSettings(user.uid, user.email).catch(async (err) => {
      if (!active) return;
      if (isExpiredSessionError(err)) {
        setAuthError('Your session expired. Please sign in again to continue.');
        await handleSignOut().catch(() => undefined);
        return;
      }
      if (isNetworkFirebaseError(err)) {
        setOfflineWarning(true);
        notify('Network unavailable. Connect to the internet to sync workspace.', 'error');
        return;
      }
      notify(err instanceof Error ? err.message : 'Unable to initialize workspace.', 'error');
    });

    const handleSubscriptionError = (err: unknown) => {
      if (!active) return;
      if (isExpiredSessionError(err)) {
        setAuthError('Your sign-in session expired or permissions changed. Please sign in again.');
        void handleSignOut().catch(() => undefined);
        return;
      }
      if (isNetworkFirebaseError(err)) {
        setOfflineWarning(true);
        return;
      }
      notify(
        err instanceof Error ? err.message : 'Unable to sync data with Firebase.',
        'error'
      );
    };

    const unsubs = [
      subscribeToSettings(
        user.uid,
        (s) => {
          if (!active) return;
          setOfflineWarning(false);
          setSettings(s);
        },
        handleSubscriptionError
      ),
      subscribeToCollection<Customer>(
        'customers',
        user.uid,
        (d) => active && setCustomers(d),
        handleSubscriptionError
      ),
      subscribeToCollection<Invoice>(
        'invoices',
        user.uid,
        (d) => active && setInvoices(d),
        handleSubscriptionError
      ),
      subscribeToCollection<JobCosting>(
        'jobCostings',
        user.uid,
        (d) => active && setJobCostings(d),
        handleSubscriptionError
      ),
      subscribeToCollection<Expense>(
        'expenses',
        user.uid,
        (d) => active && setExpenses(d),
        handleSubscriptionError
      ),
      subscribeToCollection<Payment>(
        'payments',
        user.uid,
        (d) => active && setPayments(d),
        handleSubscriptionError
      ),
    ];

    return () => {
      active = false;
      unsubs.forEach((u) => u());
    };
  }, [authReady, user, handleSignOut, notify]);

  const handleFinishIntro = useCallback(() => {
    setIntroVisible(false);
  }, []);

  const splashOverlay = introVisible ? (
    <IntroSplash
      ready={authReady}
      logoSrc={introWhiteLogoSrc}
      onFinished={handleFinishIntro}
    />
  ) : null;

  if (!authReady) {
    return (
      <>
        {splashOverlay}
        {!introVisible && (
          <div className="min-h-screen bg-[#F4F7FB] flex items-center justify-center">
            <div className="text-sm font-medium text-[#0B1F3A]">
              Loading Netzone...
            </div>
          </div>
        )}
      </>
    );
  }

  if (!user || !isAuthorizedUser(user)) {
    return (
      <>
        {splashOverlay}
        <AuthScreen
          authError={authError}
          onClearAuthError={() => setAuthError(null)}
        />
      </>
    );
  }

  const activeSettings = settings || defaultSettingsForUser(user.uid, user.email);

  const openQuickCreateInvoice = () => {
    setNewInvoiceSignal((n) => n + 1);
    navigateToTab('invoices');
  };

  const openQuickAddExpense = () => {
    setAddExpenseSignal((n) => n + 1);
    navigateToTab('expenses');
  };

  const openQuickRecordPayment = () => {
    setRecordPaymentSignal((n) => n + 1);
    navigateToTab('payments');
  };

  const primaryAction =
    activeTab === 'dashboard'
      ? { label: '+ New Invoice', onClick: openQuickCreateInvoice }
      : undefined;

  return (
    <>
      {splashOverlay}
      <Layout
        activeTab={activeTab}
        onSelectTab={navigateToTab}
        user={user}
        settings={activeSettings}
        onSignOut={handleSignOut}
        primaryAction={primaryAction}
      >
        <OfflineBanner
          firestoreOffline={offlineWarning}
          onRetryConnection={() => void checkFirestoreStatus()}
        />

        {activeTab === 'dashboard' && (
          <Dashboard
            invoices={invoices}
            payments={payments}
            jobCostings={jobCostings}
            expenses={expenses}
            settings={activeSettings}
            onNavigate={navigateToTab}
            onQuickCreateInvoice={openQuickCreateInvoice}
            onQuickAddExpense={openQuickAddExpense}
            onQuickRecordPayment={openQuickRecordPayment}
          />
        )}

        {activeTab === 'customers' && (
          <Customers
            uid={user.uid}
            customers={customers}
            invoices={invoices}
            payments={payments}
            jobCostings={jobCostings}
            settings={activeSettings}
            onNotify={notify}
          />
        )}

        {activeTab === 'invoices' && (
          <Invoices
            uid={user.uid}
            invoices={invoices}
            customers={customers}
            payments={payments}
            settings={activeSettings}
            onNotify={notify}
            onGoToCustomers={() => navigateToTab('customers')}
            newInvoiceSignal={newInvoiceSignal}
          />
        )}

        {activeTab === 'calculator' && (
          <MaterialCalculator
            uid={user.uid}
            jobCostings={jobCostings}
            customers={customers}
            invoices={invoices}
            settings={activeSettings}
            onNotify={notify}
          />
        )}

        {activeTab === 'expenses' && (
          <Expenses
            uid={user.uid}
            expenses={expenses}
            settings={activeSettings}
            onNotify={notify}
            openAddSignal={addExpenseSignal}
          />
        )}

        {activeTab === 'payments' && (
          <Payments
            uid={user.uid}
            invoices={invoices}
            payments={payments}
            settings={activeSettings}
            onNotify={notify}
            openRecordSignal={recordPaymentSignal}
          />
        )}

        {activeTab === 'pnl' && (
          <MonthlyPnL
            invoices={invoices}
            payments={payments}
            jobCostings={jobCostings}
            expenses={expenses}
            settings={activeSettings}
          />
        )}

        {activeTab === 'reports' && (
          <MonthEndReports
            invoices={invoices}
            payments={payments}
            jobCostings={jobCostings}
            expenses={expenses}
            settings={activeSettings}
            onNotify={notify}
          />
        )}

        {activeTab === 'settings' && (
          <SettingsView
            uid={user.uid}
            userEmail={user.email}
            emailVerified={user.emailVerified}
            settings={activeSettings}
            customers={customers}
            invoices={invoices}
            payments={payments}
            jobCostings={jobCostings}
            expenses={expenses}
            onNotify={notify}
          />
        )}
      </Layout>

      {/* Toast Feedback */}
      {toast && (
        <div
          role="status"
          className={`no-print fixed bottom-4 left-4 right-4 sm:left-auto sm:bottom-5 sm:right-5 z-50 px-4 py-3 rounded-lg border text-sm font-medium shadow-lg sm:max-w-sm break-words ${
            toast.type === 'error'
              ? 'bg-[#D64545] text-white border-[#B93838]'
              : 'bg-[#0B1F3A] text-white border-[#071629]'
          }`}
        >
          {toast.message}
        </div>
      )}
    </>
  );
}
