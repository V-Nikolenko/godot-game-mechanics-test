"""Which sentences of an old page are in no living document any more? Run from the repository root:
  python3 docs/plans/cmy7e55mf00izo32xr8unk4rf/vanished.py <commit> <page> [first-last]
Rewrapping, bold and backticks do not matter; a moved sentence counts as kept. What it prints was reworded, merged or dropped, and
needs a word in the migration record. It proves presence, not a good place, and it cannot see that a reworded sentence is still true."""
import pathlib, re, subprocess, sys

NOT_LIVING = ("addons/", "docs/plans/", "docs/epics-done/", "docs/ideas/", "docs/superpowers/")


def git(*args: str) -> str:
    return subprocess.run(["git", *args], capture_output=True, text=True, encoding="utf-8", check=True).stdout


def plain(text: str) -> str:
    text = re.sub(r"\]\([^)\s]*\)", "]", text)  # a link's target changes when a page moves
    return re.sub(r"[\W_]+", " ", text).strip().lower()


def sentences(text: str) -> list[str]:
    blocks = re.split(r"\n\s*\n|\n(?=\s*(?:[-*+]|\d+[.)]|\||#)\s*)|(?<=\|)\s*(?=[^|])", text)
    out = [re.sub(r"\s+", " ", s).strip() for b in blocks for s in re.split(r"(?<=[.:;!?])\s+(?=[A-Z*`(])", b)]
    return [s for s in out if len(plain(s)) >= 25]


commit, page = sys.argv[1:3]
lines = git("show", f"{commit}:{page}").splitlines()
if len(sys.argv) > 3:
    first, last = map(int, sys.argv[3].split("-"))
    lines = lines[first - 1:last]
paths = [p for p in git("ls-files", "-co", "--exclude-standard", "*.md").splitlines()
         if not p.startswith(NOT_LIVING) and pathlib.Path(p).exists()]
living = " ".join(plain(pathlib.Path(p).read_text(encoding="utf-8")) for p in paths)
old = sentences("\n".join(lines))
gone = [s for s in old if plain(s) not in living]
for s in gone:
    print("-", s)
print(f"{page}: {len(old)} sentences, {len(old) - len(gone)} still there word for word, {len(gone)} to account for")
