extends CanvasLayer
class_name DanangItemPickupShowcase

## Thin Map-2 adapter over the shared ItemPickupShowcase modal so Map 1 & Map 2
## share one evolution animation, silhouette shader, and pause/unpause pipeline.

const CoreShowcase := preload("res://scenes/ui/hud/item_pickup_showcase.gd")
const STORY_EVOLUTION_KINDS := ["shard", "sword", "armor", "warden_chest", "iphone"]
const S3_EVOLVED_CHIP_TEX: Texture2D = preload("res://assets/items/s3_chip_pixel.png")

static func _get_silhouette_shader() -> Shader:
	return CoreShowcase._get_silhouette_shader()

static func show_pickup(
	tree: SceneTree,
	title_txt: String,
	info_txt: String,
	accent: Color = Color(0.35, 0.92, 1.0),
	tex: Texture2D = null,
	kind: String = "shard",
	_duration_sec: float = 2.6,
	evolved_tex: Texture2D = null
) -> CanvasLayer:
	if tree != null and tree.root != null:
		var gm := tree.root.get_node_or_null("GameManager")
		if gm != null and gm.has_method("record_story_quote") and not title_txt.is_empty():
			gm.call("record_story_quote", title_txt, info_txt, "Vật phẩm & Cốt truyện")
	var evo_tex := evolved_tex
	if evo_tex == null and title_txt.contains("S3"):
		evo_tex = S3_EVOLVED_CHIP_TEX
	var evo := (kind in STORY_EVOLUTION_KINDS) or evo_tex != null
	return CoreShowcase.show_pickup(
		tree, kind, title_txt, PackedStringArray([info_txt]),
		Vector2.ZERO, accent, tex, Callable(), null, "", evo_tex, 1 if evo else 0
	)
