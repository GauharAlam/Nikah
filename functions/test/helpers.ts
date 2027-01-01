// Shared by the emulator suites. Everything runs against the demo-nikah project.
import { getApps, initializeApp as adminApp } from 'firebase-admin/app';
import { getAuth as adminAuth } from 'firebase-admin/auth';
import { getFirestore, Timestamp } from 'firebase-admin/firestore';
import { getStorage } from 'firebase-admin/storage';
import { initializeApp } from 'firebase/app';
import {
  applyActionCode, confirmPasswordReset, connectAuthEmulator, getAuth, signInWithCustomToken, sendEmailVerification, signInWithEmailAndPassword,
} from 'firebase/auth';
import { connectFunctionsEmulator, getFunctions, httpsCallable } from 'firebase/functions';

export const projectId = 'demo-nikah';
export const bucketName = 'demo-nikah.appspot.com';
let n = 0;

export function admin() {
  process.env.FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099';
  process.env.FIRESTORE_EMULATOR_HOST = '127.0.0.1:8080';
  process.env.FIREBASE_STORAGE_EMULATOR_HOST = '127.0.0.1:9199';
  if (getApps().length === 0) adminApp({ projectId, storageBucket: bucketName });
  return { db: getFirestore(), bucket: getStorage().bucket(), auth: adminAuth() };
}

/** Signs in as [uid] and returns a function that calls callables as them. */
export async function user(uid: string, claims: object, phoneNumber?: string) {
  const a = adminAuth();
  await a.createUser({ uid }).catch(() => undefined);
  if (phoneNumber) await a.updateUser(uid, { phoneNumber });
  await a.setCustomUserClaims(uid, claims);
  const app = initializeApp({ apiKey: 'x', projectId, appId: 'x' }, `h${uid}${n++}`);
  const auth = getAuth(app);
  connectAuthEmulator(auth, 'http://127.0.0.1:9099', { disableWarnings: true });
  await signInWithCustomToken(auth, await a.createCustomToken(uid));
  const fns = getFunctions(app, 'asia-south1');
  connectFunctionsEmulator(fns, '127.0.0.1', 5001);
  return (name: string, data: unknown = {}) => httpsCallable(fns, name)(data).then((r) => r.data as any);
}

function client() {
  const app = initializeApp({ apiKey: 'x', projectId, appId: 'x' }, `p${n++}`);
  const auth = getAuth(app);
  connectAuthEmulator(auth, 'http://127.0.0.1:9099', { disableWarnings: true });
  return { app, auth };
}

/** Signs in with an email and password, as staff may on the admin website. */
export async function withPassword(email: string, password: string) {
  const { app, auth } = client();
  await signInWithEmailAndPassword(auth, email, password);
  const fns = getFunctions(app, 'asia-south1');
  connectFunctionsEmulator(fns, '127.0.0.1', 5001);
  return (name: string, data: unknown = {}) => httpsCallable(fns, name)(data).then((r) => r.data as any);
}

/** Opens the link in our email and chooses a password, as only the owner of the address can. */
export async function followResetLink(email: string, password: string) {
  const link = await adminAuth().generatePasswordResetLink(email);
  await confirmPasswordReset(client().auth, new URL(link).searchParams.get('oobCode')!, password);
}

/**
 * What the app does to prove an email: signs in beside the real account and
 * has the link sent. `open` opens it, on another phone. `token` is the proof.
 */
export async function proveEmail(email: string, key: string) {
  const { auth } = client();
  const { user } = await signInWithEmailAndPassword(auth, email, key);
  await sendEmailVerification(user);
  return {
    open: async () => {
      const res = await fetch(`http://127.0.0.1:9099/emulator/v1/projects/${projectId}/oobCodes`);
      const { oobCodes } = await res.json() as { oobCodes: { email: string; oobCode: string }[] };
      await applyActionCode(client().auth, oobCodes.filter((o) => o.email === email).pop()!.oobCode);
    },
    token: () => user.getIdToken(true),
  };
}

export const code = (p: Promise<unknown>) => p.then(() => 'ok', (e) => e.code as string);

export const validDraft = (extra: object = {}) => ({
  fullName: 'Sara Khan', gender: 'female', maritalStatus: 'Never married', marriageReadiness: 'Ready now',
  homeCity: 'Delhi', height: `5'4"`, almaMaters: ['AMU'], qualification: 'MBA', qualificationGraduate: true,
  profession: 'Doctor', dateOfBirth: Date.UTC(1998, 0, 1), photos: ['p'], intentConfirmed: true, dataConsent: true,
  madhab: 'Hanafi', ...extra,
});

export const profile = (id: string, gender: string, extra: object = {}) => ({
  id, name: id, gender, live: true, dateOfBirth: Date.UTC(1998, 0, 1), caste: 'Syed', maritalStatus: 'Never married',
  university: 'AMU', education: 'MBA', profession: 'Doctor', location: 'Delhi', approvedAt: Timestamp.now(), ...extra,
});
