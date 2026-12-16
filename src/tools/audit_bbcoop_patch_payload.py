"""Review only: flag exact contiguous stock text in a generated local patch.

The command does not print script contents, publish artifacts, or judge licenses.
"""
from __future__ import annotations

import argparse
from collections import Counter
import json
from pathlib import Path
import re


SUBSTANTIVE = re.compile(r"[A-Za-z][A-Za-z0-9_]{2,}")


def sequence(text: str) -> list[str]:
    return [
        trimmed for line in text.splitlines()
        if len(trimmed := line.strip()) >= 12 and SUBSTANTIVE.search(trimmed)
    ]


def triples(lines: list[str]):
    return zip(lines, lines[1:], lines[2:])


def run() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--recipe", type=Path, required=True)
    parser.add_argument("--stock", type=Path, required=True)
    args = parser.parse_args()
    stock = args.stock.resolve(strict=True)
    recipe = args.recipe.resolve(strict=True)
    if not stock.is_dir() or args.stock.is_symlink() or args.stock.is_junction():
        raise ValueError("use a regular approved stock extraction directory")
    if recipe.stat().st_size > 2 * 1024 * 1024:
        raise ValueError("expected the bounded QA patch recipe")
    plan = json.loads(recipe.read_bytes())
    if plan.get("version") != 1 or len(plan.get("overlays", {})) != 4:
        raise ValueError("unexpected QA patch recipe")
    ending = re.compile(r"scripts/(?:[A-Za-z0-9_-]+/)*[A-Za-z0-9_-]+\.nut\Z")
    known: set[tuple[str, str, str]] = set()
    for path in stock.rglob("*.nut"):
        real = path.resolve(strict=True)
        if path.is_symlink() or not real.is_relative_to(stock) or real.stat().st_size > 2 * 1024 * 1024:
            raise ValueError("unexpected staged original script")
        known.update(triples(sequence(path.read_text(encoding="utf-8-sig"))))
    if not known:
        raise ValueError("no original script text to compare")
    counts: Counter[str] = Counter()
    flags: list[tuple[str, str, int]] = []
    for layer, files in sorted(plan["overlays"].items()):
        if not re.fullmatch(r"[a-z0-9-]+", layer) or not 1 <= len(files) <= 64:
            raise ValueError("unapproved overlay")
        for file, record in sorted(files.items()):
            if not ending.fullmatch(file):
                raise ValueError("unapproved patch path")
            counts["files"] += 1
            hits = 0
            for op in record["ops"]:
                if op[0] != "insert":
                    continue
                text = op[1]
                if not isinstance(text, str) or len(text) > 2 * 1024 * 1024:
                    raise ValueError("unexpected insertion")
                counts["insertion_chars"] += len(text)
                hits += sum(row in known for row in triples(sequence(text)))
            if hits:
                flags.append((layer, file, hits))
    print("BB_SETUP_PAYLOAD_AUDIT=COMPLETE", dict(counts), "flagged_files=", len(flags))
    for layer, file, count in flags:
        print(layer, file, count)
    if flags:
        raise SystemExit(3)


if __name__ == "__main__":
    run()
