"""Did anything get lost in this epic's moves? Run from the repository root. A page key is the folder name of an element page (carrier, fang) or the file stem (RACE_HAZARDS, BEAMS, roster, reference, assault):
  python3 docs/plans/cmy8mfnbl01czo32xx4s3sexz/check_move.py list t4   what is gone from t4's areas, and what this change removed elsewhere
  python3 docs/plans/cmy8mfnbl01czo32xx4s3sexz/check_move.py t4        t4 may finish: each of these has a row in some record
  python3 docs/plans/cmy8mfnbl01czo32xx4s3sexz/check_move.py all       closing: every area, and a record for every task
It compares the old text (commit SOURCE) with all living documents. Headings, line breaks, bold, backticks, link targets and the names of
.md pages do not matter, and a sentence that moved word for word counts as kept. A table row is one sentence. A piece without a digit
needs 25 characters to count; a table row and a piece with a digit need 6. Every sentence that is gone needs a row in migration/<task that changed it>.md:
  | Page | Line | Begins with | Fate | Home |
A row stands for the sentence it quotes and the gone ones after it in the same paragraph, list item or table, up to the next row, at most
MAX_ROW characters together. A row in another task's record covers only the sentence it quotes when the rest was removed by this change.
What a row covers without quoting it is printed: read it against the new text.
It cannot see that a reworded sentence is still true, that its new place is a good one, or that a later change spoiled the new wording."""
import pathlib, re, subprocess, sys

SOURCE = "3d46c7df"
HERE = pathlib.Path(__file__).resolve().parent / "migration"
NOT_LIVING = ("addons/", "graphify-out/", "docs/plans/", "docs/epics-done/", "docs/ideas/", "docs/superpowers/", "docs/race-improvements/",
              "docs/enemy-rework/")
FATES = {"merged", "duplicate", "wrong", "history"}  # history needs no home, only a reason
LISTS = ("## Dropped", "## Corrected", "## Not confirmed")  # what the closing report takes from each record
MAX_ROW = 1000
def git(*args: str) -> str:
    return subprocess.run(["git", *args], capture_output=True, text=True, encoding="utf-8", check=True).stdout


ELEMENT_FILES = ("ENEMY", "HAZARD", "STRUCTURE", "RACER", "ALLY")  # their key is the folder name; the others' key is the file stem


def page_key(path: str) -> str:
    p = pathlib.PurePosixPath(path)
    return p.parent.name if p.stem in ELEMENT_FILES else p.stem


def source_pages() -> dict[str, str]:
    """The pages this epic reads, as {key: path}, as they were at SOURCE: every .md under assault/scenes (49), the roster, the 17 system
    pages, eight module pages and the game reference."""
    paths = [p for p in git("ls-tree", "-r", "--name-only", SOURCE, "assault/scenes", "docs/game/systems").splitlines() if p.endswith(".md")]
    paths += ["docs/enemy-roster.md", "docs/game-reference.md"]
    paths += [f"docs/architecture/modules/{m}.md" for m in
              ("assault", "assault_levels", "assault_routes", "global", "global_combat", "global_enemy_ai", "global_hazards", "open_space")]
    pages = {"roster": "docs/enemy-roster.md", "reference": "docs/game-reference.md"}
    for p in paths:
        if p not in pages.values():
            key = page_key(p)
            assert key not in pages, f"two pages with the key {key}"
            pages[key] = p
    return pages


PAGES = source_pages()
# The pages of each task. Sentences of system and module pages belong to no task: whoever removes one is told by `list` and writes the row.
# t1-t3 write no pages of their own: t2 and t3 hold rows only for text they remove elsewhere; t23 is a new page, its record may hold
# only the three lists.
AREAS: dict[str, list[str]] = {
    "t1": [], "t2": [], "t3": [],
    "t4": ["bomber"],
    "t5": ["carrier"],
    "t6": ["dreadnought"],
    "t7": ["space_fortress"],
    "t8": ["heavy_gunship"],
    "t9": ["fighter"],
    "t9b": ["gatling_interceptor", "ROUNDS"],
    "t10": ["swarm_drone", "razor_drone"],
    "t11": ["missile_corvette", "ROCKETS"],
    "t12": ["ram_corvette", "support_ship"],
    "t13": ["sniper", "bonus_drone", "salvage_drone"],
    "t14": ["mine_layer", "MINES", "minefield"],
    "t15": ["hacker_frigate", "jamming_structure", "emp_zone"],
    "t16": ["twin_laser_drone", "laser_tender"],
    "t17": ["BEAMS", "laser_emitter", "laser_fence", "laser_ray"],
    "t18": ["defense_turret", "turret_group"],
    "t19": ["heavy_emplacement", "power_source", "shield_generator"],
    "t20": ["small_asteroid", "big_asteroid", "energy_anomaly", "engine_wake", "gravity_field", "gravity_well", "reactor_field", "wreck"],
    "t21": ["RACE_HAZARDS"],
    "t22": ["pacer", "reacher", "fang", "isac", "booster_gold", "bogomol"],
    "t23": [],
    "t24": ["roster"],
    "t25": ["reference"],
}
REQUIRED = [k for k, pages in AREAS.items() if pages] + ["t23"]  # every record `all` asks for
for _pages in AREAS.values():
    for _page in _pages:
        assert _page in PAGES, f"no page '{_page}' at {SOURCE}"


