extends Control

const CareerEngine = preload("res://scripts/career_engine.gd")

var page: VBoxContainer
var name_input: LineEdit
var nationality_picker: OptionButton
var starting_country_picker: OptionButton
var position_picker: OptionButton
var preferred_foot_picker: OptionButton
var skin_tone_picker: OptionButton
var hair_color_picker: OptionButton
var hair_style_picker: OptionButton

func _ready() -> void:
	_build()

func _build() -> void:
	var background := ColorRect.new()
	background.color = Color("#101a22")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 40)
	margin.add_theme_constant_override("margin_right", 40)
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_theme_constant_override("margin_bottom", 30)
	add_child(margin)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(scroll)
	page = VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 12)
	scroll.add_child(page)
	_refresh()

func _refresh() -> void:
	for child in page.get_children():
		child.queue_free()
	if not CareerBridge.save_notice.is_empty():
		_add_label(CareerBridge.save_notice, 16, Color("#ffab91") if CareerBridge.save_failed else Color("#e5c77b"))
	if not CareerBridge.has_career():
		if CareerBridge.save_failed:
			_add_button("重試讀取", func():
				CareerBridge.load_career()
				_refresh()
			)
			return
		_build_new_career()
		return
	_build_dashboard()

func _build_new_career() -> void:
	_add_label("PLAYER CAREER SIMULATOR", 30, Color("#f4f1de"))
	_add_label("從 17 歲青訓球員開始，訓練、比賽並建立你的職業生涯。", 18, Color("#b7c9c8"))
	_add_label("球隊名稱依 2026-27 賽季名單快照；球員與球隊能力值為原型模擬資料。", 14, Color("#92a6a8"))
	name_input = LineEdit.new()
	name_input.placeholder_text = "球員姓名"
	name_input.text = "Alex Taylor"
	name_input.max_length = 24
	name_input.custom_minimum_size.y = 42
	page.add_child(name_input)
	nationality_picker = _add_picker_row("國籍", [
		{"label": "英格蘭", "value": "ENG"}, {"label": "西班牙", "value": "ESP"}, {"label": "德國", "value": "GER"}, {"label": "義大利", "value": "ITA"}, {"label": "法國", "value": "FRA"}
	])
	starting_country_picker = _add_picker_row("生涯起始國家", [
		{"label": "英格蘭", "value": "ENG"}, {"label": "西班牙", "value": "ESP"}, {"label": "德國", "value": "GER"}, {"label": "義大利", "value": "ITA"}, {"label": "法國", "value": "FRA"}
	])
	position_picker = _add_picker_row("場上位置", [
		{"label": "前鋒", "value": "Forward"}, {"label": "中場", "value": "Midfielder"}, {"label": "後衛", "value": "Defender"}, {"label": "守門員", "value": "Goalkeeper"}
	])
	preferred_foot_picker = _add_picker_row("慣用腳", [
		{"label": "右腳", "value": "Right"}, {"label": "左腳", "value": "Left"}
	])
	skin_tone_picker = _add_picker_row("膚色", [
		{"label": "淺", "value": "#f1c9a5"}, {"label": "自然", "value": "#dca879"}, {"label": "橄欖", "value": "#ad7651"}, {"label": "棕", "value": "#754a35"}, {"label": "深", "value": "#432b24"}
	])
	hair_color_picker = _add_picker_row("髮色", [
		{"label": "黑", "value": "#211b19"}, {"label": "棕", "value": "#54372b"}, {"label": "金", "value": "#b99853"}, {"label": "紅", "value": "#8f4935"}, {"label": "灰白", "value": "#c9c3b5"}
	])
	hair_style_picker = _add_picker_row("髮型", [
		{"label": "短髮", "value": "short"}, {"label": "捲髮", "value": "curly"}, {"label": "長髮", "value": "long"}, {"label": "平頭", "value": "buzz"}
	])
	_add_label("起始國家會決定 2026-27 賽季頂級／次級聯賽的真實球隊名單，以及原型 U19 青訓賽事；國籍則決定代表隊徵召。慣用腳會影響跨身傳球與射門準度。", 13, Color("#92a6a8"))
	_add_button("開始新生涯", func():
		var profile := {
			"nationality": _selected_value(nationality_picker, "ENG"),
			"starting_country": _selected_value(starting_country_picker, "ENG"),
			"position": _selected_value(position_picker, "Forward"),
			"preferred_foot": _selected_value(preferred_foot_picker, "Right"),
			"appearance": {
				"skin_tone": _selected_value(skin_tone_picker, "#dca879"),
				"hair_color": _selected_value(hair_color_picker, "#211b19"),
				"hair_style": _selected_value(hair_style_picker, "short")
			}
		}
		CareerBridge.new_career(name_input.text, profile)
		_refresh()
	)

