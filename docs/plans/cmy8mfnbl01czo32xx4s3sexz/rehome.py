"""Follow a renamed or removed heading in the records of phase 2 and phase 3. Run from the repository root:
  python3 docs/plans/cmy8mfnbl01czo32xx4s3sexz/rehome.py <page path> "<old heading>" "<new page> → <new heading>" [--dry-run]
In every migration/*.md of the two older plan folders it rewrites the *Home* cell (the last one) of each row, and only the parts of it
(`page → heading`, separated by `;`) whose page is <page path> and whose heading begins with <old heading> (the old heading may also be a
shortened form of the heading written there, 5 characters or more). Each change is printed; no other cell and no other file is touched.
Afterwards `check_migration.py coverage` (phase 2) must print `coverage: ok` and phase 3's `check_move.py all` `moves: ok`."""
import pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
FOLDERS = ("cmy6kycm3006vo32xi7nityas", "cmy7e55mf00izo32xr8unk4rf")


def bare(text: str) -> str:
    return re.sub(r"\s+", " ", re.sub(r"[`*]", "", text)).strip().rstrip(".: ").lower()


def same_page(part_page: str, path: str) -> bool:
    page = bare(part_page)
    return bool(page) and (path.lower() == page or path.lower().endswith("/" + page))


def same_heading(written: str, old: str) -> bool:
    a, b = bare(re.sub(r"^\d+(?:\.\d+)*\.? ", "", bare(written))), bare(old)
    return bool(a) and (a.startswith(b) or len(a) >= 5 and b.startswith(a))


def rewrite(line: str, path: str, old: str, new: str) -> str:
    cells = re.split(r"(?<!\\)\|", line)
    if len(cells) not in (6, 7):  # an empty cell before the first and after the last pipe; phase 2 rows have four cells, phase 3 five
        return line
    last = len(cells) - 2
    parts = cells[last].split(";")
    for i, part in enumerate(parts):
        page, arrow, place = part.partition("→")
        if arrow and same_page(page, path) and same_heading(place, old):
            parts[i] = part[: len(part) - len(part.lstrip())] + new + part[len(part.rstrip()):]
    cells[last] = ";".join(parts)
    return "|".join(cells)


def main(argv: list[str]) -> int:
    args = [a for a in argv if a != "--dry-run"]
    if len(args) != 3 or "→" not in args[2]:
        print(__doc__)
        return 2
    path, old, new = args
    dry = "--dry-run" in argv
    changed = 0
    for folder in FOLDERS:
        for record in sorted((ROOT / folder / "migration").glob("*.md")):
            lines = record.read_text(encoding="utf-8").split("\n")
            out = [rewrite(line, path, old, new) for line in lines]
            for before, after in zip(lines, out):
                if before != after:
                    changed += 1
                    print(f"{folder}/migration/{record.name}:\n  - {before.split('|')[-2].strip()}\n  + {after.split('|')[-2].strip()}")
            if out != lines and not dry:
                record.write_text("\n".join(out), encoding="utf-8")
    print(f"{changed} cell(s) {'would change' if dry else 'changed'}")
    return 0


sys.exit(main(sys.argv[1:]))
