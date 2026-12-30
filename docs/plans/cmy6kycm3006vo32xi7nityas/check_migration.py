"""One-time check of the CLAUDE.md migration. Run from the repository root:
  python3 docs/plans/cmy6kycm3006vo32xi7nityas/check_migration.py names 127-129,131-136
  python3 docs/plans/cmy6kycm3006vo32xi7nityas/check_migration.py coverage [127-129,131-136]"""
import pathlib, re, subprocess, sys

SOURCE = "1142efbe"
RECORDS = pathlib.Path(__file__).resolve().parent / "migration"
NOT_LIVING = ("addons/", "docs/plans/", "docs/epics-done/", "docs/ideas/", "docs/superpowers/")
FATES = {"moved", "merged", "already there", "history", "wrong", "stays"}
MAX_PASSAGE = 1000  # characters of the old file that one row may stand for


def git(*args: str) -> str:
    return subprocess.run(["git", *args], capture_output=True, text=True, encoding="utf-8", check=True).stdout


def numbers(text: str) -> set[int]:
    out: set[int] = set()
    for part in text.split(","):
        first, _, last = part.strip().partition("-")
        out.update(range(int(first), int(last or first) + 1))
    return out


def plain(text: str) -> str:
    return re.sub(r"\s+", " ", re.sub(r"[`*]", "", text)).strip()


def living() -> dict[str, str]:
    paths = [d for d in git("ls-files", "-co", "--exclude-standard", "*.md").splitlines()
             if d != "CLAUDE.md" and not d.startswith(NOT_LIVING) and pathlib.Path(d).exists()]
    return {d: pathlib.Path(d).read_text(encoding="utf-8") for d in paths}


def home_problem(home: str, docs: dict[str, str]) -> str:
    """Empty when every `page → place` names one living page and a heading or bold opening in it."""
    for part in home.split(";"):
        page, arrow, place = (plain(p) for p in part.partition("→"))
        found = [d for d in docs if d == page or d.endswith("/" + page)]
        if not arrow or not place or len(found) != 1:
            return f"write `page → heading` with one existing page, found {len(found)} for '{page}'"
        places = re.findall(r"^#+ .*$", docs[found[0]], re.M) + re.findall(r"\*\*.+?\*\*", docs[found[0]], re.S)
        if not any(place in plain(p) for p in places):
            return f"no heading or bold opening '{place}' in {found[0]}"
    return ""


source = git("show", f"{SOURCE}:CLAUDE.md").splitlines()
wanted = numbers(sys.argv[2]) if len(sys.argv) > 2 else set(range(1, len(source) + 1))
docs = living()

if sys.argv[1] == "names":  # backticked names of these lines that no living document has
    text = "\n".join(t for d, t in docs.items() if not d.startswith(".claude/"))
    # A code span may wrap over a line end; lines that are not next to each other are not joined.
    chunk = "\n".join(source[n - 1] if n in wanted else "\n" for n in range(1, len(source) + 1)).replace("`" * 3, "")
    for name in sorted({re.sub(r"\s+", " ", m) for m in re.findall(r"`([^`]+)`", chunk)}):
        if name not in text:
            print("not found:", name)
    sys.exit()

lines = [""] + [plain(line) for line in source]  # from here: coverage
offset = [0]
for line in lines:
    offset.append(offset[-1] + len(line) + 1)  # offset[n] is where line n starts
problems: list[str] = []
rows: list[tuple[int, int, str]] = []
for record in sorted(RECORDS.glob("*.md")):
    for row in record.read_text(encoding="utf-8").splitlines():
        cells = [c.strip().replace("\\|", "|") for c in re.split(r"(?<!\\)\|", row)[1:-1]]
        if len(cells) != 4 or not re.fullmatch(r"\d+(-\d+)?", cells[0]) or not numbers(cells[0]) & wanted:
            continue
        span, quote, fate, home = numbers(cells[0]), plain(cells[1]).rstrip(" .…"), cells[2], cells[3]
        name = f"{record.name}: {row[:90]}"
        first = min(span)
        at = lines[first].find(quote) if len(quote) >= 8 or quote == lines[first] else -1
        if at < 0:
            problems.append(f"{name}\n    'Begins with' must quote line {first}, 8 characters or more")
            continue
        if not re.search(r"\w", lines[first][:at]):
            at = 0  # only a list sign stands before it
        if fate not in FATES or not home or (fate == "stays") != (record.name == "entry_page.md" and home == "CLAUDE.md"):
            problems.append(f"{name}\n    unknown fate, empty home, or `stays` outside entry_page.md")
        elif fate in ("moved", "merged", "already there") and (why := home_problem(home, docs)):
            problems.append(f"{name}\n    {why}")
        rows.append((offset[first] + at, offset[max(span)] + len(lines[max(span)]), name))
rows.sort()
reach = 0
for i, (start, end, name) in enumerate(rows):
    reach = max(reach, end)
    following = next((s for s, _, _ in rows[i + 1:] if s > start), reach)
    if min(following, reach) - start > MAX_PASSAGE:
        problems.append(f"{name}\n    stands for {min(following, reach) - start} characters, the limit is {MAX_PASSAGE}: split it")
for n in sorted(wanted):
    uncovered = [p for p in range(offset[n], offset[n] + len(lines[n])) if not any(s <= p < e for s, e, _ in rows)]
    if uncovered:
        problems.append(f"line {n}: no row for '{lines[n][uncovered[0] - offset[n]:][:60]}'")
print("\n".join(problems) or "coverage: ok")
sys.exit(1 if problems else 0)
