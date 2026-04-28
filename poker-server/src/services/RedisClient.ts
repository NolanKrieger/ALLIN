import Redis from "ioredis";
import { env } from "../environment";

/** Shared Redis client instance */
let redisClient: Redis | null = null;

/**
 * Get or create the Redis client.
 * Returns null if no REDIS_URL is configured (local dev without Redis).
 */
export function getRedisClient(): Redis | null {
  if (redisClient) return redisClient;
  if (!env.redisUrl) return null;

  redisClient = new Redis(env.redisUrl, {
    maxRetriesPerRequest: 3,
    retryStrategy(times) {
      const delay = Math.min(times * 200, 5000);
      console.log(`[Redis] Reconnecting in ${delay}ms (attempt ${times})`);
      return delay;
    },
  });

  redisClient.on("connect", () => console.log("[Redis] Connected"));
  redisClient.on("error", (err) =>
    console.error("[Redis] Error:", err.message),
  );

  return redisClient;
}

/**
 * Create a duplicate Redis client (needed for Socket.IO adapter pub/sub).
 */
export function createRedisSubscriber(): Redis | null {
  const client = getRedisClient();
  if (!client) return null;
  return client.duplicate();
}

/** Graceful shutdown */
export async function closeRedis(): Promise<void> {
  if (redisClient) {
    await redisClient.quit();
    redisClient = null;
  }
}
