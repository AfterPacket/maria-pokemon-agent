#!/usr/bin/env python3
# Copyright 2026 Afterpacket. Free for noncommercial use only, see LICENSE.
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
"""gm.py - the agent's one command. Talks to god.lua inside mGBA, and gives the agent a voice and ears.

  python gm.py setup                         install the speech and costume packages
  python gm.py init                          make the folders and the Claude Code permission fence
  python gm.py play                          START HERE once set up: opens the game, the voice window and Maria
  python gm.py rom [NAME]                    pick the game: identify it, make the working copy, open its notes
  python gm.py run --say "words" 'lua ...'   speak, then act; prints the result, the state and anything heard
  python gm.py run -f bridge/beat.lua        same, from a file
  python gm.py state                         what the game looks like right now
  python gm.py hear --wait 60                wait for The Voice to speak
  python gm.py voice                         speaker + microphone loop (leave open in its own window)
  python gm.py sym PATTERN [--game GAME]     look up memory addresses in the pret symbol files
  python gm.py career                        everything learned in earlier games
  python gm.py won --team T --how H --hacks K --avoid A     log a win so the next game can build on it
  python gm.py lesson "TEXT"                 log one lesson that would help in any game
  python gm.py map NAME [--game red]         look up a map's number (FireRed/LeafGreen/Red/Blue/Yellow)
  python gm.py skin FILE.png [--keep-size]   turn a sprite sheet into a wearable costume (needs Pillow)
"""
import argparse, collections, hashlib, json, os, pathlib, platform, queue, re, shutil, subprocess, sys, threading, time, urllib.request

ROOT = pathlib.Path(__file__).resolve().parent
DIRS = ["rom", "bridge", "voice", "shots", "states", "lib", "notes", "sprites", "cache"]
SAY, HEARD, MARK = ROOT / "voice/say.log", ROOT / "voice/heard.log", ROOT / "voice/heard.pos"
RAW = "https://raw.githubusercontent.com/pret/"
SYMS = {  # game -> (repo, branch, file)
    "firered": ("pokefirered", "symbols", "pokefirered.sym"), "firered11": ("pokefirered", "symbols", "pokefirered_rev1.sym"),
    "leafgreen": ("pokefirered", "symbols", "pokeleafgreen.sym"), "leafgreen11": ("pokefirered", "symbols", "pokeleafgreen_rev1.sym"),
    "emerald": ("pokeemerald", "symbols", "pokeemerald.sym"), "ruby": ("pokeruby", "symbols", "pokeruby.sym"),
    "sapphire": ("pokeruby", "symbols", "pokesapphire.sym"), "red": ("pokered", "symbols", "pokered.sym"),
    "blue": ("pokered", "symbols", "pokeblue.sym"), "yellow": ("pokeyellow", "symbols", "pokeyellow.sym"),
    "gold": ("pokegold", "symbols", "pokegold.sym"), "silver": ("pokegold", "symbols", "pokesilver.sym"),
    "crystal": ("pokecrystal", "symbols", "pokecrystal.sym"),
}
KNOWN = {
    "41cb23d8dccc8ebd7c649cd8fbb58eeace6e2fdc": "FireRed 1.0 (US)", "dd5945db9b930750cb39d00c84da8571feebf417": "FireRed 1.1 (US)",
    "574fa542ffebb14be69902d1d36f1ec0a4afd71e": "LeafGreen 1.0 (US)", "7862c67bdecbe21d1d69ce082ce34327e1c6ed5e": "LeafGreen 1.1 (US)",
}
SETTINGS = {"permissions": {
    "defaultMode": "dontAsk",
    "allow": ["Bash(python gm.py *)", "PowerShell(python gm.py *)", "Edit(/notes/**)", "Edit(/lib/**)", "Edit(/bridge/**)",
              "Edit(/sprites/**)", "WebSearch", "WebFetch"],
    "deny": ["Edit(/CLAUDE.md)", "Edit(/gm.py)", "Edit(/god.lua)", "Edit(/.claude/**)", "Edit(/rom/**)"],
}}


