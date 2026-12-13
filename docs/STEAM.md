# Steam setup (needs Kyle)

The Steam backend (`scripts/net/steam_backend.gd`) is written against
[GodotSteam](https://godotsteam.com) but the plugin isn't committed. It needs
Steamworks access and an App ID, which only the account owner can set up.
Until then the game plays over ENet: host, or join by IP. LAN and port-forwarded
games both work.

## What Kyle needs to do
1. Create the app in Steamworks (Steam Direct fee) and note the **App ID**.
2. Download the GodotSteam **GDExtension** build for Godot 4.7, plus the
   **GodotSteam MultiplayerPeer** extension. Unzip both into `addons/`.
3. Set the App ID: Project Settings → add `steam/app_id` (int). Until then it uses
   480 (Valve's Spacewar test app), which is enough to try lobbies with friends.
4. Run with the Steam client open. The lobby menu shows **Host on Steam**, and
   in the lobby **Invite Steam friends** opens the overlay.
   Friends can also right-click → *Join game* in their friends list.

## How it works
- `Host on Steam`: `createLobby(friends only)`, then
  `SteamMultiplayerPeer.create_host(0)`. Traffic goes through Steam's relay, so no
  port forwarding is needed.
- Joining (invite, friends list, or `+connect_lobby <id>` on the command line):
  `joinLobby`, then `create_client(lobby owner, 0)`.
- Everything above the peer (RPCs, spawners, voice packets) is unchanged. Voice uses
  the game's own µ-law packets, so it works the same over Steam and ENet.
- `--nosteam` skips Steam entirely.