func _show_forecast(title: String, forecast: Dictionary) -> void:
	var text := "%s  ·  固定週收支 €%+d  ·  下次結算後預計 €%d" % [title, forecast.recurring_eur, forecast.next_balance_eur]
	var color := Color("#9fd6ad")
	if forecast.covered_weeks == 0:
		text += "  ·  目前或下次結算將出現現金缺口"
		color = Color("#ffab91")
	elif forecast.covered_weeks > 0:
		text += "  ·  依目前收支可維持 %d 週" % forecast.covered_weeks
		color = Color("#ffab91") if forecast.covered_weeks <= 4 else Color("#e5c77b")
	_add_label(text, 14, color)

func _show_agent(state: Dictionary) -> void:
	var finances: Dictionary = state.finances
	var level := clampi(int(finances.agent_level), 0, 3)
	var name_zh: String = ["無經紀人", "在地經紀人", "專業經紀事務所", "超級經紀人"][level]
	_add_label("%s  ·  聲望 %.1f  ·  球會合約尚餘 %d 年" % [name_zh, state.player.reputation, state.player.get("contract_years", 0)], 15, Color("#d6e2d1"))
	if not state.loan.is_empty():
		_add_label("租借中  ·  季末返回 %s  ·  沿用母隊薪資與合約年限" % _club_name(str(state.loan.parent_id)), 15, Color("#e5c77b"))
	if level == 2:
		_add_label("專業服務剩餘 %d 天，到期自動轉回在地經紀人，既有報價和贊助條款照舊。" % maxi(0, int(finances.agent_until_day) - int(state.day)), 14, Color("#92a6a8"))
	elif level == 1:
		var fee := CareerEngine.AGENT_ANNUAL_FEE
		_add_label("專業事務所  ·  新贊助報價提高 25%，抽成 12%  ·  轉會談判耐心 +10，簽約金抽成 9%", 14, Color("#c4d0cc"))
		if state.player.reputation >= CareerEngine.AGENT_REPUTATION and finances.balance_eur >= fee:
			_show_forecast("支付年費後", CareerEngine.weekly_forecast(finances, fee))
			_add_button("聘用專業事務所 365 天（一次支付 €%d）" % fee, func(): CareerBridge.hire_professional_agent(); _refresh())
		else:
			_add_label("聘用條件  ·  聲望 %d  ·  年費 €%d" % [CareerEngine.AGENT_REPUTATION, fee], 13, Color("#92a6a8"))

func _show_sponsors(state: Dictionary) -> void:
	var contract: Dictionary = state.finances.sponsor_contract
	if not contract.is_empty():
		var until_bonus := (int(contract.weeks) - 1) % 13 + 1
		_add_label("%s  ·  合約剩 %d 週  ·  %d 週後結算出場獎金 €%d  ·  進度 %d / %d 場" % [contract.title, contract.weeks, until_bonus, contract.bonus, contract.appearances, contract.target], 14, Color("#e5c77b"))
		return
	for offer in CareerEngine.sponsor_offers(state):
		_add_label("%s  ·  %d 週  ·  每週 €%d  ·  每 13 週出場滿 %d 場另領 €%d  ·  已扣經紀費 %d%%" % [offer.title, offer.weeks, offer.weekly, offer.target, offer.bonus, offer.commission], 14, Color("#c4d0cc"))
		if offer.eligible:
			_add_button("簽約「%s」" % offer.title, func():
				CareerBridge.sign_sponsor(offer.id)
				_refresh()
			)
		else:
			_add_label("需要聲望 %d，目前 %.1f" % [offer.reputation, state.player.reputation], 13, Color("#92a6a8"))