NOPROMPT = "the agent's prompt isn't included. Write your own, docs/COMMANDS.md says what it needs to cover"


def mkdirs():
    for d in DIRS:
        (ROOT / d).mkdir(exist_ok=True)


def crowded():
    """Why this folder is a bad home for an agent, or None."""
    home = pathlib.Path.home()
    here = [p.lower() for p in ROOT.parts]
    if any("onedrive" in p or p in ("nextcloud", "dropbox", "google drive", "icloud drive") for p in here):
        return "it is inside a cloud-synced folder, and constant syncing will fight with the game files"
    if ROOT in (home, *(home / d for d in ("Documents", "Desktop", "Downloads"))) or ROOT == pathlib.Path(ROOT.anchor):
        return "it holds your own files, and the agent can read everything in the folder it runs from"
    return None


def setup(_):
    """Prebuilt packages only, so pip never tries to compile anything or fall back to ancient versions."""
    pip = [sys.executable, "-m", "pip", "install", "--disable-pip-version-check", "--only-binary=:all:"]
    steps = [
        ("microphone, costumes, speech engine", ["sounddevice", "numpy", "pillow", "ctranslate2>=4,<5", "huggingface-hub>=0.21", "tokenizers>=0.13,<1", "av>=11", "tqdm"], True),
        ("speech recognition", ["--no-deps", "faster-whisper>=1.2,<2"], True),
        ("optional noise filter", ["onnxruntime>=1.14,<2"], False),  # often arrives months after a new Python version
    ]
    for what, pkgs, needed in steps:
        print(f"\n== {what}", flush=True)
        done = subprocess.run(pip + pkgs, **({} if needed else {"stdout": subprocess.DEVNULL, "stderr": subprocess.DEVNULL})).returncode == 0
        if not done and needed:
            sys.exit(f"Could not install: {what}. Copy the red text above and send it over.")
        if not done:
            print(f"not available for Python {sys.version_info[0]}.{sys.version_info[1]} yet. That's fine, it works without it.")
    print()
    check()


def check():
    good = True
    for mod, why in (("faster_whisper", "hearing you"), ("sounddevice", "the microphone"), ("PIL", "costumes")):
        r = subprocess.run([sys.executable, "-c", f"import {mod}"], capture_output=True, text=True)
        if r.returncode == 0:
            print(f"ok       {mod}")
        else:
            good = False
            print(f"missing  {mod}  (needed for {why}): {(r.stderr.strip().splitlines() or ['?'])[-1]}")
    if not good:
        print("fix it with:  python gm.py setup")


def init(a):
    why = crowded()
    if why and not a.here:
        sys.exit(f"Not setting up in {ROOT}\nbecause {why}.\n"
                 f"Make a folder of its own, for example {pathlib.Path.home() / 'maria'}, move this project and your ROM there, and run this again.")
    mkdirs()
    p = ROOT / ".claude/settings.json"
    p.parent.mkdir(exist_ok=True)
    if p.exists():
        print("kept your existing .claude/settings.json")
    else:
        p.write_text(json.dumps(SETTINGS, indent=2), encoding="utf-8")
        print("wrote .claude/settings.json (the agent may only run gm.py, edit its own notes, and use the web)")
    if os.environ.get("ANTHROPIC_API_KEY"):
        print("WARNING: ANTHROPIC_API_KEY is set. Claude Code would bill the API instead of your Pro plan. Unset it first.")
    if not (ROOT / "god.lua").exists():
        print("missing  god.lua  (it has to sit next to gm.py)")
    if not (ROOT / "CLAUDE.md").exists():
        print("missing  CLAUDE.md  (" + NOPROMPT + ")")
    check()


def find_mgba(given):
    spots = [given, shutil.which("mGBA"), shutil.which("mgba-qt")]
    for var in ("ProgramFiles", "ProgramFiles(x86)", "LOCALAPPDATA"):
        if os.environ.get(var):
            spots += [os.path.join(os.environ[var], "mGBA", "mGBA.exe"), os.path.join(os.environ[var], "Programs", "mGBA", "mGBA.exe")]
    return next((p for p in spots if p and pathlib.Path(p).is_file()), None)


