"""Tests the panel with a real game server and real players on this PC, only over 127.0.0.1.
   python -I test_panel.py <folder for what they write> <godot> [web] [pack=server.pck]
   web: only the page and the login, no game.  pack: the exported server instead of the project"""
import http.client, json, os, shutil, subprocess, sys, time
from pathlib import Path

HERE = Path(__file__).resolve().parent
GAME = HERE.parents[2] / "game"
OUT, GODOT = Path(sys.argv[1]).resolve(), sys.argv[2]
WEB = "web" in sys.argv
PACK = next((a[5:] for a in sys.argv if a.startswith("pack=")), "")
PORT, UDP = 8979, 24690
bad = 0
cookie = ""


def ok(what, yes, more=""):
    global bad
    bad += not yes
    print("PANEL", "ok   " if yes else "WRONG", what, more, flush=True)


def ask(path, body=None, headers=None, jar=True):
    c = http.client.HTTPConnection("127.0.0.1", PORT, timeout=10)
    h = {"Host": "127.0.0.1:%d" % PORT}
    if jar and cookie:
        h["Cookie"] = cookie
    if body is not None:
        h.update({"X-Panel": "1", "Content-Type": "application/json"})
    h.update(headers or {})
    c.request("GET" if body is None else "POST", path, None if body is None else (body if isinstance(body, str) else json.dumps(body)), h)
    r = c.getresponse()
    data = r.read()
    try:
        data = json.loads(data)
    except ValueError:
        pass
    return r.status, data, r


def until(what, seconds=30):
    end = time.time() + seconds
    while time.time() < end:
        s = ask("/api/status")[1]
        if what(s):
            return s
        time.sleep(0.3)
    return None


