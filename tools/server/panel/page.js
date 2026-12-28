"use strict";
const $ = id => document.getElementById(id);
let now = null, fresh = false, typing = false, who = "people", things = null, told = null;

async function call(path, body) {
  const r = await fetch("/api/" + path, body === undefined ? {} : {method: "POST", headers: {"X-Panel": "1", "Content-Type": "application/json"}, body: JSON.stringify(body)});
  const said = await r.json();
  if (r.status === 401) { door(); throw new Error(""); }
  if (!r.ok) throw new Error(said.why || "Something went wrong");
  return said;
}
const set = (el, text) => { if (el.textContent !== text) el.textContent = text; };
const clock = s => Math.floor(s / 60) + ":" + String(Math.floor(s % 60)).padStart(2, "0");
const long = s => s < 90 ? "just started" : s < 5400 ? Math.round(s / 60) + " min" : s < 172800 ? Math.round(s / 3600) + " h" : Math.round(s / 86400) + " days";

async function door() {
  $("panel").hidden = true;
  $("door").hidden = false;
  const hello = await (await fetch("/api/hello")).json();
  fresh = hello.new;
  set($("door_text"), fresh ? "Make a password for this panel (8 letters or more)" : "Password");
  $("door_word").autocomplete = fresh ? "new-password" : "current-password";
  set($("door_go"), fresh ? "SAVE" : "LOG IN");
  $("door_word").focus();
}

function sure(text) {
  return new Promise(yes => {
    const box = $("ask");
    set($("ask_text"), text);
    const end = v => { box.close(); yes(v); };
    $("ask_yes").onclick = () => end(true);
    $("ask_no").onclick = () => end(false);
    box.oncancel = () => yes(false);
    box.showModal();
  });
}

function person(p) {
  const li = document.createElement("li"), name = document.createElement("b"), state = document.createElement("i"), out = document.createElement("button");
  name.textContent = p.name;
  state.textContent = p.playing ? (p.out ? "knocked out" : "playing") : p.ready ? "ready" : "not ready";
  if (p.ready || p.playing && !p.out) state.className = "yes";
  out.textContent = "Kick";
  out.dataset.id = p.id;
  out.onclick = async () => { if (await sure("Kick " + p.name + "?")) act("kick", {id: p.id}); };
  const ban = document.createElement("button");
  ban.textContent = "Ban";
  ban.className = "red";
  ban.onclick = async () => { if (await sure("Ban " + p.name + "? They can not come back until you undo it.")) act("ban", {id: p.id}); };
  li.append(name, state, out, ban);
  return li;
}

function option(value, text) {
  const o = document.createElement("option");
  o.value = value;
  o.textContent = text;
  return o;
}
async function learn() {
  things = await call("things");
  if (!things.guns) { things = null; return; }
  $("item").replaceChildren(...[["Guns", things.guns], ["Armor", things.armor], ["Food and drugs", things.food]].map(([label, list]) => {
    const g = document.createElement("optgroup");
    g.label = label;
    g.append(...list.map(t => option(t[0], t[1])));
    return g;
  }));
  $("tier").replaceChildren(...things.tiers.map(t => option(t, t[0].toUpperCase() + t.slice(1))));
  $("tier").value = "gold";
  $("power").replaceChildren(...things.powers.map(t => option(t[0], t[1])));
}
const chosen = m => who === "all" ? m.fighters : who === "people" ? m.fighters.filter(f => f.peer) : who === "bots" ? m.fighters.filter(f => !f.peer) : m.fighters.filter(f => f.id === who);

