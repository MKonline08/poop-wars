# Multiplayer

Friends on different PCs play in the same match. One game is the host and decides everything: either a server without a
screen (the main way) or the game of a player who plays along. Bots fill the empty places. Playing alone runs none of this.

## How it works
- Godot's own networking (ENet), one UDP port, 24540 unless told otherwise. No addons, no paid service.
- Before somebody comes in, both games compare `Net.VERSION` and a fingerprint of the rules (`Net.rules_print()`). Raise
  `VERSION` whenever something in the net files changes.
- The host sends the world number, a loot number and the list of fighters. Every game builds the map itself, then tells the host
  a fingerprint of it. A game that built something else is sent home with a message.
- You move yourself, so it feels instant. The host checks speed and walls and puts you back when it cannot be true.
- Everything else is decided by the host: hits, health, loot, chests, powers, breaking, storm, knockouts, vases, the winner.
  Clients only ask. Every wish is checked: who, how far away, how often, does it exist, is it the same stuff as before.
- The host sends positions 30 times a second and events one by one in order. The others are shown about 0.1 s in the past
  (more on a bad line), so they move smoothly. For shots the host goes back to what the shooter saw.
- PLAY goes to the official server (`queue_online.gd`): you are ready at once and only see how many are ready. The server waits 20 s
  for more people after the first one (`Net.GATHER`), 5 s when the room is full. The first one's mode counts, unless the panel says a fixed one.
  After the match everybody is in his normal lobby. When the server is off, PLAY says so and does nothing. Practice stays on this PC.
- PLAY WITH FRIENDS (`lobby_online.gd`) is for the same Wi-Fi: the PC of one player is the server, the others see the room or type its 4 letters.
- Who comes during a match waits in the room for the next one. Who leaves is replaced by a bot. When the host goes, everybody is
  back in the lobby with a message.
- The plane film is always shown in full. There is no skip and no vote for it. The host sends its length, taken from `Flight.FILM`.

### Numbers for the waiting screen
`Net.room.ready_count()` and `Net.room.seat_count()`, true on every client and for the server's room too. The signal
`Net.room.changed` tells when they may be different. Bots are never counted as ready. `Net.room.set_ready(true / false)`.
`Net.room` is null when nobody is online.

### The official server
`const OFFICIAL` in `net.gd`, like `"name.example:12345"`. It is the server on the home network now, so it only works there. When it is
empty, PLAY is a match with bots on this PC. The SERVER sign (`server_sign.gd`) knocks on the same port every 4 s and goes away after the
server's first words (`net_probe.gd`). Two silent times in a row mean off.

## Files
New, in `game/scripts/`: `net.gd` (room, joining, start, server), `net_match.gd` (one match), `net_ghost.gd` (the body of
somebody on another PC), `net_first.gd` (counts trigger clicks), `lobby_online.gd` (the pages), and the tests `test_net*.gd`.
`game/netcheck.tscn` starts the tests. In `tools/`: `net_test.sh`, `net_compare.py`, `bad_line.py`, `server/`.

### Existing files, all marked `# net`
`net_scripts.patch` in this folder holds these changes against the copied state (also the new scripts).

| File | Function | Why |
|---|---|---|
| main.gd | `_ready` | A server stops here and waits. Online the match is built by `NetMatch`. The loot uses the host's number |
| | `lobby`, `again` | Back to the room after a match |
| | `drop`, `pick_up` | Only the host makes or gives things, clients ask |
| map.gd | `pick_world`, `cut` | The host's world number, and exactly the stones the host took out |
| match.gd | `go_out`, `count_teams`, `throw_in` | Knockouts, the winner and the comeback come from the host |
| match_hud.gd | `mine` | Who is my friend |
| fight.gd | `hit` | Only the host hurts |
| hitbox.gd | `trace` | Where the shooter saw him |
| water.gd | `shoot`, `land` | Everybody sees the same shot, rockets go off where the host says |
| damage.gd | `smash`, `collapse` | The host breaks, the others copy it |
| powers.gd | `use`, `boom`, `fly_on`, `pile`, `surface`, `breathe`, `get_off`, `pretend_shot`, `attract`, `tug` | The host uses powers, the others copy what happens |
| mound.gd, beard.gd, mirage.gd | `raise`, `let_go`, `_physics_process` | The same for what powers leave behind |
| flight.gd | `film_over`, `step` | One plane for everybody. People on other PCs jump by themselves |
| bot.gd | `_ready`, and `real` became `human()` | Bots treat every real person as one |
| player.gd | `ghost`, `human()`, `_physics_process`, `slip`, `fly`, `feel`, `act_out`, `chew`, `reload_step`, `aim_point` | Somebody else moves this body |
| menu.gd | `play_page` | One line: the button |

