"""Did anything get lost in this epic's moves? Run from the repository root:
  python3 docs/plans/cmy7e55mf00izo32xr8unk4rf/check_move.py            every task that has a record in migration/
  python3 docs/plans/cmy7e55mf00izo32xr8unk4rf/check_move.py list t4    the sentences of t4's areas that are gone
  python3 docs/plans/cmy7e55mf00izo32xr8unk4rf/check_move.py all        every task, with or without a record
It compares the old text (commit SOURCE) with all living documents. Headings, line breaks, bold, backticks and link targets do not
matter, and a sentence that moved word for word counts as kept. Every other sentence needs a row in migration/<task>.md:
  | Page | Line | Begins with | Fate | Home |
A row stands for the gone sentence it quotes and the gone ones after it, up to the next row, at most MAX_ROW characters together.
It cannot see that a reworded sentence is still true, or that its new place is a good one."""
import pathlib, re, subprocess, sys

SOURCE = "01e09660"
HERE = pathlib.Path(__file__).resolve().parent / "migration"
NOT_LIVING = ("addons/", "docs/plans/", "docs/epics-done/", "docs/ideas/", "docs/superpowers/")
FATES = {"merged", "duplicate", "wrong", "history"}  # history needs no home, only a reason
MAX_ROW = 1000
PAGES = {"assault": "docs/architecture/modules/assault.md", "global": "docs/architecture/modules/global.md",
         "open_space": "docs/architecture/modules/open_space.md", "PROJECT": "docs/architecture/PROJECT.md",
         "BULLET_POOL": "docs/BULLET_POOL.md", "internals": "docs/assault-spawning-scoring-internals.md",
         "roster": "docs/enemy-roster.md", "RACE_HAZARDS": "assault/scenes/race/track/RACE_HAZARDS.md"}
AREAS = {
    "t2": {"assault": "1-127,1347-1384"},
    "t3": {"global": "1-162,1128-1360"},
    "t4": {"assault": "804-863,865-871", "global": "474-501", "PROJECT": "146-160", "roster": "58-62,808-888"},
    "t5": {"global": "1072-1099", "PROJECT": "196-203", "BULLET_POOL": "1-479"},
    "t6": {"assault": "171-219", "global": "163-298,502-562,1100-1127", "PROJECT": "104-112,135-140,161-168"},
    "t7": {"assault": "872-922", "global": "684-756", "PROJECT": "228-235,263-303"},
    "t8": {"assault": "923-981,985-990", "PROJECT": "304-360"},
    "t9": {"assault": "1135-1214", "global": "932-959,1002-1036,1067-1071", "PROJECT": "236-262", "roster": "711-757"},
    "t10": {"assault": "864,982-984", "global": "1037-1066", "PROJECT": "361-402"},
    "t11": {"assault": "1215-1277", "global": "299-354", "PROJECT": "169-195"},
    "t12": {"global": "355-473", "PROJECT": "403-441"},
    "t13": {"assault": "663-704", "global": "619-683,828-931,960-1001", "PROJECT": "141-145,204-209,214-227"},
    "t14": {"assault": "705-803", "global": "563-618,757-827", "PROJECT": "114-128,210-213"},
    "t15": {"assault": "128-170,220-251,1019-1134,1278-1297", "internals": "1-136"},
    "t16": {"assault": "427-484,537-662", "PROJECT": "89-103"},
    "t17": {"assault": "991-1018", "internals": "137-537"},
    "t18": {"assault": "252-426", "PROJECT": "129-134", "roster": "889-927"},
    "t19": {"assault": "485-536", "global": "1361-1527", "roster": "69-76"},
    "t20": {"open_space": "321-359", "PROJECT": "113", "roster": "63-68,683"},
    "t21": {"open_space": "249-320"},
    "t22": {"assault": "1298-1346", "RACE_HAZARDS": "1-155"},
    "t23": {"PROJECT": "1-88,442-468"},
}


def git(*args: str) -> str:
    return subprocess.run(["git", *args], capture_output=True, text=True, encoding="utf-8", check=True).stdout


def words(text: str) -> str:
    text = re.sub(r"\]\([^)\s]*\)", "]", text)  # a link's target changes when a page moves
    return re.sub(r"[\W_]+", " ", text).strip().lower()


def bare(text: str) -> str:
    return re.sub(r"\s+", " ", re.sub(r"[`*]", "", text)).strip()


def numbers(text: str) -> set[int]:
    out: set[int] = set()
    for part in text.split(","):
        first, _, last = part.strip().partition("-")
        out.update(range(int(first), int(last or first) + 1))
    return out