func _build_dashboard() -> void:
	var state: Dictionary = CareerBridge.state
	var player: Dictionary = state.player
	var club := _club_name(str(player.club_id))
	var league_id := int(_club(str(player.club_id)).league)
	var league := CareerEngine.league_name(state, league_id)
	var world_name := str(state.get("world", {}).get("name_zh", "英格蘭"))
	_add_label("CAREER HUB  ·  %s  ·  %s" % [CareerEngine.date_label(state), world_name], 26, Color("#f4f1de"))
	_add_label("真實球會名稱 · %s 賽季名單（截至 %s）· 球隊能力值與賽果為原型模擬" % [state.world.get("roster_season", "2026-27"), state.world.get("roster_as_of", "2026-12-17")], 13, Color("#92a6a8"))
	_add_label("%s  ·  %d 歲  ·  %s  ·  OVR %d  ·  %s / %s" % [player.name, player.age, _position_name(str(player.position)), CareerEngine.player_overall(state), club, league], 18, Color("#d6e2d1"))
	_add_label("國籍 %s  ·  起始國家 %s  ·  慣用腳 %s" % [_country_name(str(player.get("nationality", "ENG"))), _country_name(str(player.get("starting_country", "ENG"))), "左腳" if str(player.get("preferred_foot", "Right")) == "Left" else "右腳"], 14, Color("#b7c9c8"))
	var youth_status := "U19 資格至 18 歲" if int(player.age) >= 19 else CareerEngine.youth_league_name(state, league_id)
	_add_label("青訓隊：%s  ·  %s" % [_youth_team_name(state, str(player.get("youth_team_id", ""))), youth_status], 14, Color("#b7c9c8"))
	_add_label("體能 %.0f   狀態 %.0f   士氣 %.0f   教練信任 %.0f   傷停 %d 日" % [player.fitness, player.sharpness, player.morale, player.coach_trust, player.injury_days], 16, Color("#a8c7b5"))
	_add_label("性格  職業素養 %.0f  團隊 %.0f  心態 %.0f  野心 %.0f  ·  教練：%s" % [player.personality.professionalism, player.personality.team_orientation, player.personality.match_mentality, player.personality.ambition, {"strict": "鐵血紀律型", "attacking": "鼓勵進攻型", "youth": "重用青訓型"}.get(str(state.coach_style), str(state.coach_style))], 14, Color("#b7c9c8"))
	_add_label("生涯等級 %d  ·  XP %d  ·  可用能力點 %d  ·  動態潛力 %d" % [player.level, player.xp, player.skill_points, player.dynamic_potential], 15, Color("#e5c77b"))
	_add_label("賽季 %d  ·  出場 %d  ·  進球 %d  ·  助攻 %d  ·  國家隊 %d 場  ·  一隊獎盃 %d  ·  U19 冠軍 %d" % [state.season, state.career_stats.appearances, state.career_stats.goals, state.career_stats.assists, state.career_stats.international_caps, state.career_stats.trophies, state.career_stats.get("youth_trophies", 0)], 15, Color("#d6e2d1"))
	var finances: Dictionary = state.finances
	var forecast := CareerEngine.weekly_forecast(finances)
	_add_label("個人帳戶 €%d  ·  稅後週薪 €%d  ·  贊助 €%d／週  ·  週支出 €%d  ·  待領獎金 €%d" % [finances.balance_eur, forecast.gross_wage_eur - forecast.tax_eur, forecast.sponsor_eur, forecast.expenses_eur, forecast.performance_bonus_eur], 15, Color("#9fd6ad"))
	_show_forecast("現金預估", forecast)
	_show_agent(state)
	_show_sponsors(state)
	var latest_weekly_settlement: Dictionary = {}
	for finance_entry in finances.ledger:
		if str(finance_entry.get("type", "")) == "weekly_settlement":
			latest_weekly_settlement = finance_entry
	if not latest_weekly_settlement.is_empty():
		if int(latest_weekly_settlement.get("sponsor_bonus_eur", 0)) > 0:
			_add_label("本週另領贊助出場獎金 €%d" % latest_weekly_settlement.sponsor_bonus_eur, 14, Color("#9fd6ad"))
		var paid_net_wage: int = int(latest_weekly_settlement.gross_wage_eur) - int(latest_weekly_settlement.tax_eur)
		_add_label("最近週結算：%s  ·  現金流 %+d EUR（稅後薪資 %d、獎金 %d、支出 %d）" % [latest_weekly_settlement.date, latest_weekly_settlement.amount_eur, paid_net_wage, latest_weekly_settlement.performance_bonus_eur, latest_weekly_settlement.expenses_eur], 13, Color("#92a6a8"))
	_add_label("投資本金：穩健 €%d  ·  進取 €%d" % [finances.conservative_principal_eur, finances.aggressive_principal_eur], 14, Color("#c4d0cc"))
	_add_label("每季結算：穩健型年化 +5%～8%；進取型年化 -15%～+35%，虧損會降低進取型本金。" , 13, Color("#92a6a8"))
	for index in range(finances.ledger.size() - 1, -1, -1):
		var investment_entry: Dictionary = finances.ledger[index]
		if str(investment_entry.get("type", "")) == "investment_return":
			_add_label("最近投資結算：%s  ·  %s 報酬 %+d EUR（年化 %.1f%%）" % [investment_entry.date, "穩健" if investment_entry.investment == "conservative" else "進取", investment_entry.return_eur, float(investment_entry.annual_rate) * 100.0], 13, Color("#92a6a8"))
			break
	var investment_row := HBoxContainer.new()
	page.add_child(investment_row)
	if int(finances.balance_eur) >= 100000:
		_add_button_to(investment_row, "投入穩健 €100,000", func(): CareerBridge.invest("conservative"); _refresh())
	if int(finances.balance_eur) >= 500000:
		_add_button_to(investment_row, "投入進取 €500,000", func(): CareerBridge.invest("aggressive"); _refresh())
	if int(finances.conservative_principal_eur) > 0:
		_add_button_to(investment_row, "撤回穩健本金", func(): CareerBridge.divest("conservative"); _refresh())
	if int(finances.aggressive_principal_eur) > 0:
		_add_button_to(investment_row, "撤回進取本金", func(): CareerBridge.divest("aggressive"); _refresh())
	var physio := CareerEngine.physio_info(finances)
	_add_label("私人理療 Lv.%d  ·  週費 €%d  ·  恢復 +%d%%  ·  傷病風險 -%d%%  ·  復健天數 -%d%%" % [physio.level, physio.weekly_cost, physio.recovery_bonus_percent, physio.injury_reduction_percent, physio.rehab_reduction_percent], 14, Color("#c4d0cc"))
	if not physio.is_max_level:
		_add_label("升至 Lv.%d：建置 €%d，之後每週 €%d" % [physio.level + 1, physio.next_setup_cost, physio.next_weekly_cost], 13, Color("#92a6a8"))
		if int(finances.balance_eur) >= int(physio.next_setup_cost):
			_show_forecast("理療升級後", CareerEngine.weekly_forecast(finances, physio.next_setup_cost, physio.next_weekly_cost - physio.weekly_cost))
			_add_button("升級私人理療團隊", func(): CareerBridge.upgrade_physio(); _refresh())
		else:
			_add_label("目前現金不足以支付此級別建置費。", 13, Color("#e6a69e"))
	var personal_coach := CareerEngine.personal_coach_info(finances, player)
	_add_label("私人教練 Lv.%d  ·  週費 €%d  ·  訓練成長 +%d%%  ·  訓練體能成本 +%d%%  ·  專注度下限 %d" % [personal_coach.level, personal_coach.weekly_cost, personal_coach.growth_bonus_percent, personal_coach.fitness_cost_percent, personal_coach.sharpness_floor], 14, Color("#c4d0cc"))
	if not personal_coach.is_max_level:
		_add_label("升至 Lv.%d：之後每週 €%d%s" % [personal_coach.level + 1, personal_coach.next_weekly_cost, " · 需要聲望 %d" % personal_coach.required_reputation if personal_coach.required_reputation > 0 else ""], 13, Color("#92a6a8"))
		if personal_coach.has_reputation:
			_show_forecast("教練升級後", CareerEngine.weekly_forecast(finances, 0, personal_coach.next_weekly_cost - personal_coach.weekly_cost))
			_add_button("聘請／升級私人教練", func(): CareerBridge.upgrade_personal_coach(); _refresh())
		else:
			_add_label("目前聲望 %.1f，尚未達到升級門檻。" % float(player.get("reputation", 0.0)), 13, Color("#e6a69e"))
	_add_separator()
	_add_label("本週安排：%s" % _training_name(str(player.training_focus)), 18, Color("#f4f1de"))
	var training_row := HBoxContainer.new()
	page.add_child(training_row)
	_add_button_to(training_row, "技術訓練", func(): _set_training("technical"))
	_add_button_to(training_row, "體能訓練", func(): _set_training("physical"))
	_add_button_to(training_row, "戰術／心理", func(): _set_training("mental"))
	_add_button_to(training_row, "休息恢復", func(): _set_training("rest"))
	if int(player.skill_points) > 0:
		var skill_row := HBoxContainer.new()
		page.add_child(skill_row)
		_add_button_to(skill_row, "+速度", func(): _spend_point("pace"))
		_add_button_to(skill_row, "+射門", func(): _spend_point("finishing"))
		_add_button_to(skill_row, "+傳球", func(): _spend_point("short_pass"))
		_add_button_to(skill_row, "+體能", func(): _spend_point("stamina"))
	_add_separator()
	_build_pending_event(state)
	_build_fixture_actions(state)
	_add_label("積分榜 · %s" % league, 19, Color("#f4f1de"))
	_build_table(state, league_id)
	_add_label("青訓積分榜 · %s" % CareerEngine.youth_league_name(state, league_id), 19, Color("#f4f1de"))
	_build_youth_table(state, league_id)
	_add_label("射手榜 · 進球 / 助攻", 17, Color("#f4f1de"))
	var scorers := CareerEngine.sorted_scorers(state)
	if scorers.is_empty():
		_add_label("本賽季尚無已登記的進球。", 14, Color("#92a6a8"))
	else:
		for index in range(mini(5, scorers.size())):
			var scorer: Dictionary = scorers[index]
			_add_label("%d. %s  ·  %d 球 / %d 助攻" % [index + 1, scorer.name, scorer.goals, scorer.assists], 14, Color("#c4d0cc"))
	_add_separator()
	var actions := HBoxContainer.new()
	page.add_child(actions)
	_add_button_to(actions, "推進 1 天", func():
		CareerBridge.advance_day()
		_refresh()
	)
	_add_button_to(actions, "快轉至下一事件", func():
		CareerBridge.advance_to_event()
		_refresh()
	)
	_add_button_to(actions, "儲存生涯", func():
		var saved := CareerBridge.save_career()
		_refresh()
		if saved:
			_add_label("已儲存到本機 user://career_save.json", 14, Color("#9fd6ad"))
	)
	_add_label("背景賽事以原型攻／中／防估值與 Poisson 進球模型模擬；聯賽名單依來源快照，青年賽制與賽程為簡化原型。", 13, Color("#92a6a8"))

