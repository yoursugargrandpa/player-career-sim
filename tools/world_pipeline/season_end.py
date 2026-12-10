"""Config-driven league sorting, promotion/relegation and European-place allocation."""
from __future__ import annotations

from collections import defaultdict
from functools import cmp_to_key


def _h2h_value(club_id, tied_ids, h2h, key):
    # h2h[(club_a, club_b)] = {points_a, points_b, gf_a, ga_a, ...}
    total = 0
    for opponent in tied_ids:
        if opponent == club_id:
            continue
        result = h2h.get((club_id, opponent)) or h2h.get((opponent, club_id)) or {}
        suffix = "a" if (club_id, opponent) in h2h else "b"
        if key == "h2h_points":
            total += result.get(f"points_{suffix}", 0)
        elif key == "h2h_gd":
            if f"gd_{suffix}" in result:
                total += result[f"gd_{suffix}"]
            else:
                total += result.get(f"gf_{suffix}", 0) - result.get(f"ga_{suffix}", 0)
    return total


def sort_standings(entries, rule_config, h2h=None, playoff_ranks=None):
    """Sorts table rows with configured criteria; supports mini-table H2H and explicit spareggio ranks."""
    h2h = h2h or {}
    playoff_ranks = playoff_ranks or {}
    rows = [dict(row) for row in entries]
    for row in rows:
        row.setdefault("gd", row.get("gf", 0) - row.get("ga", 0))
        row.setdefault("points", 0)
    tied = defaultdict(list)
    for row in rows:
        tied[row["points"]].append(row["club_id"])

    def compare(left, right):
        ids = tied[left["points"]]
        result = []
        for criterion in rule_config.get("tie_breakers", ["points", "gd", "gf"]):
            if criterion == "points": a, b = left.get("points", 0), right.get("points", 0)
            elif criterion == "gd": a, b = left.get("gd", 0), right.get("gd", 0)
            elif criterion == "gf": a, b = left.get("gf", 0), right.get("gf", 0)
            elif criterion in ("h2h_points", "h2h_gd"):
                a = _h2h_value(left["club_id"], ids, h2h, criterion)
                b = _h2h_value(right["club_id"], ids, h2h, criterion)
            elif criterion == "spareggio": a, b = playoff_ranks.get(left["club_id"], 0), playoff_ranks.get(right["club_id"], 0)
            else: continue
            if a != b: return -1 if a > b else 1
        return (left["club_id"] > right["club_id"]) - (left["club_id"] < right["club_id"])

    return sorted(rows, key=cmp_to_key(compare))


def calculate_association_coefficients(season_points, entrants_by_season, season_count=5):
    """UEFA-style season association coefficient: club points divided by entrant count, then rolling sum."""
    seasons = sorted(set(season_points) | set(entrants_by_season))[-season_count:]
    out = {}
    associations = set().union(*(set(season_points.get(s, {})) for s in seasons)) if seasons else set()
    for assoc in associations:
        annual = {}
        for season in seasons:
            points = float(season_points.get(season, {}).get(assoc, 0.0))
            entrants = int(entrants_by_season.get(season, {}).get(assoc, 0))
            annual[str(season)] = round(points / entrants, 3) if entrants else 0.0
        out[assoc] = {"season_points": annual, "rolling_five_year_points": round(sum(annual.values()), 3)}
    eps = sorted(associations, key=lambda a: (-(out[a]["season_points"].get(str(seasons[-1]), 0)), a))[:2] if seasons else []
    for assoc in associations:
        out[assoc]["european_performance_spot"] = assoc in eps
    return out


def build_access_list(coefficient_table, access_map):
    """Maps rolling coefficient rank to a versioned UEFA access-map row.

    access_map is a list of {min_rank,max_rank,UCL:[...],UEL:[...],UECL:[...]} entries.
    Position values are domestic final-table positions; cup slots use {source:'cup',cup_id:'...'}.
    """
    ranked = sorted(coefficient_table.items(), key=lambda kv: (-kv[1].get("rolling_five_year_points", 0), kv[0]))
    output = {}
    for rank, (association, _values) in enumerate(ranked, 1):
        band = next((row for row in access_map if row["min_rank"] <= rank <= row["max_rank"]), None)
        if band:
            output[association] = {comp: list(band.get(comp, [])) for comp in ("UCL", "UEL", "UECL")}
    return output


