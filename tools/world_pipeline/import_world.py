#!/usr/bin/env python3
"""Offline CSV -> world_db.json importer. Uses only Python's standard library."""
from __future__ import annotations

import argparse
import csv
import hashlib
import json
import random
import re
from datetime import date, datetime, timezone
from pathlib import Path

HERE = Path(__file__).resolve().parent
ALIASES = {
    "name": ("longName", "name", "player_name"), "first": ("firstName", "first_name"),
    "last": ("lastName", "last_name"), "common": ("commonName", "known_as"),
    "id": ("id", "player_id", "sofifa_id"), "age": ("age",), "birth": ("birthdate", "dob"),
    "club": ("team", "club", "club_name"), "league": ("leagueName", "league", "league_name"),
    "nation": ("nationality", "nation", "country"), "position": ("position", "player_positions"),
    "height": ("height", "height_cm"), "weight": ("weight", "weight_kg"),
    "foot": ("preferredFoot", "preferred_foot", "foot"), "overall": ("overallRating", "overall", "OVR"),
    "potential": ("potential", "Potential"), "wage": ("wage_eur", "wage", "weekly_wage_eur"),
    "value": ("value_eur", "value", "market_value_eur"), "traits": ("traits", "playStyles", "playstyles")
}
RATING_COLUMNS = ("pac", "sho", "pas", "dri", "def", "phy", "acceleration", "sprintSpeed", "finishing", "shotPower", "longShots", "volleys", "penalties", "positioning", "shortPassing", "longPassing", "curve", "freeKickAccuracy", "crossing", "vision", "dribbling", "ballControl", "agility", "balance", "reactions", "composure", "interceptions", "defensiveAwareness", "standingTackle", "slidingTackle", "headingAccuracy", "aggression", "jumping", "stamina", "strength", "gkDiving", "gkHandling", "gkKicking", "gkPositioning", "gkReflexes")


def slug(value: str) -> str:
    s = re.sub(r"[^a-z0-9]+", "-", value.lower()).strip("-")
    return s or "unknown"


def find(row: dict, key: str):
    for name in ALIASES[key]:
        if row.get(name) not in (None, ""):
            return row[name]
    return None


def num(value, integer=True):
    if value in (None, "", "-", "N/A"):
        return None
    try:
        n = float(str(value).replace(",", "").replace("€", "").strip())
        return int(n) if integer else n
    except (ValueError, TypeError):
        return None


def age_from(row, as_of: date):
    age = num(find(row, "age"))
    if age is not None:
        return age
    raw = find(row, "birth")
    if raw:
        for fmt in ("%Y-%m-%d", "%m/%d/%Y %I:%M:%S %p", "%m/%d/%Y"):
            try:
                born = datetime.strptime(raw, fmt).date()
                return as_of.year - born.year - ((as_of.month, as_of.day) < (born.month, born.day))
            except ValueError:
                pass
    return None


def stable_noise(seed: int, player_id: str, channel: str, spread: int = 4) -> int:
    digest = hashlib.sha256(f"{seed}:{player_id}:{channel}".encode()).digest()
    return random.Random(int.from_bytes(digest[:8], "big")).randint(-spread, spread)


def clamp(n, lo=0, hi=99):
    return max(lo, min(hi, int(round(n))))


def derive_traits(player_id, age, overall, ratings, raw_traits, seed, nationality="", position=""):
    stamina = ratings.get("stamina") or 50
    strength = ratings.get("strength") or 50
    age = age or 20
    natural = clamp(50 + .35 * (stamina - 50) + .20 * (strength - 50) - max(0, age - 27) * .8 + stable_noise(seed, player_id, "natural", 3))
    injury = clamp(50 + .30 * (natural - 50) + .10 * (strength - 50) - max(0, age - 30) + stable_noise(seed, player_id, "injury", 4))
    tags = str(raw_traits or "").lower()
    rep = (overall or 50) - 50
    professional = clamp(52 + rep * .12 - max(0, age - 30) * .2 + stable_noise(seed, player_id, "professional"))
    context = f"{nationality}:{position}"
    team = clamp(52 + (5 if "leadership" in tags else 0) - (7 if "selfish" in tags else 0) + stable_noise(seed, player_id + context, "team"))
    mentality = clamp(50 + rep * .10 + (5 if "leadership" in tags else 0) - (5 if "temper" in tags else 0) + stable_noise(seed, player_id + context, "mentality"))
    ambition = clamp(50 + rep * .22 + max(0, 23 - age) * .3 + stable_noise(seed, player_id + context, "ambition"))
    injury_prone = "injury prone" in tags or "injuryprone" in tags
    return {"natural_fitness": natural, "injury_resistance": clamp(injury - (12 if injury_prone else 0)), "professionalism": professional, "team_orientation": team, "match_mentality": mentality, "ambition": ambition, "derivation_version": 1}