func _build_pending_event(state: Dictionary) -> void:
	var event: Dictionary = state.pending_event
	if event.is_empty(): return
	_add_separator()
	if str(event.get("type", "")) == "career_choice":
		_add_label(str(event.headline), 19, Color("#e5c77b"))
		_add_label(str(event.body), 15, Color("#d6e2d1"))
		var choices_row := HBoxContainer.new()
		page.add_child(choices_row)
		for choice in event.choices:
			_add_button_to(choices_row, str(choice.label), Callable(self, "_resolve_career_choice").bind(str(choice.id)))
		return
	var row := HBoxContainer.new()
	page.add_child(row)
	match str(event.type):
		"transfer_offer", "contract_expiry":
			var offer_label := "轉會邀請" if not bool(event.get("negotiated", false)) else "談判後條件"
			var expired := str(event.type) == "contract_expiry"
			if expired:
				offer_label = "留隊續約" if event.renewal else "自由轉會"
			var terms := CareerEngine.transfer_terms(event)
			_add_label_to(row, "%s  ·  %s  ·  %d 年  ·  週薪 €%d（現薪 €%d）" % [offer_label, event.club_name, event.years, event.wage, state.finances.weekly_gross_wage_eur], 17, Color("#e5c77b"))
			_add_label("實領簽約金 €%d  ·  已扣經紀費 €%d  ·  剩餘 %d 次還價" % [terms.net_bonus, terms.agent_fee, terms.rounds], 15, Color("#c4d0cc"))
			row = HBoxContainer.new()
			page.add_child(row)
			if terms.rounds > 0 and terms.next_wage > event.wage:
				_add_button_to(row, "週薪提高至 €%d" % terms.next_wage, func(): CareerBridge.resolve_event("negotiate"); _refresh())
			if terms.rounds > 0 and terms.bonus_raise > 0:
				_add_button_to(row, "簽約金增加 €%d（扣費前）" % terms.bonus_raise, func(): CareerBridge.resolve_event("bonus"); _refresh())
			_add_button_to(row, "接受續約" if expired and event.renewal else "接受轉會", func(): CareerBridge.resolve_event("accept"); _refresh())
			if expired:
				if event.has("alternative"):
					_add_button("比較另一份報價  ·  %s  ·  週薪 €%d" % [event.alternative.club_name, event.alternative.wage], func(): CareerBridge.resolve_event("compare"); _refresh())
				if event.renewal:
					_add_button("原薪留隊 1 年，不領簽約金", func(): CareerBridge.resolve_event("short"); _refresh())
				else:
					_add_label("免轉會費，換隊後教練信任重設為 40。", 14, Color("#e5c77b"))
			else:
				_add_button_to(row, "婉拒", func(): CareerBridge.resolve_event("decline"); _refresh())
				if CareerEngine.can_take_loan(state):
					_add_button("改為租借至季末  ·  維持原週薪 €%d，不領簽約金" % state.finances.weekly_gross_wage_eur, func(): CareerBridge.resolve_event("loan"); _refresh())
		"international_callup":
			_add_label_to(row, "國家隊徵召：%s" % event.team, 17, Color("#e5c77b"))
			_add_button_to(row, "接受徵召", func(): CareerBridge.resolve_event("accept"); _refresh())
			_add_button_to(row, "婉拒", func(): CareerBridge.resolve_event("decline"); _refresh())
		"media":
			_add_label_to(row, str(event.headline), 17, Color("#e5c77b"))
			_add_button_to(row, "冷靜回應", func(): CareerBridge.resolve_event("calm"); _refresh())
			_add_button_to(row, "強硬回應", func(): CareerBridge.resolve_event("bold"); _refresh())

