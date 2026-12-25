#!/usr/bin/env python3
"""Generate Buffsmith's bag item lists from the game's own data.

Buffsmith used to sort bag items by English item types, names and tooltips, so
other languages got almost nothing on the bar. This sorts every consumable at
build time instead, from the game's English data and what each use spell does,
and writes one Lua file per client keyed by item and spell ID. That works in
any language. Features/Inventory.lua checks the list first, and falls back to
item class IDs and English text for items newer than the list.

    tools/gen_consumables.py            # latest builds, writes Data/ConsumableItems_*.lua
    tools/gen_consumables.py --check    # exit 1 if the lists are out of date

Run it before a release. Downloads are shared with HammerCore's spell_check.py.
"""

from __future__ import annotations

import argparse
import csv
import json
import re
import sys
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT.parent / "HammerCore" / "tools"))
import spell_check  # noqa: E402  (shared downloads and cache)

spell_check.TABLES = ("Item", "ItemSparse", "ItemEffect", "ItemXItemEffect", "Spell", "SpellEffect", "SpellMisc",
                      "SpellDuration")
TARGETS = {"retail": ("Retail", "Mainline"), "forever": ("Forever", "Camelot")}
CONSUMABLE = 0
POTION, ELIXIR, FLASK, SCROLL, FOOD = 1, 2, 3, 4, 5
EFFECT_APPLY_AURA, EFFECT_TEMPORARY_ENCHANT = 6, 54
MINUTE = 60_000
LONG = 10 * MINUTE  # a potion lasting this long is a buff to keep up, not a combat potion
ORDER = ("food", "scroll", "flask", "other", "weapon", "none")
# Fewer than this is a broken download, not a real change.
MINIMUM = {"food": 80, "scroll": 30, "flask": 5, "other": 60, "weapon": 15}
POISON_NAME = re.compile(r"^[a-z-]+ poison[\sivx\d]*$")
STONES = ("whetstone", "weightstone", "sharpening stone")

csv.field_size_limit(10**9)


def number(value) -> int:
    try:
        return int(value)
    except (TypeError, ValueError):
        return 0


class Items:
    def __init__(self, folder: Path) -> None:
        def read(table):
            with (folder / f"{table}.csv").open(newline="", encoding="utf-8") as handle:
                yield from csv.DictReader(handle)

        self.names = {number(r["ID"]): r["Display_lang"].strip() for r in read("ItemSparse") if r["Display_lang"].strip()}
        self.kinds = {number(r["ID"]): number(r["SubclassID"]) for r in read("Item")
                      if number(r["ClassID"]) == CONSUMABLE and number(r["ID"]) in self.names}
        used = {number(r["ID"]): number(r["SpellID"]) for r in read("ItemEffect") if number(r["TriggerType"]) == 0}
        self.spells: dict[int, list[int]] = defaultdict(list)
        for row in read("ItemXItemEffect"):
            spell = used.get(number(row["ItemEffectID"]))
            if spell and number(row["ItemID"]) in self.kinds:
                self.spells[number(row["ItemID"])].append(spell)
        lengths = {number(r["ID"]): number(r["Duration"]) for r in read("SpellDuration")}
        self.durations = {number(r["SpellID"]): lengths.get(number(r["DurationIndex"]), 0) for r in read("SpellMisc")}
        self.descriptions = {number(r["ID"]): r["Description_lang"] or "" for r in read("Spell")}
        self.effects: dict[int, set[int]] = defaultdict(set)
        for row in read("SpellEffect"):
            self.effects[number(row["SpellID"])].add(number(row["Effect"]))

    def text(self, spell: int, depth: int = 0) -> str:
        """The use line in lower case, with its durations filled in as the client would."""
        def described(match):
            return self.text(number(match[1]), depth + 1) if depth < 3 else ""

        def lasts(match):
            length = self.durations.get(number(match[1]) or spell, 0)
            return f"{length / MINUTE:g} min" if length >= MINUTE else f"{length / 1000:g} sec"
        text = re.sub(r"\$@spell(?:desc|tooltip|aura)(\d+)", described, self.descriptions.get(spell, ""))
        return re.sub(r"\$(\d*)[dD]\d?(?![a-zA-Z])", lasts, text).lower()

    def poison(self, item: int) -> bool:
        """A coating for a weapon: named like one, and it enchants or says it coats."""
        return (self.kinds[item] not in (POTION, ELIXIR, FOOD) and bool(POISON_NAME.match(self.names[item].lower()))
                and any(EFFECT_TEMPORARY_ENCHANT in self.effects[s] or "coat" in self.text(s) for s in self.spells[item]))

    def sort(self, item: int) -> str | None:
        """The item's category, "none" to keep it off the bar, or None when the addon should decide."""
        name, kind, spells = self.names[item].lower(), self.kinds[item], self.spells[item]
        if not spells:
            return None
        texts = [self.text(spell) for spell in spells]
        minutes = [t for t in texts if re.search(r"\d\s*(min|hour)", t)]
        buff = any("increase" in t for t in minutes)
        if kind == POTION:
            lasting = max(self.durations.get(spell, 0) for spell in spells) >= LONG
            return "other" if buff and lasting else "none"
        if self.poison(item):
            return "weapon"
        if kind == FOOD:
            if any("well fed" in t for t in texts):
                return "food"
            return "other" if buff else None
        if kind == SCROLL or name.startswith("scroll"):
            return "scroll"
        if kind == FLASK or name.startswith("flask"):
            return "flask"
        if any(stone in name for stone in STONES):
            return "weapon"
        enchants = any(EFFECT_TEMPORARY_ENCHANT in self.effects[spell] for spell in spells)
        if enchants and re.search(r"\boil\b", name):
            return "weapon"
        if kind == ELIXIR:
            # Water breathing, detection and other tricks aren't worth a reminder.
            return "other" if any(re.search(r"increase|regenerate|gain", t) for t in minutes) else "none"
        lasts = max(self.durations.get(spell, 0) for spell in spells)
        meal = any("seated" in t for t in texts)  # its own spell only lasts while you sit
        if buff and not meal and 0 < lasts < MINUTE:
            return "none"  # drums: a short burst whose lockout is in minutes
        if buff:
            return "other"
        # Things the English fallback would get wrong: "oil" in a name, or a
        # cooldown in minutes on a buff that lasts seconds.
        settled = not any("$@" in t or "$<" in t for t in texts)
        short = any("increase" in t and re.search(r"\d\s*sec", t) for t in texts)
        return "none" if settled and ("oil" in name or short) else None


