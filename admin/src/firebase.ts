import { initializeApp, type FirebaseApp } from 'firebase/app';
import {
  browserSessionPersistence, connectAuthEmulator, getAuth, setPersistence, type Auth,
} from 'firebase/auth';
import { connectFunctionsEmulator, getFunctions, httpsCallable, type Functions } from 'firebase/functions';

const env = import.meta.env;

/** The web app's Firebase settings come from `.env.local`. See admin/README.md. */
export const configured = Boolean(env.VITE_FIREBASE_API_KEY && env.VITE_FIREBASE_PROJECT_ID);
export const usingEmulators = env.VITE_USE_EMULATORS === 'true';
// The emulators always run the isolated demo project, whatever .env.local holds, so local testing
// can never be pointed at real members.
export const projectId: string = usingEmulators ? 'demo-nikah' : env.VITE_FIREBASE_PROJECT_ID ?? '';

let app: FirebaseApp | null = null;
let authInstance: Auth | null = null;
let functionsInstance: Functions | null = null;

if (configured || usingEmulators) {
  app = initializeApp(usingEmulators ? { apiKey: 'demo-key', projectId } : {
    apiKey: env.VITE_FIREBASE_API_KEY,
    authDomain: env.VITE_FIREBASE_AUTH_DOMAIN,
    projectId,
    storageBucket: env.VITE_FIREBASE_STORAGE_BUCKET,
    appId: env.VITE_FIREBASE_APP_ID,
    messagingSenderId: env.VITE_FIREBASE_MESSAGING_SENDER_ID,
  });
  authInstance = getAuth(app);
  // Staff are signed out when the browser closes, so a shared computer stays safe.
  void setPersistence(authInstance, browserSessionPersistence);
  // The region must match `setGlobalOptions` in functions/src/shared.ts.
  functionsInstance = getFunctions(app, 'asia-south1');
  if (usingEmulators) {
    connectAuthEmulator(authInstance, 'http://127.0.0.1:9099', { disableWarnings: true });
    connectFunctionsEmulator(functionsInstance, '127.0.0.1', 5001);
  }
}

export function auth(): Auth {
  if (!authInstance) throw new Error('Firebase is not configured.');
  return authInstance;
}

/** Calls a Cloud Function. The server checks the caller's role on every call. */
export async function call<T>(name: string, data: Record<string, unknown> = {}): Promise<T> {
  if (!functionsInstance) throw new Error('Firebase is not configured.');
  // The SDK sends a missing value as null, which the server reads as given. Leave it out instead.
  const sent = Object.fromEntries(Object.entries(data).filter(([, v]) => v !== undefined && v !== null));
  const res = await httpsCallable(functionsInstance, name)(sent);
  return res.data as T;
}

/** The server's own message for a refused call, which is written for people. */
export function messageOf(e: unknown): string {
  if (e && typeof e === 'object' && 'message' in e && typeof e.message === 'string') {
    return e.message.replace(/^Firebase: /, '').replace(/ \(functions\/[a-z-]+\)\.?$/, '');
  }
  return 'Something went wrong. Please try again.';
}