func _build_fixture_actions(state: Dictionary) -> void:
	var fixture: Dictionary = state.pending_fixture
	if fixture.is_empty():
		fixture = _next_fixture(state)
		if fixture.is_empty():
			_add_label("目前沒有待處理賽事。推進日曆以進入下一輪。", 16, Color("#b7c9c8"))
			return
	var actions := HBoxContainer.new()
	page.add_child(actions)
	var is_pending: bool = not state.pending_fixture.is_empty()
	_add_label_to(actions, ("今日賽事：" if is_pending else "下一場：") + CareerEngine.fixture_label(state, fixture), 17, Color("#b7c9c8"))
	if is_pending:
		var selection := CareerEngine.selection_forecast(state, fixture)
		var role_text: String = {"starter": "預計先發", "substitute": "預計替補", "unused": "預計未入選", "injured": "傷停中", "ineligible": "不符合本賽事年齡"}[selection.role]
		_add_label("教練評估：%s  ·  信任 %.0f  ·  同位置能力基準 %.0f  ·  預計出場 %d 分鐘" % [role_text, state.player.coach_trust, selection.get("position_strength", 0), selection.minutes], 15, Color("#e5c77b"))
		if int(state.player.injury_days) <= 0:
			_add_button_to(actions, "親自上場", func(): _enter_match())
		else:
			_add_label_to(actions, "傷停中，無法出賽。", 15, Color("#e6a69e"))
		_add_button_to(actions, "依教練安排模擬", func(): CareerBridge.simulate_manager_selected_match(); _refresh())
		_add_button_to(actions, "模擬賽果／確認未出場", func(): CareerBridge.simulate_unused_substitute(); _refresh())

