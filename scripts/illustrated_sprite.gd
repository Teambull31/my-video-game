extends AnimatedSprite2D
## Chaque ligne contient quatre poses. Les directions gauches utilisent le miroir.
enum Actor { HERO, IMP, VILLAGER, PROWLER, SYLVAN, GOLEM, SPROUT }
@export var actor: Actor
@export var sheet: Texture2D

const HERO_ROW := [1, 0, 0, 0, 1, 2, 3, 2]


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	animation_changed.connect(_face)
	frame_changed.connect(_face)
	use_sheet(sheet)


func use_sheet(texture_sheet: Texture2D) -> void:
	sheet = texture_sheet
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	var poses: Array[AtlasTexture] = []
	for row: int in sheet.get_height() / 192:
		for column: int in 4:
			var texture := AtlasTexture.new()
			texture.atlas = sheet
			texture.region = Rect2(column * 192, row * 192, 192, 192)
			poses.append(texture)
	for d: int in 8:
		match actor:
			Actor.HERO:
				var base: int = HERO_ROW[d] * 4
				_sequence(frames, poses, "idle_%d" % d, [base], 1)
				_sequence(frames, poses, "run_%d" % d, [base + 1, base, base + 2, base], 10)
				_sequence(frames, poses, "pickup_%d" % d, [base + 3, base + 3, base + 1, base], 12, false)
			Actor.IMP, Actor.PROWLER, Actor.SYLVAN, Actor.GOLEM, Actor.SPROUT:
				var base := 0 if actor == Actor.IMP else (actor - Actor.PROWLER) * 4
				var heavy := actor in [Actor.SYLVAN, Actor.GOLEM]
				_sequence(frames, poses, "idle_%d" % d, [base, base, base, base + 3, base], 2 if heavy else 3)
				_sequence(frames, poses, "run_%d" % d, [base + 3, base + 1, base], 7 if heavy else 10)
				_sequence(frames, poses, "pickup_%d" % d, [base + 3, base + 2, base + 2, base], 11 if heavy else 14, false)
			Actor.VILLAGER:
				_sequence(frames, poses, "idle_%d" % d, [4 if d == 2 else 6], 1)
				_sequence(frames, poses, "run_%d" % d, [5, 6, 7, 6], 8)
	sprite_frames = frames
	play(&"idle_2")


func _face() -> void:
	var d := animation.get_slice("_", 1).to_int()
	flip_h = d in [3, 4, 5]
	if actor == Actor.HERO and d in [2, 6] and animation.begins_with("run"):
		flip_h = frame == 2


func _sequence(frames: SpriteFrames, poses: Array[AtlasTexture], id: StringName, indices: Array, fps: float, loop := true) -> void:
	frames.add_animation(id)
	frames.set_animation_speed(id, fps)
	frames.set_animation_loop(id, loop)
	for i: int in indices:
		frames.add_frame(id, poses[i])
