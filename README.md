# ALLIN

ALLIN is a real-time, multiplayer **Texas Hold'em poker** game. It is made up of a Flutter client (iOS, Android, Web, Windows) and a Node.js / Socket.IO game server backed by Firebase. Players can join Quick Play tables against bots or real opponents, run Sit & Go tournaments, level up a profile, unlock cosmetics, spin daily rewards, and play with friends in private rooms.

This repository contains **both** the mobile/web client and the game server.

---

## 🎯 What is this project?

A casual, free-to-play multiplayer poker app. Real-time gameplay is driven by a Socket.IO server that runs the game engine (deck, betting rounds, hand evaluation, side pots, turn timers, bot opponents). User accounts, profiles, friends, teams, and persistent currency are stored in Firebase (Auth + Firestore). The Flutter client is a single codebase that ships to iOS, Android, Web, and Windows.

## 👥 Who is it for?

- **Players**: casual poker fans who want a quick mobile/web Texas Hold'em game with friends or bots — no real-money gambling.
- **Future contributors / open-source developers**: anyone who wants to study or extend a full-stack real-time multiplayer game (Flutter front-end + authoritative Node game server + Firebase). The `ALLIN_DOCUMENTATION.md` file in this repo is a deep technical reference for the game flow.

---

## 🧱 Architecture at a glance

```
┌───────────────────┐        Socket.IO          ┌────────────────────────┐
│  Flutter client   │ ◄──────────────────────►  │  Node.js game server   │
│ (iOS/Android/Web/ │        REST (auth,        │  (poker-server/)       │
│   Windows)        │         teams, etc.)      │  Socket.IO + Express-  │
│                   │                           │   style HTTP routes    │
└─────────┬─────────┘                           └──────────┬─────────────┘
          │                                                │
          │  Firebase Auth / Firestore                     │  Firebase Admin SDK
          ▼                                                ▼
                ┌─────────────────────────────────────┐
                │  Firebase project (Auth, Firestore) │
                │  + optional Redis (pub/sub)         │
                └─────────────────────────────────────┘
```

- **Client** (`lib/`): Flutter + Provider for state, `socket_io_client` for real-time, `firebase_auth` + `cloud_firestore` for user/profile data, in-app purchases and rewarded ads.
- **Server** (`poker-server/`): TypeScript, Socket.IO, Firebase Admin SDK, optional Redis adapter for horizontal scaling. Implements the authoritative poker engine (`src/engine/`), room/matchmaking (`src/rooms/`), and bot AI (`src/engine/BotAI.ts`).

---

## 🛠 Required tech / tools

You will need **all** of these installed before you can run the project locally:

