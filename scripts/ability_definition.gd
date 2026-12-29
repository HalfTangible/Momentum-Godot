extends Resource
class_name AbilityDefinition

enum Category { OFFENSIVE, DEFENSIVE, UTILITY }
enum Delivery { IMMEDIATE, DELAYED }

@export var ability_name: String = "New Ability"
@export var description: String = ""
@export var category: Category = Category.OFFENSIVE
@export var delivery: Delivery = Delivery.IMMEDIATE
@export_range(0, 99) var momentum_cost: int = 0
@export_range(0, 99) var damage: int = 0
@export_range(1, 10) var hits: int = 1
@export var momentum_cost_per_hit: bool = false
@export_range(0, 99) var shield_amount: int = 0
@export_range(0, 99) var grit_amount: int = 0
@export_range(0, 99) var ward_amount: int = 0
@export_range(0, 99) var cover_amount: int = 0
@export_range(0, 99) var momentum_bonus: int = 0
