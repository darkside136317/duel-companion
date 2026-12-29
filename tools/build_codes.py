"""Builds the two lists the app carries.

    python tools/build_codes.py [--source FILE] [--tcg-sets FILE] [--ae-list FILE]

assets/card_codes.json.gz: every set code a card was printed with, the kinds of
print, and the release dates of the sets.
assets/card_extras.json.gz: the order in which cards were revealed, and the
card pool and forbidden list of the Asian-English edition. It is small, as the
app needs it right at the start.

The codes come from YAML Yugi (https://github.com/DawnbrandBots/yaml-yugi),
which collects them from Yugipedia and Konami's card database. Its file is
about 25 MB, too much for a phone. What it lacks is in tools/set_facts.json;
run tools/fetch_sets.py first to renew that. Run both before building a new
version of the app.
"""

import argparse
import datetime
import gzip
import html
import json
import re
import statistics
import urllib.request
from pathlib import Path

URL = "https://dawnbrandbots.github.io/yaml-yugi/cards.json"
TCG_SETS = "https://db.ygoprodeck.com/api/v7/cardsets.php"
AE_LIST = ("https://dawnbrandbots.github.io/yaml-yugi-limit-regulation/"
           "ocg-ae/current.vector.json")
HERE = Path(__file__).parent
OUT = HERE.parent / "assets" / "card_codes.json.gz"
EXTRAS = HERE.parent / "assets" / "card_extras.json.gz"
MIN_CARDS = 10_000

# Language letters in a code, longest first. Codes without any are kept as is.
TCG = {"en": ["EN", "E", "A"], "de": ["DE", "D", "G"], "fr": ["FR", "F", "C"],
       "it": ["IT", "I"], "es": ["SP", "ES", "S"], "pt": ["PT", "P"]}
OCG = {"ja": ["JP", "JA"], "ko": ["KR", "KO", "K"], "zh-CN": ["SC"], "zh-TW": ["TC"]}

# Slips in the source.
RARITIES = {"UR": "Ultra Rare", "StR": "Starlight Rare"}

# From here on, Yugipedia pages were made one by one as cards were revealed.
FIRST_PAGE = 1_026_000


def read(source, url):
    if source:
        body = source.read_bytes()
    else:
        request = urllib.request.Request(
            url, headers={"User-Agent": "DuelCompanion/1.0", "Accept-Encoding": "gzip"}
        )
        with urllib.request.urlopen(request, timeout=900) as response:
            body = response.read()
    if body[:2] == b"\x1f\x8b":
        body = gzip.decompress(body)
    return json.loads(body)


def split(code, tags):
    """"YS17-EN041" -> ("YS17-", "EN", "041")."""
    dash = code.rfind("-") + 1
    if dash:
        for tag in tags:
            rest = code[dash + len(tag):]
            if code.startswith(tag, dash) and any(c.isdigit() for c in rest):
                return code[:dash], tag, rest
    return code, "", ""


class Names:
    """Texts by number, in the order they came up."""

    def __init__(self):
        self.numbers = {}

    def __call__(self, name):
        return self.numbers.setdefault(name, len(self.numbers)) if name else ""


def pack(found, set_index, rarity_index):
    """The printings of one region, joined by "|"."""
    return "|".join(
        f"{before};{','.join(tags)};{after};{set_index(name)};"
        + ".".join(str(rarity_index(rarity)) for rarity in rarities)
        for (before, after), (tags, name, rarities) in found.items()
    )


def prints(card, languages_of):
    sets = card.get("sets") or {}
    found = {}
    for language, tags in languages_of.items():
        for entry in sets.get(language) or []:
            code = (entry.get("set_number") or "").strip()
            if not code or ";" in code or "|" in code or "," in code:
                continue
            before, tag, after = split(code, tags)
            # The first language's name for the product stays, as do its rarities.
            known = found.setdefault(
                (before, after),
                ([], entry.get("set_name"),
                 [RARITIES.get(r, r) for r in entry.get("rarities") or [] if r]),
            )
            if tag not in known[0]:
                known[0].append(tag)
    return found


