import { Capacitor } from '@capacitor/core';
import { initializeApp } from 'firebase/app';
import {
  getAuth,
  getRedirectResult,
  GoogleAuthProvider,
  signInWithPopup,
  signInWithRedirect,
  signOut as firebaseSignOut,
  type User,
} from 'firebase/auth';
import {
  getFirestore,
  doc,
  getDocFromServer,
} from 'firebase/firestore';
import firebaseConfig from '../firebase-applet-config.json';

const app = initializeApp(firebaseConfig);

export const db = getFirestore(app, firebaseConfig.firestoreDatabaseId);
export const auth = getAuth(app);
export const googleProvider = new GoogleAuthProvider();
googleProvider.setCustomParameters({ prompt: 'select_account' });

export enum OperationType {
  CREATE = 'create',
  UPDATE = 'update',
  DELETE = 'delete',
  LIST = 'list',
  GET = 'get',
  WRITE = 'write',
}

export interface FirestoreErrorInfo {
  error: string;
  operationType: OperationType;
  path: string | null;
  authInfo: {
    userId?: string | null;
    email?: string | null;
    emailVerified?: boolean | null;
    isAnonymous?: boolean | null;
    tenantId?: string | null;
    providerInfo?: {
      providerId?: string | null;
      email?: string | null;
    }[];
  };
}

export function handleFirestoreError(
  error: unknown,
  operationType: OperationType,
  path: string | null
): never {
  const errInfo: FirestoreErrorInfo = {
    error: error instanceof Error ? error.message : String(error),
    authInfo: {
      userId: auth.currentUser?.uid,
      email: auth.currentUser?.email,
      emailVerified: auth.currentUser?.emailVerified,
      isAnonymous: auth.currentUser?.isAnonymous,
      tenantId: auth.currentUser?.tenantId,
      providerInfo:
        auth.currentUser?.providerData?.map((provider) => ({
          providerId: provider.providerId,
          email: provider.email,
        })) || [],
    },
    operationType,
    path,
  };
  console.error('Firestore Error: ', JSON.stringify(errInfo));
  throw new Error(JSON.stringify(errInfo));
}

export function isExpiredSessionError(err: unknown): boolean {
  const msg = err instanceof Error ? err.message : String(err || '');
  const code =
    typeof err === 'object' && err !== null && 'code' in err
      ? String((err as { code?: unknown }).code || '')
      : '';
  return (
    code === 'auth/user-token-expired' ||
    code === 'auth/id-token-expired' ||
    code === 'auth/user-disabled' ||
    code === 'auth/requires-recent-login' ||
    code === 'unauthenticated' ||
    msg.includes('auth/user-token-expired') ||
    msg.includes('Missing or insufficient permissions') ||
    msg.includes('UNAUTHENTICATED')
  );
}

export function isNetworkFirebaseError(err: unknown): boolean {
  const msg = (err instanceof Error ? err.message : String(err || '')).toLowerCase();
  const code =
    typeof err === 'object' && err !== null && 'code' in err
      ? String((err as { code?: unknown }).code || '').toLowerCase()
      : '';
  return (
    code === 'unavailable' ||
    code === 'auth/network-request-failed' ||
    msg.includes('the client is offline') ||
    msg.includes('network-request-failed') ||
    msg.includes('failed to get document because the client is offline') ||
    msg.includes('network error')
  );
}

export function formatFirebaseAuthError(err: unknown): string {
  const code =
    typeof err === 'object' && err !== null && 'code' in err
      ? String((err as { code?: unknown }).code || '')
      : '';

  switch (code) {
    case 'auth/popup-closed-by-user':
      return 'Google Sign-In was closed before completion. Please try again.';
    case 'auth/cancelled-popup-request':
      return 'Previous sign-in request was cancelled. Please tap Continue with Google again.';
    case 'auth/popup-blocked':
      return 'Sign-in pop-up was blocked. Please allow pop-ups or continue when redirected.';
    case 'auth/network-request-failed':
      return 'Network error during Google Sign-In. Please check your internet connection and try again.';
    case 'auth/user-token-expired':
    case 'auth/id-token-expired':
      return 'Your sign-in session expired. Please sign in again with your authorized Google account.';
    case 'auth/unauthorized-domain':
      return 'This domain is not authorized in Firebase Authentication yet. Add it under Firebase Console → Authentication → Settings → Authorized domains.';
    case 'auth/account-exists-with-different-credential':
      return 'An account already exists with a different sign-in method. Please use your authorized Google account.';
    default:
      return err instanceof Error && err.message
        ? err.message
        : 'Google Sign-In failed. Please try again.';
  }
}

export async function testFirestoreConnection(): Promise<{ ok: boolean; offline: boolean }> {
  if (typeof navigator !== 'undefined' && !navigator.onLine) {
    return { ok: false, offline: true };
  }
  try {
    await getDocFromServer(doc(db, 'test', 'connection'));
    return { ok: true, offline: false };
  } catch (error) {
    if (isNetworkFirebaseError(error)) {
      console.error('Firestore appears offline or unreachable.');
      return { ok: false, offline: true };
    }
    return { ok: true, offline: false };
  }
}

export const AUTHORIZED_EMAIL = 'netzonefabrics@gmail.com';
export const UNAUTHORIZED_ACCESS_MESSAGE =
  'Access denied. This account is not authorized to access Netzone Invoice Manager.';

export function isAuthorizedUser(user: User | null | undefined): user is User {
  if (!user || !user.emailVerified || !user.email) return false;
  return user.email.trim().toLowerCase() === AUTHORIZED_EMAIL;
}

export async function signInWithGoogle(): Promise<User | null> {
  if (typeof navigator !== 'undefined' && !navigator.onLine) {
    throw new Error('No internet connection. Connect to the internet to sign in with Google.');
  }

  try {
    const result = await signInWithPopup(auth, googleProvider);
    return result.user;
  } catch (err) {
    const code =
      typeof err === 'object' && err !== null && 'code' in err
        ? String((err as { code?: unknown }).code || '')
        : '';
    if (
      Capacitor.isNativePlatform() &&
      (code === 'auth/popup-blocked' ||
        code === 'auth/operation-not-supported-in-this-environment')
    ) {
      await signInWithRedirect(auth, googleProvider);
      return null;
    }
    throw err;
  }
}

export async function completeGoogleRedirectSignIn(): Promise<User | null> {
  const result = await getRedirectResult(auth);
  return result?.user ?? null;
}

export async function signOutUser(): Promise<void> {
  await firebaseSignOut(auth);
}
