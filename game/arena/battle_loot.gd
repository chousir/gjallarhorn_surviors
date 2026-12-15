class_name BattleLoot
extends RefCounted
## Battle 的掉落與拾取（battle.gd 已到 1000 行上限）：碎銀、磁鐵、寶箱、永久裝備與卡片、寵物蛋、
## 限時藥水（SX-31）、烤肉、回復祝福，以及魂晶帶的結算經驗（經驗等級差，03-formulas.md 第 21 節）。
## 全部是靜態函式、不持有 Battle。


## 怪物死亡時（loot_enabled）：依機率掉碎銀與磁鐵；菁英另外在原地掉一個寶箱（D-13），場上的寶箱已滿或
## 在災主戰期間改掉一筆碎銀。永久裝備與卡片另外擲（gear_rng）；藥水用自己的亂數（potion_rng）。
## 事件怪（evt_，金袋侏儒）不走這裡：獎勵由 GreedGnomes 給。
static func drop(battle: Battle, position: Vector2, type_index: int) -> void:
	if battle.enemies.type_ids[type_index].begins_with(GameData.EVENT_MONSTER_PREFIX):
		return
	if battle.gear_drops != null:
		for entry: Dictionary in battle.gear_drops.roll_kill(
			battle.type_rank_ids[type_index],
			battle.type_card_monsters[type_index],
			battle.stats.bonus(StatIds.DISCOVERY)
		):
			battle.drop_field.drop(position, entry, battle.map, battle.gear_rng)
	if battle.pet_eggs != null:
		var egg: String = battle.pet_eggs.roll(battle.type_card_monsters[type_index])
		if not egg.is_empty():
			battle.drop_field.drop(
				position, PetEggs.drop_data(egg), battle.map, battle.pet_eggs.rng
			)
	var rates: Dictionary = battle.loot_rates
	var silver_chance: float = float(rates.get("silver", 0.0))
	if silver_chance > 0.0 and battle.loot_rng.chance(silver_chance):
		battle.silver_pickups.drop(position, float(rates.get("silver_value", 0.0)))
	var magnet_chance: float = float(rates.get("magnet", 0.0))
	if magnet_chance > 0.0 and battle.loot_rng.chance(magnet_chance):
		battle.magnets.drop(position, 1.0)
	var rank: int = battle.enemies.type_rank[type_index]
	var calamity: bool = battle.director != null and battle.director.calamity.active
	battle.potions.on_kill(position, rank, calamity)
	if rank != EnemyManager.RANK_ELITE:
		return
	if calamity or not battle.chests.drop_at(position, battle.map):
		battle.silver_pickups.drop(position, battle.chests.overflow_silver)


## 碎銀、磁鐵、藥水的拾取，寶箱的接觸（allow_chests false：不開寶箱，打倒災主後的拾取時間）。
static func step(battle: Battle, delta: float, allow_chests: bool = true) -> void:
	var player: Vector2 = battle.motor.position
	battle.silver_pickups.step(delta, player)
	if battle.silver_pickups.collected_xp > 0.0:
		var gained: float = (
			battle.silver_pickups.collected_xp * (1.0 + battle.stats.bonus(StatIds.SILVER_GAIN))
		)
		battle.silver += gained
		battle.silver_earned += gained
	battle.magnets.step(delta, player)
	if battle.magnets.collected_xp > 0.0:
		battle.step_magnet = true
		battle.magnets_collected += roundi(battle.magnets.collected_xp)
		battle.pickups.attract_all()
		battle.silver_pickups.attract_all()
		battle.drop_field.attract_all()
		battle.potions.attract_all()
		if battle.interactables != null:
			battle.interactables.loot.bags.attract_all()
	if battle.potions.step(delta, player, battle.stats.block, battle.stats.scales):
		battle.refresh_stats()
	battle.drop_field.step(delta, player)
	if battle.interactables != null:
		battle.interactables.loot.collect(battle, delta)
	if not allow_chests:
		return
	var entered: bool = battle.chests.step(player)
	if battle.chests.touching_index() == ChestField.NONE:
		return
	# 站在寶箱上時，碎銀一夠就打開（不必走出去再進來）；碎銀不足的提示只在走進來的那一步。
	if battle.silver >= float(battle.chests.price()):
		battle.try_open_chest()
	elif entered:
		battle.step_chest_denied = true


## 烤肉（S1.7-12～13）：保底計時、拾取；每塊回復 max(30, 最大 HP × 15%) × (1 + 0.02 × VIT)。
static func step_meat(battle: Battle, delta: float) -> void:
	battle.meat.advance(delta)
	battle.step_meat_eaten = battle.meat.collect(delta, battle.motor.position)
	if battle.step_meat_eaten <= 0:
		return
	var each: float = Formulas.meat_heal(
		battle.run.max_hp,
		battle.stats.heal_multiplier(),
		battle.meat.heal_ratio,
		battle.meat.heal_min
	)
	battle.meat_healed += battle.run.heal(each * battle.step_meat_eaten)


## 回復祝福：每 periodic_heal_interval 秒回復最大 HP × 比例（沒有這項加成時不計時）。
static func step_periodic_heal(battle: Battle, delta: float) -> void:
	var ratio: float = battle.stats.bonus(StatIds.PERIODIC_HEAL)
	if ratio <= 0.0:
		return
	var interval: float = float(battle.loot_rates.get("periodic_heal_interval", 0.0))
	if interval <= 0.0:
		return
	battle.periodic_heal_timer += delta
	while battle.periodic_heal_timer >= interval:
		battle.periodic_heal_timer -= interval
		battle.run.heal(battle.run.max_hp * ratio)


## 經驗等級差的倍率（03-formulas.md 第 21 節）：exp_level 的 enabled 為 false（或缺少）時是 1；
## 否則 Curves.apply(exp_level, Base 等級 − 怪物等級)（halving：怪物等級較高時是 1）。
static func level_factor(exp_level: Dictionary, base_level: int, monster_level: int) -> float:
	if not bool(exp_level.get("enabled", false)):
		return 1.0
	return Curves.apply(exp_level, float(base_level - monster_level))


## 撿到魂晶時：局內經驗 × (1 + 經驗加成)；結算經驗（打折後與未打折）依 settlement_uses_xp_gain
## 決定要不要乘經驗加成（第 3 節第 18 項）。回傳這一步升了幾級。
static func collect_xp(battle: Battle) -> int:
	var gain: float = 1.0 + battle.stats.bonus(StatIds.XP_GAIN)
	var settle_gain: float = gain if battle.settlement_uses_xp_gain else 1.0
	return battle.run.add_xp(
		battle.pickups.collected_xp * gain,
		battle.pickups.collected_extra * settle_gain,
		battle.pickups.collected_xp * settle_gain
	)
