import json
import tempfile
import unittest
from pathlib import Path

from import_world import import_world
from season_end import allocate_european_places, build_access_list, calculate_association_coefficients, settle_promotion_relegation, sort_standings, swiss_phase_route


class PipelineTests(unittest.TestCase):
    def test_spanish_head_to_head_precedes_overall_goal_difference(self):
        table = [
            {"club_id": "A", "points": 70, "gd": 30, "gf": 70},
            {"club_id": "B", "points": 70, "gd": 40, "gf": 80},
        ]
        h2h = {("A", "B"): {"points_a": 4, "points_b": 1, "gd_a": 2, "gd_b": -2}}
        ranked = sort_standings(table, {"tie_breakers": ["points", "h2h_points", "h2h_gd", "gd"]}, h2h)
        self.assertEqual([r["club_id"] for r in ranked], ["A", "B"])

    def test_promotion_playoff_cascade(self):
        rules = {"leagues": [
            {"id": "top", "tier": 1, "relegation_positions": [4], "tie_breakers": ["points", "gd", "gf"]},
            {"id": "second", "tier": 2, "promotion_direct_positions": [1], "promotion_playoff_positions": [2, 3], "tie_breakers": ["points", "gd", "gf"]},
        ]}
        clubs = {cid: {"league_id": lid} for cid, lid in [("T1", "top"), ("T2", "top"), ("T3", "top"), ("T4", "top"), ("S1", "second"), ("S2", "second"), ("S3", "second")]}
        tables = {
            "top": [{"club_id": x, "points": 10-i, "gd": 0} for i, x in enumerate(["T1", "T2", "T3", "T4"])],
            "second": [{"club_id": x, "points": 10-i, "gd": 0} for i, x in enumerate(["S1", "S2", "S3"])],
        }
        result = settle_promotion_relegation(rules, tables, clubs, {"second-promotion": "S2"})
        self.assertEqual(result["membership"]["S1"], "top")
        self.assertEqual(result["membership"]["S2"], "top")
        self.assertEqual(result["membership"]["T4"], "second")

    def test_second_tier_relegation_uses_configured_lower_outlet(self):
        rules = {"leagues": [{"id": "second", "tier": 2, "relegation_positions": [2], "relegated_to": "third", "tie_breakers": ["points"]}]}
        clubs = {"safe": {"league_id": "second"}, "down": {"league_id": "second"}}
        result = settle_promotion_relegation(rules, {"second": [{"club_id": "safe", "points": 10}, {"club_id": "down", "points": 1}]}, clubs)
        self.assertEqual(result["membership"]["down"], "third")

    def test_spareggio_requires_result_when_configured_boundary_is_tied(self):
        rules = {"leagues": [{"id": "serie-a", "tier": 1, "spareggio_tie_positions": [[1, 2]], "tie_breakers": ["points", "spareggio", "gd"]}]}
        clubs = {"A": {"league_id": "serie-a"}, "B": {"league_id": "serie-a"}}
        table = {"serie-a": [{"club_id": "A", "points": 80, "gd": 20}, {"club_id": "B", "points": 80, "gd": 10}]}
        with self.assertRaisesRegex(ValueError, "provide distinct spareggio ranks"):
            settle_promotion_relegation(rules, table, clubs)
        result = settle_promotion_relegation(rules, table, clubs, spareggio_winners={"serie-a": {"A": 2, "B": 1}})
        self.assertEqual([r["club_id"] for r in sort_standings(table["serie-a"], {"tie_breakers": ["points", "spareggio", "gd"]}, playoff_ranks={"A": 2, "B": 1})], ["A", "B"])

    def test_b_team_forced_down_if_parent_joins_its_tier(self):
        rules = {"youth": {"b_team_max_tier": 3}, "leagues": [
            {"id": "l1", "tier": 1, "relegation_positions": [1], "tie_breakers": ["points"]},
            {"id": "l2", "tier": 2, "promotion_direct_positions": [1], "relegation_positions": [], "tie_breakers": ["points"]},
            {"id": "l3", "tier": 3, "promotion_direct_positions": [], "tie_breakers": ["points"]},
        ]}
        clubs = {"parent": {"league_id": "l1"}, "parent2": {"league_id": "l2"}, "b": {"league_id": "l2", "is_reserve_team": True, "parent_club_id": "parent", "max_tier": 3}, "x": {"league_id": "l3"}}
        tables = {"l1": [{"club_id": "parent", "points": 0}], "l2": [{"club_id": "parent2", "points": 10}, {"club_id": "b", "points": 0}], "l3": [{"club_id": "x", "points": 0}]}
        result = settle_promotion_relegation(rules, tables, clubs)
        self.assertEqual(result["membership"]["parent"], "l2")
        self.assertEqual(result["membership"]["b"], "l3")

    def test_european_cup_slot_cascades_and_eps_is_additive(self):
        places = allocate_european_places(
            {"England": {"UCL": [1, 2], "UEL": [{"source": "cup", "cup_id": "cup"}, 3], "UECL": [4]}},
            {"England": ["A", "B", "C", "D", "E", "F"]}, {"cup": "A"},
            titleholders={"UCL": "A"}, eps_associations=["England"])
        self.assertIn("UCL", places["C"])
        self.assertIn("UEL", places["D"])
        self.assertIn("UEL", places["E"])
        self.assertIn("UECL", places["F"])
        self.assertEqual(swiss_phase_route(8), "direct_round_of_16")
        self.assertEqual(swiss_phase_route(24), "knockout_playoff")
        self.assertEqual(swiss_phase_route(25), "eliminated")

    def test_five_year_coefficients_divide_by_entry_count(self):
        data = calculate_association_coefficients({"2022": {"X": 40}, "2023": {"X": 50}}, {"2022": {"X": 4}, "2023": {"X": 5}})
        self.assertEqual(data["X"]["rolling_five_year_points"], 20.0)

    def test_coefficient_rank_maps_to_configured_access_list(self):
        access = build_access_list({"A": {"rolling_five_year_points": 90}, "B": {"rolling_five_year_points": 70}}, [{"min_rank": 1, "max_rank": 1, "UCL": [1, 2], "UEL": [3], "UECL": [4]}, {"min_rank": 2, "max_rank": 2, "UCL": [1], "UEL": [2], "UECL": [3]}])
        self.assertEqual(access["A"]["UCL"], [1, 2])
        self.assertEqual(access["B"]["UECL"], [3])

    def test_importer_keeps_missing_fields_null_and_fills_youth(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            csv_path = root / "ea.csv"
            csv_path.write_text("id,firstName,lastName,birthdate,team,leagueName,nationality,position,overallRating,pac,phy,stamina,strength,playStyles\n1,Test,Player,2005-01-01,Test FC,LALIGA EA SPORTS,Spain,ST,65,70,60,60,55,Leadership\n2,Real,Third-Tier,2005-01-01,Real Third FC,League One,England,ST,65,70,60,60,55,\n", encoding="utf-8")
            out = root / "world_db.json"
            import_world([csv_path], out, Path(__file__).with_name("league_rules.json"), None, 42, __import__("datetime").date(2026, 12, 10))
            world = json.loads(out.read_text(encoding="utf-8"))
            player = next(p for p in world["players"] if p["player_id"] == "1")
            self.assertIsNone(player["potential"])
            self.assertIsNone(player["weekly_wage_eur"])
            self.assertEqual(player["league_id"], "esp-laliga")
            self.assertEqual(len(world["youth_teams"][0]["player_ids"]), 22)
            self.assertEqual(player["career_traits"], next(p for p in world["players"] if p["player_id"] == "1")["career_traits"])
            virtual_counts = {league["league_id"]: len(league["club_ids"]) for league in world["leagues"] if league["rule_config"].get("virtual_clubs")}
            self.assertEqual(virtual_counts, {"eng-league-one": 24, "esp-primera-federacion": 40, "deu-3-liga": 20, "ita-serie-c": 60, "fra-ligue-3": 18})
            self.assertNotIn("real-third-fc", {club["club_id"] for club in world["clubs"]})
            self.assertTrue(all(club["virtual"] for club in world["clubs"] if club["league_id"] in virtual_counts))


if __name__ == "__main__":
    unittest.main()
