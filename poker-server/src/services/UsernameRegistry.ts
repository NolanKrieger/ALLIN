import fs from 'fs';
import path from 'path';

const REGISTRY_FILE = path.join(__dirname, '..', '..', 'registered-usernames.json');

/** Tracks registered usernames for dev-auth (Windows) clients */
class UsernameRegistry {
  private usernames = new Map<string, string>(); // lowercase name -> original name

  constructor() {
    this.load();
  }

  /** Check if a username is available (case-insensitive) */
  isAvailable(name: string): boolean {
    return !this.usernames.has(name.toLowerCase().trim());
  }

  /** Register a username. Returns false if already taken. */
  register(name: string): boolean {
    const key = name.toLowerCase().trim();
    if (this.usernames.has(key)) return false;
    this.usernames.set(key, name);
    this.save();
    return true;
  }

  private load(): void {
    try {
      if (fs.existsSync(REGISTRY_FILE)) {
        const data = JSON.parse(fs.readFileSync(REGISTRY_FILE, 'utf8'));
        if (Array.isArray(data)) {
          for (const name of data) {
            this.usernames.set(name.toLowerCase(), name);
          }
        }
      }
    } catch {
      // Start fresh if file is corrupted
    }
  }

  private save(): void {
    try {
      const names = Array.from(this.usernames.values());
      fs.writeFileSync(REGISTRY_FILE, JSON.stringify(names, null, 2));
    } catch (e) {
      console.error('[UsernameRegistry] Failed to save:', e);
    }
  }
}

export const usernameRegistry = new UsernameRegistry();
