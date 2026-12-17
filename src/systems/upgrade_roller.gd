class_name UpgradeRoller
extends RefCounted
## 三选一词条的抽取。结果只取决于 GameRNG.seed_value 与 stream_id，
## 与战斗过程无关，因此同一 Seed 下同一房间的选项永远一致。

const STREAM_BASE := 5000

## 稀有度权重，数值越大越常出现。
const RARITY_WEIGHTS := {
	UpgradeDef.Rarity.COMMON: 60,
	UpgradeDef.Rarity.RARE: 30,
	UpgradeDef.Rarity.EPIC: 10,
}


## 从词条池里抽 count 条不重复的词条。池不足时返回全部可用词条。
static func roll(pool: UpgradePool, count: int, stream_id: int) -> Array[UpgradeDef]:
	var picked: Array[UpgradeDef] = []
	if pool == null or count <= 0:
		return picked
	var remaining := pool.valid_upgrades()
	if remaining.is_empty():
		push_error("[UpgradeRoller] 词条池为空或全部数据无效")
		return picked

	var rng := GameRNG.fork(STREAM_BASE + stream_id)
	var picks := mini(count, remaining.size())
	for i in range(picks):
		var index := _pick_weighted(rng, remaining)
		picked.append(remaining[index])
		remaining.remove_at(index)
	return picked


static func _pick_weighted(rng: RandomNumberGenerator, candidates: Array[UpgradeDef]) -> int:
	var total := 0
	for def in candidates:
		total += int(RARITY_WEIGHTS.get(def.rarity, 1))
	var ticket := rng.randi_range(1, total)
	var acc := 0
	for i in range(candidates.size()):
		acc += int(RARITY_WEIGHTS.get(candidates[i].rarity, 1))
		if ticket <= acc:
			return i
	return candidates.size() - 1
