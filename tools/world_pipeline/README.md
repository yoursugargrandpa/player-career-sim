# World database import and season-end rules

The importer uses Python 3.10+ standard library only. It reads one or more CSVs (the FC-style `ea_fc26_players.csv`, `ea_fc26_outfield.csv`, and `ea_fc26_goalkeepers.csv` layouts are supported), joins rows by player ID, and writes a single local `world_db.json`. It does not fetch, bundle, or redistribute third-party datasets or media.

```powershell
python tools/world_pipeline/import_world.py path\to\players.csv path\to\outfield.csv path\to\goalkeepers.csv --out game\data\world_db.json --seed-config path\to\world_seed.json --seed 20261210 --as-of 2026-12-10
```

The CSV names/ratings/IDs/positions/club/league/nationality/physical fields/playstyles are mapped directly and also retained under `raw_source`. `potential`, `weekly_wage_eur` and `market_value_eur` are nullable: the supplied EA FC 26 archive does not contain these columns, so the importer never invents them. Career traits and coach/career settings are deterministic heuristics; their output includes derivation markers or is marked inferred.

## Optional `world_seed.json`

```json
{
  "youth_roster_target": 22,
  "clubs": [
    {"name":"Example FC", "country":"England", "league_id":"eng-premier-league", "primary_color":"#123456", "secondary_color":"#ffffff", "academy_rating":72},
    {"name":"Example FC U21", "country":"England", "league_id":"eng-championship", "parent_club_id":"example-fc", "is_reserve_team":true, "max_tier":3}
  ],
  "national_name_pools": {
    "England": {"first_names":["Sample"], "surnames":["Surname"]}
  },
  "coefficient_table": []
}
```

See `world_seed.example.json`. The seed file is where you supply a complete club master, season-appropriate leagues, local name pools, crest colors and UEFA association access-list/coefficient data. Without a local name pool, generated youth players are clearly labeled placeholders; they are not represented as real people. The game uses local asset paths with fallback shield metadata; the importer does not download images.

## Output contract

`schema.json` defines `Player`, `Club`, `LeagueRuleConfig`, `YouthTeam` and `CoefficientTable` shape. `league_rules.json` is a versioned baseline for the five target countries, youth models, domestic cups and UEFA formats. The five third tiers are fictionalized pools (England 24, Spain 40, Germany 20, Italy 60, France 18): CSV clubs from those divisions are ignored and deterministic virtual clubs are generated instead. Their league formats are temporary single-table abstractions, not complete real third-tier rules. Unknown CSV league names are retained as unconfigured leagues only with `--include-unconfigured`. Replace/extend the rules before a production season; competition regulations and access lists change over time.

## Season-end API

`season_end.py` provides:

- `sort_standings`: configured points/GD/GF/H2H order and explicit spareggio ranks.
- `settle_promotion_relegation`: configured adjacent-tier movements, playoff results passed by ID, reserve eligibility and B-team forced drop when parent and reserve would share a tier.
- `calculate_association_coefficients`: per-season points divided by entrants and rolling five-season sum; top two single-season associations receive an EPS flag.
- `allocate_european_places`: season access-list input, cup-place cascade, UCL/UEL titleholder slots and EPS assignment.
- `swiss_phase_route`: 1–8 to R16, 9–24 to playoff, 25–36 eliminated; UCL/UEL have eight matches per club, UECL six, as in the current league-phase format.

This is a deterministic season-end engine, not a match/playoff simulator. Supply actual tie/playoff/spareggio results to settlement. `build_access_list` ranks the rolling five-year coefficient table against a season-versioned access-map; `calculate_association_coefficients` also flags the two best single-season associations for EPS. UEFA access-list tables have rules and titleholder/licensing exceptions beyond a bare coefficient ranking, so the official season access-map must be loaded as data rather than guessed from player CSV files.

The engine's competition movement is based on the bundled baseline config and user-specified formats. It needs complete league tables/results, all participating clubs, and playoff/spareggio winners. It does not simulate fixture schedules, draws, matches, licensing decisions, or legal eligibility appeals.

Run verification:

```powershell
python -m unittest discover -s tools/world_pipeline -p "test_*.py" -v
dotnet build game/core/PlayerCareer.Core.csproj
```
