extends RefCounted
class_name CharacterCatalog

const SHEETS: Dictionary = {
	"hero": preload("res://data/characters/hero.tres"),
	"vanguard": preload("res://data/characters/vanguard.tres"),
	"mage": preload("res://data/characters/mage.tres"),
	"scout": preload("res://data/characters/scout.tres"),
	"goblin": preload("res://data/characters/goblin.tres"),
	"wolf": preload("res://data/characters/wolf.tres"),
	"slime": preload("res://data/characters/slime.tres"),
	"assassin": preload("res://data/characters/assassin.tres"),
	"bruiser": preload("res://data/characters/bruiser.tres"),
}


static func sheet_for(character_id: String) -> CharacterSheet:
	var key := character_id.strip_edges().to_lower()
	if not SHEETS.has(key):
		push_error("Unknown character id: %s" % character_id)
		return null
	return SHEETS[key]


static func path_for(character_id: String) -> String:
	var sheet := sheet_for(character_id)
	if sheet == null:
		return ""
	return sheet.resource_path
