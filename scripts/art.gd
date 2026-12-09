class_name Art
## Cached texture lookup. Art.tex("enemies/cog_0_0") -> res://assets/enemies/cog_0_0.png
## Every sprite PNG already contains its 1px dark outline. "_w" files are the all-white flash variants.

static var _cache := {}

static func tex(path: String) -> Texture2D:
	if not _cache.has(path):
		_cache[path] = load("res://assets/" + path + ".png")
	return _cache[path]

static func has(path: String) -> bool:
	return ResourceLoader.exists("res://assets/" + path + ".png")