def _ranked(standings, config, h2h=None, playoff_ranks=None):
    return sort_standings(standings, config, h2h, playoff_ranks)


def settle_promotion_relegation(country_config, standings_by_league, clubs, playoff_winners=None, h2h_by_league=None, spareggio_winners=None):
    """Returns new club->league membership and movement log. Playoff results are explicit input IDs.

    playoff_winners keys: "<upper_league_id>-relegation" for relegation playoffs, or
    "<lower_league_id>-promotion" for promotion playoffs. For ordinary single promotion playoffs,
    value is winning club id. Where the upper and lower clubs meet, use the upper-key.
    """
    playoff_winners = playoff_winners or {}
    h2h_by_league = h2h_by_league or {}
    spareggio_winners = spareggio_winners or {}
    membership = {cid: c["league_id"] for cid, c in clubs.items() if c.get("league_id")}
    log = []
    league_cfgs = sorted(country_config.get("leagues", []), key=lambda x: x.get("tier", 999))
    cfg_by_id = {x["id"]: x for x in league_cfgs}
    standings = {lid: _ranked(standings_by_league.get(lid, []), cfg_by_id[lid], h2h_by_league.get(lid), spareggio_winners.get(lid)) for lid in cfg_by_id}
    # Conditional Italian single-match playoffs must have an explicit result when the relevant
    # boundary is tied on points; alphabetical fallbacks must never decide title/relegation.
    for lid, cfg in cfg_by_id.items():
        rows = standings[lid]
        playoff_ranks = spareggio_winners.get(lid, {})
        for pair in cfg.get("spareggio_tie_positions", []):
            if max(pair) > len(rows):
                continue
            left, right = rows[pair[0] - 1], rows[pair[1] - 1]
            if left.get("points", 0) == right.get("points", 0):
                left_rank, right_rank = playoff_ranks.get(left["club_id"]), playoff_ranks.get(right["club_id"])
                if left_rank is None or right_rank is None or left_rank == right_rank:
                    raise ValueError(f"{lid} positions {pair} are level on points; provide distinct spareggio ranks")

    def eligible(club_id, upper_tier):
        club = clubs.get(club_id, {})
        if not club.get("is_reserve_team"):
            return True
        max_tier = club.get("max_tier", country_config.get("youth", {}).get("b_team_max_tier", 99))
        parent_id = club.get("parent_club_id")
        parent = clubs.get(parent_id, {})
        parent_tier = cfg_by_id.get(membership.get(parent_id), {}).get("tier", parent.get("tier", 0))
        return upper_tier >= max_tier and upper_tier > parent_tier

    for upper, lower in zip(league_cfgs, league_cfgs[1:]):
        uid, lid = upper["id"], lower["id"]
        upper_rows, lower_rows = standings.get(uid, []), standings.get(lid, [])
        up = {r["club_id"] for r in upper_rows}
        low = {r["club_id"] for r in lower_rows}
        down = {r["club_id"] for i, r in enumerate(upper_rows, 1) if i in upper.get("relegation_positions", [])}
        promote = {r["club_id"] for i, r in enumerate(lower_rows, 1) if i in lower.get("promotion_direct_positions", []) and eligible(r["club_id"], upper["tier"])}
        direct_slots = len(lower.get("promotion_direct_positions", []))
        for row in lower_rows:
            if len(promote) >= direct_slots:
                break
            if row["club_id"] not in promote and eligible(row["club_id"], upper["tier"]):
                promote.add(row["club_id"])

        # Standard cross-tier playoff, e.g. Bundesliga 16th vs 2. Bundesliga 3rd.
        upper_playoff_pos = upper.get("relegation_playoff_position")
        lower_playoff_pos = lower.get("promotion_playoff_position")
        if upper_playoff_pos and lower_playoff_pos:
            candidate_upper = next((r["club_id"] for i, r in enumerate(upper_rows, 1) if i == upper_playoff_pos), None)
            candidate_lower = next((r["club_id"] for i, r in enumerate(lower_rows, 1) if i == lower_playoff_pos and eligible(r["club_id"], upper["tier"])), None)
            winner = playoff_winners.get(f"{uid}-relegation")
            if winner and candidate_upper and candidate_lower:
                if winner == candidate_lower: down.add(candidate_upper); promote.add(candidate_lower)
                elif winner == candidate_upper: down.discard(candidate_upper); promote.discard(candidate_lower)

        # Winner of a multi-team lower-tier promotion playoff (England/Spain/Italy/France).
        playoff_positions = lower.get("promotion_playoff_positions", [])
        if playoff_positions and not lower_playoff_pos:
            winner = playoff_winners.get(f"{lid}-promotion")
            candidate_ids = {r["club_id"] for i, r in enumerate(lower_rows, 1) if i in playoff_positions and eligible(r["club_id"], upper["tier"])}
            if lower.get("promotion_playoff_gap_limit") and len(lower_rows) >= 4:
                third, fourth = lower_rows[2], lower_rows[3]
                if third.get("points", 0) - fourth.get("points", 0) > lower["promotion_playoff_gap_limit"]:
                    promote.add(third["club_id"])
                    if upper_rows:
                        down.add(upper_rows[-1]["club_id"])
                    winner = None
            if winner in candidate_ids:
                # France has a final play-off against the upper-tier 16th-place club.
                if upper.get("relegation_playoff_position"):
                    candidate_upper = next((r["club_id"] for i, r in enumerate(upper_rows, 1) if i == upper["relegation_playoff_position"]), None)
                    final_winner = playoff_winners.get(f"{uid}-relegation")
                    if candidate_upper and final_winner == winner:
                        promote.add(winner); down.add(candidate_upper)
                    elif final_winner == candidate_upper:
                        pass
                else:
                    promote.add(winner)
                    if upper_rows:
                        down.add(upper_rows[-1]["club_id"])
        for cid in sorted(down):
            if cid in up:
                membership[cid] = lid
                log.append({"club_id": cid, "from": uid, "to": lid, "reason": "relegated"})
        for cid in sorted(promote):
            if cid in low:
                membership[cid] = uid
                log.append({"club_id": cid, "from": lid, "to": uid, "reason": "promoted"})

    configured_tiers = {cfg["tier"] for cfg in league_cfgs}
    for cfg in league_cfgs:
        if cfg.get("tier", 0) + 1 in configured_tiers or not cfg.get("relegated_to"):
            continue
        rows = standings.get(cfg["id"], [])
        for place, row in enumerate(rows, 1):
            if place in cfg.get("relegation_positions", []):
                cid = row["club_id"]
                membership[cid] = cfg["relegated_to"]
                log.append({"club_id": cid, "from": cfg["id"], "to": cfg["relegated_to"], "reason": "relegated_to_unconfigured_lower_tier"})

    # Reserve/B teams cannot share a tier with their parent. If parent drops into the B team's tier,
    # the B team is pushed down one additional configured tier (space permitting).
    tier_league = {cfg["tier"]: cfg["id"] for cfg in league_cfgs}
    for cid, club in clubs.items():
        if not club.get("is_reserve_team") or not club.get("parent_club_id"):
            continue
        parent_id = club["parent_club_id"]
        current = membership.get(cid)
        parent_league = membership.get(parent_id)
        current_tier = cfg_by_id.get(current, {}).get("tier")
        parent_tier = cfg_by_id.get(parent_league, {}).get("tier")
        if current_tier is not None and parent_tier == current_tier:
            next_league = tier_league.get(current_tier + 1)
            if next_league:
                membership[cid] = next_league
                log.append({"club_id": cid, "from": current, "to": next_league, "reason": "reserve_forced_down_parent_same_tier"})
    return {"membership": membership, "movement_log": log}