func _build_table(state: Dictionary, league_id: int) -> void:
	_add_label("#   球隊                         賽   勝   和   敗    +/-   分", 14, Color("#92a6a8"))
	var table := CareerEngine.sorted_table(state, league_id)
	for index in range(table.size()):
		var row: Dictionary = table[index]
		var club: Dictionary = row.club
		var stats: Dictionary = row.stats
		var mark := " ▶" if str(club.id) == str(state.player.club_id) else ""
		_add_label("%2d  %-24s %2d   %2d   %2d   %2d   %+3d   %2d%s" % [index + 1, club.name, stats.played, stats.won, stats.drawn, stats.lost, stats.gd, stats.points, mark], 14, Color("#f2e8cf") if mark != "" else Color("#c4d0cc"))

func _build_youth_table(state: Dictionary, league_id: int) -> void:
	_add_label("#   青訓球隊                     賽   勝   和   敗    +/-   分", 14, Color("#92a6a8"))
	var table := CareerEngine.sorted_youth_table(state, league_id)
	for index in range(table.size()):
		var row: Dictionary = table[index]
		var club: Dictionary = row.club
		var stats: Dictionary = row.stats
		var mark := " ▶" if str(club.id) == str(state.player.club_id) else ""
		_add_label("%2d  %-24s %2d   %2d   %2d   %2d   %+3d   %2d%s" % [index + 1, str(club.name) + " U19", stats.played, stats.won, stats.drawn, stats.lost, stats.gd, stats.points, mark], 14, Color("#f2e8cf") if mark != "" else Color("#c4d0cc"))