`game/export_presets.cfg`: the test scene stays out of the export, and a new "Linux Server" preset.
Not touched: `searching.gd`, `arrival.gd`, `animals.gd`, `ui.gd`, `settings*.gd`, `look.gd`.

### Good to know when merging
- A player's look goes along as one dictionary (`Net.room.me.looks`), so new fields travel without new code. When it
  is bigger than 4000 bytes the host drops it and the plain look is shown, see `Net.hear_me`.
- A new power, a new thing that breaks or a new way to get items needs its own look at `net_match.gd` (`happens`, `use`). If a new
  power only does what the old ones do, it works by itself.
- New random things in building the map must use the map's own dice, or the fingerprints differ and nobody can join.
- `tools/net_merge.sh <newer game/scripts> <output folder>` does the merge without writing into the newer copy (`net_base/` holds
  the 16 files as they were). On 2026-12-27 against the newest main copy only `main.gd` had conflicts, two of them, and in both
  places both sides are needed:
  - `_ready`: keep `Loot.square = map.square_at`, and use `Net.dice(randi())` in the `Loot.fill` line below it.
  - `pick_up`: first the urn rule (`if g.kind == "vase" and not game.his_team(g, p): return`), then `if Net.client:` with `Net.game.wants(g)` and `return`.
- With `looks.gd` there, the looks of others go through `Looks.clean()` by themselves and online bots get random ones (`Net.dress_up`).
- The plane party: the moment in the film is the same in every game to 0.01 s. The seats are not: `Flight.start()` puts the one who
  plays on seat 0, where the film looks, so everybody is the star of his own film. To show the same seats to everybody, leave out
  that swap when `Net.on`.
- `tools/net_test.sh film <folder>` with `FILM=28.5` plays the whole film. The other tests start when the plane is nearly across.
- After merging run the tests below.

## Try it
From `game/`, with `. ../tools/godot.sh`:
- A player hosts: PLAY WITH FRIENDS, OPEN A ROOM. Friends in the same house type the 4 letters or pick the room in the list.
- By address: type `host:port` in the same box. Any port works, it need not be the one inside.
- A server on this PC: `"$G" --headless --audio-driver Dummy --path . -- server port=24540 mode=duo name=Test`
- Words, or the same as environment variables (`GAME_PORT`, `GAME_NAME`, `GAME_MODE`, `GAME_MOST`, `GAME_CODE`, `GAME_BIND`, `GAME_FIND`, `GAME_STOP`):
  `port`, `name`, `mode` (solo, duo, trio), `most` (1 to 9 people), `code`, `bind`, `find=0` (does not answer who looks for rooms),
  `stop=<file>` (stops when that file is there), `password`, `desk=<folder>` (for the panel).
- Windows may ask about the firewall the first time somebody opens a room. That is only needed for friends on other PCs.
  Finding rooms on the network uses UDP 24541 to 24543. A server does not need those.

## The server in Docker
1. In Godot, with the official Linux export templates of the same version: Project > Export > "Linux Server", save it as
   `tools/server/server.x86_64` (`server.pck` appears beside it). No templates are on the PC where this was made.
2. Copy the folder `tools/server` to the server.
3. There: `docker compose up -d --build`. Stop with `docker compose down`, look with `docker compose logs`.
4. Mode, most people and the password are set on the panel. In `compose.yml`: name, memory (1 GB) and processor (2 cores) limits. It is not root, has a
   read-only disk and one UDP port. `run.sh` turns the stop signal into a clean end, so players hear that the server closed.

From outside: people need one UDP tunnel to port 24540 on that machine, for example playit.gg. The outside name and port are typed
in the box, or put in `OFFICIAL`. Everybody seems to come from the same address then; nothing here looks at addresses.

## The panel
A small web page to look after the server: who is there, the match, start, stop, restart, mode, most players, room password, kick, ban,
end the match, log, and the admin buttons. `tools/server/panel/`, only Python, no other packages. It comes along with `docker compose up -d --build`, then open
`http://<number of that computer>:8971` at home. The first visit asks for a new password.
- It answers only to home addresses, and only by number. **Never make a tunnel to it.** On a network you do not trust: do not open it, the page has no https.
- It does not talk to the game directly. Both share the folder `desk`: `status.json` from the game (`net_desk.gd`), `order_*.json`,
  `settings.json`, `want` and `again` from the panel, `state` and `log.txt` from `run.sh`, which starts and stops the game and starts it again
  after a crash. When the panel is gone, the match goes on.
