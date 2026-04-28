import admin from "firebase-admin";
import { Socket } from "socket.io";
import { SocketAuth } from "../types";
import { env } from "../environment";
import https from "https";
import http from "http";
import fs from "fs";

let firebaseInitialized = false;

/** Initialize Firebase Admin SDK from env var JSON or service account file */
export function initFirebaseAdmin(): void {
  if (firebaseInitialized) return;

  try {
    // Priority 1: FIREBASE_SERVICE_ACCOUNT env var (JSON string — used in production/Railway)
    if (env.firebaseServiceAccount) {
      const serviceAccount = JSON.parse(env.firebaseServiceAccount);
      admin.initializeApp({
        credential: admin.credential.cert(serviceAccount),
      });
      firebaseInitialized = true;
      console.log("[Auth] Firebase Admin SDK initialized (from env var)");
      return;
    }

    // Priority 2: Service account file on disk (local dev)
    if (fs.existsSync(env.firebaseServiceAccountPath)) {
      const serviceAccount = JSON.parse(
        fs.readFileSync(env.firebaseServiceAccountPath, "utf8"),
      );
      admin.initializeApp({
        credential: admin.credential.cert(serviceAccount),
      });
      firebaseInitialized = true;
      console.log("[Auth] Firebase Admin SDK initialized (from file)");
    } else {
      console.log(
        "[Auth] No service account found - running in dev mode (no auth verification)",
      );
    }
  } catch (e) {
    console.error("[Auth] Failed to initialize Firebase Admin:", e);
  }
}

/**
 * Verify a Firebase ID token.
 * Returns { uid, displayName } or null if invalid.
 */
async function verifyIdToken(token: string): Promise<SocketAuth | null> {
  if (!firebaseInitialized) return null;

  try {
    const decoded = await admin.auth().verifyIdToken(token);
    return {
      uid: decoded.uid,
      displayName:
        decoded.name ||
        decoded.email?.split("@")[0] ||
        `Player${decoded.uid.substring(0, 4)}`,
    };
  } catch {
    return null;
  }
}

/**
 * Verify Windows client auth via Firebase Auth REST API.
 * Windows clients pass email+password since Flutter Firebase SDK has threading issues on Windows.
 */
async function verifyPasswordAuth(
  email: string,
  password: string,
): Promise<SocketAuth | null> {
  const apiKey = env.firebaseWebApiKey;
  if (!apiKey) {
    console.warn(
      "[Auth] FIREBASE_WEB_API_KEY not set - password auth unavailable",
    );
    return null;
  }

  return new Promise((resolve) => {
    const postData = JSON.stringify({
      email,
      password,
      returnSecureToken: true,
    });

    const req = https.request(
      `https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=${apiKey}`,
      {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "Content-Length": Buffer.byteLength(postData),
        },
      },
      (res) => {
        let body = "";
        res.on("data", (chunk: Buffer) => {
          body += chunk.toString();
        });
        res.on("end", () => {
          try {
            const json = JSON.parse(body);
            if (json.localId && res.statusCode === 200) {
              resolve({
                uid: json.localId,
                displayName: json.displayName || email.split("@")[0],
              });
            } else {
              console.warn(
                "[Auth] Password auth failed:",
                json.error?.message || "unknown error",
              );
              resolve(null);
            }
          } catch {
            resolve(null);
          }
        });
      },
    );

    req.on("error", (err) => {
      console.error("[Auth] Password auth request error:", err.message);
      resolve(null);
    });

    req.write(postData);
    req.end();
  });
}

/**
 * Socket.IO authentication middleware.
 * Checks handshake for:
 *   1. auth.token (Firebase ID token - mobile/web clients)
 *   2. auth.email + auth.password (Windows clients)
 *   3. auth.uid + auth.displayName (dev mode only)
 */
export async function authMiddleware(
  socket: Socket,
  next: (err?: Error) => void,
): Promise<void> {
  const { token, email, password, uid, displayName } = socket.handshake.auth;

  // Method 1: Firebase ID token
  if (token) {
    const auth = await verifyIdToken(token);
    if (auth) {
      (socket.data as any).auth = auth;
      return next();
    }
  }

  // Method 2: Windows email/password fallback
  if (email && password) {
    const auth = await verifyPasswordAuth(email, password);
    if (auth) {
      (socket.data as any).auth = auth;
      return next();
    }
  }

  // Method 3: Dev mode - accept uid + displayName directly (must be explicitly enabled)
  if (env.devAuthEnabled && uid && displayName) {
    (socket.data as any).auth = { uid, displayName } as SocketAuth;
    return next();
  }

  next(new Error("Authentication failed"));
}

/** Get auth data from a socket */
export function getSocketAuth(socket: Socket): SocketAuth {
  return (socket.data as any).auth as SocketAuth;
}