def collect(items: Items) -> tuple[dict, list, list, list]:
    sorted_items = {item: category for item in items.kinds if (category := items.sort(item))}
    poisons = [i for i, c in sorted_items.items() if c == "weapon" and items.poison(i)]
    fishing = [i for i, c in sorted_items.items()
               if c in ("other", "weapon") and any("fishing" in items.text(s) for s in items.spells[i])]
    flasks = {s for i, c in sorted_items.items() if c == "flask" for s in items.spells[i]
              if EFFECT_APPLY_AURA in items.effects[s] and items.durations.get(s, 0) >= LONG}
    return sorted_items, sorted(poisons), sorted(fishing), sorted(flasks)


def rows(values) -> list[str]:
    values = [str(v) for v in values]
    return ["    " + ", ".join(values[i:i + 14]) + "," for i in range(0, len(values), 14)]


def render(label: str, target: str, build: str, found: tuple) -> str:
    sorted_items, poisons, fishing, flasks = found
    lines = [
        f"-- Generated by tools/gen_consumables.py from {label} build {build}. Do not edit by hand.",
        "-- Sorted by item ID, so it works in every language.",
        "local _, ns = ...",
        f'if ns.TARGET ~= "{target}" then return end',
        "",
        "local function add(category, ids)",
        "    for _, id in ipairs(ids) do ns.CONSUMABLE_ITEMS[id] = category end",
        "end",
        "local function set(ids)",
        "    local found = {}",
        "    for _, id in ipairs(ids) do found[id] = true end",
        "    return found",
        "end",
        "",
    ]
    for category in ORDER:
        if category == "none":
            lines.append("-- Known, and kept off the bar.")
        value = "false" if category == "none" else f'"{category}"'
        lines += [f"add({value}, {{", *rows(sorted(i for i, c in sorted_items.items() if c == category)), "})"]
    lines += ["", "ns.POISON_ITEMS = set({", *rows(poisons), "})", "ns.FISHING_ITEMS = set({", *rows(fishing), "})",
              "-- The buffs flasks and phials put up.", "ns.FLASK_AURAS = set({", *rows(flasks), "})", ""]
    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--check", action="store_true", help="fail if a list would change")
    parser.add_argument("--names", action="store_true", help="also print every item's name and category")
    args = parser.parse_args()

    builds = json.loads(spell_check.fetch(f"{spell_check.SITE}/api/builds"))
    outputs = []
    for client, (label, target) in TARGETS.items():
        folder, build = spell_check.tables(client, builds)
        items = Items(folder)
        found = collect(items)
        counts = Counter(found[0].values())
        short = [c for c, least in MINIMUM.items() if counts[c] < least and not (client == "retail" and c == "weapon")]
        if short:
            raise SystemExit(f"{label} {build} has too few items for {', '.join(short)}; refusing to write anything")
        print(f"{label} {build}: " + ", ".join(f"{c} {counts[c]}" for c in ORDER)
              + f"; poisons {len(found[1])}, fishing {len(found[2])}, flask buffs {len(found[3])}")
        if args.names:
            for item, category in sorted(found[0].items(), key=lambda pair: (ORDER.index(pair[1]), pair[0])):
                print(f"  {category:7}{item:>8}  {items.names[item]}")
        outputs.append((ROOT / "Data" / f"ConsumableItems_{label}.lua", render(label, target, build, found)))
    if args.check:
        # The build in the first line changes with every patch; compare the lists.
        stale = [path.name for path, text in outputs
                 if not path.is_file() or path.read_text().split("\n", 1)[-1] != text.split("\n", 1)[-1]]
        for name in stale:
            print(f"{name} is out of date")
        return 1 if stale else 0
    for path, text in outputs:
        path.write_text(text)
    return 0


if __name__ == "__main__":
    sys.exit(main())