def words(text: str) -> str:
    text = re.sub(r"\]\([^)\s]*\)", "]", text)  # a link's target changes when a page moves
    text = re.sub(r"[\w./-]+\.md\b", " ", text)  # and so does the page a pointer names
    return re.sub(r"[\W_]+", " ", text).strip().lower()


def bare(text: str) -> str:
    return re.sub(r"\s+", " ", re.sub(r"[`*]", "", text)).strip()


def sentences(lines: list[str]) -> list[tuple[int, int, str]]:
    """(line, block, sentence) for every statement. A block is a paragraph, a list item, a whole table or a run of lines in a code fence."""
    blocks: list[list[tuple[int, str]]] = []
    kinds: list[str] = []
    fenced, kind = False, ""
    for n, line in enumerate(lines, 1):
        if line.lstrip().startswith("```"):
            fenced, kind = not fenced, ""
        elif not line.strip() or (not fenced and re.match(r"#{1,6} ", line)):  # a new heading is no loss
            kind = ""
        else:
            new = "code" if fenced else "table" if line.lstrip().startswith("|") else "text"
            after_stop = kind == "text" and re.search(r"[.:;!?)][*`)]*\s*$", lines[n - 2])
            opens = new == "text" and (re.match(r"\s*(?:[-*+]|\d+[.)])\s", line) or line.startswith("**") and after_stop)
            if new != kind or opens:
                blocks.append([])
                kinds.append(new)
            kind = new
            blocks[-1].append((n, line))
    out = []
    for b, (block, kind) in enumerate(zip(blocks, kinds)):
        if kind != "text":
            pieces = [(n, line) for n, line in block]
        else:
            text, starts, pieces, at = "", [], [], 0
            for _, line in block:
                starts.append(len(text))
                text += line + "\n"
            for cut in [*re.finditer(r"(?<=[.:;!?])\s+(?=[A-Z*`(])", text), None]:
                piece = text[at:cut.start() if cut else len(text)]
                begin = at + len(piece) - len(piece.lstrip())
                pieces.append((block[max(sum(s <= begin for s in starts), 1) - 1][0], piece))
                at = cut.end() if cut else at
        for n, piece in pieces:
            size = len(words(piece))
            if size >= 25 or size >= 6 and (kind == "table" or re.search(r"\d", words(piece))):
                out.append((n, b, re.sub(r"\s+", " ", piece).strip()))
    return out


def home_problem(home: str) -> str:
    """Empty when every `page → place` names one living page and the beginning of a heading or bold opening in it."""
    for part in home.split(";"):
        page, arrow, place = (bare(p) for p in part.partition("→"))
        found = [d for d in DOCS if d == page or d.endswith("/" + page)]
        if not arrow or not place or len(found) != 1:
            return f"write `page → heading` with one existing page, found {len(found)} for '{page}'"
        text = DOCS[found[0]]
        places = [re.sub(r"^#+\s+", "", h) for h in re.findall(r"^#+ .*$", text, re.M)]
        places += re.findall(r"^[ \t|>]*(?:(?:[-*+]|\d+[.)])[ \t]+)?(\*\*.+?\*\*)", text, re.M | re.S)
        places = [re.sub(r"^\d+(?:\.\d+)*\.? ", "", bare(p)) for p in places] + [bare(p) for p in places]
        if not any(p.rstrip(".: ") == place.rstrip(".: ") or len(place) >= 5 and p.startswith(place) for p in places):
            return f"no heading or bold opening in {found[0]} begins with '{place}' (5 characters or more, or all of it)"
    return ""


def records() -> tuple[list[tuple], list[str]]:
    """Every row of every record as (task, page, line, quote, fate, home, name), and what is wrong with their form."""
    rows, problems = [], []
    for record in sorted(HERE.glob("*.md")) if HERE.exists() else []:
        text = record.read_text(encoding="utf-8")
        if record.stem not in AREAS:
            problems.append(f"{record.name}: no task of this epic")
        problems += [f"{record.name}: the heading '{h}' is missing, write `nothing` under it if so" for h in LISTS if h not in text]
        for row in text.splitlines():
            cells = [c.strip().replace("\\|", "|") for c in re.split(r"(?<!\\)\|", row)[1:-1]]
            if len(cells) != 5 or cells[0] == "Page" or not re.search(r"\w", row):
                continue
            page, line, quote, fate, home = cells[0], cells[1], words(cells[2]), cells[3], cells[4]
            name = f"{record.stem}: {row[:110]}"
            old = [words(s) for n, _, s in OLD.get(page, []) if str(n) == line]
            if not any(s.startswith(quote) and (len(quote) >= 8 or quote == s) for s in old):
                problems.append(f"{name}\n    no old sentence of '{page}' at line {line} begins so (8 characters or more): use what `list` prints")
                continue
            if fate not in FATES or not home or fate == "history" and len(words(home)) < 10:
                problems.append(f"{name}\n    the fate is one of {', '.join(sorted(FATES))}; the last cell names the place, or the reason for `history`")
            elif fate != "history" and (why := home_problem(home)):
                problems.append(f"{name}\n    {why}")
            rows.append((record.stem, page, int(line), quote, fate, home, name))
    return rows, problems


