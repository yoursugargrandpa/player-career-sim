extends SceneTree

const Career = preload("res://scripts/career_engine.gd")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, detail: String) -> void:
	if not condition:
		failed = true
		push_error(detail)

func run() -> void:
	var state := Career.create_career("Forecast")
	var finances: Dictionary = state.finances
	var initial := Career.weekly_forecast(finances)
	check(initial.recurring_eur == 740 and initial.covered_weeks == -1, "Default budget")
	finances.balance_eur = 300
	finances.living_cost_weekly_eur = 1240
	finances.sponsor_weekly_eur = 100
	finances.pending_performance_bonus_eur = 100
	var before := finances.duplicate(true)
	var forecast := Career.weekly_forecast(finances)
	check(forecast.recurring_eur == -100 and forecast.covered_weeks == 4, "One-time bonus counted incorrectly")
	var upgrade := Career.weekly_forecast(finances, 200, 150)
	check(upgrade.covered_weeks == 0 and upgrade.next_balance_eur == -50, "Upgrade warning")
	check(finances == before, "Preview modified state")
	Career._settle_weekly_finances(state)
	check(finances.balance_eur == forecast.next_balance_eur and finances.ledger.size() == 1, "Preview and payment disagree")
	Career._settle_weekly_finances(state)
	check(finances.balance_eur == 200 and finances.pending_performance_bonus_eur == 0, "Bonus paid twice")
	root.get_node("CareerBridge").state = state
	var dashboard = load("res://scenes/career.tscn").instantiate()
	root.add_child(dashboard)
	var visible_forecast := false
	for child in dashboard.page.get_children():
		if child is Label and "現金預估" in child.text and "可維持 2 週" in child.text:
			visible_forecast = true
	check(visible_forecast, "Forecast missing from career dashboard")
	var deals := Career.create_career("Sponsor")
	check(not Career.sign_sponsor(deals, "kit"), "Reputation gate bypassed")
	check(Career.sign_sponsor(deals, "local") and not Career.sign_sponsor(deals, "local"), "Duplicate contract")
	check(deals.finances.sponsor_weekly_eur == 184, "Agent commission")
	deals.finances.living_cost_weekly_eur = 1140
	deals.finances.balance_eur = 0
	check(Career.weekly_forecast(deals.finances).covered_weeks == 23, "Forecast ignored expiry")
	for week in 12:
		Career._settle_weekly_finances(deals)
	var played := 0
	for fixture in deals.fixtures:
		if deals.player.club_id not in [fixture.home, fixture.away]:
			continue
		var minutes := 0 if played == 0 else 30
		Career.apply_player_match(deals, fixture, 0, 0, 6.0, minutes)
		Career.apply_player_match(deals, fixture, 0, 0, 6.0, minutes)
		played += 1
		if played == 5:
			break
	check(deals.finances.sponsor_contract.appearances == 4 and deals.career_stats.appearances == 4, "Unused or duplicate appearance")
	deals = Career._normalise_loaded_state(JSON.parse_string(JSON.stringify(deals)))
	var due := Career.weekly_forecast(deals.finances)
	Career._settle_weekly_finances(deals)
	check(due.sponsor_bonus_eur == 460 and deals.finances.balance_eur == due.next_balance_eur, "Missed payout on reload")
	check(deals.finances.sponsor_contract.is_empty() and deals.finances.sponsor_weekly_eur == 0, "Contract did not expire")
	deals.player.reputation = 25
	check(Career.sign_sponsor(deals, "kit"), "Re-sign after expiry")
	for week in 13:
		Career._settle_weekly_finances(deals)
	check(deals.finances.ledger.back().sponsor_bonus_eur == 0 and deals.finances.sponsor_contract.weeks == 13, "Unearned bonus")
	print("Forecast finished, failed = ", failed)
	quit(1 if failed else 0)
