#!/usr/bin/env python3
"""A small page to look after the game server. Needs nothing but Python.

It never talks to the game over the network. Both share one folder (DESK): the game writes status.json there, the panel leaves
orders, and run.sh starts and stops the game. When the panel is gone, the match goes on.

PANEL_PORT (8971), PANEL_BIND (all), PANEL_DESK, PANEL_DATA (the login, only for the panel).
"""
import hashlib, hmac, ipaddress, json, os, re, secrets, stat, sys, threading, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

HERE = Path(__file__).resolve().parent
DESK = Path(os.environ.get("PANEL_DESK", HERE / "desk"))
DATA = Path(os.environ.get("PANEL_DATA", HERE / "data"))
PORT = int(os.environ.get("PANEL_PORT", "8971"))
DAYS = 7
MODES = ("any", "solo", "duo", "trio")
lock = threading.Lock()
wrong = []  # (when, from where): wrong passwords
busy = []  # when buttons were pressed


def write(path, text):
    """All of it or nothing: nobody ever reads half a file."""
    new = path.with_name(path.name + "." + secrets.token_hex(4))
    new.write_text(text, encoding="utf-8")
    os.replace(new, path)


def plain(path):
    """Opens a normal file, never a link, a pipe or a device: the game shares the folder, and it could be broken into."""
    fd = os.open(path, os.O_RDONLY | getattr(os, "O_NOFOLLOW", 0) | getattr(os, "O_NONBLOCK", 0) | getattr(os, "O_BINARY", 0))
    f = os.fdopen(fd, "rb")
    if not stat.S_ISREG(os.fstat(fd).st_mode):
        f.close()
        raise OSError("not a file")
    return f


def raw(path, most=300000):
    with plain(path) as f:
        return f.read(most).decode("utf-8", "replace")


def never(_):
    raise ValueError("not a number")


def read(path, other=None):
    try:
        return json.loads(raw(path), parse_constant=never)
    except (OSError, ValueError, RecursionError):
        return other


def words(path):
    try:
        return raw(path).strip()
    except OSError:
        return ""


# ---------------------------------------------------------------- the login
def mix(password, salt):
    return hashlib.scrypt(password.encode(), salt=salt, n=2**14, r=8, p=1).hex()


def login():
    return read(DATA / "login.json")


def make_login(password):
    salt = secrets.token_bytes(16)
    write(DATA / "login.json", json.dumps({"salt": salt.hex(), "hash": mix(password, salt), "key": secrets.token_hex(32)}))
    os.chmod(DATA / "login.json", 0o600)


def ticket():
    until = str(int(time.time()) + DAYS * 86400)
    return until + "." + hmac.new(login()["key"].encode(), until.encode(), "sha256").hexdigest()


def forget():
    """A new key: every login there is stops working."""
    write(DATA / "login.json", json.dumps(dict(login(), key=secrets.token_hex(32))))


def right(password):
    it = login()
    return bool(it) and hmac.compare_digest(mix(password, bytes.fromhex(it["salt"])), it["hash"])


def guess(address, password):
    """Is it the password? None: too many wrong ones, wait. One place gets 8 tries in 5 minutes, all together 40."""
    wrong[:] = [w for w in wrong if time.time() - w[0] < 300]
    if len(wrong) >= 40 or sum(w[1] == address for w in wrong) >= 8:
        return None
    if right(password):
        wrong[:] = [w for w in wrong if w[1] != address]
        return True
    wrong.append((time.time(), address))
    return False


def note(address, text):
    """Who pressed what. Kept short, and only the panel can write it."""
    path = DATA / "done.txt"
    old = words(path).splitlines()[-300:]
    write(path, "\n".join(old + ["%s  %s  %s" % (time.strftime("%Y-%m-%d %H:%M:%S"), address, re.sub(r"[^ -~]", "?", text)[:160])]) + "\n")