function control(m) {
  $("admin").hidden = !m || m.phase !== "match" || !m.fighters;
  if ($("admin").hidden) return;
  if (!things) learn();
  if (!chosen(m).length) who = "all";
  const key = JSON.stringify(m.fighters.map(f => [f.id, f.name, f.peer, f.out]));
  if ($("who").dataset.key !== key) {
    $("who").dataset.key = key;
    const chip = (value, text, gone) => {
      const b = document.createElement("button");
      b.textContent = text;
      b.dataset.who = value;
      if (gone) b.className = "gone";
      b.onclick = () => { who = value; show(now); };
      return b;
    };
    const order = [...m.fighters].sort((a, b) => !!b.peer - !!a.peer);
    $("who").replaceChildren(chip("people", "All players"), chip("bots", "All bots"), chip("all", "Everybody"), ...order.map(f => chip(f.id, f.name + (f.peer ? "" : " (bot)"), f.out)));
    const old = $("to").value;
    $("to").replaceChildren(option("middle", "Middle of the storm ring"), ...order.filter(f => !f.out).map(f => option(f.id, f.name)));
    if ([...$("to").options].some(o => o.value === old)) $("to").value = old;
  }
  for (const b of $("who").children) b.setAttribute("aria-pressed", b.dataset.who === String(who));
  const list = chosen(m), one = list.length === 1 && list[0];
  set($("about"), one ? (one.out ? "Knocked out" : one.health + " health") + "  ·  " + one.power.replaceAll("_", " ") : list.length + " picked");
  for (const b of $("flags").children) b.setAttribute("aria-pressed", list.length > 0 && list.every(f => f.flags.includes(b.dataset.flag)));
}

function show(s) {
  now = s;
  const names = {on: "Online", off: "Stopped", starting: "Starting ...", stopping: "Stopping ...", crashed: "Crashed, starting again"}, l = s.live;
  const off = s.state === "off" && s.want === "off";
  set($("state"), s.state === "off" && !off ? "Not running" : names[s.state] || s.state);
  $("dot").className = s.state === "on" ? "on" : s.state === "crashed" ? "bad" : off ? "" : "wait";
  set($("facts"), l ? "Up: " + long(l.up) + "  ·  Memory: " + l.memory + " MB" : "");
  document.querySelector("[data-do=start]").disabled = s.want === "on";
  document.querySelector("[data-do=stop]").disabled = s.want === "off";
  document.querySelector("[data-do=restart]").disabled = s.state !== "on";
  const m = l && l.match;
  $("match").hidden = !m;
  if (m) set($("match_text"), m.mode[0].toUpperCase() + m.mode.slice(1) + "  ·  " + (m.phase === "plane" ? "in the plane" : m.phase === "over" ? "over" : clock(m.time) + " played  ·  " + m.alive + " of " + m.all + " still in (bots too)  ·  " + (m.held ? "Storm paused" : m.storm)));
  $("world").hidden = !m || m.phase === "over";
  for (const b of $("world").querySelectorAll("[data-act]")) b.disabled = !m || m.phase !== "match";
  set($("hold"), m && m.held ? "Resume storm" : "Pause storm");
  control(m);
  if (l && told !== null && l.told_n !== told) set($("told"), l.told);
  if (l) told = l.told_n;
  $("begin").hidden = !l || !!m;
  $("begin").disabled = !l || !l.people.length;
  $("shout_form").hidden = !l;
  const bans = l ? l.bans : [];
  $("banned").hidden = !bans.length;
  if ($("bans").dataset.key !== JSON.stringify(bans)) {
    $("bans").dataset.key = JSON.stringify(bans);
    $("bans").replaceChildren(...bans.map(b => {
      const li = document.createElement("li"), name = document.createElement("b"), undo = document.createElement("button");
      name.textContent = b[1];
      undo.textContent = "Undo ban";
      undo.onclick = () => act("unban", {mark: b[0]});
      li.append(name, undo);
      return li;
    }));
  }
  const people = l ? l.people : [], key = JSON.stringify(people.map(p => [p.id, p.name, p.ready, p.playing, p.out]));
  if ($("people").dataset.key !== key) {
    $("people").dataset.key = key;
    const none = document.createElement("li");
    none.className = "none";
    none.textContent = "Nobody is here";
    $("people").replaceChildren(...(people.length ? people.map(person) : [none]));
  }
  set($("ready"), l && !m ? l.ready + " / " + l.seats + " ready" : people.length ? String(people.length) : "");
  const mode = s.settings.mode;
  for (const b of $("modes").children) b.setAttribute("aria-pressed", b.dataset.mode === mode);
  set($("most"), String(s.settings.most));
  $("less").disabled = s.settings.most <= 1;
  $("more").disabled = s.settings.most >= 9;
  if (!typing) $("word").value = s.settings.password;
  if (l && l.next) set($("note"), "The mode changes after this match");
  else if ($("note").textContent.startsWith("The mode")) set($("note"), "");
}

