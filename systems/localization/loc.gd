extends Node

signal language_changed(lang: String)

const DATA_EN := preload("res://systems/localization/loc_data_en.gd")
const DATA_KO := preload("res://systems/localization/loc_data_ko.gd")
const UI_FONT_PATH := "res://assets/ui/fonts/ui_font.tres"

static var current_lang: String = "en"
static var _instance: Node = null
static var _vi_from_en: Dictionary = {}
static var _split_en: Dictionary = {}
static var _split_ko: Dictionary = {}


func _ready() -> void:
	_instance = self
	_setup_multilingual_font()


func _setup_multilingual_font() -> void:
	if not ResourceLoader.exists(UI_FONT_PATH):
		return
	var base_res := ResourceLoader.load(UI_FONT_PATH) as Font
	if base_res == null:
		return
	var active_font: Font = base_res
	if base_res is FontVariation:
		var font_var := base_res.duplicate() as FontVariation
		if font_var != null:
			if not OS.has_feature("web"):
				var sf := SystemFont.new()
				sf.font_names = PackedStringArray(["Segoe UI Emoji", "Segoe UI", "Malgun Gothic", "Apple SD Gothic Neo", "Noto Sans KR", "sans-serif"])
				var fb: Array[Font] = font_var.fallbacks.duplicate()
				fb.append(sf)
				font_var.fallbacks = fb
			active_font = font_var
	ThemeDB.fallback_font = active_font
	var theme := ThemeDB.get_default_theme()
	if theme != null:
		theme.default_font = active_font


static func get_language() -> String:
	return current_lang


static func set_language(lang: String) -> void:
	var norm := lang.to_lower()
	if not (norm in ["en", "vi", "ko"]):
		norm = "en"
	if current_lang == norm:
		return
	current_lang = norm
	if is_instance_valid(_instance):
		var tree := _instance.get_tree()
		if tree != null:
			var gm := tree.get_root().get_node_or_null("GameManager")
			if gm != null and "language" in gm:
				gm.set("language", norm)
			if tree.current_scene != null:
				translate_tree(tree.current_scene)
		_instance.emit_signal("language_changed", norm)


static func _ensure_reverse_map() -> void:
	if not _vi_from_en.is_empty():
		return
	for vi_key: String in DATA_EN.MAP:
		var en_val: String = DATA_EN.MAP[vi_key]
		if not en_val.is_empty() and not _vi_from_en.has(en_val):
			_vi_from_en[en_val] = vi_key
		if "\n" in vi_key and "\n" in en_val:
			var vk_parts := vi_key.split("\n")
			var ev_parts := en_val.split("\n")
			if vk_parts.size() == ev_parts.size():
				for i in range(vk_parts.size()):
					var a := vk_parts[i].strip_edges()
					var b := ev_parts[i].strip_edges()
					if not a.is_empty() and not b.is_empty():
						if not _split_en.has(a):
							_split_en[a] = b
						if not _vi_from_en.has(b):
							_vi_from_en[b] = a
	for vi_key: String in DATA_KO.MAP:
		var ko_val: String = DATA_KO.MAP[vi_key]
		if not ko_val.is_empty() and not _vi_from_en.has(ko_val):
			_vi_from_en[ko_val] = vi_key
		if "\n" in vi_key and "\n" in ko_val:
			var vk_parts := vi_key.split("\n")
			var kv_parts := ko_val.split("\n")
			if vk_parts.size() == kv_parts.size():
				for i in range(vk_parts.size()):
					var a := vk_parts[i].strip_edges()
					var b := kv_parts[i].strip_edges()
					if not a.is_empty() and not b.is_empty():
						if not _split_ko.has(a):
							_split_ko[a] = b
						if not _vi_from_en.has(b):
							_vi_from_en[b] = a


static func t(src: String) -> String:
	if src.is_empty():
		return src
	_ensure_reverse_map()
	var vi_key: String = _vi_from_en.get(src, src)
	match current_lang:
		"vi":
			return vi_key
		"ko":
			if DATA_KO.MAP.has(vi_key):
				return DATA_KO.MAP[vi_key]
			if _split_ko.has(vi_key):
				return _split_ko[vi_key]
			if "\n" in vi_key:
				var parts := vi_key.split("\n")
				var any_hit := false
				for i in range(parts.size()):
					if DATA_KO.MAP.has(parts[i]):
						parts[i] = DATA_KO.MAP[parts[i]]
						any_hit = true
					elif _split_ko.has(parts[i]):
						parts[i] = _split_ko[parts[i]]
						any_hit = true
				if any_hit:
					return "\n".join(parts)
			if DATA_EN.MAP.has(vi_key):
				return DATA_EN.MAP[vi_key]
			if _split_en.has(vi_key):
				return _split_en[vi_key]
			return src
		_:
			if DATA_EN.MAP.has(vi_key):
				return DATA_EN.MAP[vi_key]
			if _split_en.has(vi_key):
				return _split_en[vi_key]
			if "\n" in vi_key:
				var parts := vi_key.split("\n")
				var any_hit := false
				for i in range(parts.size()):
					if DATA_EN.MAP.has(parts[i]):
						parts[i] = DATA_EN.MAP[parts[i]]
						any_hit = true
					elif _split_en.has(parts[i]):
						parts[i] = _split_en[parts[i]]
						any_hit = true
				if any_hit:
					return "\n".join(parts)
			return src


static func translate_tree(node: Node) -> void:
	if not is_instance_valid(node):
		return
	if node is Label or node is Button or node is RichTextLabel:
		var cur_txt: String = str(node.get("text"))
		var src_txt: String = str(node.get_meta("_loc_src")) if node.has_meta("_loc_src") else cur_txt
		if not src_txt.is_empty():
			if not node.has_meta("_loc_src"):
				node.set_meta("_loc_src", src_txt)
			var translated := t(src_txt)
			if translated != cur_txt:
				node.set("text", translated)
	var n := node.get_child_count()
	for i in range(n):
		translate_tree(node.get_child(i))