def sentences(lines: list[str], wanted: set[int]) -> list[tuple[int, str]]:
    """(line, sentence) for every piece of prose, table cell and code comment with enough words to be a statement."""
    text, starts, out = "", [], []
    fenced = False
    for n, line in enumerate(lines, 1):
        starts.append(len(text))
        fenced ^= line.lstrip().startswith("```")
        heading = not fenced and re.match(r"#{1,6} ", line)  # a new heading is no loss
        text += (line if n in wanted and not heading else "") + "\n"
    blocks = r"\n\s*\n|\n(?=\s*(?:[-*+]|\d+[.)]|\||#)\s*)|(?<=\|)\s*(?=[^|\n])|(?<=[.:;!?])\s+(?=[A-Z*`(])"
    at = 0
    for cut in [*re.finditer(blocks, text), None]:
        piece = text[at:cut.start() if cut else len(text)]
        if len(words(piece)) >= 25:
            begin = at + len(piece) - len(piece.lstrip())
            out.append((sum(s <= begin for s in starts), re.sub(r"\s+", " ", piece).strip()))
        at = cut.end() if cut else at
    return out


def home_problem(home: str, docs: dict[str, str]) -> str:
    """Empty when every `page → place` names one living page and a heading or bold opening in it."""
    for part in home.split(";"):
        page, arrow, place = (bare(p) for p in part.partition("→"))
        found = [d for d in docs if d == page or d.endswith("/" + page)]
        if not arrow or not place or len(found) != 1:
            return f"write `page → heading` with one existing page, found {len(found)} for '{page}'"
        places = re.findall(r"^#+ .*$", docs[found[0]], re.M) + re.findall(r"\*\*.+?\*\*", docs[found[0]], re.S)
        if not any(place in bare(p) for p in places):
            return f"no heading or bold opening '{place}' in {found[0]}"
    return ""


def gone(task: str) -> list[tuple[str, int, str]]:
    out = []
    for page, span in AREAS[task].items():
        lines = git("show", f"{SOURCE}:{PAGES[page]}").splitlines()
        out += [(page, n, s) for n, s in sentences(lines, numbers(span)) if words(s) not in LIVING]
    return out


def check(task: str) -> list[str]:
    left, problems, starts = gone(task), [], {}
    record = HERE / f"{task}.md"
    for row in record.read_text(encoding="utf-8").splitlines() if record.exists() else []:
        cells = [c.strip().replace("\\|", "|") for c in re.split(r"(?<!\\)\|", row)[1:-1]]
        if len(cells) != 5 or not cells[1].isdigit():
            continue
        page, line, quote, fate, home = cells[0], int(cells[1]), words(cells[2]), cells[3], cells[4]
        name = f"{task}: {row[:100]}"
        if fate not in FATES or not home:
            problems.append(f"{name}\n    the fate is one of {', '.join(sorted(FATES))}, and the last cell is never empty")
        elif fate != "history" and (why := home_problem(home, DOCS)):
            problems.append(f"{name}\n    {why}")
        if len(quote) < 8:
            problems.append(f"{name}\n    quote at least the first 8 characters of the sentence")
            continue
        hits = [i for i, (p, n, s) in enumerate(left) if p == page and n == line and words(s).startswith(quote)]
        if hits:  # no hit: the sentence stands word for word somewhere after all, or the quote is wrong and its sentence is reported
            starts[hits[0]] = name
    size, name = 0, ""
    for i, (page, n, sentence) in enumerate(left):
        if i in starts or (i and page != left[i - 1][0]):
            size, name = 0, starts.get(i, "")
        if not name:
            problems.append(f"{task}: {page} {n}: no row for '{sentence[:90]}'")
            continue
        size += len(sentence)
        if size > MAX_ROW and size - len(sentence) > 0:
            problems.append(f"{name}\n    stands for more than {MAX_ROW} characters: add a row at {page} {n} '{sentence[:60]}'")
            size, name = 0, ""
    return problems


paths = [p for p in git("ls-files", "-co", "--exclude-standard", "*.md").splitlines()
         if not p.startswith(NOT_LIVING) and pathlib.Path(p).exists()]
DOCS = {p: pathlib.Path(p).read_text(encoding="utf-8") for p in paths}
LIVING = " ".join(words(t) for t in DOCS.values())
if sys.argv[1:2] == ["list"]:
    for page, n, sentence in gone(sys.argv[2]):
        print(f"{page} {n}: {sentence}")
    sys.exit()
tasks = [t for t in AREAS if sys.argv[1:2] == ["all"] or (HERE / f"{t}.md").exists()]
found = [p for t in tasks for p in check(t)]
print("\n".join(found) or f"moves: ok ({len(tasks)} records)")
sys.exit(1 if found else 0)
