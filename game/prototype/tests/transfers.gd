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
	var state := Career.create_career("Contract")
	var offer := {"type": "transfer_offer", "club_id": state.clubs[1].id, "club_name": state.clubs[1].name, "wage": 3000}
	for level in 4:
		state.finances.agent_level = level
		state.pending_event = offer.duplicate()
		Career._prepare_transfer(state.finances, state.pending_event)
		var terms := Career.transfer_terms(state.pending_event)
		check(terms.rounds == [1, 2, 3, 2][level], "Agent patience")
		check(terms.net_bonus == [0, 5700, 5460, 5100][level], "Signing commission")
		check(state.pending_event.ceiling == (4248 if level == 3 else 3600), "Wage ceiling")
		if level == 3:
			Career.resolve_event(state, "negotiate")
			Career.resolve_event(state, "negotiate")
			check(state.pending_event.wage == 4248, "Agent ceiling unreachable")
		Career.resolve_event(state, "decline")
		check(state.finances.balance_eur == 2500 and state.transfer_log.is_empty(), "Decline paid out")
	state.finances.agent_level = 2
	state.pending_event = offer.duplicate()
	state.player.contract_years = 0
	Career.resolve_event(state, "negotiate")
	state = Career._normalise_loaded_state(JSON.parse_string(JSON.stringify(state)))
	check(state.pending_event.wage == 3300 and Career.transfer_terms(state.pending_event).rounds == 2, "Reload reset offer")
	root.get_node("CareerBridge").state = state
	var dashboard = load("res://scenes/career.tscn").instantiate()
	root.add_child(dashboard)
	check(dashboard.page.find_children("*", "Button", true, false).any(func(button): return "簽約金增加" in button.text), "Missing bonus action")
	Career.resolve_event(state, "negotiate")
	Career.resolve_event(state, "negotiate")
	check(state.pending_event.wage == 3600 and state.pending_event.patience == 20, "Ceiling consumed round")
	Career.resolve_event(state, "bonus")
	Career.resolve_event(state, "bonus")
	check(state.pending_event.signing_bonus == 24000 and state.finances.balance_eur == 2500, "Invalid bonus")
	Career.resolve_event(state, "accept")
	Career.resolve_event(state, "accept")
	check(state.player.contract_years == 3 and state.finances.weekly_gross_wage_eur == 3600, "Contract terms")
	check(state.finances.balance_eur == 24340 and state.finances.ledger.size() == 1, "Duplicate payment")
	check(state.transfer_log.size() == 1 and state.transfer_log[0].agent_fee == 2160, "Transfer history")
	state.finances.agent_level = 1
	check(not Career.hire_professional_agent(state), "Reputation gate")
	state.player.reputation = 25
	state.finances.balance_eur = 19999
	check(not Career.hire_professional_agent(state), "Unaffordable agent")
	state.finances.balance_eur = 20000
	state.day = 40
	check(Career.hire_professional_agent(state) and not Career.hire_professional_agent(state), "Duplicate hiring")
	check(state.finances.balance_eur == 0 and state.finances.ledger.back().amount_eur == -20000, "Annual fee")
	state = Career._normalise_loaded_state(JSON.parse_string(JSON.stringify(state)))
	check(state.finances.agent_until_day == 405 and state.finances.agent_level == 2, "Agent reload")
	state.day = 403
	Career.advance_one_day(state)
	check(Career.sign_sponsor(state, "local") and state.finances.sponsor_weekly_eur == 220, "Professional quote")
	Career.advance_one_day(state)
	check(state.finances.agent_level == 1 and state.finances.sponsor_weekly_eur == 220, "Expiry changed signed deal")
	check(state.finances.balance_eur == 0, "Unexpected automatic renewal")
	print("Transfer tests finished, failed = ", failed)
	quit(1 if failed else 0)
