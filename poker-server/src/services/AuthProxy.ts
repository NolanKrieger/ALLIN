import https from 'https';
import admin from 'firebase-admin';
import { env } from '../environment';

const API_KEY = env.firebaseWebApiKey;

interface AuthResult {
  uid: string;
  idToken: string;
  refreshToken: string;
  displayName: string;
}

/** Register a new user via Firebase Auth REST API */
export async function registerUser(
  username: string,
  password: string,
): Promise<AuthResult> {
  if (!API_KEY) throw new Error('FIREBASE_WEB_API_KEY not configured');

  const email = `${username.toLowerCase().trim()}@allin.app`;

  // Create the Firebase Auth account
  const signup = await firebaseRestCall('accounts:signUp', {
    email,
    password,
    returnSecureToken: true,
  });

  // Set display name on the auth account
  const updated = await firebaseRestCall('accounts:update', {
    idToken: signup.idToken,
    displayName: username,
    returnSecureToken: true,
  });

  const uid = signup.localId;

  // Create Firestore user document (if Firebase Admin is initialized)
  try {
    await admin.firestore().collection('users').doc(uid).set({
      username,
      usernameLower: username.toLowerCase().trim(),
      chips: 1000,
      gems: 100,
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    });
  } catch (e) {
    console.warn('[AuthProxy] Could not create Firestore user doc (Admin SDK may not be initialized):', e);
  }

  return {
    uid,
    idToken: updated.idToken || signup.idToken,
    refreshToken: updated.refreshToken || signup.refreshToken,
    displayName: username,
  };
}

/** Sign in a user via Firebase Auth REST API */
export async function loginUser(
  username: string,
  password: string,
): Promise<AuthResult> {
  if (!API_KEY) throw new Error('FIREBASE_WEB_API_KEY not configured');

  const email = `${username.toLowerCase().trim()}@allin.app`;

  const result = await firebaseRestCall('accounts:signInWithPassword', {
    email,
    password,
    returnSecureToken: true,
  });

  return {
    uid: result.localId,
    idToken: result.idToken,
    refreshToken: result.refreshToken,
    displayName: result.displayName || username,
  };
}

/** Refresh an expired ID token using a refresh token */
export async function refreshIdToken(
  token: string,
): Promise<{ idToken: string; refreshToken: string }> {
  if (!API_KEY) throw new Error('FIREBASE_WEB_API_KEY not configured');

  return new Promise((resolve, reject) => {
    const postData = JSON.stringify({
      grant_type: 'refresh_token',
      refresh_token: token,
    });

    const req = https.request(
      `https://securetoken.googleapis.com/v1/token?key=${API_KEY}`,
      {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'Content-Length': Buffer.byteLength(postData),
        },
      },
      (res) => {
        let body = '';
        res.on('data', (chunk: Buffer) => {
          body += chunk.toString();
        });
        res.on('end', () => {
          try {
            const json = JSON.parse(body);
            if (json.id_token) {
              resolve({
                idToken: json.id_token,
                refreshToken: json.refresh_token,
              });
            } else {
              reject(new Error(json.error?.message || 'Token refresh failed'));
            }
          } catch {
            reject(new Error('Invalid response from token refresh'));
          }
        });
      },
    );

    req.on('error', reject);
    req.write(postData);
    req.end();
  });
}

/** Check if a username already has a Firebase Auth account */
export async function isUsernameTaken(username: string): Promise<boolean> {
  if (!API_KEY) return false;

  // Try to look up the user via Firestore first (more reliable)
  try {
    const snapshot = await admin
      .firestore()
      .collection('users')
      .where('usernameLower', '==', username.toLowerCase().trim())
      .get();
    return !snapshot.empty;
  } catch {
    // Firestore not available, can't check
    return false;
  }
}

// ─── Internal helpers ────────────────────────────────────────────

interface RestResponse {
  idToken: string;
  refreshToken: string;
  localId: string;
  email: string;
  displayName?: string;
}

function firebaseRestCall(
  endpoint: string,
  body: Record<string, unknown>,
): Promise<RestResponse> {
  return new Promise((resolve, reject) => {
    const postData = JSON.stringify(body);

    const req = https.request(
      `https://identitytoolkit.googleapis.com/v1/${endpoint}?key=${API_KEY}`,
      {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'Content-Length': Buffer.byteLength(postData),
        },
      },
      (res) => {
        let data = '';
        res.on('data', (chunk: Buffer) => {
          data += chunk.toString();
        });
        res.on('end', () => {
          try {
            const json = JSON.parse(data);
            if (json.error) {
              reject(new Error(json.error.message || 'Firebase auth error'));
            } else {
              resolve({
                idToken: json.idToken,
                refreshToken: json.refreshToken,
                localId: json.localId,
                email: json.email,
                displayName: json.displayName,
              });
            }
          } catch {
            reject(new Error('Invalid response from Firebase'));
          }
        });
      },
    );

    req.on('error', reject);
    req.write(postData);
    req.end();
  });
}
