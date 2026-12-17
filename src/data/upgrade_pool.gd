class_name UpgradePool
extends Resource
## 词条池：一局内所有可能出现在三选一里的升级。数值调整只需改 .tres。

@export var upgrades: Array[UpgradeDef] = []


## 过滤掉空引用与数据不合法的词条，抽取逻辑只从这份列表里选。
func valid_upgrades() -> Array[UpgradeDef]:
	var out: Array[UpgradeDef] = []
	for def in upgrades:
		if def != null and def.is_valid():
			out.append(def)
	return out
