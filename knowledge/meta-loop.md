# Career Meta Loop Prototype

## Scene and bridge

- `career.tscn` is the main scene. `career_controller.gd` builds the local career hub and calls the engine-independent `career_engine.gd` rules.
- `CareerBridge` is an autoload boundary between the career layer and `main.tscn` match scene. `prepare_match()` provides a fixture, player attributes, season, and date. `submit_match_result()` absorbs the match score, minutes, rating, goals, assists, completed passes, interceptions, close-control moves, and sprint load.
- The bridge saves the state as JSON at `user://career_save.json`; the save contains a schema version, calendar, attributes, fixtures, tables, player history, competition history, scorer data, transfers, training, injuries, and progression.

## Season model

- A new player starts at age 17 in a simulated academy. Attribute names match the Godot match `PlayerAttributes` resource. Positional OVR uses role weights.
- Starting country selects real club names from the 2026–27 season lists for England, Spain, Germany, Italy, or France. Each country includes every listed top- and second-division club; the league sizes are 20/24, 20/22, 18/18, 20/20, and 18/18 respectively. Existing prototype club IDs remain stable, with IDs added for the rest of each roster.
- The U19 teams play corresponding two-tier home-and-away leagues on their own calendar, with playable or simulated fixtures, separate standings, academy-rating-based results, season champions, and youth trophy records. A senior club's promotion/relegation carries its academy to the matching U19 division.
- A prototype domestic knockout cup with entrants from both selected senior divisions shares the calendar; the bracket gives first-division clubs byes as needed. Non-player matches use prototype club attack, midfield, and defense ratings, a home modifier, and a Poisson goal model; academy results also use simulated youth academy ratings. Generated results include fictional scorers and assists.
- The player may play the scheduled match or simulate it as an unused substitute. Match fitness, sprint load, rest, training, and random injury recovery feed into later fixtures.
- Personal physio level 0–4 can be upgraded with cash. Its recurring fee is paid weekly; it improves daily fitness recovery, reduces match injury risk, and shortens the injury duration roll.
- Personal coach level 0–4 is paid weekly and trades cash and extra training fatigue for growth and sharpness stability; levels 3–4 require match-earned reputation and reduce post-30 attribute decline.
- Weekly training raises a focused attribute. Match XP and performance create levels and spendable skill points. Dynamic potential reacts to performance; annual growth emphasizes physical/technical development through age 23, technical/mental development through 30, and age-scaled decline after 30.
- The calendar can advance one day or stop at the next fixture/event. Event prototypes include media responses, youth call-ups, and transfer offers with a wage negotiation choice.
- Career-choice events now have a data-driven condition/phase/priority/cooldown/season-limit pipeline. Events 1 and 3 are integrated with personality, teammate relationships, coach style, fitness, long-term load, attributes, and cash. Save migration is at v7; the other 18 designed events remain pending.

## Current boundaries

This is a systems slice using real club names with prototype ratings, simplified two-tier adult and U19 schedules, and a prototype knockout cup made from the selected country's two listed divisions. The club-name snapshot follows league pages as of 2026-12-17; schedules and competition formats do not reproduce each country's official rules, and no official badges or licensed player data are included. Youth teams and scorers are simulated. National-team call-ups currently update the career record without a separate international match scene. Transfer choices do not yet implement agents, clauses, contract talks, or a full transfer market. Injuries, growth rates, academy ratings, and club strengths are initial tuning values.
