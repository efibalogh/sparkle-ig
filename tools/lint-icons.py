#!/usr/bin/env python3
"""Find Sparkle icon names that resolve to no Instagram asset in a given IG build.

SPKAssetUtils falls back to the questionmark.square.dashed symbol when none of a
name's candidates exists in Instagram's asset catalogs, which is easy to miss on
an older build such as 410.1.0. This mirrors the lookup in src/AssetUtils.m
offline: the explicit candidates in SPKAssetOverrides(), alias merges, and the
heuristic ig_icon_<name>_<variant>_<size> names, checked case-insensitively
against both catalogs (App.app and FBSharedFramework) of every extracted IG app.

Names come from the override map and from string literals passed to
instagramIconNamed: / menuIconNamed: (and resolvedImageNamed: for ig_icon_ names
or names in the map). Names built at runtime are not seen here; the runtime
warning logged under the "Assets" category covers those.

Usage:
  tools/lint-icons.py                       # every packages/Payload*/Instagram.app
  tools/lint-icons.py path/to/Instagram.app # specific app bundles (or .ipa files)
  tools/lint-icons.py --verbose             # also show which asset each name uses
Every name a build lacks is listed as MISSING. Ones already covered (an SF Symbol
fallback at every call site, or a KNOWN_HANDLED entry) are tagged with how; exits 1
only when an uncovered name is missing in any scanned build.
"""

from __future__ import annotations

import argparse
import json
import plistlib
import re
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "src"
ASSET_UTILS = SOURCE / "AssetUtils.m"
SOURCE_SUFFIXES = {".m", ".mm", ".x", ".xm"}
CANDIDATE_SIZES = [24, 22, 20, 18, 16, 14, 12, 10, 32]

# Names that miss on some build but are handled in a way this scan cannot see.
# Each entry says how, so a stale one is easy to spot.
KNOWN_HANDLED = {
    "device_tablet": "What's New entry carries an ipad SF Symbol fallback",
    "instants_filled": "built as <name>_filled; Gallery filter/grid fall back to the outline glyph",
    "muse": "Muse settings row is hidden on builds without Muse",
    "playback": "SPKSettingsPlaybackIcon falls back to speedometer; Stories panel has its own fallback",
    "tap": "SPKSettingsTapIcon falls back to hand.point.up",
}

ENTRY_RE = re.compile(r'@"([^"]+)"\s*:\s*@\{(.*?)\}', re.S)
CANDIDATES_RE = re.compile(r'@"candidates"\s*:\s*@\[(.*?)\]', re.S)
ALIAS_RE = re.compile(r'@"alias"\s*:\s*@"([^"]+)"')
STRING_RE = re.compile(r'@"([^"]*)"')
CALL_RE = re.compile(r'\b(instagramIconNamed|menuIconNamed|resolvedImageNamed)\s*:\s*@"([^"]+)"')
GUARD_RE = re.compile(r'fallbackSystemName\s*:\s*@"|\?:\s*\[UIImage\s+systemImageNamed')
GUARDED = " (SF fallback)"
CAR_NAME_RE = re.compile(r'"Name"\s*:\s*"([^"]+)"')


def normalize(name: str) -> str:
    name = name.strip().lower()
    while "__" in name:
        name = name.replace("__", "_")
    return name


def parse_overrides() -> dict[str, dict]:
    text = ASSET_UTILS.read_text()
    start = text.index("overrides = @{")
    end = text.index("};", start)
    block = re.sub(r"//[^\n]*", "", text[start + len("overrides = @{"):end])
    overrides: dict[str, dict] = {}
    for key, body in ENTRY_RE.findall(block):
        cands = CANDIDATES_RE.search(body)
        alias = ALIAS_RE.search(body)
        overrides[normalize(key)] = {
            "candidates": STRING_RE.findall(cands.group(1)) if cands else [],
            "alias": normalize(alias.group(1)) if alias else None,
        }
    return overrides


def explicit_candidates(name: str, overrides: dict[str, dict]) -> list[str]:
    entry = overrides.get(name)
    if not entry:
        return []
    result = list(entry["candidates"])
    if entry["alias"] and entry["alias"] in overrides:
        result += overrides[entry["alias"]]["candidates"]
    return result


def heuristic_candidates(name: str) -> list[str]:
    if name.startswith("ig_icon_"):
        return [name]
    base, variant = name, None
    for suffix in ("_filled", "_outline"):
        if base.endswith(suffix):
            base, variant = base[: -len(suffix)], suffix[1:]
            break
    result = [name, f"ig_icon_{name}"]
    for size in CANDIDATE_SIZES:
        if variant:
            result += [f"ig_icon_{base}_{variant}_{size}", f"ig_icon_{base}_{size}"]
        else:
            result += [f"ig_icon_{base}_{size}", f"ig_icon_{base}_outline_{size}", f"ig_icon_{base}_filled_{size}"]
    return result


def candidates_for(name: str, overrides: dict[str, dict]) -> list[str]:
    seen: dict[str, None] = {}
    for candidate in explicit_candidates(name, overrides) + heuristic_candidates(name):
        seen.setdefault(candidate, None)
    return list(seen)