- Admin buttons (`net_admin.gd`): give things, armor and powers, heal, god mode, endless water, freeze, launch, move, rocket strike, take
  everything, knock out, bring back, for one, all players, bots or everybody. Storm, loot, rocket rain, fireworks, a message, start now.
  They only change the world of the host, which tells the others as always. Nothing of it can be asked for over the game's network.
  The panel checks every word against the list in `things.json`, and the game checks again.
- A ban remembers a random mark of that game, not the address (`Net.my_mark()`). Somebody who deletes the game's saved settings gets a new one:
  against that, set a room password.
- Wrong passwords: 8 in 5 minutes from one address, 40 from all. A new panel password ends every other login. A login lasts 7 days.
  `done.txt` keeps who pressed what, without passwords.
- Forgot the panel password: delete `login.json` in its `login` volume, then the next visit asks for a new one.
- Test: `python -I tools/server/panel/test_panel.py <folder named panel_test...> <godot>` (add `web` for the page only, without a game).

## Tests
`tools/net_test.sh <plan> <folder>` starts a host and clients as separate games on this PC, lets scripted players act and compares
what every game knows. Words: `PEOPLE=2 MODE=duo SERVER=1 LAG=80 LOSS=3 PICTURES=1 FILM=28.5`. With LAG or LOSS the clients come in
through another port than the one the server listens on, like through a tunnel. LAG is for each direction.
`tools/server/test_run.sh <server.pck> <folder>` tests `run.sh` with an exported pack.

Results of 2026-12-27, all on one PC over 127.0.0.1:

| Test | What | Result |
|---|---|---|
| basic | same map and loot in three games, plane, landing | same in every run, each on another map |
| fight | guns, hits, reload, two people grab one thing, chest, rockets on a wall, 80 ms and 3% loss | 9 moments, 0 differences |
| shoot | hitting somebody who walks | 78 of 100 health with 7 shots on a good line, 94 with 80 ms and 3% loss |
| powers | all 16 powers, 80 ms and 3% loss | 33 moments, the same in the end. In between health that is just going down, and things in the air, are seen about 0.1 s later |
| vase | knocked out, carried, brought back, end screen, back in the room, 80 ms and 3% loss | 6 moments, 0 differences |
| story | whole matches with bots to the winner screen: a player hosts (duo), a server with 2 or 3 people (solo, duo, trio). The storm was hurried, so about 2 minutes each | same winner and places everywhere |
| leave | one leaves and comes back, one is cut off, second match, host leaves | bots take over, noticed after 6 s, message shown |
| door | room full, other version, room again | right message each time |
| cheat | invented items, wrong numbers, teleport, 1000 wishes at once | nothing gained, the match goes on |
| server | exported pack with `run.sh`: two matches, everybody leaves, stop signal | room open again each time, stopped after 1 s with code 0 |
| film | the whole 28.5 s film in the merged game | same moment everywhere |
| netlobby | the pages, ready number, wrong addresses | right |
| old tests | all 40, before and after | the same checks pass and fail as before: `match` 1, `newguns` 8, `slide` 2 and `flight` had problems before too |

basic, fight, powers, vase, story and film were also run on a trial merge with the main copy of 2026-12-27.

What a server costs, measured on a Ryzen 5 9600X with the Windows version of Godot: about 110 MB (Godot's own count) while it waits.
In a match 375 MB and 26 to 38% of one core (2 people, 7 bots). Merged with the main copy: 408 MB and about 25% (3 people, 5 bots).
Linux and the home server will differ. Nobody has measured nine real people or whether memory grows over days.

## Not tested, not finished
- The Linux program and the Docker files: no Linux templates, no Docker and no Linux on this PC. What was tested is the pack of the
  "Linux Server" export, run by the Windows Godot, and `run.sh` in Git Bash.
- Two real PCs, the internet, a tunnel, real friends, and a full match of 13 minutes. No more than 4 games at once were tried.
- Animals and lightning are different in every game. A shot that hits an animal on the host stops there, also when you saw none.
- `Net.OFFICIAL` is the server at home, so PLAY only works on that network until there is a tunnel.
- A kicked player can come back at once, a banned one can not. The room password travels mixed with a fresh number, not as text.
- The panel in Docker (tested here with the Windows Python and `run.sh` in Git Bash).
- The room page uses the old look of the lobby.
