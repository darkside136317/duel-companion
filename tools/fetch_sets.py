"""Collects into tools/set_facts.json what YAML Yugi does not know about sets:
the Asian-English products, and the release dates of the Japanese ones.

    python tools/fetch_sets.py --source FILE [--ygojson FILE] [--keep-ae]

--source is a copy of YAML Yugi's cards.json. Which cards an Asian-English
product holds, and when it came out, is from YGOResources: one small request
per product and one per part of it. --keep-ae skips those and keeps the last
answers. Rarities and older dates are from YGOJSON (MIT licence,
https://github.com/iconmaster5326/YGOJSON), which stopped in October 2025. Its
sets.json is 94 MB, so pass a copy with --ygojson. Without it, what was found
last time stays.

tools/build_codes.py puts the result into the app. The app itself looks for
products that are newer than that.
"""

import argparse
import concurrent.futures
import gzip
import json
import re
import time
import urllib.error
import urllib.request
from pathlib import Path

API = "https://db.ygoresources.com"
OUT = Path(__file__).parent / "set_facts.json"

# English names of the products, where the Japanese product has another name or
# there is none.
NAMES = {
    "BN01": "Bonus Pack: Awakened by the Primites",
    "CH01": "The Chronicles Deck: The Fallen & The Virtuous",
    "CH02": "The Chronicles Deck: Spirit Charmers",
    "DI01": "Duel-Ignition Deck: HERO",
    "DI02": "Duel-Ignition Deck: Swordsoul",
    "ES01": "Essential Selection 01",
    "ES02": "Essential Selection 02",
    "LAVD": "Legendary Arc-V Decks",
    "SDID": "Structure Deck: Illusion of the Dark Magicians",
    "SDRB": "Structure Deck: Rise of the Blue-Eyes",
    "SDSS": "Structure Deck: Salamangreat Sanctum",
    "SLF1": "Selection 5: Quarter Century Edition",
    "TFTV": "The Fallen & The Virtuous",
    "TH01": "Teaching Deck: Dragon x Fusion Summon",
    "TH02": "Teaching Deck: Spellcaster x Synchro Summon",
    "TH03": "Teaching Deck: Warrior x Xyz Summon",
    "TT02": "Tactical-Try Deck: Rescue-ACE / Exosister",
}

# YGOJSON's names for rarities, in the words of YAML Yugi.
RARITIES = {
    "common": "Common", "shortprint": "Short Print", "rare": "Rare",
    "super": "Super Rare", "ultra": "Ultra Rare", "secret": "Secret Rare",
    "ultimate": "Ultimate Rare", "ghost": "Ghost Rare",
    "collectors": "Collector's Rare", "prismaticsecret": "Prismatic Secret Rare",
    "extrasecret": "Extra Secret Rare", "25thsecret": "Quarter Century Secret Rare",
    "platinumsecret": "Platinum Secret Rare", "starlight": "Starlight Rare",
    "commonparallel": "Normal Parallel Rare", "superparallel": "Super Parallel Rare",
    "ultraparallel": "Ultra Parallel Rare", "secretparallel": "Secret Parallel Rare",
    "grandmaster": "Grand Master Rare", "gold": "Gold Rare",
}


def get(path, attempts=3):
    request = urllib.request.Request(
        API + path, headers={"User-Agent": "DuelCompanion/1.0", "Accept-Encoding": "gzip"}
    )
    for attempt in range(attempts):
        try:
            with urllib.request.urlopen(request, timeout=30) as response:
                body = response.read()
                if body[:2] == b"\x1f\x8b":
                    body = gzip.decompress(body)
                return json.loads(body), response.headers.get("X-Cache-Revision")
        except urllib.error.HTTPError as error:
            if error.code == 404:
                return None, None
            time.sleep(2 + attempt)
        except OSError:
            time.sleep(2 + attempt)
    raise SystemExit(f"No answer for {path}")


def part(prefix, number):
    """Cards of a product that came out together: "C12" -> "C", "301" -> "3"
    for tournament packs, whose volumes share one code."""
    letters = re.match(r"\D*", number).group(0)
    return number[0] if re.match(r"\d\dAT-", prefix) and not letters else letters


def fetch(prefix):
    """Cards by number, and the release dates by part."""
    cards, _ = get(f"/data/idx/printcode/{prefix}")
    time.sleep(0.3)
    if not cards:
        return prefix, None, None
    dates = {}
    for number, card in cards.items():
        if part(prefix, number) in dates:
            continue
        data, _ = get(f"/data/card/{card}")
        time.sleep(0.3)
        prints = (((data or {}).get("cardData") or {}).get("ae") or {}).get("prints") or []
        dates[part(prefix, number)] = next(
            (p.get("date") for p in prints if p.get("code") == f"{prefix[:-2]}AE{number}"), None
        )
    return prefix, cards, dates


def read(file):
    body = file.read_bytes()
    if body[:2] == b"\x1f\x8b":
        body = gzip.decompress(body)
    return json.loads(body)


