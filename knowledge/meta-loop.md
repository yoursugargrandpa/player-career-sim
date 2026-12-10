# Career Meta Loop Prototype

## Scene and bridge

- `career.tscn` is the main scene. `career_controller.gd` builds the local career hub and calls the engine-independent `career_engine.gd` rules.
- `CareerBridge` is an autoload boundary between the career layer and `main.tscn` match scene. `prepare_match()` provides a fixture, player attributes, season, and date. `submit_match_result()` absorbs the match score, minutes, rating, goals, assists, completed passes, interceptions, close-control moves, and sprint load.
- The bridge saves the state as JSON at `user://career_save.json`; the save contains a schema version, calendar, attributes, fixtures, tables, player history, competition history, scorer data, transfers, training, injuries, and progression.

## Season model

- A new player starts at age 17 in a fictional academy. Attribute names match the Godot match `PlayerAttributes` resource. Positional OVR uses role weights.
- Two eight-club divisions play home-and-away schedules. Standings rank by points, goal difference, goals scored, then head-to-head result; two clubs are promoted and relegated each season.
- A 16-club domestic knockout cup shares the calendar. Non-player matches use club attack, midfield, and defense ratings, a home modifier, and a Poisson goal model; generated results include fictional scorers and assists.
- The player may play the scheduled match or simulate it as an unused substitute. Match fitness, sprint load, rest, training, and random injury recovery feed into later fixtures.
- Personal physio level 0–4 can be upgraded with cash. Its recurring fee is paid weekly; it improves daily fitness recovery, reduces match injury risk, and shortens the injury duration roll.
- Personal coach level 0–4 is paid weekly and trades cash and extra training fatigue for growth and sharpness stability; levels 3–4 require match-earned reputation and reduce post-30 attribute decline.
- Weekly training raises a focused attribute. Match XP and performance create levels and spendable skill points. Dynamic potential reacts to performance; annual growth emphasizes physical/technical development through age 23, technical/mental development through 30, and age-scaled decline after 30.
- The calendar can advance one day or stop at the next fixture/event. Event prototypes include media responses, youth call-ups, and transfer offers with a wage negotiation choice.
- Career-choice events now have a data-driven condition/phase/priority/cooldown/season-limit pipeline. Events 1 and 3 are integrated with personality, teammate relationships, coach style, fitness, long-term load, attributes, and cash. Save migration is at v4; the other 18 designed events remain pending.

## Current boundaries

This is a systems slice using fictional teams and a single domestic cup. National-team call-ups currently update the career record without a separate international match scene. Transfer choices do not yet implement agents, clauses, contract talks, or a full transfer market. Injuries, growth rates, and club strengths are initial tuning values.
