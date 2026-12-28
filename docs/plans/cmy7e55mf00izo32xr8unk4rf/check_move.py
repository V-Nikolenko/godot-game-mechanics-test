"""Did anything get lost in this epic's moves? Run from the repository root:
  python3 docs/plans/cmy7e55mf00izo32xr8unk4rf/check_move.py list t4   what is gone from t4's areas, and what this change removed elsewhere
  python3 docs/plans/cmy7e55mf00izo32xr8unk4rf/check_move.py t4        t4 may finish: each of these has a row in some record
  python3 docs/plans/cmy7e55mf00izo32xr8unk4rf/check_move.py all       closing: every area, and a record for every task
It compares the old text (commit SOURCE) with all living documents. Headings, line breaks, bold, backticks, link targets and the names of
.md pages do not matter, and a sentence that moved word for word counts as kept. A table row is one sentence. A piece without a digit
needs 25 characters to count; a table row and a piece with a digit need 6. Every sentence that is gone needs a row in migration/<task that changed it>.md:
  | Page | Line | Begins with | Fate | Home |
A row stands for the sentence it quotes and the gone ones after it in the same paragraph, list item or table, up to the next row, at most
MAX_ROW characters together. A row in another task's record covers only the sentence it quotes when the rest was removed by this change.
What a row covers without quoting it is printed: read it against the new text.
It cannot see that a reworded sentence is still true, that its new place is a good one, or that a later change spoiled the new wording."""
import pathlib, re, subprocess, sys

SOURCE = "01e09660"
HERE = pathlib.Path(__file__).resolve().parent / "migration"
NOT_LIVING = ("addons/", "graphify-out/", "docs/plans/", "docs/epics-done/", "docs/ideas/", "docs/superpowers/", "docs/race-improvements/",
              "docs/enemy-rework/")
FATES = {"merged", "duplicate", "wrong", "history"}  # history needs no home, only a reason
LISTS = ("## Dropped", "## Corrected", "## Not confirmed")  # what the closing report takes from each record
MAX_ROW = 1000
PAGES = {"assault": "docs/architecture/modules/assault.md", "global": "docs/architecture/modules/global.md",
         "open_space": "docs/architecture/modules/open_space.md", "PROJECT": "docs/architecture/PROJECT.md",
         "BULLET_POOL": "docs/BULLET_POOL.md", "internals": "docs/assault-spawning-scoring-internals.md",
         "roster": "docs/enemy-roster.md", "RACE_HAZARDS": "assault/scenes/race/track/RACE_HAZARDS.md"}
# Lines in no area (Player ship, Autoloads, Ship menu, the hub's flight, the roster's list of ships) belong to nobody here: other epics may
# change them. A task that removes one of them itself is still told.
AREAS = {
    "t2": {"assault": "1-68,1347-1384"},
    "t3": {"global": "1-105,125-162,1128-1151,1185-1360"},
    "t4": {"assault": "804-863,865-871", "global": "474-501", "PROJECT": "146-160", "roster": "58-62,808-888"},
    "t5": {"global": "1072-1099", "PROJECT": "196-203", "BULLET_POOL": "1-479"},
    "t6": {"assault": "171-219", "global": "163-298,502-562,1100-1127", "PROJECT": "104-112,135-140,161-168"},
    "t7": {"assault": "872-922", "global": "684-756", "PROJECT": "228-235,263-303"},
    "t8": {"assault": "923-981,985-990", "PROJECT": "304-360"},
    "t9": {"assault": "1135-1179,1209-1214", "global": "1002-1018,1020-1036,1067-1071", "PROJECT": "236-252", "roster": "711-736"},
    "t9b": {"assault": "1180-1208", "global": "932-959,1019", "PROJECT": "253-262", "roster": "737-757"},
    "t10": {"assault": "864,982-984", "global": "1037-1066,1527", "PROJECT": "361-402"},
    "t11": {"assault": "1215-1277", "global": "299-354", "PROJECT": "169-195"},
    "t12": {"global": "355-473", "PROJECT": "403-441"},
    "t13": {"assault": "663-704", "global": "619-683,828-931,960-1001", "PROJECT": "141-145,204-209,214-227"},
    "t14": {"assault": "705-803", "global": "563-618,757-827", "PROJECT": "114-128,210-213"},
    "t15": {"assault": "128-170,220-251,1019-1134,1278-1297", "internals": "9-136"},
    "t16": {"assault": "427-484,537-662", "PROJECT": "89-103"},
    "t17": {"assault": "991-1018", "internals": "1-8,137-537"},
    "t18": {"assault": "252-426", "PROJECT": "129-134", "roster": "889-927"},
    "t19": {"assault": "485-536", "global": "1361-1526", "roster": "69-76"},
    "t20": {"open_space": "321-359", "PROJECT": "113", "roster": "63-68,683"},
    "t21": {"open_space": "249-320"},
    "t22": {"assault": "1298-1346", "RACE_HAZARDS": "1-155"},
    "t23": {"PROJECT": "1-49,72-88,442-468"},
}


def git(*args: str) -> str:
    return subprocess.run(["git", *args], capture_output=True, text=True, encoding="utf-8", check=True).stdout


def words(text: str) -> str:
    text = re.sub(r"\]\([^)\s]*\)", "]", text)  # a link's target changes when a page moves
    text = re.sub(r"[\w./-]+\.md\b", " ", text)  # and so does the page a pointer names
    return re.sub(r"[\W_]+", " ", text).strip().lower()


def bare(text: str) -> str:
    return re.sub(r"\s+", " ", re.sub(r"[`*]", "", text)).strip()


def numbers(text: str) -> set[int]:
    out: set[int] = set()
    for part in text.split(","):
        first, _, last = part.strip().partition("-")
        out.update(range(int(first), int(last or first) + 1))
    return out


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
    return next((t for t, area in AREAS.items() if page in area and line in numbers(area[page])), "")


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
for key in AREAS if mode == "all" else [task]:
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