def from_ygojson(products, listed):
    """Rarities by Asian-English product code and number, such as
    ["CR09-AE"]["S12"], products that are not [listed], and the dates of the
    Japanese and of the English ones by name."""
    found, named, old, dates, english = {}, {}, [], {}, {}
    for product in products:
        japanese = (product.get("locales") or {}).get("jp") or {}
        if japanese.get("date") and product["name"].get("en"):
            dates[product["name"]["en"]] = japanese["date"]
        american = (product.get("locales") or {}).get("na") or {}
        if american.get("date") and product["name"].get("en"):
            english[product["name"]["en"]] = american["date"]
        locale = (product.get("locales") or {}).get("ae")
        if not locale or not locale.get("prefix"):
            continue
        prefix = locale["prefix"]
        start, _, letters = prefix.partition("-AE")
        cards = {}
        for content in product.get("contents") or []:
            if "ae" not in (content.get("locales") or []):
                continue
            for card in content.get("cards") or []:
                rarity = RARITIES.get(card.get("rarity"))
                if card.get("suffix") and rarity:
                    known = cards.setdefault(letters + card["suffix"], [])
                    if rarity not in known:
                        known.append(rarity)
        if "-AE" in prefix:
            if not letters and len(cards) > 10:
                named[f"{start}-AE"] = {"code": start, "tag": "AE", "rarities": cards,
                                        "name": product["name"]["en"],
                                        "date": locale.get("date")}
            product_cards = found.setdefault(f"{start}-AE", {})
            for number, names in cards.items():
                known = product_cards.setdefault(number, [])
                known += [name for name in names if name not in known]
        elif prefix.endswith("-") and len(cards) > 10:
            # Before 2004, English cards for Asia had the codes of the TCG.
            old.append({"code": prefix[:-1], "name": product["name"]["en"],
                        "date": locale.get("date"), "rarities": cards})
    # YGOResources does not know some of the older ones.
    old += [p for code, p in named.items() if code not in listed]
    return found, old, dates, english


def japanese_sets(cards):
    """Konami ids and codes of the products in YAML Yugi, by name."""
    products = {}
    for card in cards:
        for entry in (card.get("sets") or {}).get("ja") or []:
            code = entry.get("set_number") or ""
            if entry.get("set_name") and "-" in code and card.get("konami_id"):
                products.setdefault(entry["set_name"], []).append((card["konami_id"], code))
    return products


def japanese_date(product):
    """Asks for the first card of the product that YGOResources knows."""
    name, cards = product
    for card, code in cards[:2]:
        data, _ = get(f"/data/card/{card}")
        time.sleep(0.3)
        prints = (((data or {}).get("cardData") or {}).get("ja") or {}).get("prints") or []
        for entry in prints:
            if entry.get("code") == code and entry.get("date"):
                return name, entry["date"]
    return name, None


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", type=Path, required=True, help="YAML Yugi's cards.json")
    parser.add_argument("--ygojson", type=Path, help="a copy of its sets.json")
    parser.add_argument("--keep-ae", action="store_true")
    parser.add_argument("--out", type=Path, default=OUT)
    args = parser.parse_args()

    before = json.loads(args.out.read_text("utf-8")) if args.out.exists() else {}
    found = {s["code"]: s["rarities"] for s in before.get("ae", [])}
    old = before.get("ae_old", [])
    dates = before.get("ja_dates", {})
    english = before.get("en_dates", {})
    sets = before.get("ae", [])
    revision = before.get("revision")
    with concurrent.futures.ThreadPoolExecutor(3) as pool:
        if not args.keep_ae:
            # Since revision 1, that is every product there is.
            manifest, revision = get("/manifest/1")
            prefixes = sorted(p for p in manifest["data"]["idx"]["printcode"]
                              if p.endswith("-AE"))
            sets = [{"code": prefix, "dates": parts, "cards": cards}
                    for prefix, cards, parts in pool.map(fetch, prefixes) if cards]
        if args.ygojson:
            found, old, known, english = from_ygojson(read(args.ygojson), {s["code"] for s in sets})
            dates = {**known, **dates}
        for product in sets:
            product["name"] = NAMES.get(product["code"][:-3])
            product["rarities"] = found.get(product["code"], {})
        source = read(args.source)
        products = japanese_sets(source)
        missing = [p for p in products.items() if p[0] not in dates]
        if args.keep_ae and dates:
            missing = []  # These were asked for last time.
        for name, date in pool.map(japanese_date, missing):
            if date:
                dates[name] = date
    data = {"revision": int(revision), "ae": sets, "ae_old": old,
            "ja_dates": {name: dates[name] for name in products if name in dates},
            "en_dates": {name: english[name] for name in sorted(
                {entry.get("set_name") for card in source
                 for entry in (card.get("sets") or {}).get("en") or []} & english.keys())}}
    args.out.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")), "utf-8")
    print(f"Wrote {len(sets)} products, {sum(len(s['cards']) for s in sets)} codes, "
          f"{len(old)} old products, dates of {len(data['ja_dates'])}/{len(products)} "
          f"Japanese ones, {len(missing)} of them asked for")


if __name__ == "__main__":
    main()
