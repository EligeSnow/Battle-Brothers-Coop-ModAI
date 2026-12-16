#!/usr/bin/env python3
"""Build a local overlay recipe from a reviewed QA checkout, then reapply it.

Original .nut files remain in the player's own verified extraction. The local
recipe is not a distributable game package. Nothing is written into the game.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import re
import sys
import uuid

PROJECT = Path(__file__).resolve().parents[2]
BUILD = PROJECT.with_name(PROJECT.name + "-build")
OVERLAYS = (
    "campaign-peer-watch-mod",
    "campaign-variable-roster-mod",
    "campaign-result-rejoin-mod",
    "campaign-save-roundtrip-mod",
)
NUT_PATH = re.compile(r"scripts/(?:[A-Za-z0-9_-]+/)*[A-Za-z0-9_-]+\.nut\Z")
REPO_NUT = re.compile(r"src/scripts/[A-Za-z0-9_-]+\.nut\Z")
PRIVATE = re.compile(
    r"C:[/\\]+Users[/\\]|[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}|"
    r"ghp_[A-Za-z0-9]{20,}|github_pat_|authorization:|BEGIN .{0,16}PRIVATE KEY",
    re.IGNORECASE,
)
MAX_FILE = 2 * 1024 * 1024
MAX_RECIPE = 20 * 1024 * 1024


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def contained(leaf: Path, parent: Path) -> Path:
    parent = parent.resolve(strict=True)
    resolved = leaf.resolve()
    if not resolved.is_relative_to(parent):
        raise ValueError(f"{leaf.name}: outside declared input/output folder")
    for item in (leaf, *leaf.parents):
        if item == parent.parent:
            break
        if item.is_symlink() or item.is_junction():
            raise ValueError(f"{item.name}: redirects are not accepted")
        if item == parent:
            break
    return resolved


def read_checked(root: Path, relative: str, pattern: re.Pattern) -> bytes:
    if not pattern.fullmatch(relative):
        raise ValueError("unapproved script path in recipe")
    file = contained(root / relative, root)
    if not file.is_file() or file.stat().st_size > MAX_FILE:
        raise ValueError(f"{file.name}: missing or oversized script")
    return file.read_bytes()


def lines(data: bytes) -> list[tuple[bytes, str]]:
    result: list[tuple[bytes, str]] = []
    for row in data.splitlines(keepends=True):
        if row.endswith(b"\r\n"):
            result.append((row[:-2], "crlf"))
        elif row.endswith(b"\n"):
            result.append((row[:-1], "lf"))
        elif row.endswith(b"\r"):
            result.append((row[:-1], "cr"))
        else:
            result.append((row, "none"))
    return result


END = {"none": b"", "lf": b"\n", "crlf": b"\r\n", "cr": b"\r"}


def recipe_for(old: bytes, new: bytes) -> list[list]:
    known: dict[bytes, int] = {}
    base = lines(old)
    normalized: dict[bytes, int] = {}
    for i, (body, _) in enumerate(base):
        known.setdefault(body, i)
        stripped = body.strip(b" \t")
        if stripped:
            normalized.setdefault(stripped, i)
    instructions: list[list] = []
    next_copy = None
    insert = bytearray()

    def flush() -> None:
        if not insert:
            return
        text = insert.decode("utf-8")
        if PRIVATE.search(text):
            raise ValueError("private-looking text was found in new overlay lines")
        instructions.append(["insert", text])
        insert.clear()

    for body, ending in lines(new):
        best = known.get(body)
        if next_copy is not None and next_copy < len(base) and base[next_copy][0] == body:
            best = next_copy
        if best is None:
            trimmed = body.strip(b" \t")
            stock_index = normalized.get(trimmed)
            if stock_index is not None:
                leading = len(body) - len(body.lstrip(b" \t"))
                trailing = len(body) - len(body.rstrip(b" \t"))
                if leading <= 256 and trailing <= 256:
                    flush()
                    instructions.append([
                        "indent_ref", stock_index, body[:leading].decode("ascii"),
                        body[len(body)-trailing:].decode("ascii") if trailing else "", ending,
                    ])
                    next_copy = None
                    continue
            insert.extend(body + END[ending])
            next_copy = None
            continue
        flush()
        if instructions and instructions[-1][0] == "ref":
            op = instructions[-1]
            if op[1] + op[2] == best and op[3] == ending:
                op[2] += 1
            else:
                instructions.append(["ref", best, 1, ending])
        else:
            instructions.append(["ref", best, 1, ending])
        next_copy = best + 1
    flush()
    return instructions


def apply_recipe(base: bytes, instructions: list[list]) -> bytes:
    rows = lines(base)
    output = bytearray()
    for op in instructions:
        if len(op) == 2 and op[0] == "insert" and isinstance(op[1], str):
            if PRIVATE.search(op[1]):
                raise ValueError("private-looking text is not accepted")
            output.extend(op[1].encode("utf-8"))
        elif len(op) == 4 and op[0] == "ref":
            i, count, end = op[1:]
            if not isinstance(i, int) or not isinstance(count, int) or i < 0 or count <= 0 or i + count > len(rows) or end not in END:
                raise ValueError("invalid original line reference")
            for body, _ in rows[i:i + count]:
                output.extend(body + END[end])
        elif len(op) == 5 and op[0] == "indent_ref":
            _, index, prefix, suffix, end = op
            if (type(index) is not int or not 0 <= index < len(rows)
                or not isinstance(prefix, str) or not re.fullmatch(r"[ \t]{0,256}", prefix)
                or not isinstance(suffix, str) or not re.fullmatch(r"[ \t]{0,256}", suffix)
                or end not in END):
                raise ValueError("invalid indented original line reference")
            output.extend(prefix.encode("ascii") + rows[index][0].strip(b" \t") + suffix.encode("ascii") + END[end])
        else:
            raise ValueError("unknown overlay instruction")
        if len(output) > MAX_FILE:
            raise ValueError("expanded overlay script exceeds size limit")
    return bytes(output)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("create", "verify", "apply"))
    parser.add_argument("--vanilla", required=True, type=Path)
    parser.add_argument("--recipe", type=Path)
    args = parser.parse_args()
    base_root = args.vanilla.resolve(strict=True)
    if not base_root.is_dir() or args.vanilla.is_symlink() or args.vanilla.is_junction():
        raise ValueError("an ordinary extracted GOG script directory is required")
    root = BUILD.resolve(strict=True)
    if args.mode == "create":
        manifest: dict = {"version": 1, "overlays": {}}
        count = 0
        for overlay in OVERLAYS:
            layer = contained(root / overlay, root)
            listed: dict = {}
            for file in sorted((layer / "scripts").rglob("*.nut")):
                relative = file.relative_to(layer).as_posix()
                new = read_checked(layer, relative, NUT_PATH)
                src_relative = "src/scripts/" + file.name
                if (base_root / relative).is_file():
                    source = ["game", relative]
                    old = read_checked(base_root, relative, NUT_PATH)
                elif (PROJECT / src_relative).is_file():
                    source = ["project", src_relative]
                    old = read_checked(PROJECT, src_relative, REPO_NUT)
                else:
                    source = ["empty", ""]
                    old = b""
                ops = recipe_for(old, new)
                if apply_recipe(old, ops) != new:
                    raise ValueError(f"{relative}: overlay bytes cannot be reconstructed")
                listed[relative] = {"from": source, "base_sha256": digest(old), "sha256": digest(new), "ops": ops}
                count += 1
            if not listed:
                raise ValueError(f"{overlay}: no reviewed scripts")
            manifest["overlays"][overlay] = listed
        path = root / ("overlay-recipe-" + uuid.uuid4().hex + ".json")
        payload = json.dumps(manifest, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
        if len(payload) > MAX_RECIPE:
            raise ValueError("recipe unexpectedly large")
        with path.open("xb") as file:
            file.write(payload)
        print(f"BB_OVERLAY_RECIPE={path}")
        print(f"BB_OVERLAY_RECIPE_CREATE=PASS {count} scripts reconstructed exactly in memory")
        return

    if args.recipe is None:
        raise ValueError("--recipe is required to verify or apply")
    recipe = contained(args.recipe, root)
    if recipe.stat().st_size > MAX_RECIPE:
        raise ValueError("recipe unusually large")
    manifest = json.loads(recipe.read_bytes())
    if manifest.get("version") != 1 or set(manifest.get("overlays", {})) != set(OVERLAYS):
        raise ValueError("unknown overlay recipe")
    outputs: list[tuple[str, str, bytes]] = []
    for overlay in OVERLAYS:
        layer = manifest["overlays"][overlay]
        if not isinstance(layer, dict) or not 1 <= len(layer) <= 64:
            raise ValueError("unexpected overlay script count")
        for relative, row in layer.items():
            if not NUT_PATH.fullmatch(relative):
                raise ValueError("unapproved overlay target")
            source, src_relative = row["from"]
            if source == "game":
                old = read_checked(base_root, src_relative, NUT_PATH)
            elif source == "project":
                old = read_checked(PROJECT, src_relative, REPO_NUT)
            elif source == "empty" and src_relative == "":
                old = b""
            else:
                raise ValueError("unexpected overlay source")
            if digest(old) != row["base_sha256"]:
                raise ValueError(f"{relative}: original source differs")
            data = apply_recipe(old, row["ops"])
            if digest(data) != row["sha256"]:
                raise ValueError(f"{relative}: reproduced script differs")
            outputs.append((overlay, relative, data))
    if args.mode == "apply":
        destination = root / ("overlay-reproduced-" + uuid.uuid4().hex)
        destination.mkdir()
        for overlay, relative, data in outputs:
            target = destination / overlay / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            with target.open("xb") as file:
                file.write(data)
        print(f"BB_REPRODUCED_OVERLAYS={destination}")
    print(f"BB_OVERLAY_RECIPE_{args.mode.upper()}=PASS {len(outputs)} exact scripts")


if __name__ == "__main__":
    try:
        main()
    except (ValueError, KeyError, TypeError, OSError) as exc:
        sys.exit(f"Battle Brothers overlay preparation stopped: {exc}")
