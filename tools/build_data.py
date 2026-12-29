"""Builds the compact card file the app downloads.

    python tools/build_data.py OUT_DIR [--current VERSION] [--source FILE]

Writes OUT_DIR/cards.json.gz and OUT_DIR/version.json. With --current, does
nothing when YGOPRODeck still has that version. The card format must match
slimFromApi in lib/models/card.dart; test/build_data_test.dart checks that.
"""

import argparse
import gzip
import html
import json
import re
import urllib.request
from pathlib import Path

API = "https://db.ygoprodeck.com/api/v7"
BAN_LIMITS = {"Forbidden": 0, "Banned": 0, "Limited": 1, "Semi-Limited": 2}
MIN_CARDS = 10_000
SCHEMA = 4  # slimSchema in lib/models/card.dart


def fetch(path):
    request = urllib.request.Request(
        f"{API}/{path}",
        headers={"User-Agent": "DuelCompanion/1.0", "Accept-Encoding": "gzip"},
    )
    with urllib.request.urlopen(request, timeout=120) as response:
        body = response.read()
        if response.headers.get("Content-Encoding") == "gzip":
            body = gzip.decompress(body)
    return json.loads(body)


def rarity_table():
    """The names in lib/logic/rarities.dart, by their lower case."""
    source = Path(__file__).parent.parent / "lib" / "logic" / "rarities.dart"
    text = source.read_text(encoding="utf-8")
    names = re.findall(r"""^  (?:'([^']+)'|"([^"]+)"): '[^']+',$""",
                       text.split("};")[0], re.M)
    known = {(a or b).lower(): a or b for a, b in names}
    aliases = re.findall(r"""^  '([a-z ]+)': (?:'([^']+)'|"([^"]+)"),$""",
                         text.split("_byLowerCase = {")[1].split("};")[0], re.M)
    return known | {alias: a or b for alias, a, b in aliases}


RARITIES = rarity_table()


def clean_rarity(name):
    """The same as cleanRarity in the app."""
    name = (name or "").strip()
    return RARITIES.get(name.lower()) or (name if name.endswith(" Rare") else None)


def set_codes(sets):
    """"YS17-EN041=Ultra_Rare,Secret_Rare", joined by spaces."""
    codes = {}
    for entry in sets:
        rarity = clean_rarity(entry.get("set_rarity"))
        codes.setdefault(entry["set_code"], {}).update({rarity: 1} if rarity else {})
    return " ".join(
        f"{code}={','.join(rarities).replace(' ', '_')}" if rarities else code
        for code, rarities in codes.items()
    )


def slim(card):
    misc = (card.get("misc_info") or [{}])[0]
    formats = misc.get("formats") or []
    sets = card.get("card_sets") or []
    ban = card.get("banlist_info") or {}
    name = card["name"]
    is_link = card["frameType"] == "link"
    real = name != "???"
    treated_as = misc.get("treated_as")
    temporary = misc.get("beta_id") or 0
    out = {
        "id": card["id"],
        "n": name,
        "t": card.get("humanReadableCardType") or card.get("type"),
        "f": card["frameType"],
        "d": (card.get("desc") or "").replace("\r\n", "\n").strip(),
        "r": card.get("race"),
        "at": card.get("attribute"),
        "ar": card.get("archetype"),
        "a": card.get("atk"),
        "df": None if is_link else card.get("def"),
        "l": None if is_link else card.get("level"),
        "s": card.get("scale"),
        "lk": card.get("linkval"),
        "lm": card.get("linkmarkers"),
        "bt": BAN_LIMITS.get(ban.get("ban_tcg")),
        "bo": BAN_LIMITS.get(ban.get("ban_ocg")),
        "tcg": 1 if real and "TCG" in formats else None,
        "ocg": 1 if real and "OCG" in formats else None,
        "td": misc.get("tcg_date"),
        "od": misc.get("ocg_date"),
        "k": misc.get("konami_id"),
        "ta": treated_as if treated_as != name else None,
        "im": [i["id"] for i in card.get("card_images", []) if i["id"] != card["id"]]
        or None,
        "c": set_codes(sets) or None,
        "b": temporary if temporary > 99_999_999 and temporary != card["id"] else None,
    }
    return {key: value for key, value in out.items() if value is not None}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("out", type=Path)
    parser.add_argument("--current", default="")
    parser.add_argument("--source", type=Path, help="use this file, not the API")
    args = parser.parse_args()

    if args.source:
        version, updated = "local", None
        raw = json.loads(args.source.read_text(encoding="utf-8"))["data"]
    else:
        latest = fetch("checkDBVer.php")[0]
        version = str(latest["database_version"])
        updated = latest.get("last_update")
        if version == args.current:
            print(f"Already at version {version}")
            return
        # Their servers keep copies for half an hour. A limit that differs for
        # each version, and is above the number of cards, skips older copies.
        digits = "".join(c for c in version if c.isdigit()) or "0"
        limit = 1_000_000 + int(digits) % 1_000_000
        raw = fetch(f"cardinfo.php?misc=yes&num={limit}&offset=0")["data"]
        if len(raw) < MIN_CARDS:
            raise SystemExit(f"Only {len(raw)} cards received, not publishing")

    data = {
        "schema": SCHEMA,
        "version": version,
        "updated": updated,
        "sets": {
            s["set_code"].split("-")[0]: html.unescape(s["set_name"])
            for card in raw
            for s in card.get("card_sets") or []
        },
        "cards": [slim(card) for card in raw],
    }
    body = json.dumps(data, ensure_ascii=False, separators=(",", ":")).encode()
    args.out.mkdir(parents=True, exist_ok=True)
    (args.out / "cards.json.gz").write_bytes(gzip.compress(body, 9, mtime=0))
    (args.out / "version.json").write_text(json.dumps({"version": version}))
    print(f"Wrote {len(raw)} cards, version {version}")


if __name__ == "__main__":
    main()
