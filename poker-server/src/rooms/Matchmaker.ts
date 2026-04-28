import { RoomState, RoomStatus } from "../types";
import { RoomManager } from "./RoomManager";
import { createRoom } from "./Room";

/**
 * Matchmaking for Quick Play, Sit & Go, and Ranked modes.
 */
export class Matchmaker {
  constructor(private roomManager: RoomManager) {}

  /** Quick play: find or create a room at the given blind level */
  async findOrCreateQuickPlay(opts: {
    uid: string;
    displayName: string;
    bigBlind: number;
    startingChips: number;
    avatarIndex?: number;
  }): Promise<RoomState> {
    const allRooms = await this.roomManager.getAllRooms();

    const rooms = allRooms.filter((room) => {
      return (
        room.gameType === "cash" &&
        room.bigBlind === opts.bigBlind &&
        !room.isPrivate &&
        room.players.length < room.maxPlayers &&
        !room.players.some((p) => p.uid === opts.uid) &&
        (room.status === RoomStatus.Waiting ||
          room.status === RoomStatus.Playing)
      );
    });

    // Sort by fullest first
    rooms.sort((a, b) => b.players.length - a.players.length);

    if (rooms.length > 0) {
      return rooms[0];
    }

    // Create new room
    const roomId = await this.roomManager.generateRoomId();
    const room = createRoom({
      id: roomId,
      hostId: opts.uid,
      hostName: opts.displayName,
      hostAvatarIndex: opts.avatarIndex,
      bigBlind: opts.bigBlind,
      startingChips: opts.startingChips,
      gameType: "cash",
    });
    await this.roomManager.setRoom(room);
    await this.roomManager.setPlayerRoom(opts.uid, roomId);
    return room;
  }

  /** Sit & Go: find or create a tournament room */
  async findOrCreateSitAndGo(opts: {
    uid: string;
    displayName: string;
    buyIn: number;
    startingChips: number;
    maxPlayers?: number;
    avatarIndex?: number;
  }): Promise<RoomState> {
    const maxPlayers = opts.maxPlayers ?? 6;
    const allRooms = await this.roomManager.getAllRooms();

    const rooms = allRooms.filter((room) => {
      return (
        room.gameType === "sitandgo" &&
        room.bigBlind === opts.buyIn &&
        !room.isPrivate &&
        room.players.length < maxPlayers &&
        room.status === RoomStatus.Waiting &&
        !room.players.some((p) => p.uid === opts.uid)
      );
    });

    // Sort by fullest first
    rooms.sort((a, b) => b.players.length - a.players.length);

    if (rooms.length > 0) {
      return rooms[0];
    }

    // Create new room
    const roomId = await this.roomManager.generateRoomId();
    const room = createRoom({
      id: roomId,
      hostId: opts.uid,
      hostName: opts.displayName,
      hostAvatarIndex: opts.avatarIndex,
      bigBlind: opts.buyIn,
      startingChips: opts.startingChips,
      maxPlayers,
      gameType: "sitandgo",
    });
    await this.roomManager.setRoom(room);
    await this.roomManager.setPlayerRoom(opts.uid, roomId);
    return room;
  }
}