def web():
    global cookie
    ok("nothing without a login", all(ask(p)[0] == 401 for p in ("/api/status", "/api/log", "/api/done", "/api/things")) and all(ask("/api/" + p, {})[0] == 401 for p in ("start", "stop", "restart", "end", "kick", "settings", "admin", "ban", "unban", "word")))
    ok("first visit asks for a new password", ask("/api/hello")[1] == {"new": True, "in": False})
    ok("a short one is refused", ask("/api/new", {"password": "short"})[0] == 400)
    ok("a name instead of a number is refused", ask("/", headers={"Host": "panel.example.com"})[0] == 403)
    ok("a foreign page is refused", ask("/api/new", {"password": "x" * 12}, {"Origin": "http://evil.example"})[0] == 403 and ask("/api/new", {"password": "x" * 12}, {"X-Panel": "0"})[0] == 403)
    word = os.urandom(9).hex()  # only for this run
    code, _, r = ask("/api/new", {"password": word})
    cookie = (r.getheader("Set-Cookie") or "").split(";")[0]
    ok("new password", code == 200 and "HttpOnly" in r.getheader("Set-Cookie") and ask("/api/status")[0] == 200)
    ok("nobody can set it again", ask("/api/new", {"password": "y" * 12})[0] == 403)
    ok("the password lies nowhere as text", all(word.encode() not in f.read_bytes() for f in OUT.rglob("*") if f.is_file()))
    for bad_cookie in ("panel=9999999999.00", "panel=1.aa", "panel=" + cookie[6:-1] + ("0" if cookie[-1] != "0" else "1")):
        ok("made up ticket is refused", ask("/api/status", headers={"Cookie": bad_cookie}, jar=False)[0] == 401)
    ok("rubbish is refused", [ask("/api/settings", b)[0] for b in ("[1]", "{", "x" * 5000, {"mode": "zoo"}, {"most": 0}, {"most": 10}, {"most": True}, {"most": "9"}, {"password": 5}, {"password": "p" * 25}, {"password": "a\nb"})] == [400] * 11, "")
    ok("kick needs a number, no unknown words", ask("/api/kick", {"id": "../x"})[0] == 400 and ask("/api/unknown", {})[0] == 400)
    ok("only its own files", [ask(p)[0] for p in ("/panel.py", "/../panel.py", "/data/login.json", "/%2e%2e/panel.py", "//etc/passwd")] == [404] * 5)
    ok("page, style, script, letters", [ask(p)[0] for p in ("/", "/page.css", "/page.js", "/title.ttf", "/text.ttf")] == [200] * 5)
    new = os.urandom(9).hex()
    ok("another password needs the old one", ask("/api/word", {"old": "nope", "new": new})[0] == 403 and ask("/api/word", {"old": word, "new": "short"})[0] == 400)
    before = cookie
    code, _, r = ask("/api/word", {"old": word, "new": new})
    cookie = (r.getheader("Set-Cookie") or "").split(";")[0]
    ok("new password: the old login is over", code == 200 and ask("/api/status")[0] == 200 and ask("/api/status", headers={"Cookie": before}, jar=False)[0] == 401 and ask("/api/login", {"password": word}, jar=False)[0] == 403)
    word = new
    r = ask("/api/login", {"password": word}, jar=False)[2]
    other = (r.getheader("Set-Cookie") or "").split(";")[0]
    ask("/api/logout", {"all": True}, headers={"Cookie": other}, jar=False)
    ok("log out everywhere", ask("/api/status")[0] == 401)
    cookie = (ask("/api/login", {"password": word}, jar=False)[2].getheader("Set-Cookie") or "").split(";")[0]
    (OUT / "desk" / "things.json").write_text(json.dumps({"guns": [["ak", "AK"]], "food": [], "armor": [], "powers": [["camel_caller", "x"]], "tiers": ["grey", "gold"]}))
    rubbish = [{}, {"act": "quit"}, {"act": ["heal"]}, {"act": "heal"}, {"act": "heal", "who": "../x"}, {"act": "heal", "who": True}, {"act": "heal", "who": -1}, {"act": "give", "who": 1, "item": "bomb"}, {"act": "give", "who": 1, "item": "ak", "tier": "x"},
               {"act": "power", "who": 1, "power": "fly"}, {"act": "god", "who": 1, "on": "yes"}, {"act": "bring", "who": 1, "to": "x"}, {"act": "shout", "text": ""}, {"act": "shout", "text": "a" * 121}]
    ok("rubbish for a match is refused", [ask("/api/admin", b)[0] for b in rubbish] == [400] * len(rubbish), [ask("/api/admin", b)[0] for b in rubbish])
    ok("nothing of it reached the game", not [f for f in (OUT / "desk").iterdir() if f.name.startswith("order_") and "admin" in f.read_text()])
    time.sleep(5.2)
    many = [ask("/api/admin", {"act": "world_rain"})[0] for _ in range(45)]
    ok("not too many at once", many.count(200) == 40 and many[-1] == 429, (many.count(200), many[-1]))
    time.sleep(5.2)
    for f in (OUT / "desk").glob("order_*"):
        f.unlink()
    ok("it is written down who did what, no passwords", "admin" in "\n".join(ask("/api/done")[1]) and word not in "\n".join(ask("/api/done")[1]))
    codes = [ask("/api/login", {"password": "nope"}, jar=False)[0] for _ in range(9)]
    ok("wrong passwords, then a break", codes == [403] * 8 + [429] and ask("/api/word", {"old": word, "new": "z" * 9})[0] == 429 and ask("/api/login", {"password": word}, jar=False)[0] == 429, codes)


def player(name, **more):
    f = open(OUT / (name + ".txt"), "w")
    return subprocess.Popen([GODOT, "--headless", "--audio-driver", "Dummy", "--path", str(GAME), "res://netcheck.tscn", "--", "role=client", "plan=panel", "name=" + name, "port=%d" % UDP] + ["%s=%s" % i for i in more.items()], stdout=f, stderr=subprocess.STDOUT)


def said(name):
    return [l[5 + len(name):].strip() for l in (OUT / (name + ".txt")).read_text(errors="replace").splitlines() if l.startswith("NET ")]


def heard(name, what, seconds=30):
    end = time.time() + seconds
    while time.time() < end:
        if any(what in l for l in said(name)):
            return True
        time.sleep(0.3)
    return False