func _enter_match() -> void:
	var payload := CareerBridge.prepare_match()
	if payload.is_empty(): return
	get_tree().change_scene_to_file("res://scenes/main.tscn")

func _next_fixture(state: Dictionary) -> Dictionary:
	var candidates: Array = []
	for fixture in state.fixtures + state.get("youth_fixtures", []):
		if str(fixture.get("competition", "")) == "youth_league" and int(state.player.get("age", 17)) >= 19:
			continue
		if not fixture.played and (str(fixture.home) == str(state.player.club_id) or str(fixture.away) == str(state.player.club_id)):
			candidates.append(fixture)
	if candidates.is_empty(): return {}
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.date_day) < int(b.date_day))
	return candidates[0]

func _set_training(focus: String) -> void:
	CareerBridge.set_training_focus(focus)
	_refresh()

func _resolve_career_choice(choice_id: String) -> void:
	CareerBridge.resolve_event(choice_id)
	_refresh()

func _spend_point(attribute: String) -> void:
	CareerBridge.spend_skill_point(attribute)
	_refresh()

func _club(club_id: String) -> Dictionary:
	for club in CareerBridge.state.clubs:
		if str(club.id) == club_id: return club
	return CareerBridge.state.clubs[0]

func _club_name(club_id: String) -> String:
	return str(_club(club_id).name)

func _youth_team_name(state: Dictionary, youth_team_id: String) -> String:
	for youth_team in state.get("youth_teams", []):
		if str(youth_team.get("id", "")) == youth_team_id:
			return str(youth_team.get("name", youth_team_id))
	return youth_team_id

func _training_name(focus: String) -> String:
	return {"technical": "技術", "physical": "體能", "mental": "戰術／心理", "rest": "休息"}.get(focus, focus)

func _add_picker_row(caption: String, items: Array) -> OptionButton:
	var row := HBoxContainer.new()
	page.add_child(row)
	_add_label_to(row, caption, 15, Color("#d6e2d1"))
	var picker := OptionButton.new()
	picker.custom_minimum_size = Vector2(220, 38)
	for item in items:
		var index := picker.item_count
		picker.add_item(str(item.label))
		picker.set_item_metadata(index, item.value)
	row.add_child(picker)
	return picker

func _selected_value(picker: OptionButton, fallback: String) -> String:
	if picker == null or picker.item_count == 0 or picker.selected < 0:
		return fallback
	var value: Variant = picker.get_item_metadata(picker.selected)
	return str(value) if value != null else fallback

func _country_name(code: String) -> String:
	return {"ENG": "英格蘭", "ESP": "西班牙", "GER": "德國", "ITA": "義大利", "FRA": "法國"}.get(code, code)

func _position_name(position: String) -> String:
	return {"Forward": "前鋒", "Midfielder": "中場", "Defender": "後衛", "Goalkeeper": "守門員"}.get(position, position)

func _add_separator() -> void:
	var line := HSeparator.new()
	page.add_child(line)

func _add_label(text: String, size: int = 16, color: Color = Color.WHITE) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(label)
	return label

func _add_label_to(parent: Control, text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func _add_button(text: String, callback: Callable) -> Button:
	return _add_button_to(page, text, callback)

func _add_button_to(parent: Control, text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 38)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button