def read_csvs(paths):
    rows = {}
    for path in paths:
        with path.open("r", encoding="utf-8-sig", newline="") as stream:
            for row in csv.DictReader(stream):
                pid = str(find(row, "id") or "").strip()
                if pid:
                    rows.setdefault(pid, {}).update(row)
    return list(rows.values())


def load_json(path, default):
    return json.loads(path.read_text(encoding="utf-8")) if path and path.exists() else default


def import_world(csv_paths, output: Path, rules_path: Path, seed_path: Path | None, seed: int, as_of: date, include_unconfigured=False):
    rules = load_json(rules_path, {})
    seed_data = load_json(seed_path, {})
    rows = read_csvs(csv_paths)
    league_by_name = {}
    league_by_id = {}
    country_for_league = {}
    seed_club_by_name = {x["name"].casefold(): x for x in seed_data.get("clubs", []) if x.get("name")}
    player_rows, clubs_by_id, youth_by_club = [], {}, {}
    for country, cdata in rules.get("countries", {}).items():
        for league in cdata.get("leagues", []):
            league_by_name[league["name"].casefold()] = league
            league_by_id[league["id"]] = league
            country_for_league[league["id"]] = country
    configured_league_ids = set(league_by_id) | {x.get("league_id") for x in seed_data.get("clubs", [])}

    # Optional authoritative master data supplements CSV-derived teams (e.g. clubs with no players in the dataset).
    for item in seed_data.get("clubs", []):
        if league_by_id.get(item.get("league_id"), {}).get("virtual_clubs"):
            continue
        club_id = item.get("club_id") or slug(item.get("name", ""))
        clubs_by_id[club_id] = {"club_id": club_id, "name": item["name"], "country": item["country"], "league_id": item["league_id"], "tier": league_by_id.get(item["league_id"], {}).get("tier"), "parent_club_id": item.get("parent_club_id"), "is_reserve_team": bool(item.get("is_reserve_team", False)), "max_tier": item.get("max_tier"), "academy_rating": int(item.get("academy_rating", 50)), "primary_color": item.get("primary_color", "#2f5da8"), "secondary_color": item.get("secondary_color", "#ffffff"), "tactics": item.get("tactics", {})}

    league_aliases = {"laliga ea sports": "laliga", "la liga": "laliga", "ligue 1 mcdonald's": "ligue 1", "serie a enilive": "serie a", "bundesliga": "bundesliga"}

    for row in rows:
        raw_club = str(find(row, "club") or "").strip()
        raw_league = str(find(row, "league") or "").strip()
        seeded_club = seed_club_by_name.get(raw_club.casefold())
        canonical = league_aliases.get(raw_league.casefold(), raw_league).casefold()
        league = league_by_name.get(canonical)
        if seeded_club:
            league_id = seeded_club["league_id"]
            country = seeded_club["country"]
            league = league_by_id.get(league_id, {"id": league_id, "name": league_id, "tier": seeded_club.get("tier")})
        elif league is None:
            # Unknown or licensed league IDs stay explicit and are not silently mapped to another country.
            league_id = slug(raw_league) if raw_league else "unassigned-league"
            if not include_unconfigured and league_id not in configured_league_ids:
                continue
            league = {"id": league_id, "name": raw_league or "Unassigned", "tier": None, "teams": None}
            country = str(find(row, "nation") or "Unknown")
        else:
            league_id = league["id"]
            country = country_for_league[league_id]
        if league.get("virtual_clubs"):
            continue
        club_id = ((seeded_club.get("club_id") or slug(raw_club)) if seeded_club else slug(raw_club)) if raw_club else None
        if club_id:
            entry = clubs_by_id.setdefault(club_id, {"club_id": club_id, "name": raw_club, "country": country, "league_id": league_id, "tier": league.get("tier"), "parent_club_id": None, "is_reserve_team": bool(re.search(r"\b(B|II|U23|Atl[eé]tic|Castilla|Jong)\b", raw_club, re.I)), "academy_rating": 50, "primary_color": "#2f5da8", "secondary_color": "#ffffff", "tactics": {}})
            if entry["league_id"] != league_id:
                # Collision when source names a club across multiple seasons: retain deterministic first record.
                entry.setdefault("alternate_leagues", []).append(league_id)

        pid = str(find(row, "id"))
        first, last, common = find(row, "first"), find(row, "last"), find(row, "common")
        name = str(common or " ".join(x for x in (first, last) if x) or pid).strip()
        ratings = {col: num(row.get(col)) for col in RATING_COLUMNS if row.get(col) not in (None, "")}
        overall, age = num(find(row, "overall")), age_from(row, as_of)
        potential = num(find(row, "potential"))
        foot = find(row, "foot")
        foot = {"1": "left", "2": "right", "3": "both"}.get(str(foot), foot)
        player = {
            "player_id": pid, "name": name, "nationality": find(row, "nation"), "age": age,
            "birthdate": find(row, "birth"), "club_id": club_id, "league_id": league_id,
            "position": find(row, "position"), "height_cm": num(find(row, "height")), "weight_kg": num(find(row, "weight")),
            "preferred_foot": foot, "overall": overall, "potential": potential,
            "weekly_wage_eur": num(find(row, "wage"), False), "market_value_eur": num(find(row, "value"), False),
            "ratings": ratings, "playstyles": str(find(row, "traits") or "").split(",") if find(row, "traits") else [],
            "career_traits": derive_traits(pid, age, overall, ratings, find(row, "traits"), seed, find(row, "nation") or "", find(row, "position") or ""),
            "raw_source": dict(row), "assets": {"crest": f"crests/{club_id}.png" if club_id else None, "face": f"faces/{pid}.png"}
        }
        player_rows.append(player)
        if club_id and age is not None and age <= 21:
            youth_by_club.setdefault(club_id, []).append(pid)

    # Third-tier divisions are deliberately fictionalized: retain no CSV clubs from those
    # competitions and fill a stable league-sized roster with generated club identities.
    for country, cdata in rules.get("countries", {}).items():
        for league in cdata.get("leagues", []):
            if not league.get("virtual_clubs"):
                continue
            league_id = league["id"]
            existing = [c for c in clubs_by_id.values() if c["league_id"] == league_id]
            target_count = int(league.get("teams", 0))
            for index in range(len(existing) + 1, target_count + 1):
                name = f"{country} Virtual Club {index:02d}"
                club_id = f"{league_id}-virtual-{index:02d}"
                rng = random.Random(f"{seed}:{club_id}:club")
                colors = ["#245a9b", "#b02f36", "#287a54", "#d39b22", "#583e86", "#277b88"]
                clubs_by_id[club_id] = {"club_id": club_id, "name": name, "country": country, "league_id": league_id, "tier": league["tier"], "parent_club_id": None, "is_reserve_team": False, "academy_rating": rng.randint(25, 55), "primary_color": colors[(index - 1) % len(colors)], "secondary_color": "#f4f1e8", "tactics": {"formation": rng.choice(["4-4-2", "4-2-3-1", "4-3-3"]), "coach_preference": rng.choice(["iron_discipline", "attacking_encouragement", "youth_trust"]), "inferred": True}, "virtual": True, "generate_youth_roster": False}

    # Club OVR/tactical defaults are deterministic heuristics and always marked inferred.
    by_club = {}
    for p in player_rows:
        if p["club_id"]:
            by_club.setdefault(p["club_id"], []).append(p)
    coach_types = ("iron_discipline", "attacking_encouragement", "youth_trust")
    for cid, club in clubs_by_id.items():
        squad = by_club.get(cid, [])
        avg_ovr = sum(p["overall"] for p in squad if p["overall"] is not None) / max(1, sum(p["overall"] is not None for p in squad))
        avg_age = sum(p["age"] for p in squad if p["age"] is not None) / max(1, sum(p["age"] is not None for p in squad))
        youth_share = sum((p["age"] or 99) <= 21 for p in squad) / max(1, len(squad))
        idx = 2 if youth_share > .28 and avg_age < 25 else (1 if avg_ovr > 75 else 0)
        rng = random.Random(f"{seed}:{cid}:coach")
        club["academy_rating"] = clamp(35 + youth_share * 50 + (avg_ovr - 65) * .4, 20, 95)
        club["tactics"] = {"formation": rng.choice(["4-3-3", "4-2-3-1", "4-4-2", "3-4-2-1"]), "coach_preference": coach_types[idx], "inferred": True}

    name_pools = seed_data.get("national_name_pools", {})
    target = int(seed_data.get("youth_roster_target", 22))
    youth_teams = []
    players_by_id = {p["player_id"]: p for p in player_rows}
    for club in clubs_by_id.values():
        if club["is_reserve_team"] or not club.get("generate_youth_roster", True):
            continue
        ids = youth_by_club.setdefault(club["club_id"], [])
        pool = name_pools.get(club["country"], {})
        first_names, surnames = pool.get("first_names", []), pool.get("surnames", [])
        rng = random.Random(f"{seed}:{club['club_id']}:youth")
        while len(ids) < target:
            ordinal = len(ids) + 1
            pid = f"gen-{club['club_id']}-{ordinal:03d}"
            if first_names and surnames:
                generated_name = f"{rng.choice(first_names)} {rng.choice(surnames)}"
                generated_flag = "name_pool"
            else:
                generated_name = f"Academy Prospect {club['name']} {ordinal:02d}"
                generated_flag = "placeholder_no_local_name_pool"
            pos = rng.choice(["GK", "CB", "FB", "DM", "CM", "AM", "W", "ST"])
            age = rng.randint(16, 19)
            rating = clamp(43 + (club["academy_rating"] - 50) * .16 + rng.randint(-8, 8), 25, 65)
            youth_player = {"player_id": pid, "name": generated_name, "nationality": club["country"], "age": age, "birthdate": None, "club_id": club["club_id"], "league_id": club["league_id"], "position": pos, "height_cm": None, "weight_kg": None, "preferred_foot": rng.choice(["left", "right"]), "overall": rating, "potential": clamp(rating + rng.randint(6, 25)), "weekly_wage_eur": None, "market_value_eur": None, "ratings": {}, "playstyles": [], "career_traits": derive_traits(pid, age, rating, {}, "", seed, club["country"], pos), "raw_source": {"generated": True, "generator": "youth_roster_filler_v1", "name_source": generated_flag}, "assets": {"crest": f"crests/{club['club_id']}.png", "face": f"faces/{pid}.png"}}
            player_rows.append(youth_player)
            ids.append(pid)
        youth_teams.append({"team_id": f"{club['club_id']}-youth", "parent_club_id": club["club_id"], "model": rules.get("countries", {}).get(club["country"], {}).get("youth", {}).get("model", "academy_placeholder"), "player_ids": ids, "competition_ids": [c["id"] for c in rules.get("countries", {}).get(club["country"], {}).get("youth", {}).get("competitions", [])]})

    leagues = []
    for country, cdata in rules.get("countries", {}).items():
        for cfg in cdata.get("leagues", []):
            member_ids = sorted(cid for cid, club in clubs_by_id.items() if club["league_id"] == cfg["id"])
            leagues.append({"league_id": cfg["id"], "name": cfg["name"], "country": country, "tier": cfg["tier"], "club_ids": member_ids, "rule_config": cfg})
    known_league_ids = {l["league_id"] for l in leagues}
    for lid in sorted({p["league_id"] for p in player_rows if p["league_id"]} - known_league_ids):
        cids = sorted(cid for cid, c in clubs_by_id.items() if c["league_id"] == lid)
        leagues.append({"league_id": lid, "name": next((p["league_id"] for p in player_rows if p["league_id"] == lid), lid), "country": "Unknown", "tier": None, "club_ids": cids, "rule_config": {"unconfigured": True}})

    uefa = dict(rules.get("uefa", {}))
    uefa["association_access_map"] = seed_data.get("uefa_access_map", [])
    world = {"schema_version": 1, "source": {"dataset": ",".join(p.name for p in csv_paths), "imported_at": datetime.now(timezone.utc).isoformat(), "seed": seed, "as_of_date": as_of.isoformat()}, "players": player_rows, "clubs": sorted(clubs_by_id.values(), key=lambda x: x["club_id"]), "leagues": leagues, "youth_teams": youth_teams, "coefficient_table": seed_data.get("coefficient_table", []), "league_rule_config": rules, "uefa_competitions": uefa, "assets": {"crest_root": "assets/crests", "face_root": "assets/faces", "fallback": "generated SVG shield in club primary/secondary colours"}}
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(world, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"Wrote {len(player_rows)} players, {len(clubs_by_id)} clubs, {len(leagues)} leagues, {len(youth_teams)} youth teams -> {output}")


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("csv", nargs="+", type=Path, help="One or more player CSV files")
    ap.add_argument("--out", type=Path, default=Path("world_db.json"))
    ap.add_argument("--rules", type=Path, default=HERE / "league_rules.json")
    ap.add_argument("--seed-config", type=Path, help="Optional JSON with name pools and coefficient/access-list data")
    ap.add_argument("--seed", type=int, default=20261210)
    ap.add_argument("--as-of", type=date.fromisoformat, default=date.today())
    ap.add_argument("--include-unconfigured", action="store_true", help="Keep every CSV league, not only leagues configured in league_rules.json / seed club master")
    args = ap.parse_args()
    import_world(args.csv, args.out, args.rules, args.seed_config, args.seed, args.as_of, args.include_unconfigured)


if __name__ == "__main__":
    main()
