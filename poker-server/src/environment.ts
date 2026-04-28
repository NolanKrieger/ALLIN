import dotenv from "dotenv";
import path from "path";
dotenv.config({ path: path.resolve(__dirname, "..", ".env") });

export const env = {
  port: parseInt(process.env.PORT || "3000", 10),
  firebaseServiceAccountPath:
    process.env.FIREBASE_SERVICE_ACCOUNT_PATH ||
    "./firebase-service-account.json",
  firebaseServiceAccount: process.env.FIREBASE_SERVICE_ACCOUNT || "",
  firebaseWebApiKey: process.env.FIREBASE_WEB_API_KEY || "",
  corsOrigin: process.env.CORS_ORIGIN || "*",
  turnTimeLimit: parseInt(process.env.TURN_TIME_LIMIT || "10", 10),
  nodeEnv: process.env.NODE_ENV || "development",
  devAuthEnabled: process.env.DEV_AUTH_ENABLED === "true",
  redisUrl: process.env.REDIS_URL || "",
};