def alive():
    f = ROOT / "voice/alive"
    return f.exists() and time.time() - f.stat().st_mtime < 6


def play(a):
    """Everything between 'installed' and 'Maria is playing', one check at a time."""
    mkdirs()
    cur = ROOT / "notes/CURRENT.txt"
    games = list((ROOT / "rom").glob(f"PLAY-{cur.read_text(encoding='utf-8').strip()}.*")) if cur.exists() else []
    if not games:
        sys.exit("No game picked yet. Run:  python gm.py rom")
    if not (ROOT / "god.lua").exists():
        sys.exit(f"god.lua is missing. Put it in {ROOT} next to gm.py, then run this again.")
    if not (ROOT / "CLAUDE.md").exists():
        sys.exit("There is no CLAUDE.md here: " + NOPROMPT)

    claude = shutil.which("claude") or next((str(p) for p in (pathlib.Path.home() / ".local/bin/claude.exe", pathlib.Path.home() / ".local/bin/claude") if p.is_file()), None)
    if not claude:
        sys.exit("[1/4] Claude Code is not installed yet. It is the brain, so nothing plays without it.\n"
                 "      Paste this into PowerShell:   irm https://claude.ai/install.ps1 | iex\n"
                 "      Then close PowerShell, open a new one, and run:   cd " + str(ROOT) + "   and   python gm.py play")
    print("[1/4] Claude Code found")

    ok, _ = send("print(1)", 1.5)
    if ok:
        print("[2/4] the game is already open and connected")
    else:
        exe = find_mgba(a.mgba)
        if exe:
            subprocess.Popen([exe, str(games[0])], cwd=str(pathlib.Path(exe).parent))
            print(f"[2/4] opening {games[0].name} in mGBA")
        else:
            print(f"[2/4] I can't find mGBA. Open it yourself and load {games[0]}")
        print("\n      NOW YOU, in the mGBA window (it can't be automated):\n"
              "        1. menu  Tools > Scripting...\n"
              "        2. in the window that opens:  File > Load script...\n"
              f"        3. pick  {ROOT / 'god.lua'}\n\n"
              "      waiting for it ", end="", flush=True)
        end = time.time() + a.patience
        while not ok:
            if time.time() > end:
                sys.exit("\n\nStill no connection. Check that the game is on screen and not paused, and look in the scripting\n"
                         "window: it should say '[god] ... ready'. If there is red text there instead, send it over.")
            print(".", end="", flush=True)
            ok, _ = send("print(1)", 2)
        print(" connected!")

    if a.no_voice:
        print("[3/4] voice skipped")
    elif alive():
        print("[3/4] the voice window is already open")
    else:
        cmd = [sys.executable, str(ROOT / "gm.py"), "voice"]
        if os.name == "nt":  # cmd /k keeps the window open if something goes wrong, so the error can be read
            subprocess.Popen(f'cmd /k "{subprocess.list2cmdline(cmd)}"', cwd=str(ROOT), creationflags=subprocess.CREATE_NEW_CONSOLE)
        else:
            subprocess.Popen(cmd, cwd=str(ROOT))
        print("[3/4] opening the voice window (the first time, it downloads the speech model)")

    env = dict(os.environ)
    if env.pop("ANTHROPIC_API_KEY", None):
        print("      (ignoring ANTHROPIC_API_KEY so this runs on your Pro plan)")
    print("[4/4] waking Maria. If Claude asks, sign in and say yes to trusting this folder.\n", flush=True)
    sys.exit(subprocess.call([claude, "bootstrap"], cwd=str(ROOT), env=env))


CAREER = """# Career playbook (carries over to every game)
## Trophies
## Lessons for any game
## What the person likes, running jokes, nicknames
"""


def playbook():
    mkdirs()
    f = ROOT / "notes/career.md"
    if not f.exists():
        f.write_text(CAREER, encoding="utf-8")
    return f


