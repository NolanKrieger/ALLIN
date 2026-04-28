import Redis from "ioredis";
import { RoomState, RoomStatus } from "../types";
import { creditChips, refundActiveRooms } from "../services/ChipService";
import { getRedisClient } from "../services/RedisClient";

// --- Redis key prefixes ---
const ROOM_KEY_PREFIX = "room:";
const PLAYER_ROOMS_KEY = "playerRooms";

/**
 * Room registry backed by Redis (production) or in-memory Maps (local dev).
 * All public methods are async to support Redis operations.
 */
export class RoomManager {
  private redis: Redis | null;

  /** In-memory fallback when Redis is unavailable */
  private localRooms = new Map<string, RoomState>();
  private localPlayerRooms = new Map<string, string>();

  private cleanupInterval: NodeJS.Timeout | null = null;

  constructor() {
    this.redis = getRedisClient();

    if (this.redis) {
      console.log("[RoomManager] Using Redis-backed storage");
    } else {
      console.log("[RoomManager] Using in-memory storage (no REDIS_URL)");
    }

    this.cleanupInterval = setInterval(() => this.cleanupStaleRooms(), 60_000);
  }

  // --- Room CRUD ---

  async getRoom(roomId: string): Promise<RoomState | undefined> {
    if (!this.redis) return this.localRooms.get(roomId);

    const data = await this.redis.get(ROOM_KEY_PREFIX + roomId);
    if (!data) return undefined;
    return JSON.parse(data) as RoomState;
  }

  async setRoom(room: RoomState): Promise<void> {
    if (!this.redis) {
      this.localRooms.set(room.id, room);
      return;
    }

    await this.redis.set(ROOM_KEY_PREFIX + room.id, JSON.stringify(room));
  }

  async deleteRoom(roomId: string): Promise<void> {
    if (!this.redis) {
      const room = this.localRooms.get(roomId);
      if (room) {
        for (const player of room.players) {
          if (this.localPlayerRooms.get(player.uid) === roomId) {
            this.localPlayerRooms.delete(player.uid);
          }
        }
      }
      this.localRooms.delete(roomId);
      return;
    }

    // Clean up player mappings before deleting room
    const data = await this.redis.get(ROOM_KEY_PREFIX + roomId);
    if (data) {
      const room = JSON.parse(data) as RoomState;
      for (const player of room.players) {
        const mapped = await this.redis.hget(PLAYER_ROOMS_KEY, player.uid);
        if (mapped === roomId) {
          await this.redis.hdel(PLAYER_ROOMS_KEY, player.uid);
        }
      }
    }
    await this.redis.del(ROOM_KEY_PREFIX + roomId);
  }

  // --- Player-room tracking ---

  async getPlayerRoom(uid: string): Promise<string | undefined> {
    if (!this.redis) return this.localPlayerRooms.get(uid);

    const roomId = await this.redis.hget(PLAYER_ROOMS_KEY, uid);
    return roomId ?? undefined;
  }

  async setPlayerRoom(uid: string, roomId: string): Promise<void> {
    if (!this.redis) {
      this.localPlayerRooms.set(uid, roomId);
      return;
    }

    await this.redis.hset(PLAYER_ROOMS_KEY, uid, roomId);
  }

  async removePlayerRoom(uid: string): Promise<void> {
    if (!this.redis) {
      this.localPlayerRooms.delete(uid);
      return;
    }

    await this.redis.hdel(PLAYER_ROOMS_KEY, uid);
  }

  // --- Queries ---

  async getAllRooms(): Promise<RoomState[]> {
    if (!this.redis) return [...this.localRooms.values()];

    const keys = await this.redis.keys(ROOM_KEY_PREFIX + "*");
    if (keys.length === 0) return [];

    const pipeline = this.redis.pipeline();
    for (const key of keys) {
      pipeline.get(key);
    }
    const results = await pipeline.exec();
    if (!results) return [];

    const rooms: RoomState[] = [];
    for (const [err, data] of results) {
      if (!err && data) rooms.push(JSON.parse(data as string));
    }
    return rooms;
  }

  async getJoinableRooms(gameType: string, uid?: string): Promise<RoomState[]> {
    const allRooms = await this.getAllRooms();
    return allRooms.filter((room) => {
      const isCorrectType = room.gameType === gameType;
      const notPrivate = !room.isPrivate;
      const notFull = room.players.length < room.maxPlayers;
      const userNotIn = !uid || !room.players.some((p) => p.uid === uid);

      let isJoinable: boolean;
      if (gameType === "sitandgo") {
        isJoinable = room.status === RoomStatus.Waiting;
      } else {
        isJoinable =
          room.status === RoomStatus.Waiting ||
          room.status === RoomStatus.Playing;
      }

      return isCorrectType && notPrivate && notFull && userNotIn && isJoinable;
    });
  }

  // --- ID generation ---

  async generateRoomId(): Promise<string> {
    const chars = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789";
    let id: string;
    do {
      id = Array.from(
        { length: 6 },
        () => chars[Math.floor(Math.random() * chars.length)],
      ).join("");
    } while ((await this.getRoom(id)) !== undefined);
    return id;
  }

  generateRoomPin(): string {
    return Array.from({ length: 4 }, () => Math.floor(Math.random() * 10)).join(
      "",
    );
  }

  // --- Cleanup ---

  private async cleanupStaleRooms(): Promise<void> {
    const now = Date.now();
    const allRooms = await this.getAllRooms();

    for (const room of allRooms) {
      let shouldDelete = false;

      if (room.players.length === 0) {
        shouldDelete = true;
      } else if (
        room.status === RoomStatus.Finished &&
        now - room.createdAt > 60_000
      ) {
        shouldDelete = true;
      } else if (
        room.status === RoomStatus.Waiting &&
        now - room.createdAt > 300_000
      ) {
        shouldDelete = true;
      } else if (
        room.status === RoomStatus.Playing &&
        now - room.createdAt > 1_800_000
      ) {
        shouldDelete = true;
      }

      if (shouldDelete) {
        for (const player of room.players) {
          if (!player.uid.startsWith("bot_") && player.chips > 0) {
            await creditChips(player.uid, player.chips);
          }
        }
        await this.deleteRoom(room.id);
      }
    }
  }

  async destroy(): Promise<void> {
    if (this.cleanupInterval) {
      clearInterval(this.cleanupInterval);
    }
    const allRooms = await this.getAllRooms();
    await refundActiveRooms(allRooms);

    if (this.redis) {
      // Clean up all room keys
      const keys = await this.redis.keys(ROOM_KEY_PREFIX + "*");
      if (keys.length > 0) {
        await this.redis.del(...keys);
      }
      await this.redis.del(PLAYER_ROOMS_KEY);
    } else {
      this.localRooms.clear();
      this.localPlayerRooms.clear();
    }
  }

  async getStats(): Promise<{ rooms: number; players: number }> {
    if (!this.redis) {
      return {
        rooms: this.localRooms.size,
        players: this.localPlayerRooms.size,
      };
    }

    const keys = await this.redis.keys(ROOM_KEY_PREFIX + "*");
    const playerCount = await this.redis.hlen(PLAYER_ROOMS_KEY);
    return { rooms: keys.length, players: playerCount };
  }
}
