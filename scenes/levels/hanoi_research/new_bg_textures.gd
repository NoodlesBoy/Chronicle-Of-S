@tool
extends RefCounted

const TEXTURE_PATHS: Dictionary = {
	"R01": "res://assets/Background/SquareSet/R01_square.png",
	"R01_FAR": "res://assets/Background/R01/R01_Background_FAR.png",
	"R01_MID": "res://assets/Background/R01/R01_Background_MID.png",
	"R02": "res://assets/Background/SquareSet/R02_square.png",
	"SECRET": "res://assets/Background/SquareSet/Secret_square.png",
	"R03": "res://assets/Background/R03/R03_Lab_Corridor_Pixel.png",
	"R04": "res://assets/Background/SquareSet/R04_square.png",
	"R05": "res://assets/Background/SquareSet/R05_square.png",
	"GLOBAL_FAR": "res://assets/Background/GlobalSet/global_far.jpg",
	"GLOBAL_MID": "res://assets/Background/GlobalSet/global_mid.jpg",
	"GLOBAL_NEAR": "res://assets/Background/GlobalSet/global_near.jpg",
	"WORLD_FAR": "res://assets/Background/GlobalSet/global_far.jpg",
}

static var _tex_cache: Dictionary = {}

static func get_zone_texture(zone_id: String) -> Texture2D:
	if _tex_cache.has(zone_id):
		return _tex_cache[zone_id] as Texture2D
	if TEXTURE_PATHS.has(zone_id):
		var path: String = TEXTURE_PATHS[zone_id]
		var tex: Texture2D = load(path) as Texture2D
		if tex != null:
			_tex_cache[zone_id] = tex
			return tex
	return null