def valid(value):
    known = login()
    until, _, sign = (value or "").partition(".")
    if not known or not until.isdigit() or int(until) < time.time():
        return False
    return hmac.compare_digest(sign, hmac.new(known["key"].encode(), until.encode(), "sha256").hexdigest())


# ---------------------------------------------------------------- the game
def settings():
    s = read(DESK / "settings.json", {})
    s = s if isinstance(s, dict) else {}
    return {"mode": s.get("mode") if s.get("mode") in MODES else "solo", "most": int(s["most"]) if type(s.get("most")) in (int, float) and 1 <= s["most"] <= 9 else 9, "password": str(s.get("password", ""))}


def status():
    state = words(DESK / "state") or "off"
    want = "off" if words(DESK / "want") == "off" else "on"
    live = None
    try:
        if time.time() - (DESK / "status.json").stat().st_mtime < 6:
            live = read(DESK / "status.json")
    except OSError:
        pass
    if state == "on" and not live:
        state = "starting"
    if state != "on":
        live = None
    return {"state": state, "want": want, "live": live, "settings": settings()}


def order(what):
    write(DESK / ("order_%d_%s.json" % (time.time_ns(), secrets.token_hex(3))), json.dumps(what))


def log():
    try:
        with plain(DESK / "log.txt") as f:
            f.seek(0, 2)
            f.seek(max(0, f.tell() - 30000))
            lines = f.read().decode("utf-8", "replace").splitlines()
    except OSError:
        return []
    return [re.sub(r"\x1b\[[0-9;]*m", "", l)[:300] for l in lines[-120:]]


class Refused(Exception):
    pass


# what the page may ask for in a match: act -> what comes with it
ON_ONE = {"heal": (), "give": ("item", "tier"), "power": ("power",), "god": ("on",), "freeze": ("on",), "ammo": ("on",), "fast": ("on",), "launch": (), "bring": ("to",),
          "strike": (), "empty": (), "out": (), "revive": ()}
WORLD = {"shout": ("text",), "begin": (), "world_crate": ("who",), "world_rain": (), "world_fireworks": (), "world_storm_now": (), "world_storm_hold": ("on",)}


def number(v):
    return type(v) is int and 0 < v < 100


def admin(more):
    """Only known words go on to the game, and the game looks at them again."""
    act = more.get("act")
    if not isinstance(act, str) or act not in ON_ONE and act not in WORLD:
        raise Refused("Unknown")
    out = {"do": "admin", "act": act}
    things = read(DESK / "things.json", {})
    who = more.get("who")
    if act in ON_ONE and not (number(who) or who in ("all", "people", "bots")):
        raise Refused("Pick a player first")
    if number(who) or isinstance(who, str) and who in ("all", "people", "bots"):
        out["who"] = who
    for key in ON_ONE.get(act, ()) + WORLD.get(act, ()):
        v = more.get(key)
        if key == "who":
            continue
        fine = {"item": lambda: isinstance(v, str) and any(v == t[0] for k in ("guns", "food", "armor") for t in things.get(k, [])),
                "tier": lambda: v in (None, *things.get("tiers", [])),
                "power": lambda: isinstance(v, str) and any(v == t[0] for t in things.get("powers", [])),
                "on": lambda: isinstance(v, bool),
                "to": lambda: number(v) or v == "middle",
                "text": lambda: isinstance(v, str) and 0 < len(v.strip()) <= 120}[key]()
        if not fine:
            raise Refused("Type a message, at most 120 letters" if key == "text" else "That does not exist")
        if v is not None:
            out[key] = v
    order(out)