def note(heading, text):
    f = playbook()
    lines = f.read_text(encoding="utf-8").splitlines()
    at = next((i for i, l in enumerate(lines) if l.strip().lower().startswith(heading.lower())), None)
    if at is None:
        lines += ["", heading]; at = len(lines) - 1
    lines.insert(at + 1, text)
    f.write_text("\n".join(lines) + "\n", encoding="utf-8")


def career(_):
    print(playbook().read_text(encoding="utf-8"))


def won(a):
    cur = ROOT / "notes/CURRENT.txt"
    game = a.game or (cur.read_text(encoding="utf-8").strip() if cur.exists() else "?")
    note("## Trophies", f"- **{game}: CHAMPION** ({time.strftime('%Y-%m-%d')})\n  - Team: {a.team}\n  - How: {a.how}\n  - Hacks that mattered: {a.hacks}\n  - Avoid next time: {a.avoid}")
    print("logged. Every future game starts with this.")


def lesson(a):
    note("## Lessons for any game", "- " + a.text)
    print("logged")


def rom(a):
    mkdirs()
    found = [p for p in list(ROOT.glob("*.gb*")) + list((ROOT / "rom").glob("*.gb*"))
             if p.suffix.lower() in (".gba", ".gb", ".gbc") and not p.stem.startswith("PLAY")]
    if a.name:
        found = [p for p in found if a.name.lower() in p.name.lower()]
    if not found:
        sys.exit("No matching .gba/.gb/.gbc file. Put your own ROM dump next to gm.py and run this again.")
    if len(found) > 1:
        sys.exit("Several games here. Pick one with:  python gm.py rom NAME\n  " + "\n  ".join(p.name for p in found))
    src, data = found[0], found[0].read_bytes()
    sha, gba = hashlib.sha1(data).hexdigest(), src.suffix.lower() == ".gba"
    head = data[0xA0:0xAC] if gba else data[0x134:0x143]
    title = re.sub(r"[^A-Za-z0-9 ]", "", head.split(b"\0")[0].decode("ascii", "ignore")).strip() or src.stem
    for start, nice in (("PMCRYSTAL", "Pokemon Crystal"), ("POKEMONGLD", "Pokemon Gold"), ("POKEMONSLV", "Pokemon Silver"), ("POKEMON FIRE", "Pokemon FireRed"),
                        ("POKEMON LEAF", "Pokemon LeafGreen"), ("POKEMON EMER", "Pokemon Emerald"), ("POKEMON RUBY", "Pokemon Ruby"), ("POKEMON SAPP", "Pokemon Sapphire")):
        if title.startswith(start):
            title = nice
    slug = re.sub(r"\W+", "-", title.lower()).strip("-")
    copy = ROOT / "rom" / f"PLAY-{slug}{src.suffix.lower()}"
    if not copy.exists():
        shutil.copyfile(src, copy)
    game, book = ROOT / "notes/games" / slug, playbook()
    new = not game.exists()
    game.mkdir(parents=True, exist_ok=True)
    for n in ("progress", "world", "hacks"):
        f = game / f"{n}.md"
        if not f.exists():
            f.write_text(f"# {title}: {n}\n", encoding="utf-8")
    (ROOT / "notes/CURRENT.txt").write_text(slug, encoding="utf-8")
    print("original:", src.name, "(never touched)\nsha1:", sha)
    if gba:
        print("match:", KNOWN.get(sha, "not a clean English FireRed/LeafGreen dump: check every address before writing (a hack, or another game)"))
        print("title:", title, " code:", data[0xAC:0xB0].decode("ascii", "replace"), " revision:", data[0xBC])
    else:
        print("title:", title)
    print("play copy:", copy)
    print(("new game" if new else "continuing") + f". Game notes: notes/games/{slug}/   Career playbook: notes/career.md")
    wins = [l for l in book.read_text(encoding="utf-8").splitlines() if "CHAMPION" in l]
    if new and wins:
        print("\nAlready won:")
        for w in wins:
            print(" ", re.sub(r"[*]", "", w).lstrip("- ")[:110])
        print("Read 'python gm.py career' before the first move: strategies carry over, addresses don't.")
    print("\nNext:  python gm.py play")