def game(players):
    s = until(lambda s: s["live"], 40)
    ok("the server is on", bool(s), s and s["live"])
    if not s:
        return
    ok("settings", ask("/api/settings", {"mode": "duo", "most": 5, "password": "camel milk"})[0] == 200)
    s = until(lambda s: s["live"] and s["live"]["mode"] == "duo" and s["live"]["seats"] == 5, 8)
    ok("mode and most players arrive", bool(s))
    players.append(player("none"))
    players.append(player("wrong", word="goat"))
    players.append(player("ana", word="camel milk", ready=0))
    ok("no password: told so", heard("none", "This room has a password' locked true"), said("none"))
    ok("wrong password: told so", heard("wrong", "Wrong password' locked true"), said("wrong"))
    s = until(lambda s: s["live"] and len(s["live"]["people"]) == 1)
    ok("the right one is in, and on the page", bool(s), s and s["live"]["people"])
    ask("/api/kick", {"id": s["live"]["people"][0]["id"]})
    ok("kicked and told so", heard("ana", "gone 'You were kicked", 8), said("ana"))
    ok("off the page", bool(until(lambda s: s["live"] and not s["live"]["people"], 8)))
    players.append(player("bob", word="camel milk"))
    s = until(lambda s: s["live"] and s["live"]["match"] and s["live"]["match"]["all"], 50)
    ok("a match starts and is on the page", bool(s), s and (s["live"]["match"], s["live"]["memory"]))
    ask("/api/settings", {"mode": "trio"})
    ok("the mode waits for the end of the match", bool(until(lambda s: s["live"] and s["live"]["next"] == "trio" and s["live"]["mode"] == "duo", 6)))
    ok("he is in the match", heard("bob", "match duo", 40))
    ask("/api/admin", {"act": "shout", "text": "Hello from the test"})
    admin()
    ask("/api/end", {})
    ok("ended and told so", heard("bob", "back 'The match was ended'", 15), said("bob"))
    ok("the room is open again, with the new mode", bool(until(lambda s: s["live"] and not s["live"]["match"] and s["live"]["mode"] == "trio" and len(s["live"]["people"]) == 1, 15)))
    s = ask("/api/status")[1]
    ask("/api/ban", {"id": s["live"]["people"][0]["id"]})
    ok("banned and told so", heard("bob", "gone 'You are banned", 8), said("bob")[-3:])
    ok("on the list, and the ban can be undone", bool(until(lambda s: s["live"] and len(s["live"]["bans"]) == 1, 6)) and ask("/api/unban", {"mark": ask("/api/status")[1]["live"]["bans"][0][0]})[0] == 200 and bool(until(lambda s: s["live"] and not s["live"]["bans"], 6)))
    players.append(player("cy", word="camel milk", ready=0))
    heard("cy", "in ''")
    up = ask("/api/status")[1]["live"]["up"]
    ask("/api/restart", {})
    ok("restart: he hears it closed", heard("cy", "gone 'The server closed'", 15), said("cy"))
    s = until(lambda s: s["live"] and s["live"]["up"] < up, 40)
    ok("and it is back with the same settings", bool(s) and s["live"]["mode"] == "trio" and s["live"]["seats"] == 5)
    ask("/api/stop", {})
    ok("stop", bool(until(lambda s: s["state"] == "off" and not s["live"], 20)))
    time.sleep(3)
    ok("it stays off", ask("/api/status")[1]["state"] == "off")
    ask("/api/start", {})
    ok("start", bool(until(lambda s: s["live"], 40)))
    log = "\n".join(ask("/api/log")[1])
    ok("the log is there, without the password", "SERVER open on port" in log and "camel milk" not in log)


def fighter(test):
    s = until(lambda s: s["live"] and s["live"]["match"] and any(test(f) for f in s["live"]["match"].get("fighters", [])), 8)
    return next((f for f in s["live"]["match"]["fighters"] if test(f)), None) if s else None


def act(what, **more):
    return ask("/api/admin", dict(more, act=what))[0] == 200