def old_number(code):
    """"LOB-EN001" and "LOB-001" -> ("LOB", "001")."""
    match = re.match(r"^([A-Z0-9]+)-(?:EN|E|A)?(\d+)$", code)
    return match.groups() if match else None


class AsianEnglish:
    """The products of facts["ae"], turned around into printings by card."""

    def __init__(self, facts, cards):
        names, english = {}, {}
        for card in cards:
            for language in ("en", "ja"):
                for entry in (card.get("sets") or {}).get(language) or []:
                    code, name = entry.get("set_number") or "", entry.get("set_name") or ""
                    if name and " +1 " not in name:
                        counts = names.setdefault(code.split("-")[0], {})
                        counts[name] = counts.get(name, 0) + 1
                    if language == "en" and old_number(code):
                        english.setdefault(old_number(code), card.get("konami_id"))
        self.found, self.dates, self.first = {}, {}, {}
        for product in facts.get("ae", []):
            start = product["code"][:-2]
            code = start[:-1]
            name = product.get("name") or max(
                names.get(code, {}).items(), key=lambda n: n[1], default=(None,))[0]
            booster = re.match(r"^CR(\d\d)$", code)
            if booster:
                name = f"Creation Pack {booster[1]}"
            for number, card in product["cards"].items():
                part = re.match(r"\D*", number).group(0)
                own, day = name, product["dates"].get(part)
                tournament = re.match(r"^(\d\d)AT$", code)
                if tournament and not part:
                    own = f"Tournament Pack 20{tournament[1]} Vol.{number[0]}"
                    day = product["dates"].get(number[0])
                rarities = product.get("rarities", {}).get(number, [])
                self.add(card, start, "AE", number, own, rarities, code, day)
        # The same cards as in the TCG, under the same codes.
        for product in facts.get("ae_old", []):
            for number, rarities in product["rarities"].items():
                card = english.get((product["code"], number))
                if card:
                    tag = product.get("tag", "")
                    before = f"{product['code']}-"
                    self.add(card, before if tag else before + number, tag,
                             number if tag else "", product["name"],
                             rarities, product["code"], product["date"])

    def add(self, card, before, tag, after, name, rarities, code, day):
        self.found.setdefault(card, {})[(before, after)] = ([tag], name, rarities)
        if day:
            self.dates[f"ae|{code}|{name or ''}"] = day
        self.first[card] = min(day or "", self.first.get(card, day or "")) or day or ""


def set_dates(cards, facts, tcg_sets):
    """Release dates by "region|name", of the sets that are in [cards]."""
    tcg = facts.get("en_dates", {}) | {
        html.unescape(s["set_name"]): s["tcg_date"] for s in tcg_sets if s.get("tcg_date")}
    dates = {}
    # Names differ here and there, so the code alone also counts where it can.
    by_code = {}
    for s in tcg_sets:
        by_code.setdefault(s["set_code"], []).append(s.get("tcg_date"))
    for code, days in by_code.items():
        if len(days) == 1 and days[0]:
            dates[f"tcg|{code}|"] = days[0]
    for card in cards:
        for language, region, known in (("en", "tcg", tcg), ("ja", "ocg", facts["ja_dates"])):
            for entry in (card.get("sets") or {}).get(language) or []:
                name = entry.get("set_name")
                if known.get(name):
                    dates[f"{region}|{name}"] = known[name]
    return dates


def older_sets(cards, dates, made):
    """Japanese products that are out for a month, such as "PASO-JP". The app
    need not read them again when something about them changes."""
    before = (datetime.date.fromisoformat(made) - datetime.timedelta(days=30)).isoformat()
    latest = {}
    for card in cards:
        for entry in (card.get("sets") or {}).get("ja") or []:
            match = re.match(r"^([A-Z0-9]+-JP)", entry.get("set_number") or "")
            if match:
                date = dates.get(f"ocg|{entry.get('set_name')}", "")
                latest[match[1]] = max(date or "9999", latest.get(match[1], ""))
    return sorted(start for start, date in latest.items() if date < before)