async function act(what, body = {}) {
  try { show(await call(what, body)); set($("why"), ""); return true; } catch (e) { set($("why"), e.message); return false; }
}

async function look() {
  if (!$("panel").hidden && !document.hidden) {
    try {
      show(await call("status"));
      if ($("why").dataset.lost) { set($("why"), ""); delete $("why").dataset.lost; }
      if ($("logs").open) {
        const box = $("log"), low = box.scrollTop + box.clientHeight > box.scrollHeight - 30;
        set(box, (await call("log")).join("\n") || "Nothing yet");
        if (low) box.scrollTop = box.scrollHeight;
      }
      if ($("dones").open) set($("done"), (await call("done")).reverse().join("\n") || "Nothing yet");
    } catch (e) { if (e.message) { set($("why"), "The panel does not answer"); $("why").dataset.lost = "1"; } }
  }
  setTimeout(look, 1000);
}

$("door_form").onsubmit = async e => {
  e.preventDefault();
  try {
    await call(fresh ? "new" : "login", {password: $("door_word").value});
    $("door_word").value = "";
    set($("door_why"), "");
    await enter();
  } catch (x) { set($("door_why"), x.message); }
};
$("logout").onclick = async () => { await call("logout", {}); door(); };
for (const b of document.querySelectorAll("[data-do]")) b.onclick = async () => {
  const busy = now && now.live && now.live.people.length;
  if (b.dataset.sure && busy && !await sure(b.dataset.sure)) return;
  act(b.dataset.do);
};
const admin = (what, more = {}) => act("admin", {act: what, who, ...more});
for (const b of document.querySelectorAll("[data-act]")) b.onclick = () => {
  const what = b.dataset.act;
  if (what === "world_storm_hold") return admin(what, {on: !now.live.match.held});
  if (what === "world_crate") return act("admin", {act: what, ...(typeof who === "number" ? {who} : {})});
  admin(what);
};
for (const b of $("flags").children) b.onclick = () => admin(b.dataset.flag, {on: b.getAttribute("aria-pressed") !== "true"});
$("give").onclick = () => admin("give", {item: $("item").value, tier: $("tier").value});
$("item").onchange = () => { $("tier").disabled = !things.guns.some(g => g[0] === $("item").value); };
$("power_go").onclick = () => admin("power", {power: $("power").value});
$("bring").onclick = () => admin("bring", {to: $("to").value === "middle" ? "middle" : Number($("to").value)});
$("begin").onclick = () => act("admin", {act: "begin"});
$("shout_form").onsubmit = async e => { e.preventDefault(); if (await act("admin", {act: "shout", text: $("shout").value})) $("shout").value = ""; };
$("new_form").onsubmit = async e => {
  e.preventDefault();
  try { await call("word", {old: $("old").value, new: $("new").value}); $("new_form").reset(); set($("new_note"), "Changed. Everybody else is logged out"); } catch (x) { set($("new_note"), x.message); }
};
$("out_all").onclick = async () => { await call("logout", {all: true}); door(); };
for (const b of $("modes").children) b.onclick = () => act("settings", {mode: b.dataset.mode});
$("less").onclick = () => act("settings", {most: now.settings.most - 1});
$("more").onclick = () => act("settings", {most: now.settings.most + 1});
$("word").oninput = () => { typing = true; };
$("word_form").onsubmit = async e => {
  e.preventDefault();
  const word = $("word").value.trim();
  if (await act("settings", {password: word})) { typing = false; set($("note"), word ? "Saved. New players have to type it" : "Saved. Anyone can join"); }
};
async function enter() {
  show(await call("status"));
  $("door").hidden = true;
  $("panel").hidden = false;
}
(async () => { const h = await (await fetch("/api/hello")).json(); if (h.in) await enter(); else await door(); look(); })();
