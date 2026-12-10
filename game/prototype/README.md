# Godot match prototype

This is the first graybox implementation of the match prototype. It uses Godot 4.7.2 stable and built-in primitives; no external assets or plugins are required.

## Open

1. Download the standard Windows x86_64 editor from the [official Godot download page](https://godotengine.org/download/windows/).
2. Extract and launch Godot, then import this folder (`game/prototype`) as a project.
3. Press F6/F5 or use **Run Project**.

The Unity-versus-Godot performance decision is still open. This project is a Godot graybox candidate, not the final engine decision.

## Controls

- Enter: kick off / continue after half-time / restart after full-time
- `+` / `-` before kick-off: set half length from 6 to 20 real minutes (default 6)
- `1`–`5` before kick-off: select difficulty (Amateur to Legendary)
- WASD: move relative to the team's attacking direction
- Shift: sprint; Q: close control while in possession; V: jockey while defending
- Hold J: short pass; hold K: through ball; hold I: lofted pass/cross; hold L: shoot (release to kick, longer hold adds power)
- While charging a pass, use WASD to aim; receiver assistance is slight. Through balls lead the receiver's run.
- While charging a shot, A/D aim across goal and W/S aim high or low. Overcharging raises the chance of sending the shot high.
- Hold F and press A/D/W/S: dribble move; hold F and press L: fake shot
- Space: header; E: standing tackle; R: sliding tackle
- T: request short pass; Y: request through ball; U: ask a teammate to shoot
- C: change camera; hold Tab: temporarily focus the player camera on the ball; Esc: pause

The match prototype is split into tuning, player attributes, movement, ball physics, team tactics, goalkeeper behavior, and match-rule scripts. Match halves remain adjustable from 6–20 real minutes and map to 45 minutes of match time. Dead balls have quick automatic restarts, with Enter available for an immediate restart. The HUD tracks rating changes for goals, completed passes, interceptions, and close-control moves, alongside stamina and a tactical position marker. C switches between broadcast and player-follow cameras; hold Tab to temporarily focus the follow camera on the ball. The broadcast camera follows a weighted ball/player target with velocity look-ahead, smooth motion, field bounds, and zoom changes near the goal; the follow camera stays behind the player. The 4-3-3 defensive line shifts together with the ball, attackers make diagonal runs while checking the second-last defender and ball line, and midfield support points spread out into passing triangles. On the ball, AI weighs shooting space, forward lanes, pressure, and safe outlets; off the ball, one defender presses while difficulty-scaled cover players block lanes. Five difficulty levels change reaction time, decision depth, error rate, cover count, pressure range, goalkeeper reactions, and player assistance without boosting AI movement speed. Defending also includes jockey steering, standing-tackle recovery, directional slide tackles with foul checks, and interceptions influenced by skill and body facing. Goalkeepers track the shot angle, may rush loose balls when arrival time is favorable, catch manageable efforts, parry harder shots wide, and select a quick throw, short outlet, or long kick after claiming possession. Match laws and physics still need in-engine tuning.

The prototype was loaded and its match flow was smoke-checked with the Godot 4.7.2 headless runtime. Interactive play, animation feel, balance, and performance on a target PC still need manual review.

AI tactical targets are now reconsidered at 15 Hz in four staggered player groups while player movement and stamina remain on the 60 Hz physics tick. Soft-edged blob shadows follow all players and the ball; the ball shadow expands and fades with height. This is the active GDScript prototype path; the engine-independent C# budget helpers remain available for a future .NET match project. Target-PC frame-time and transparency-overdraw measurements are still pending.

## Career prototype

The project now opens at a local career hub. Create a 17-year-old player, set a weekly training focus, advance the calendar, play or simulate fixtures, review a two-tier league table and domestic knockout cup, and respond to prototype media, call-up, and transfer events. Career data is stored as JSON at `user://career_save.json`. The match scene receives a player snapshot through the `CareerBridge` autoload and returns its score, rating, goals, assists, completed passes, interceptions, dribble moves, and sprint load. League teams, player names, offers, and call-ups are fictional graybox data; this is a systems prototype rather than a complete transfer, international, or media simulation.