# ---------------------------------------------------------------- talking to the game
def heard():
    if not HEARD.exists():
        return []
    pos = int(MARK.read_text() or 0) if MARK.exists() else 0
    with HEARD.open("rb") as f:
        f.seek(pos); chunk = f.read()
    end = chunk.rfind(b"\n") + 1
    MARK.write_text(str(pos + end))
    return [l for l in chunk[:end].decode("utf-8", "replace").splitlines() if l.strip()]


def show_heard():
    lines = heard()
    for l in lines:
        print("[THE VOICE] " + l)
    return lines


def mapname(text):
    f = ROOT / "cache/map_groups.json"
    m = re.search(r"map=(\d+)\.(\d+)", text)
    if m and f.exists():
        try:
            d = json.loads(f.read_text(encoding="utf-8"))
            text = text.replace(m.group(0), f"{m.group(0)}({d[d['group_order'][int(m.group(1))]][int(m.group(2))]})", 1)
        except Exception:
            pass
    g = ROOT / "cache/map_constants.asm"
    m = re.search(r"map=(\d+) ", text)
    if m and g.exists():
        names = dict((int(b, 16), n) for n, b in re.findall(r"map_const\s+(\w+),.*?;\s*\$([0-9A-Fa-f]+)", g.read_text(encoding="utf-8")))
        text = text.replace(m.group(0), f"map={m.group(1)}({names.get(int(m.group(1)), '?')}) ", 1)
    return text


def send(lua, timeout):
    mkdirs()
    jid = format(time.time_ns(), "x")
    tmp, out = ROOT / "bridge/in.tmp", ROOT / f"bridge/out-{jid}.txt"
    tmp.write_text(f"-- id:{jid}\n{lua}\n", encoding="utf-8")
    for _ in range(40):
        try:
            os.replace(tmp, ROOT / "bridge/in.lua"); break
        except PermissionError:  # Windows: god.lua has the old one open for a moment
            time.sleep(0.05)
    end = time.time() + timeout
    while time.time() < end:
        if out.exists():
            text = out.read_text(encoding="utf-8", errors="replace"); out.unlink()
            status, _, body = text.partition("\n")
            return status == "OK", body
        time.sleep(0.03)
    try:
        (ROOT / "bridge/in.lua").unlink(); why = "mGBA never picked it up. Is the game running (not paused, and 'Pause when inactive' off) with god.lua loaded?"
    except FileNotFoundError:
        why = f"still running after {timeout}s. Use shorter scripts, or --timeout."
    return False, why


def run(a):
    lua = pathlib.Path(a.file).read_text(encoding="utf-8") if a.file else (a.lua if a.lua and a.lua != "-" else "" if a.say else sys.stdin.read())
    if a.say:
        lua = f"say({json.dumps(clean(a.say))})\n{lua}"
    ok, body = send(lua + ("" if a.quiet else "\nprint(state())"), a.timeout)
    print(mapname(body.strip()) if ok else "FAILED: " + body.strip())
    show_heard()
    sys.exit(0 if ok else 1)


def state(a):
    a.lua, a.file, a.say, a.quiet = "", None, None, False
    a.lua = " "
    run(a)


def hear(a):
    end = time.time() + a.wait
    while not show_heard():
        if time.time() > end:
            print("(silence)"); return
        time.sleep(0.2)


# ---------------------------------------------------------------- lookups
def fetch(url, name):
    f = ROOT / "cache" / name
    if not f.exists():
        mkdirs()
        with urllib.request.urlopen(url, timeout=60) as r:
            f.write_bytes(r.read())
    return f.read_text(encoding="utf-8", errors="replace")


def sym(a):
    repo, branch, name = SYMS[a.game]
    pat = re.compile(a.pattern, re.I)
    hits = [l for l in fetch(f"{RAW}{repo}/{branch}/{name}", name).splitlines() if pat.search(l)]
    print("\n".join(hits[:a.max]) or "no match")
    if len(hits) > a.max:
        print(f"... {len(hits) - a.max} more, narrow the pattern")


