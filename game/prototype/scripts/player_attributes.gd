extends Resource
class_name MatchPlayerAttributes

@export_enum("Right", "Left") var preferred_foot := "Right"
@export_range(1, 100) var pace := 65
@export_range(1, 100) var acceleration := 65
@export_range(1, 100) var agility := 65
@export_range(1, 100) var balance := 65
@export_range(1, 100) var strength := 65
@export_range(1, 100) var stamina := 70
@export_range(1, 100) var ball_control := 60
@export_range(1, 100) var dribbling := 60
@export_range(1, 100) var first_touch := 60
@export_range(1, 100) var short_pass := 60
@export_range(1, 100) var long_pass := 55
@export_range(1, 100) var crossing := 55
@export_range(1, 100) var finishing := 55
@export_range(1, 100) var shot_power := 60
@export_range(1, 100) var curve := 50
@export_range(1, 100) var heading := 50
@export_range(1, 100) var tackling := 55
@export_range(1, 100) var interceptions := 55
@export_range(1, 100) var vision := 55
@export_range(1, 100) var decisions := 55
@export_range(1, 100) var composure := 55
@export_range(1, 100) var anticipation := 55
@export_range(1, 100) var teamwork := 60
@export_range(1, 100) var work_rate := 60
@export_range(1, 100) var goalkeeper_reflexes := 45
@export_range(1, 100) var goalkeeper_handling := 45
@export_range(1, 100) var goalkeeper_positioning := 45
@export_range(1, 100) var goalkeeper_diving := 45
@export_range(1, 100) var goalkeeper_distribution := 45

func sprint_speed() -> float:
	return lerpf(5.2, 8.4, float(pace - 1) / 99.0)

func acceleration_value() -> float:
	return lerpf(4.5, 10.0, float(acceleration - 1) / 99.0)

func turn_rate() -> float:
	return lerpf(2.4, 5.0, float(agility - 1) / 99.0)
