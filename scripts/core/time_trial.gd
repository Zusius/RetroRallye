extends RefCounted
## Zeitjagd: alle Strecken nach Kategorien. Die Klassiker gibt es bei jedem Wetter, eine Strecke der Karriere nur
## bei dem Wetter, das dort vorkommt. Alle fahren den Falken; auf den Strecken der Karriere sind für alle dieselben
## Reifen drauf, sonst käme er auf Eis und im Tiefsand kaum voran.

const Stages := preload("res://scripts/track/stages.gd")
const Career := preload("res://scripts/core/career.gd")
const Data := preload("res://scripts/track/time_trial_data.gd")

const GROUPS := ["KLASSIKER", "HEIMAT", "KÜSTE", "GEBIRGE", "NORDEN", "WÜSTE"]   ## ab 1 die Regionen der Karriere

static var _lists := []            ## je Kategorie die Kennungen der Strecken
static var _rally := {}            ## Kennung -> Rallye der Karriere


## Strecken einer Kategorie, in der Karriere nach Rallyes sortiert
static func stages(group: int) -> Array:
	if _lists.is_empty():
		_lists.append(Stages.ORDER)
		for i in Career.REGIONS.size():
			_lists.append([])
		for id: String in Career.RALLIES:
			for leg: Array in Career.RALLIES[id].legs:
				_lists[Career.region_of(id) + 1].append(leg[0])
				_rally[leg[0]] = id
	return _lists[group]


static func count() -> int:
	return Stages.ORDER.size() + Data.STAGES.size()


## 0 = Klassiker, auch wenn die Strecke in keiner Kategorie steht
static func group_of(id: String) -> int:
	for g in GROUPS.size():
		if id in stages(g):
			return g
	return 0


static func has(id: String) -> bool:
	return id in Stages.ORDER or Data.STAGES.has(id)


static func weathers(id: String) -> Array:
	return Data.STAGES[id][1].keys() if Data.STAGES.has(id) else Stages.CONDITIONS


## Das gewünschte Wetter, wenn es das hier gibt, sonst das übliche
static func weather_for(id: String, wish: String) -> String:
	var list := weathers(id)
	return wish if wish in list else list[0]


static func km(id: String) -> String:
	return "%.1f" % (Data.STAGES[id][0] / 1000.0) if Data.STAGES.has(id) else String(Stages.DATA[id].length_km)


## Name der Rallye, in der die Strecke vorkommt; leer bei den Klassikern
static func rally_title(id: String) -> String:
	stages(0)
	return Career.RALLIES[_rally[id]].title if _rally.has(id) else ""


static func tires(id: String, cond: String) -> String:
	return Data.STAGES[id][1].get(cond, "") if Data.STAGES.has(id) else ""


## Ausstattung für car.set_kit(); leer = Falke im Serienzustand
static func kit(id: String, cond: String) -> Dictionary:
	var sort := tires(id, cond)
	return {"car": "falke", "tires": sort} if sort != "" else {}


## So viele Strecken der Kategorie haben schon eine Zeit
static func driven(group: int, boards: Dictionary) -> int:
	return stages(group).filter(func(id: String) -> bool:
		return weathers(id).any(func(c: String) -> bool: return not boards.get(Stages.run_id(id, c), []).is_empty())).size()