def maps(a):
    if a.game in ("red", "blue", "yellow"):
        q = re.sub(r"\W|_", "", a.name.lower())
        for n, b in re.findall(r"map_const\s+(\w+),.*?;\s*\$([0-9A-Fa-f]+)", fetch(RAW + "pokered/master/constants/map_constants.asm", "map_constants.asm")):
            if q in n.lower().replace("_", ""):
                print(f"{int(b, 16)}  {n}")
        return
    d = json.loads(fetch(RAW + "pokefirered/master/data/maps/map_groups.json", "map_groups.json"))
    q = re.sub(r"\W|_", "", a.name.lower())
    for g, key in enumerate(d["group_order"]):
        for n, m in enumerate(d[key]):
            if q in re.sub(r"\W|_", "", m.lower()):
                print(f"{g}.{n}  {m}")


# ---------------------------------------------------------------- costumes
def skin(a):
    from PIL import Image
    im = Image.open(a.png).convert("RGBA")
    key = im.getpixel((0, 0))
    if key[3] > 0:  # solid background: treat the top-left colour as see-through
        im.putdata([(0, 0, 0, 0) if p[:3] == key[:3] else p for p in im.getdata()])
    if im.width % 9:
        sys.exit(f"The sheet is {im.width}px wide. It needs 9 equal frames side by side: "
                 "stand down, up, left; walk down 1,2; walk up 1,2; walk left 1,2 (right is mirrored).")
    fw, frames = im.width // 9, []
    for i in range(9):
        f = im.crop((i * fw, 0, (i + 1) * fw, im.height))
        if not a.keep_size and (fw > 16 or im.height > 32):
            s = min(16 / fw, 32 / im.height)
            f = f.resize((max(1, round(fw * s)), max(1, round(im.height * s))), Image.NEAREST)
        c = Image.new("RGBA", (16, 32)); c.paste(f, ((16 - f.width) // 2, 32 - f.height)); frames.append(c)
    strip = Image.new("RGBA", (144, 32))
    for i, f in enumerate(frames):
        strip.paste(f, (i * 16, 0))
    alpha = strip.getchannel("A").point(lambda v: 255 if v >= 128 else 0)
    q = strip.convert("RGB").quantize(15, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    pal = (q.getpalette() or [])[:45]; pal += [0] * (45 - len(pal))
    px, al = q.load(), alpha.load()
    data = []
    for i in range(9):
        b = bytearray()
        for ty in range(4):
            for tx in range(2):
                for y in range(8):
                    for x in range(0, 8, 2):
                        v = [0 if not al[i * 16 + tx * 8 + x + k, ty * 8 + y] else px[i * 16 + tx * 8 + x + k, ty * 8 + y] + 1 for k in (0, 1)]
                        b.append(v[0] | v[1] << 4)
        data.append(b.hex())
    cols = [0x7C1F] + [(pal[i] >> 3) | (pal[i + 1] >> 3) << 5 | (pal[i + 2] >> 3) << 10 for i in range(0, 45, 3)]
    ph = b"".join(c.to_bytes(2, "little") for c in cols).hex()
    name = "skin_" + re.sub(r"\W", "_", pathlib.Path(a.png).stem)
    (ROOT / "lib").mkdir(exist_ok=True)
    (ROOT / f"lib/{name}.lua").write_text(
        'local function h(s) return (s:gsub("..", function(c) return string.char(tonumber(c, 16)) end)) end\n'
        "wear({" + ",\n".join(f'h"{d}"' for d in data) + f'}}, h"{ph}")\n', encoding="utf-8")
    print(f"costume ready. Put it on with:  python gm.py run 'use(\"{name}\")'   Take it off with:  romundo(\"skin\")")


# ---------------------------------------------------------------- voice
def clean(t):
    for a_, b_ in (("\u2019", "'"), ("\u2018", "'"), ("\u201c", '"'), ("\u201d", '"'), ("\u2014", ", "), ("\u2013", "-"), ("\u2026", "...")):
        t = t.replace(a_, b_)
    return re.sub(r"\s+", " ", t).encode("ascii", "ignore").decode().strip()


class Mouth:
    """One line at a time through the system voice."""
    def __init__(self, name, rate):
        self.p, self.kind, self.name, self.rate = None, platform.system(), name, rate
        if self.kind == "Windows":
            n = re.sub(r"[^\w ]", "", name)
            ps = ("$v=New-Object -ComObject SAPI.SpVoice;$v.Rate=%d;foreach($x in $v.GetVoices()){if($x.GetDescription() -match '%s'){$v.Voice=$x;break}};"
                  "while($null -ne ($l=[Console]::In.ReadLine())){[void]$v.Speak($l,16);[Console]::Out.WriteLine('ok');[Console]::Out.Flush()}" % (rate, n))
            self.p = subprocess.Popen(["powershell", "-NoProfile", "-Command", ps], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True)

    def speak(self, t):
        if self.kind == "Windows":
            self.p.stdin.write(t + "\n"); self.p.stdin.flush(); self.p.stdout.readline()
        elif self.kind == "Darwin":
            subprocess.run(["say", "--", t])
        else:
            exe = shutil.which("espeak-ng") or shutil.which("espeak")
            subprocess.run([exe, "--", t]) if exe else time.sleep(0.2)


class Segmenter:
    """Cuts a stream of 30 ms loudness-tagged blocks into spoken phrases."""
    def __init__(self, sens=3.0, floor=0.004):
        self.sens, self.floor, self.pre = sens, floor, collections.deque(maxlen=12)
        self.on, self.buf, self.loud, self.quiet = False, [], 0, 0

    def reset(self):
        self.on, self.buf, self.loud, self.quiet = False, [], 0, 0; self.pre.clear()

    def feed(self, block, rms):
        speech = rms > max(0.008, self.floor * self.sens)
        if not self.on:
            self.pre.append(block)
            if not speech:
                self.floor = 0.97 * self.floor + 0.03 * rms
            self.loud = self.loud + 1 if speech else 0
            if self.loud >= 4:
                self.on, self.buf, self.quiet = True, list(self.pre), 0
            return None
        self.buf.append(block)
        self.quiet = 0 if speech else self.quiet + 1
        if self.quiet >= 27 or len(self.buf) >= 500:  # 0.8 s of silence, or 15 s of talking
            out, long_enough = self.buf, len(self.buf) - self.quiet >= 14
            self.reset()
            return out if long_enough else None
        return None


def voice(a):
    mkdirs()
    SAY.touch(); HEARD.touch()
    busy = threading.Event()

    def pulse():
        while True:
            (ROOT / "voice/alive").touch()
            time.sleep(2)

    threading.Thread(target=pulse, daemon=True).start()
    mouth, seg = Mouth(a.voice, a.rate), Segmenter(a.sens)

    def talk():
        with SAY.open("rb") as f:
            f.seek(0, 2); rest = b""
            while True:
                rest += f.read()
                *lines, rest = rest.split(b"\n")
                if not lines:
                    time.sleep(0.08); continue
                if len(lines) > a.lag:
                    lines = lines[-a.lag:]  # fell behind: skip to the newest lines
                for l in lines:
                    t = clean(l.decode("utf-8", "replace"))
                    if t:
                        polite = time.time() + 8  # don't talk over someone mid-sentence
                        while seg.on and time.time() < polite:
                            time.sleep(0.05)
                        print("AI:", t, flush=True); busy.set()
                        try:
                            mouth.speak(t)
                        finally:
                            time.sleep(0.35); busy.clear()

    threading.Thread(target=talk, daemon=True).start()
    if a.no_mic:
        print("speaker on, microphone off. Ctrl+C to stop.")
        while True:
            time.sleep(1)
    try:
        import numpy as np, sounddevice as sd
        from faster_whisper import WhisperModel
    except ImportError as e:
        print(f"speaker on. No microphone yet: {e}. Run: python gm.py setup")
        while True:
            time.sleep(1)
    try:
        __import__("onnxruntime")
        tidy = True
    except ImportError:
        tidy = False  # no filter for this Python version; the loudness gate below does the job alone
    print("loading speech recognition (the first run downloads the model)...", flush=True)
    model, q = WhisperModel(a.model, device="cpu", compute_type="int8"), queue.Queue()
    print("listening. Talk any time; wear headphones so the game doesn't get transcribed. Ctrl+C to stop.", flush=True)
    with sd.InputStream(samplerate=16000, channels=1, dtype="float32", blocksize=480, device=a.device, callback=lambda d, n, t, s: q.put(d[:, 0].copy())):
        while True:
            block = q.get()
            if busy.is_set() and not a.barge:
                seg.reset(); continue
            phrase = seg.feed(block, float(np.sqrt(np.mean(block ** 2))))
            if phrase is None:
                continue
            parts, _ = model.transcribe(np.concatenate(phrase), language="en", beam_size=1, vad_filter=tidy, condition_on_previous_text=False)
            text = " ".join(p.text.strip() for p in parts if p.no_speech_prob < 0.6).strip()
            if text:
                print("YOU:", text, flush=True)
                with HEARD.open("a", encoding="utf-8") as f:
                    f.write(text.replace("\n", " ") + "\n")


def main():
    for s in (sys.stdout, sys.stderr):
        try:
            s.reconfigure(encoding="utf-8", errors="replace")
        except Exception:
            pass
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sp = ap.add_subparsers(dest="cmd", required=True)
    sp.add_parser("setup").set_defaults(f=setup)
    p = sp.add_parser("init"); p.set_defaults(f=init); p.add_argument("--here", action="store_true", help="use this folder anyway")
    p = sp.add_parser("rom"); p.set_defaults(f=rom); p.add_argument("name", nargs="?")
    p = sp.add_parser("play"); p.set_defaults(f=play); p.add_argument("--mgba", help="path to mGBA.exe if it isn't found"); p.add_argument("--no-voice", action="store_true"); p.add_argument("--patience", type=float, default=900)
    sp.add_parser("career").set_defaults(f=career)
    p = sp.add_parser("won"); p.set_defaults(f=won); p.add_argument("--game")
    for x in ("team", "how", "hacks", "avoid"):
        p.add_argument("--" + x, required=True)
    p = sp.add_parser("lesson"); p.set_defaults(f=lesson); p.add_argument("text")
    p = sp.add_parser("run"); p.set_defaults(f=run)
    p.add_argument("lua", nargs="?"); p.add_argument("--say"); p.add_argument("-f", "--file"); p.add_argument("--timeout", type=float, default=60); p.add_argument("--quiet", action="store_true")
    p = sp.add_parser("state"); p.set_defaults(f=state); p.add_argument("--timeout", type=float, default=10)
    p = sp.add_parser("hear"); p.set_defaults(f=hear); p.add_argument("--wait", type=float, default=0)
    p = sp.add_parser("sym"); p.set_defaults(f=sym); p.add_argument("pattern"); p.add_argument("--game", choices=SYMS, default="firered"); p.add_argument("--max", type=int, default=25)
    p = sp.add_parser("map"); p.set_defaults(f=maps); p.add_argument("name"); p.add_argument("--game", choices=("firered", "leafgreen", "red", "blue", "yellow"), default="firered")
    p = sp.add_parser("skin"); p.set_defaults(f=skin); p.add_argument("png"); p.add_argument("--keep-size", action="store_true")
    p = sp.add_parser("voice"); p.set_defaults(f=voice)
    p.add_argument("--no-mic", action="store_true"); p.add_argument("--voice", default="Zira"); p.add_argument("--rate", type=int, default=2)
    p.add_argument("--model", default="base.en"); p.add_argument("--sens", type=float, default=3.0); p.add_argument("--device", type=int)
    p.add_argument("--lag", type=int, default=3); p.add_argument("--barge", action="store_true", help="keep listening while the AI talks (headphones only)")
    a = ap.parse_args()
    try:
        a.f(a)
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
