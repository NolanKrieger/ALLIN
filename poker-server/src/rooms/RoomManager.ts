import { RoomState, RoomStatus, GamePlayer } from '../types';
import { creditChips, refundActiveRooms } from '../services/ChipService';

/**
 * In-memory room registry.
 * Manages all active rooms and player-to-room mappings.
 */
export class RoomManager {
  /** All active rooms by ID */
  private rooms = new Map<string, RoomState>();

  /** Player UID -> room ID (enforces one room per player) */
  private playerRooms = new Map<string, string>();

  /** Stale room cleanup interval */
  private cleanupInterval: NodeJS.Timeout | null = null;

  constructor() {
    // Clean up stale rooms every 60 seconds
    this.cleanupInterval = setInterval(() => this.cleanupStaleRooms(), 60_000);
  }

  /** Get a room by ID */
  getRoom(roomId: string): RoomState | undefined {
    return this.rooms.get(roomId);
  }

  /** Set/update a room */
  setRoom(room: RoomState): void {
    this.rooms.set(room.id, room);
  }

  /** Delete a room and clean up player mappings */
  deleteRoom(roomId: string): void {
    const room = this.rooms.get(roomId);
    if (room) {
      for (const player of room.players) {
        if (this.playerRooms.get(player.uid) === roomId) {
          this.playerRooms.delete(player.uid);
        }
      }
    }
    this.rooms.delete(roomId);
  }

  /** Get the room a player is currently in */
  getPlayerRoom(uid: string): string | undefined {
    return this.playerRooms.get(uid);
  }

  /** Track which room a player is in */
  setPlayerRoom(uid: string, roomId: string): void {
    this.playerRooms.set(uid, roomId);
  }

  /** Remove player from tracking */
  removePlayerRoom(uid: string): void {
    this.playerRooms.delete(uid);
  }

  /** Get all rooms (for lobby listing) */
  getAllRooms(): RoomState[] {
    return [...this.rooms.values()];
  }

  /** Get rooms available to join */
  getJoinableRooms(gameType: string, uid?: string): RoomState[] {
    return this.getAllRooms().filter(room => {
      const isCorrectType = room.gameType === gameType;
      const notPrivate = !room.isPrivate;
      const notFull = room.players.length < room.maxPlayers;
      const userNotIn = !uid || !room.players.some(p => p.uid === uid);

      let isJoinable: boolean;
      if (gameType === 'sitandgo') {
        isJoinable = room.status === RoomStatus.Waiting;
      } else {
        isJoinable = room.status === RoomStatus.Waiting || room.status === RoomStatus.Playing;
      }

      return isCorrectType && notPrivate && notFull && userNotIn && isJoinable;
    });
  }

  /** Generate a unique 6-character room ID */
  generateRoomId(): string {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    let id: string;
    do {
      id = Array.from({ length: 6 }, () => chars[Math.floor(Math.random() * chars.length)]).join('');
    } while (this.rooms.has(id));
    return id;
  }

  /** Generate a 4-digit PIN for private rooms */
  generateRoomPin(): string {
    return Array.from({ length: 4 }, () => Math.floor(Math.random() * 10)).join('');
  }

  /** Clean up stale/empty rooms, crediting chips for non-bot players */
  private async cleanupStaleRooms(): Promise<void> {
    const now = Date.now();
    for (const [roomId, room] of this.rooms) {
      let shouldDelete = false;

      if (room.players.length === 0) {
        shouldDelete = true;
      } else if (room.status === RoomStatus.Finished && now - room.createdAt > 60_000) {
        shouldDelete = true;
      } else if (room.status === RoomStatus.Waiting && now - room.createdAt > 300_000) {
        shouldDelete = true;
      } else if (room.status === RoomStatus.Playing && now - room.createdAt > 1_800_000) {
        shouldDelete = true;
      }

      if (shouldDelete) {
        // Credit remaining chips to non-bot players before deletion
        for (const player of room.players) {
          if (!player.uid.startsWith('bot_') && player.chips > 0) {
            await creditChips(player.uid, player.chips);
          }
        }
        this.deleteRoom(roomId);
      }
    }
  }

  /** Shutdown cleanup — refund all active rooms first */
  async destroy(): Promise<void> {
    if (this.cleanupInterval) {
      clearInterval(this.cleanupInterval);
    }
    await refundActiveRooms(this.getAllRooms());
    this.rooms.clear();
    this.playerRooms.clear();
  }

  /** Stats for monitoring */
  getStats(): { rooms: number; players: number } {
    return {
      rooms: this.rooms.size,
      players: this.playerRooms.size,
    };
  }
}
