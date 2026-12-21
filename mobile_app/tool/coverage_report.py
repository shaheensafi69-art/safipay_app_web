"""Summarize Flutter LCOV without excluding files or rounding up to the target."""
from pathlib import Path
import sys
import math

def summarize(path):
    hits = {}
    for line in path.read_text().splitlines():
        if line.startswith("SF:"):
            name = Path(line[3:]).resolve().relative_to(Path.cwd()).as_posix()
            counts = hits.setdefault(name, {})
        elif line.startswith("DA:"):
            number, count, *_ = line[3:].split(",")
            counts[int(number)] = counts.get(int(number), 0) + int(count)
    if not any(hits.values()):
        raise ValueError("No line coverage data")
    missing = sorted({str(p) for p in Path("lib").rglob("*.dart")} - hits.keys())
    total = sum(map(len, hits.values()))
    covered = sum(n > 0 for file in hits.values() for n in file.values())
    pct = math.floor(10000 * covered / total) / 100
    print(f"# Flutter line coverage\n\n{covered}/{total} ({pct:.2f}%). "
          f"{total-covered} uncovered lines. {len(missing)} files absent from LCOV.\n")
    print("Files absent from LCOV have unknown coverage. They are listed separately.\n")
    for name in missing:
        print(f"- `{name}`")
    print("\n| File | Covered | Uncovered |\n|---|---:|---:|")
    def gaps(name):
        return sorted(i for i, count in hits[name].items() if count == 0)
    names = sorted(hits, key=lambda x: (-len(gaps(x)),x))
    for name in names:
        print(f"| `{name}` | {len(hits[name])-len(gaps(name))} | {len(gaps(name))} |")
    for name in names:
        lines = gaps(name)
        if lines:
            print(f"\n## {name}\n\n" + ", ".join(map(str, lines)))
    return not missing and total == covered

if __name__ == "__main__":
    complete = summarize(Path(sys.argv[1]))
    if "--require-full" in sys.argv and not complete:
        sys.exit(1)