def missing_numbers(sentence: str, home: str) -> list[str]:
    """Numbers of an old sentence that none of its new pages has. A hint, not an error: they may be history."""
    pages = [bare(p.partition("→")[0]) for p in home.split(";")]
    text = " ".join(t for d, t in DOCS.items() if any(d == p or d.endswith("/" + p) for p in pages))
    old = re.findall(r"(?<![\w.])\d+(?:\.\d+)?", re.sub(r"\b(?:Phase|plan|§)\s*[\d.]+", "", re.sub(r"\]\([^)\s]*\)", "]", sentence)))
    return [x for x in dict.fromkeys(old) if not re.search(rf"(?<![\w.]){re.escape(x)}(?![\d]|\.\d)", text)]


def owner(page: str, line: int) -> str:
    return next((t for t, pages in AREAS.items() if page in pages), "")


mode, task = (sys.argv[1:] + ["", ""])[:2]
if mode in AREAS:
    task = mode
if mode != "all" and (task not in AREAS or mode not in ("list", task)):
    sys.exit(__doc__)
paths = [p for p in git("ls-files", "-co", "--exclude-standard", "*.md").splitlines()
         if not p.startswith(NOT_LIVING) and pathlib.Path(p).exists()]
DOCS = {p: pathlib.Path(p).read_text(encoding="utf-8") for p in paths}
OLD = {page: sentences(git("show", f"{SOURCE}:{path}").splitlines()) for page, path in PAGES.items()}
living = " " + " ".join(words(t) for t in DOCS.values()) + " "
gone = [(page, n, b, s) for page, old in OLD.items() for n, b, s in old if f" {words(s)} " not in living]
if mode == "all":
    gone = [g for g in gone if owner(g[0], g[1])]
else:  # tasks do not commit, so what the last commit still had was removed by this change
    head = git("grep", "-h", "-I", "", "HEAD", "--", "*.md", *(f":!{p}" for p in NOT_LIVING))
    before = " " + words(head) + " "
    gone = [g for g in gone if owner(g[0], g[1]) == task or f" {words(g[3])} " in before]
if mode == "list":
    for page, n, _, sentence in gone:
        print(f"{page} {n}{'' if owner(page, n) == task else ' (' + (owner(page, n) or 'no task') + ')'}: {sentence}")
    sys.exit()

rows, problems = records()
for key in REQUIRED if mode == "all" else [task]:
    if not (HERE / f"{key}.md").exists():
        problems.append(f"{key}: no record {key}.md")
starts: dict[int, tuple] = {}
for row in rows:
    for i, (page, n, _, sentence) in enumerate(gone):
        if i not in starts and (page, n) == (row[1], row[2]) and words(sentence).startswith(row[3]):
            starts[i] = row
            break  # no hit: the sentence stands word for word somewhere after all
size, row, seen = 0, None, []
for i, (page, n, block, sentence) in enumerate(gone):
    if i in starts or i and (page, block) != (gone[i - 1][0], gone[i - 1][2]):
        size, row = 0, starts.get(i)
    # The row of another record covers what it quotes, not what this change removes beside it.
    borrowed = row and i not in starts and row[0] != task and mode != "all" and f" {words(sentence)} " in before
    if row is None or borrowed:
        problems.append(f"{page} {n} ({owner(page, n) or 'no task'}'s text): no row for '{sentence[:90]}'")
        continue
    size += len(sentence)
    if size > MAX_ROW and size > len(sentence):
        problems.append(f"{row[6]}\n    stands for more than {MAX_ROW} characters: add a row at {page} {n} '{sentence[:60]}'")
        size, row = 0, None
        continue
    if row[0] == task:
        if i not in starts:
            seen.append(f"{page} {n} is covered by the row '{row[3][:40]}': {sentence}")
        if row[4] in ("merged", "duplicate") and (lost := missing_numbers(sentence, row[5])):
            seen.append(f"{page} {n}: {', '.join(lost)} not on {row[5]}: {sentence[:90]}")
if seen:
    print("To read, no errors:\n  " + "\n  ".join(seen) + "\n")
print("\n".join(problems) or f"moves: ok ({len(rows)} rows, {len(list(HERE.glob('*.md')))} records)")
sys.exit(1 if problems else 0)
