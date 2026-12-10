class_name ConditionDef
extends Resource
## One eye condition a weapon can inflict. Shared by server and client logic.
## Stacking rule: each hit adds `seconds_per_hit` up to `cap_seconds`; severity
## derives from time remaining. `fixed` conditions just refresh to the cap.

@export var id: StringName
@export var display_name: String
@export var seconds_per_hit: float = 1.0
@export var cap_seconds: float = 6.0
@export var fixed: bool = false
## Meaning depends on the condition (dioptres per second of myopia, cylinder
## dioptres of astigmatism ...). See VisionState.
@export var magnitude: float = 0.0
## Clinical-voice line for gun cards and the HUD.
@export var card_text: String