def reveals(cards, dates, made):
    """Pages that tell when a card was revealed, and the latest day for them."""
    recent = []
    for card in cards:
        page = card.get("yugipedia_page_id") or 0
        if page < FIRST_PAGE:
            continue
        days = [dates.get(f"{region}|{entry.get('set_name')}")
                for language, region in (("en", "tcg"), ("ja", "ocg"))
                for entry in (card.get("sets") or {}).get(language) or []]
        recent.append((page, min((d for d in days if d), default=None), card))
    recent.sort(key=lambda r: r[0])

    # A few pages were made long after the card came out.
    number = {r[0]: datetime.date.fromisoformat(r[1]).toordinal() for r in recent if r[1]}
    kept = []
    for i, (page, day, card) in enumerate(recent):
        near = [number[r[0]] for r in recent[max(0, i - 20):i + 21] if r[0] in number]
        if day and near and number[page] < statistics.median(near) - 120:
            continue
        kept.append((page, day, card))

    # A card came out after its reveal, and later pages were revealed later.
    latest, days = made, []
    for page, day, _ in reversed(kept):
        latest = min(latest, day or latest)
        if not days or days[-1][1] != latest:
            days.append([page, latest])
    pages = {str(card["konami_id"]): page for page, _, card in kept if card.get("konami_id")}
    # Cards that are not out yet are only known by name.
    names = {card["name"]["en"]: page for page, _, card in kept
             if not card.get("konami_id") and card["name"].get("en")}
    return pages, names, days[::-1]


def write(path, data):
    body = json.dumps(data, ensure_ascii=False, separators=(",", ":")).encode()
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(gzip.compress(body, 9, mtime=0))
    return f"{path.name}: {path.stat().st_size / 1e6:.2f} MB"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", type=Path, help="use this file, not the network")
    parser.add_argument("--tcg-sets", type=Path, help="the same for the TCG's sets")
    parser.add_argument("--ae-list", type=Path, help="the same for the forbidden list")
    parser.add_argument("--facts", type=Path, default=HERE / "set_facts.json")
    parser.add_argument("--out", type=Path, default=OUT)
    parser.add_argument("--extras", type=Path, default=EXTRAS)
    parser.add_argument("--min-cards", type=int, default=MIN_CARDS)
    parser.add_argument("--made", default=datetime.date.today().isoformat(),
                        help="day of the list; the app asks for newer cards itself")
    args = parser.parse_args()

    cards = read(args.source, URL)
    facts = json.loads(args.facts.read_text("utf-8"))
    dates = set_dates(cards, facts, read(args.tcg_sets, TCG_SETS))
    asian = AsianEnglish(facts, cards)
    set_index, rarity_index = Names(), Names()
    by_konami_id, by_passcode = {}, {}
    for card in cards:
        konami_id = card.get("konami_id")
        regions = [pack(found, set_index, rarity_index) for found in (
            prints(card, TCG), prints(card, OCG), asian.found.get(konami_id, {}))]
        if not any(regions):
            continue
        if konami_id:
            by_konami_id[konami_id] = regions
        elif card.get("password"):
            by_passcode[card["password"]] = regions

    count = len(by_konami_id) + len(by_passcode)
    if count < args.min_cards:
        raise SystemExit(f"Only {count} cards with codes, not writing")
    codes = write(args.out, {
        "made": args.made, "sets": list(set_index.numbers),
        "rarities": list(rarity_index.numbers), "dates": {**dates, **asian.dates},
        "konami": by_konami_id, "passcode": by_passcode,
    })

    pages, names, days = reveals(cards, dates, args.made)
    pool = {}
    for card, day in asian.first.items():
        pool.setdefault(day, []).append(card)
    ae_list = read(args.ae_list, AE_LIST)
    extras = write(args.extras, {
        "made": args.made, "pages": pages, "names": names, "days": days,
        "ae": {"revision": facts["revision"], "pool": dict(sorted(pool.items())),
               "date": ae_list["date"], "list": ae_list["regulation"]},
        "known": older_sets(cards, dates, args.made),
    })
    print(f"Wrote codes of {count} cards, {len(set_index.numbers)} sets, "
          f"{len(asian.found)} Asian-English cards, {len(pages) + len(names)} pages. {codes}, {extras}")


if __name__ == "__main__":
    main()
