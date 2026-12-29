#!/usr/bin/env python3
"""Offline repository checks. Building and running the app do not need Python."""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
THEMES = ROOT / "themes"
TEXT = {
    ".metal", ".hlsl", ".inc", ".swift", ".cs", ".h", ".hpp", ".cpp", ".xaml", ".manifest", ".plist",
    ".json", ".md", ".py", ".ps1", ".sh", ".command", ".cmd", ".yml", ".yaml",
}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def check_sources():
    files = [p for p in ROOT.iterdir() if p.is_file()]
    for folder in ("src", "scripts", "tests", "themes", "docs", ".github"):
        files.extend((ROOT / folder).rglob("*"))
    count = 0
    for path in sorted(files):
        if path.suffix not in TEXT and path.name not in {".editorconfig", ".swift-format", ".clang-format"}:
            continue
        name = path.relative_to(ROOT)
        text = path.read_bytes().decode("utf-8")
        require(text.endswith("\n") and "\r" not in text, f"{name} needs LF and a final newline")
        require(not text.startswith("\ufeff"), f"{name} must use UTF-8 without BOM")
        if path.suffix == ".ps1":
            require(text.isascii(), f"{name} needs ASCII source for Windows PowerShell 5.1")
        for number, line in enumerate(text.splitlines(), 1):
            require(line == line.rstrip() and "\t" not in line, f"{name}({number}) check whitespace")
        if "Core" in name.parts:
            ui = r"^(?:import (?:AppKit|SwiftUI|QuartzCore)|using (?:\w+ = )?System\.Windows)\b"
            require(not re.search(ui, text, re.MULTILINE), f"{name} imports a UI framework in Core")
        if path.suffix == ".md":
            for href in re.findall(r"\]\(([^ )]+)\)", text):
                if "://" not in href and not href.startswith("#"):
                    target = path.parent / href.split("#")[0]
                    require(target.exists(), f"{name} has a broken link to {href}")
        count += 1
    return count


def check_themes():
    catalog = json.loads((THEMES / "catalog.json").read_text(encoding="utf-8"))
    require(set(catalog) == {"defaultID", "sections"}, "unexpected catalog keys")
    ids, folded_ids, names = set(), set(), set()
    reserved = {"shared"} | {p.stem.casefold() for p in (THEMES / "Shared").glob("*.inc")}
    for section in catalog["sections"]:
        require(set(section) == {"title", "themes"} and section["title"].strip() and section["themes"],
                "every section needs a title and artwork")
        for item in section["themes"]:
            key, title = item["id"], item["title"].strip()
            require(re.fullmatch("[A-Z][A-Za-z0-9]*", key) and key.casefold() not in reserved,
                    f"invalid theme ID {key}")
            require(key.casefold() not in folded_ids, f"duplicate ID {key}")
            require(title and title.casefold() not in names, f"empty or duplicate title {title}")
            require(set(item) <= {"id", "title", "customFace", "rounded"}, f"unknown option for {key}")
            for option in ("customFace", "rounded"):
                require(isinstance(item.get(option, False), bool), f"{key}.{option} must be a boolean")
            ids.add(key)
            folded_ids.add(key.casefold())
            names.add(title.casefold())
            sources = {p.name for p in (THEMES / key).iterdir() if p.is_file()}
            require({f"{key}.swift", f"{key}.cs", f"{key}.inc"} <= sources, f"missing source for {key}")
            shader = (THEMES / key / f"{key}.inc").read_text(encoding="utf-8")
            require("float3 art(" in shader and "#include" not in shader, f"check material entry for {key}")
            require(("#define HAS_TRAIL" in shader) == ("float3 flight(" in shader),
                    f"check trail declaration for {key}")
            require(("#define BAKE" in shader) == ("float4 back(" in shader),
                    f"check scenery declaration for {key}")
            require("#define SECOND_CHANNEL" not in shader or
                    re.search(r"^#define SECOND_CHANNEL [12]$", shader, re.MULTILINE),
                    f"check noise channels for {key}")
    require(catalog["defaultID"] in ids, "defaultID is not registered")
    folders = {p.name for p in THEMES.iterdir() if p.is_dir() and not p.name.startswith(".")}
    mismatch = folders ^ (ids | {"Shared"})
    require(not mismatch, f"check theme registration for {sorted(mismatch)}")
    return len(ids)


if __name__ == "__main__":
    try:
        print(f"Checked {check_sources()} text files and {check_themes()} registered themes.")
    except (KeyError, TypeError, ValueError, OSError, AttributeError) as error:
        sys.exit(f"Check failed: {error}")
