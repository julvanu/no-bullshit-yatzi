class_name SoundSet
extends RefCounted
## One of the sets of sound effects the player can choose from ([constant SETTING]). Every set
## has the same cues, some in several variants so that no two knocks sound alike. To add one:
## make it (tools/art/make_sounds.py), add its id here, a choice to `game/settings_rows.tscn` and
## its name to localization/strings.csv.

const SETTING := &"game/sound_set"
const DEFAULT := "wood"
const IDS: Array[String] = ["wood", "hippo", "glass", "arcade"]
## Cue to number of variants. A die hits the board (table) or another die (clack), or rattles in
## the cup; the rest are single events.
const CUES: Dictionary[StringName, int] = {
	&"table": 4,
	&"clack": 3,
	&"cup": 3,
	&"place": 1,
	&"write": 1,
	&"yatzi": 1,
	&"unlock": 1,
	&"finish": 1,
	&"click": 1,
}

const _FOLDER := "res://assets/audio/sfx"

static var _sets: Dictionary[String, SoundSet] = {}

var id := DEFAULT
var _streams: Dictionary[StringName, Array] = {}


## The set with this id; the default one if there is none.
static func find(set_id: String) -> SoundSet:
	if set_id not in IDS:
		set_id = DEFAULT
	if not _sets.has(set_id):
		_sets[set_id] = SoundSet.new(set_id)
	return _sets[set_id]


## The set chosen in the settings.
static func chosen(settings: SettingsService) -> SoundSet:
	if settings == null or not settings.has_key(SETTING):
		return find(DEFAULT)
	return find(settings.get_value(SETTING) as String)


func _init(set_id := DEFAULT) -> void:
	id = set_id
	for cue in CUES:
		var variants: Array[AudioStream] = []
		for i in CUES[cue]:
			variants.append(load("%s/%s/%s_%d.wav" % [_FOLDER, id, cue, i + 1]) as AudioStream)
		_streams[cue] = variants


## One of the variants of a cue.
func stream(cue: StringName) -> AudioStream:
	return _streams[cue].pick_random() as AudioStream
