# LuaSlice Online Relay

**You do not need this server to play online.** LuaSlice uses `public` as the server by default, which goes through a free public message server (broker.hivemq.com). Nobody hosts anything and no ports need opening. To use another public MQTT server type `mqtt://host:port` in the Server box.

Use this relay only if you want your own server, for example on a home network.

A tiny server that lets two LuaSlice players meet in a room and play the same song against each other.
It only passes messages between the two players. It does not need any npm packages.

## What you need

- [Node.js](https://nodejs.org) 18 or newer (the LTS download is fine).

## Start the server

Open a terminal in this folder (`tools/online-server`) and run:

```
node server.js
```

You should see `LuaSlice online relay running on 0.0.0.0:7777`. Keep the window open while you play.

To use another port, set `LUASLICE_PORT` first:

```
# Windows PowerShell
$env:LUASLICE_PORT = 8000; node server.js

# macOS / Linux
LUASLICE_PORT=8000 node server.js
```

## Play on the same PC

1. Start the server.
2. In LuaSlice open the Quick Panel and press **Online**.
3. Server address: `127.0.0.1:7777` (this is the default).

## Play on your home network (LAN)

1. Start the server on one PC.
2. Find that PC's local address: on Windows run `ipconfig` and look for `IPv4 Address` (for example `192.168.1.20`).
3. Both players type `192.168.1.20:7777` as the server address. This also works from an Android phone on the same Wi-Fi.
4. If Windows asks about the firewall the first time, allow Node.js on private networks.

## Play over the internet for free with playit.gg

[playit.gg](https://playit.gg) gives you a free public address that forwards to the server on your PC. No router setup is needed.

1. Start the server (`node server.js`).
2. Download and run the playit agent from https://playit.gg/download and sign in (a free account is enough).
3. In the playit dashboard add a tunnel:
   - Tunnel type: **TCP**
   - Local address: `127.0.0.1`
   - Local port: `7777`
4. playit shows a public address such as `something.gl.at.ply.gg:12345`.
5. Both players type that full address (with the port) into the Server field in LuaSlice. The PC running the server can use `127.0.0.1:7777` instead.

Keep both the server window and the playit agent running while you play.

## How a match works

1. One player presses **Create Room** and tells the other the 6 character room code.
2. The other player types the code and presses **Join Room**.
3. The room creator picks the song and difficulty.
4. LuaSlice checks that both players have the same LuaSlice version, chart, song audio and song Lua scripts. If something is different the match is blocked and the lobby lists what differs.
5. Both press **Ready** and the song starts for both players.
6. Each player plays on their own. Scores are shared live and the winner is shown at the end.

## Run the tests

```
node --test
```

## Messages

Every message is one line of JSON ending with a newline.

| From | Message | What it does |
| --- | --- | --- |
| player | `{"t":"create","name":"..."}` | Makes a room. Answer: `{"t":"created","code":"ABC123"}` |
| player | `{"t":"join","code":"ABC123","name":"..."}` | Joins a room. Answer: `{"t":"joined","code":"ABC123","peer":"host name"}` or `{"t":"error","reason":"..."}` |
| player | `{"t":"leave_room"}` | Leaves the room. |
| server | `{"t":"peer_joined","name":"..."}` | The second player arrived. |
| server | `{"t":"peer_left","reason":"left"}` | The other player left or lost connection (`disconnected`). |
| server | `{"t":"ping"}` | Sent every 3 seconds so the game can notice a dead connection. |

Any other message is passed to the other player in the room unchanged.
