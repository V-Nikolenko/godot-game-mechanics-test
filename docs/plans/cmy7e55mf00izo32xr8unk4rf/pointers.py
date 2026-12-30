"""Lists `page.md → *Place*` pointers in living documents, and code comments, that the link test does not check.
Run from the repository root:  python3 docs/plans/cmy7e55mf00izo32xr8unk4rf/pointers.py [all]
Without `all` it prints only pointers whose place is neither a heading nor a bold opening of the page, or whose page does not exist.
It reads new files that are not in git yet, and skips deleted ones."""
import pathlib, re, subprocess, sys

NOT_LIVING = ("addons/", "docs/plans/", "docs/epics-done/", "docs/ideas/", "docs/superpowers/", "docs/race-improvements/",
              "docs/enemy-rework/")
POINTER = re.compile(r"([\w./-]+\.md)`?(?:\]\([^)\s]*\))?`?\*{0,2}\s*(?:→|->)\s*((?:\*[^*]+\*|\"[^\"]+\"|§?[\w.' ]{3,50})"
                     r"(?:\s*(?:/|and|,)\s*\*[^*]+\*)*)")


def plain(text: str) -> str:
    return re.sub(r"\s+", " ", re.sub(r"[`*]", "", text)).strip().lower()


files = [p for p in subprocess.run(["git", "ls-files", "-co", "--exclude-standard"], capture_output=True, text=True, check=True).stdout.splitlines()
         if p.endswith((".md", ".gd", ".tres", ".tscn")) and pathlib.Path(p).exists()]
paths = [p for p in files if not p.startswith(NOT_LIVING)]
docs = {p: pathlib.Path(p).read_text(encoding="utf-8") for p in paths}
total = bad = 0
for path, text in docs.items():
    flat = re.sub(r"\n[ \t]*#*[ \t]*", " ", text) if path.endswith(".md") else re.sub(r"\n[ \t]*[#;]*[ \t]*", " ", text)
    for m in POINTER.finditer(flat):
        page = m.group(1).split("/")[-1]
        targets = [d for d in docs if d.endswith("/" + page) or d == page]
        if not targets and not any(d.endswith("/" + page) or d == page for d in files):
            total, bad = total + 1, bad + 1
            print(f"GONE {path}: there is no {page}")
        if len(targets) != 1:
            continue  # ENEMY.md and the like: many pages of that name
        places = [plain(x) for x in re.findall(r"^#+ .*$", docs[targets[0]], re.M) + re.findall(r"\*\*.+?\*\*", docs[targets[0]], re.S)]
        for place in re.findall(r"\*([^*]+)\*|\"([^\"]+)\"", m.group(2)) or [(m.group(2), "")]:
            name = plain(place[0] or place[1]).strip(" .")
            total += 1
            ok = any(name in p for p in places)
            bad += not ok
            if not ok or "all" in sys.argv:
                print(("ok   " if ok else "GONE ") + f"{path}: {page} → {name}")
print(f"{total} pointers, {bad} lead to no heading or bold opening")