def do(what, more):
    if what in ("start", "stop"):
        write(DESK / "want", "on" if what == "start" else "off")
    elif what == "restart":
        write(DESK / "want", "on")
        write(DESK / "again", "1")
    elif what == "end":
        order({"do": "end"})
    elif what == "kick":
        if not isinstance(more.get("id"), int):
            raise Refused("Who?")
        order({"do": "kick", "id": more["id"]})
    elif what == "ban":
        if not isinstance(more.get("id"), int):
            raise Refused("Who?")
        order({"do": "ban", "id": more["id"]})
    elif what == "unban":
        if not re.fullmatch(r"[0-9a-f]{12}", str(more.get("mark", ""))):
            raise Refused("Who?")
        order({"do": "unban", "mark": more["mark"]})
    elif what == "admin":
        admin(more)
    elif what == "settings":
        s = settings()
        if "mode" in more:
            if more["mode"] not in MODES:
                raise Refused("There is no such mode")
            s["mode"] = more["mode"]
        if "most" in more:
            if type(more["most"]) is not int or not 1 <= more["most"] <= 9:
                raise Refused("1 to 9 players")
            s["most"] = more["most"]
        if "password" in more:
            p = more["password"]
            if not isinstance(p, str) or len(p) > 24 or any(ord(c) < 32 for c in p):
                raise Refused("At most 24 letters")
            s["password"] = p.strip()
        write(DESK / "settings.json", json.dumps(s))
        order({"do": "settings", "keys": [k for k in ("mode", "most", "password") if k in more]})
    else:
        raise Refused("Unknown")


# ---------------------------------------------------------------- the web page
def home(address):
    try:
        a = ipaddress.ip_address(address.split("%")[0])
        a = getattr(a, "ipv4_mapped", None) or a
        return a.is_private or a.is_loopback
    except ValueError:
        return False