def admin():
    """Every button, and what the game of the player says about it."""
    ok("he landed", heard("bob", "landed", 150), said("bob"))
    bob = fighter(lambda f: f["peer"])
    me = bob["id"]
    bot = fighter(lambda f: not f["peer"] and not f["out"] and f["team"] != bob["team"])["id"]
    ok("god mode shows on the page", act("god", who=me, on=True) and bool(fighter(lambda f: f["id"] == me and "god" in f["flags"])))
    ok("a gold AK", act("give", who=me, item="ak", tier="gold") and heard("bob", "ak:gold", 8))
    ok("armor", act("give", who=me, item="armor_trash") and heard("bob", "wears=5", 8))
    ok("burgers", act("give", who=me, item="burger") and heard("bob", "burgers=1", 8))
    ok("another power", act("power", who=me, power="camel_caller") and heard("bob", "power=camel_caller", 8))
    ok("up in the air", act("launch", who=me) and heard("bob", "high=true", 8))
    heard("bob", "high=false", 12)
    ok("frozen", act("freeze", who=me, on=True) and heard("bob", "stuck=true", 8))
    ok("and loose again", act("freeze", who=me, on=False) and until(lambda s: said("bob") and [l for l in said("bob") if l.startswith("stuck=")][-1].startswith("stuck=false"), 8))
    ok("moved to a bot", act("bring", who=me, to=bot) and heard("bob", "moved far", 8))
    ok("storm stands still", act("world_storm_hold", on=True) and heard("bob", "held=true", 8))
    s1 = ask("/api/status")[1]["live"]["match"]["storm"]; time.sleep(3); s2 = ask("/api/status")[1]["live"]["match"]["storm"]
    ok("its clock too", s1 == s2, (s1, s2))
    ok("storm moves now", act("world_storm_now") and heard("bob", "moving=true", 8))
    n = len(said("bob"))
    ok("loot falls", act("world_crate", who=me) and heard("bob", "message=Loot dropped", 8))
    ok("a rocket does not hurt in god mode", act("strike", who=me) and not time.sleep(2) and fighter(lambda f: f["id"] == me)["health"] == 100, fighter(lambda f: f["id"] == me))
    ok("all bots out but not him", act("strike", who=bot) and act("out", who=bot) and bool(fighter(lambda f: f["id"] == bot and f["out"])))
    ok("bring the bot back", act("revive", who=bot) and bool(fighter(lambda f: f["id"] == bot and not f["out"])), ask("/api/status")[1]["live"]["told"])
    ok("knocked out", act("out", who=me) and heard("bob", "out=true", 8))
    ok("and back again", act("revive", who=me) and until(lambda s: [l for l in said("bob") if l.startswith("out=")][-1].startswith("out=false"), 8))
    time.sleep(3)
    ok("he can walk about after that, the host does not pull him back", fighter(lambda f: f["id"] == me)["out"] is False)
    act("world_rain"); act("world_fireworks"); act("god", who="people", on=True); act("ammo", who="all", on=True); act("fast", who="all", on=True); act("heal", who="all"); act("empty", who="bots")
    time.sleep(12)
    s = ask("/api/status")[1]
    ok("the match goes on after all that", bool(s["live"]) and bool(s["live"]["match"]), s["live"] and s["live"]["told"])
    ok("no mistakes in the log of the server", not [l for l in ask("/api/log")[1] if "SCRIPT ERROR" in l], [l for l in ask("/api/log")[1] if "SCRIPT ERROR" in l][:3])
    ok("and none in his game", "SCRIPT ERROR" not in (OUT / "bob.txt").read_text(errors="replace"))


def main():
    shutil.rmtree(OUT, ignore_errors=True) if OUT.name.startswith("panel_test") else None
    for d in ("desk", "data", "tmp"):
        (OUT / d).mkdir(parents=True, exist_ok=True)
    env = dict(os.environ, PANEL_PORT=str(PORT), PANEL_BIND="127.0.0.1", PANEL_DESK=str(OUT / "desk"), PANEL_DATA=str(OUT / "data"))
    page = subprocess.Popen([sys.executable, "-I", str(HERE / "panel.py")], env=env)
    keeper, players = None, []
    try:
        time.sleep(1.0)
        web()
        if not WEB:
            env = dict(os.environ, GAME=GODOT.replace("\\", "/"), GAME_WORDS="--main-pack " + PACK if PACK else "--path " + GAME.as_posix(), GAME_PORT=str(UDP), GAME_BIND="127.0.0.1", GAME_FIND="0", GAME_DESK=(OUT / "desk").as_posix(), TMPDIR=(OUT / "tmp").as_posix())
            keeper = subprocess.Popen(["bash", (HERE.parent / "run.sh").as_posix()], env=env)
            game(players)
    finally:
        (OUT / "desk" / "want").write_text("off")  # run.sh stops the game itself
        if keeper:
            for _ in range(60):
                if (OUT / "desk" / "state").read_text().strip() == "off":
                    break
                time.sleep(0.3)
            keeper.kill()
        for p in players + [page]:
            p.kill()
    print("PANEL RESULT", "all good" if not bad else "%d wrong" % bad)


main()