def allocate_european_places(access_list, league_finishes, cup_winners, titleholders=None, eps_associations=None):
    """Allocates config-driven UEFA places; duplicate cup places cascade to the next league finisher.

    access_list: {country: {UCL:[1,2], UEL:[{"source":"cup","cup_id":"..."}, 5], UECL:[6]}}
    league_finishes: {country:[club_id,...]} in final table order.
    cup_winners: {cup_id: club_id}; titleholders: {"UCL":club_id,"UEL":club_id};
    eps_associations: iterable country names. EPS goes to highest league finisher not already in UCL.
    """
    titleholders = titleholders or {}
    eps_associations = set(eps_associations or [])
    result = {cid: set() for clubs in league_finishes.values() for cid in clubs}
    occupied = defaultdict(set)
    strength = {"UCL": 3, "UEL": 2, "UECL": 1}
    def eligible_for(club_id, competition):
        return not any(strength.get(existing, 0) > strength[competition] for existing in result.setdefault(club_id, set()))
    for country, by_comp in access_list.items():
        table = list(league_finishes.get(country, []))
        def league_pick(position, competition):
            preferred = table[position - 1] if isinstance(position, int) and 0 < position <= len(table) else None
            if preferred and competition not in result.setdefault(preferred, set()) and eligible_for(preferred, competition):
                return preferred
            return next((cid for cid in table if competition not in result.setdefault(cid, set()) and eligible_for(cid, competition)), None)
        for competition in ("UCL", "UEL", "UECL"):
            for slot in by_comp.get(competition, []):
                if isinstance(slot, dict) and slot.get("source") == "cup":
                    cid = cup_winners.get(slot.get("cup_id"))
                    if cid and competition not in result.setdefault(cid, set()) and eligible_for(cid, competition):
                        result[cid].add(competition); occupied[country].add(cid)
                    else:
                        # Vacated cup entitlement cascades to the next eligible league club.
                        cid = next((candidate for candidate in table if competition not in result.setdefault(candidate, set()) and eligible_for(candidate, competition)), None)
                        if cid: result[cid].add(competition); occupied[country].add(cid)
                else:
                    position = slot.get("position") if isinstance(slot, dict) else slot
                    cid = league_pick(position, competition)
                    if cid: result[cid].add(competition); occupied[country].add(cid)
    # UCL and UEL holders receive titleholder berths when not already qualified.
    for comp, club_id in titleholders.items():
        if club_id and club_id not in result:
            result[club_id] = set()
        if club_id:
            result[club_id].add(comp)
    # EPS adds a UCL place to the best league finisher not otherwise in UCL; any lower
    # competition place this displaces cascades down the table.
    for country in eps_associations:
        table = list(league_finishes.get(country, []))
        eps_index = next((i for i, cid in enumerate(table) if "UCL" not in result.setdefault(cid, set())), None)
        if eps_index is None:
            continue
        club_id = table[eps_index]
        displaced = sorted((c for c in result[club_id] if strength.get(c, 0) < strength["UCL"]), key=lambda c: -strength[c])
        result[club_id].difference_update(displaced)
        result[club_id].add("UCL")
        def cascade(comp, start):
            for idx in range(start, len(table)):
                candidate = table[idx]
                if comp in result.setdefault(candidate, set()) or not eligible_for(candidate, comp):
                    continue
                displaced_lower = sorted((c for c in result[candidate] if strength.get(c, 0) < strength[comp]), key=lambda c: -strength[c])
                result[candidate].difference_update(displaced_lower)
                result[candidate].add(comp)
                for lower_comp in displaced_lower:
                    cascade(lower_comp, idx + 1)
                return
        for comp in displaced:
            cascade(comp, eps_index + 1)
    return {cid: sorted(comps) for cid, comps in result.items() if comps}


def swiss_phase_route(position):
    """Returns progression for a 36-club league phase; positions are 1-indexed."""
    if not 1 <= position <= 36:
        raise ValueError("Swiss league-phase position must be between 1 and 36")
    if position <= 8: return "direct_round_of_16"
    if position <= 24: return "knockout_playoff"
    return "eliminated"