def used_names(overrides: dict[str, dict]) -> dict[str, set[str]]:
    """name -> set of source locations ('map' for the override table)."""
    names: dict[str, set[str]] = {key: {"map"} for key in overrides}
    for path in sorted(SOURCE.rglob("*")):
        if path.suffix not in SOURCE_SUFFIXES or path == ASSET_UTILS:
            continue
        lines = path.read_text(errors="replace").splitlines()
        for index, line in enumerate(lines):
            for selector, raw in CALL_RE.findall(line):
                name = normalize(raw)
                if selector == "resolvedImageNamed" and not (name.startswith("ig_icon_") or name in overrides):
                    continue  # SF Symbol name, resolved by UIKit
                where = f"{path.relative_to(ROOT)}:{index + 1}"
                # A call that names an SF Symbol fallback never shows the placeholder.
                statement = "\n".join(lines[index:index + 10]).split(";", 1)[0]
                if GUARD_RE.search(statement):
                    where += GUARDED
                names.setdefault(name, set()).add(where)
    return names


def catalog_names(car: Path) -> set[str]:
    out = subprocess.run(["assetutil", "--info", str(car)], capture_output=True, text=True, check=False).stdout
    return {normalize(n) for n in CAR_NAME_RE.findall(out)}


def app_label(app: Path) -> str:
    try:
        with open(app / "Info.plist", "rb") as handle:
            return plistlib.load(handle).get("CFBundleShortVersionString", app.name)
    except OSError:
        return str(app)


def app_assets(app: Path) -> set[str]:
    names: set[str] = set()
    for car in (app / "Assets.car", app / "Frameworks/FBSharedFramework.framework/Assets.car"):
        if car.is_file():
            names |= catalog_names(car)
    return names


def resolve_apps(args: list[str], tmp: Path) -> list[Path]:
    if not args:
        return sorted(p for p in (ROOT / "packages").glob("Payload*/Instagram.app") if p.is_dir())
    apps = []
    for arg in args:
        path = Path(arg)
        if path.suffix == ".ipa":
            dest = tmp / path.stem
            with zipfile.ZipFile(path) as archive:
                members = [m for m in archive.namelist()
                           if re.match(r"Payload/[^/]+\.app/(Info\.plist|Assets\.car|Frameworks/FBSharedFramework\.framework/Assets\.car)$", m)]
                archive.extractall(dest, members)
            apps += list(dest.glob("Payload/*.app"))
        else:
            apps.append(path)
    return apps


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("apps", nargs="*", help="Instagram.app bundles or .ipa files (default: packages/Payload*)")
    parser.add_argument("--verbose", "-v", action="store_true", help="print the asset each name resolves to")
    parser.add_argument("--unused", action="store_true", help="also report map entries nothing references by literal")
    opts = parser.parse_args()

    overrides = parse_overrides()
    names = used_names(overrides)

    with tempfile.TemporaryDirectory() as tmp:
        apps = resolve_apps(opts.apps, Path(tmp))
        if not apps:
            print("no Instagram.app found; pass a bundle or .ipa", file=sys.stderr)
            return 2

        failed = False
        for app in apps:
            assets = app_assets(app)
            label = app_label(app)
            if not assets:
                print(f"IG {label}: no asset catalogs found at {app}", file=sys.stderr)
                failed = True
                continue

            missing, guarded, fallbacks = [], [], []
            for name in sorted(names):
                cands = candidates_for(name, overrides)
                hit = next((c for c in cands if normalize(c) in assets), None)
                explicit = explicit_candidates(name, overrides)
                if hit is None:
                    refs = names[name] - {"map"}
                    if name in KNOWN_HANDLED:
                        guarded.append(name)
                    elif refs and all(r.endswith(GUARDED) for r in refs):
                        guarded.append(name)
                    else:
                        missing.append(name)
                elif explicit and normalize(hit) not in {normalize(c) for c in explicit}:
                    fallbacks.append((name, hit))
                if opts.verbose and hit:
                    print(f"  IG {label}: {name} -> {hit}")

            print(f"IG {label}: {len(names) - len(missing) - len(guarded)}/{len(names)} icon names resolve")
            for name in missing:
                where = sorted(names[name])
                refs = [w for w in where if w != "map"]
                origin = ", ".join(refs[:3]) + (f" (+{len(refs) - 3})" if len(refs) > 3 else "") if refs else "override map only"
                print(f"  MISSING {name}  [{origin}]")
            for name in guarded:
                reason = KNOWN_HANDLED.get(name, "every call site has an SF Symbol fallback")
                print(f"  MISSING {name}  [covered: {reason}]")
            for name, hit in fallbacks:
                print(f"  note    {name} -> {hit} (heuristic, none of its explicit candidates exist)")
            failed |= bool(missing)

        if opts.unused:
            unused = sorted(n for n, where in names.items() if where == {"map"})
            print(f"\n{len(unused)} map entries with no literal reference (may be used via variables): {', '.join(unused)}")

    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