class Page(BaseHTTPRequestHandler):
    server_version = "panel"
    sys_version = ""
    timeout = 15

    def log_message(self, *_):
        pass

    def answer(self, code, body, kind="application/json", more=()):
        data = body if isinstance(body, bytes) else (body if isinstance(body, str) else json.dumps(body)).encode()
        self.send_response(code)
        self.send_header("Content-Type", kind + ("" if kind.startswith("font") else "; charset=utf-8"))
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "max-age=86400" if kind.startswith("font") else "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("X-Frame-Options", "DENY")
        self.send_header("Referrer-Policy", "no-referrer")
        self.send_header("Content-Security-Policy", "default-src 'none'; script-src 'self'; style-src 'self'; font-src 'self'; connect-src 'self'; img-src data:; base-uri 'none'; form-action 'none'; frame-ancestors 'none'")
        for k, v in more:
            self.send_header(k, v)
        self.end_headers()
        self.wfile.write(data)

    def allowed(self):
        """Only for the home network, and only by its number: a tunnel or a foreign page comes with a name."""
        host = self.headers.get("Host", "")
        name = host.rsplit(":", 1)[0] if not host.endswith("]") else host
        if home(self.client_address[0]) and (name == "localhost" or home(name.strip("[]"))):
            return True
        self.answer(403, {"why": "Only on the home network"})
        return False

    def known(self):
        m = re.search(r"(?:^|;\s*)panel=([0-9a-f.]+)", self.headers.get("Cookie", ""))
        return valid(m.group(1) if m else "")

    def do_GET(self):
        if not self.allowed():
            return
        files = {"/": ("page.html", "text/html"), "/page.css": ("page.css", "text/css"), "/page.js": ("page.js", "text/javascript"),
                 "/title.ttf": ("title.ttf", "font/ttf"), "/text.ttf": ("text.ttf", "font/ttf")}
        path = self.path.split("?")[0]
        if path in files:
            name, kind = files[path]
            return self.answer(200, (HERE / name).read_bytes(), kind)
        if path == "/api/hello":
            return self.answer(200, {"new": login() is None, "in": self.known()})
        if not self.known():
            return self.answer(401, {"why": "Log in first"})
        if path == "/api/status":
            return self.answer(200, status())
        if path == "/api/things":
            return self.answer(200, read(DESK / "things.json", {}))
        if path == "/api/done":
            return self.answer(200, words(DATA / "done.txt").splitlines()[-100:])
        if path == "/api/log":
            return self.answer(200, log())
        self.answer(404, {"why": "Not here"})

    def do_POST(self):
        if not self.allowed():
            return
        # a foreign page can not send this header, and not this origin
        origin = self.headers.get("Origin")
        if self.headers.get("X-Panel") != "1" or origin and origin.split("://")[-1] != self.headers.get("Host"):
            return self.answer(403, {"why": "Not from here"})
        try:
            size = int(self.headers.get("Content-Length", "0"))
            if not 0 <= size <= 4000:
                raise ValueError
            said = json.loads(self.rfile.read(size) or b"{}")
            if not isinstance(said, dict):
                raise ValueError
        except ValueError:
            self.close_connection = True
            return self.answer(400, {"why": "Not understood"})
        path = self.path
        if path in ("/api/new", "/api/login"):
            return self.come_in(path, said)
        if not self.known():
            return self.answer(401, {"why": "Log in first"})
        if path == "/api/logout":
            if said.get("all") is True:
                with lock:
                    forget()
            return self.answer(200, {}, more=[("Set-Cookie", "panel=; Path=/; Max-Age=0; HttpOnly; SameSite=Strict")])
        if path == "/api/word":
            return self.new_word(said)
        with lock:
            busy[:] = [t for t in busy if time.time() - t < 5]
            if len(busy) >= 40:
                return self.answer(429, {"why": "Slow down a little"})
            busy.append(time.time())
        what = path.removeprefix("/api/")
        try:
            do(what, said)
            with lock:
                note(self.client_address[0], what + " " + json.dumps({k: v for k, v in said.items() if k != "password"}))
        except Refused as why:
            return self.answer(400, {"why": str(why)})
        except OSError:
            return self.answer(500, {"why": "Could not write to the shared folder"})
        self.answer(200, status())

    def new_word(self, said):
        """Another password for the panel. Needs the old one, and everybody else is logged out."""
        old, new = said.get("old"), said.get("new")
        if not all(isinstance(w, str) and len(w) <= 200 for w in (old, new)):
            return self.answer(400, {"why": "Type both passwords"})
        with lock:
            good = guess(self.client_address[0], old)
            if not good:
                return self.answer(429 if good is None else 403, {"why": "Too many tries. Wait 5 minutes" if good is None else "The old password is wrong"})
            if len(new) < 8:
                return self.answer(400, {"why": "At least 8 letters"})
            make_login(new)
            note(self.client_address[0], "new panel password")
            cookie = ticket()
        self.answer(200, {}, more=[("Set-Cookie", "panel=%s; Path=/; Max-Age=%d; HttpOnly; SameSite=Strict" % (cookie, DAYS * 86400))])

    def come_in(self, path, said):
        password = said.get("password")
        if not isinstance(password, str) or len(password) > 200:
            return self.answer(400, {"why": "Type a password"})
        with lock:
            if path == "/api/new":
                if login():
                    return self.answer(403, {"why": "There is a password already"})
                if len(password) < 8:
                    return self.answer(400, {"why": "At least 8 letters"})
                make_login(password)
            else:
                good = guess(self.client_address[0], password)
                if good is None:
                    return self.answer(429, {"why": "Too many tries. Wait 5 minutes"})
                note(self.client_address[0], "logged in" if good else "wrong password")
                if not good:
                    return self.answer(403, {"why": "Wrong password"})
            cookie = ticket()
        self.answer(200, {}, more=[("Set-Cookie", "panel=%s; Path=/; Max-Age=%d; HttpOnly; SameSite=Strict" % (cookie, DAYS * 86400))])


if __name__ == "__main__":
    DESK.mkdir(parents=True, exist_ok=True)
    DATA.mkdir(parents=True, exist_ok=True)
    site = ThreadingHTTPServer((os.environ.get("PANEL_BIND", ""), PORT), Page)
    site.daemon_threads = True
    print("PANEL on port", PORT, flush=True)
    try:
        site.serve_forever()
    except KeyboardInterrupt:
        sys.exit(0)