| Tool                                                        | Version           | Why                                                      |
| ----------------------------------------------------------- | ----------------- | -------------------------------------------------------- |
| [Flutter SDK](https://docs.flutter.dev/get-started/install) | 3.10+ (Dart 3.6+) | Builds and runs the client                               |
| [Node.js](https://nodejs.org/)                              | 20 LTS or newer   | Runs the game server                                     |
| npm                                                         | comes with Node   | Installs server dependencies                             |
| [Firebase project](https://console.firebase.google.com/)    | —                 | Auth + Firestore for user data                           |
| Firebase Admin **service account JSON**                     | —                 | Lets the server verify tokens / write Firestore          |
| (Optional) [Redis](https://redis.io/download/)              | 6+                | Only needed if you want multi-instance Socket.IO scaling |
| Android Studio **or** Xcode                                 | latest            | For Android / iOS builds                                 |
| VS Code (recommended)                                       | —                 | With the Flutter + Dart extensions                       |

You do **not** need a paid Apple/Google Play account just to run the project locally — only to publish it.

---

## 🚀 Local setup — step by step

> The project has two pieces. You need to start the **server** first, then run the **client** pointed at it.

### 1. Clone the repo

```bash
git clone <this-repo-url>
cd ALLIN2
```

### 2. Set up the Firebase project

1. Create a Firebase project at <https://console.firebase.google.com/>.
2. Enable **Authentication → Email/Password** and **Anonymous** sign-in.
3. Enable **Firestore Database** (start in test mode for local dev).
4. In **Project settings → Service accounts**, click _Generate new private key_. This downloads a JSON file — keep it secret, do not commit it.
5. Rename that file to `firebase-service-account.json` and place it in the `poker-server/` directory.
6. Run `flutterfire configure` (install with `dart pub global activate flutterfire_cli` first) from the repo root and pick the same Firebase project. This generates `lib/firebase_options.dart` for the client.

### 3. Run the game server

```bash
cd poker-server
npm install

# Create a .env file (see "Server environment variables" below).
# Minimum: FIREBASE_SERVICE_ACCOUNT_PATH=./firebase-service-account.json

npm run dev   # starts on http://127.0.0.1:3030 (or PORT in .env)
```

You should see log output ending with `Server listening on …`.

### 4. Run the Flutter client

In a **separate terminal**, from the repo root:

```bash
flutter pub get

# Run on a connected device/emulator (Android, iOS, Chrome, Windows):
flutter run

# Or pick a specific device:
flutter run -d chrome
flutter run -d windows
```

By default the client points at `http://127.0.0.1:3030` (see `lib/config/socket_config.dart`). Override with build flags if needed:

```bash
flutter run --dart-define=DEV_URL=http://192.168.1.50:3030
flutter run --dart-define=FORCE_PROD=true   # use production server URL
```

### 5. (Optional) Run everything at once

`run_all_platforms.bat` (Windows) launches the server and client(s) together for convenience.

---

## 🔐 Server environment variables (`poker-server/.env`)

Create `poker-server/.env` with at least:

```env
PORT=3030
FIREBASE_SERVICE_ACCOUNT_PATH=./firebase-service-account.json
FIREBASE_WEB_API_KEY=<your Firebase Web API Key from Project Settings>
CORS_ORIGIN=*
TURN_TIME_LIMIT=10
NODE_ENV=development
# REDIS_URL=redis://localhost:6379   # only if you want multi-instance scaling
```

Where to find these:

- `FIREBASE_WEB_API_KEY` → Firebase Console → Project Settings → General → _Web API Key_.
- `FIREBASE_SERVICE_ACCOUNT_PATH` → path to the JSON you downloaded in step 2.4.

---

## 🧪 Build for production

```bash
# Client
flutter build apk --release            # Android APK
flutter build appbundle --release      # Android App Bundle (Play Store)
flutter build ios --release            # iOS (requires macOS)
flutter build web --release --dart-define=FORCE_PROD=true

# Server
cd poker-server
npm run build      # outputs to dist/
npm start          # runs the built server
```

A `Dockerfile` and `Procfile` are included in `poker-server/` for deploying the server (e.g. to Railway, Fly.io, or any Docker host).

---

## 📁 Project structure

```
ALLIN2/
├── lib/                       # Flutter client
│   ├── config/                # Theme, routes, socket config
│   ├── models/                # Data models (game state, avatar, etc.)
│   ├── providers/             # Provider state (user session, friends)
│   ├── screens/               # App screens (home, game, shop, profile…)
│   ├── services/              # Auth, socket, room, game, bots, currency
│   └── widgets/               # Reusable UI components
├── poker-server/              # Node.js Socket.IO game server
│   ├── src/
│   │   ├── engine/            # Authoritative poker engine + bot AI
│   │   ├── rooms/             # Rooms, matchmaking, tournaments
│   │   ├── socket/            # Connection / event handlers
│   │   ├── routes/            # HTTP routes (e.g. teams)
│   │   ├── services/          # Auth proxy, ELO, chips, Redis, usernames
│   │   ├── auth/              # Firebase token verification
│   │   └── index.ts           # Server entry point
│   ├── Dockerfile
│   └── package.json
├── android/  ios/  web/  windows/   # Platform shells
├── images/                    # App image assets
├── ALLIN_DOCUMENTATION.md     # In-depth technical docs (game flow, debugging)
└── README.md
```

---

## ❓ Troubleshooting

- **Client connects but games never start** → make sure the server is running and the URL in `lib/config/socket_config.dart` matches it. On a real phone, `127.0.0.1` is the _phone_, not your laptop — use your laptop's LAN IP via `--dart-define=DEV_URL=…`.
- **Server crashes with `FIREBASE_SERVICE_ACCOUNT` error** → the `firebase-service-account.json` file is missing or in the wrong place. It must sit at `poker-server/firebase-service-account.json` (or set `FIREBASE_SERVICE_ACCOUNT_PATH`).
- **`flutter pub get` fails on Windows** → make sure you ran `flutter doctor` and have the Windows desktop tooling installed.
- **In-app purchase / ads errors in dev** → these features need real store accounts and can be safely ignored when running locally.

---

## 📚 Further reading

- [`ALLIN_DOCUMENTATION.md`](./ALLIN_DOCUMENTATION.md) — deep technical docs: full game lifecycle, file responsibilities, state machines, debugging notes.
- [Flutter docs](https://docs.flutter.dev/) · [Provider](https://pub.dev/packages/provider) · [Socket.IO](https://socket.io/docs/v4/) · [Firebase Admin](https://firebase.google.com/docs/admin/setup)
