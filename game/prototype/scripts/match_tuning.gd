extends RefCounted

const FIELD_WIDTH := 68.0
const FIELD_LENGTH := 105.0
const FIELD_HALF_WIDTH := FIELD_WIDTH * 0.5
const FIELD_HALF_LENGTH := FIELD_LENGTH * 0.5
const GOAL_WIDTH := 7.32
const GOAL_HEIGHT := 2.44
const PLAYER_RADIUS := 0.45
const PLAYER_HEIGHT := 1.8
const BALL_RADIUS := 0.11
const BALL_MASS := 0.43
const MATCH_TICK_RATE := 60
const DEFAULT_HALF_MINUTES := 6
const MIN_HALF_MINUTES := 6
const MAX_HALF_MINUTES := 20
const GRAVITY := 9.81

# These are first-pass gameplay values and should be tuned against recorded ball travel.
const BALL_RESTITUTION := 0.48
const GROUND_ROLL_DECELERATION := 1.1
const AIR_DENSITY := 1.225
const BALL_DRAG_COEFFICIENT := 0.25
const MAGNUS_COEFFICIENT := 0.00045

const DIFFICULTY_NAMES := ["Amateur", "Semi-Pro", "Professional", "World Class", "Legendary"]
const DIFFICULTY_REACTION_SECONDS := [0.42, 0.32, 0.24, 0.17, 0.12]
const DIFFICULTY_DECISION_DEPTH := [1, 1, 2, 2, 3]
const DIFFICULTY_ERROR_CHANCE := [0.28, 0.2, 0.13, 0.08, 0.04]
const DIFFICULTY_ASSIST := [1.0, 0.82, 0.62, 0.4, 0.2]
const DIFFICULTY_COVER_COUNT := [1, 1, 1, 2, 2]
const DIFFICULTY_PRESSURE_RANGE := [0.82, 0.88, 0.94, 1.0, 1.06]
const DIFFICULTY_GK_REACTION := [1.14, 1.08, 1.0, 0.93, 0.87]
