class_name Trail
## Crash journal. The first time each kind of thing happens in a run (an enemy's move, a sound, an effect being drawn...)
## one line is appended to user://journal.txt and flushed at once. If the app dies, the last lines say what was new
## right before it. main.gd shows them on the next launch.

const PATH := "user://journal.txt"
static var _f: FileAccess
static var _seen := {}
static var _mx := Mutex.new()
static var _dirty := false
static var clock := ""              ## set by the game: "제3장 02:11"

static func begin() -> void:        ## a hunt starts: fresh journal
	_mx.lock()
	_seen.clear()
	_f = FileAccess.open(PATH, FileAccess.WRITE)
	_dirty = false
	_mx.unlock()

static func end() -> void:          ## the hunt was left normally
	_mx.lock()
	_f = null
	if FileAccess.file_exists(PATH): DirAccess.remove_absolute(PATH)
	_mx.unlock()

static func mark(key: String) -> void:
	if _f == null or _seen.has(key): return
	_mx.lock()
	_seen[key] = true
	if _f != null:
		_f.store_line(clock + " " + key)
		_f.flush()
		_dirty = true
	_mx.unlock()

## called at the start of every drawn frame: the frame that held the last new things got through the renderer
static func frame() -> void:
	if not _dirty or _f == null: return
	_mx.lock()
	_dirty = false
	_f.store_line("  ↳ 프레임 통과")
	_f.flush()
	_mx.unlock()

static func last(n: int) -> String:
	if not FileAccess.file_exists(PATH): return ""
	var lines: PackedStringArray = FileAccess.get_file_as_string(PATH).strip_edges().split("\n")
	return "\n".join(lines.slice(maxi(0, lines.size() - n)))
