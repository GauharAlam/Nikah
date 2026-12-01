// Imported first by suites that load the functions' own code, so its admin
// app starts against the emulators.
process.env.GCLOUD_PROJECT ??= 'demo-nikah';
process.env.FIRESTORE_EMULATOR_HOST ??= '127.0.0.1:8080';
process.env.FIREBASE_AUTH_EMULATOR_HOST ??= '127.0.0.1:9099';
process.env.FIREBASE_STORAGE_EMULATOR_HOST ??= '127.0.0.1:9199';
