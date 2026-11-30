extends Resource
class_name Chart

class BeatSegment:
	var time: float
	var beat: float
	var bpm: float
	var index: int

enum CourseType {
	EASY,
	NORMAL,
	HARD,
	ONI,
	EDIT,
	URA = 4,
	TOWER,
	DAN,
}

enum ChartFlags {
	NONE = 0,
	BMSCROLL = (1 << 0),
	HBSCROLL = (1 << 1),
}

var song: Song

@export var course_type: CourseType = CourseType.ONI
@export var level: int = 0
@export var balloons: PackedInt32Array
@export var balloon_nor: PackedInt32Array
@export var balloon_exp: PackedInt32Array
@export var balloon_mas: PackedInt32Array
@export var score_init: int = 300
@export var score_diff: int = 1000
@export var hidden_branch: bool = false
@export var flags: int = 0

@export var notes: Array[Note]
@export var barlines: Array[Note]
@export var events: Array[Event]
@export var bpm_events: Array[Event]
@export var delays: Array[Event]
@export var branches: Array[Branch]

var bpm_segments: Array[BeatSegment]

var drawable_notes: Array[Note]
var drawable_barlines: Array[Note]

@export var raw_data: String

static func sort_note_func(a: Note, b: Note):
	if a.time == b.time:
		return a.index > b.index
	return a.time > b.time

static func sort_event_func(a: Event, b: Event):
	if a.time == b.time:
		return a.index > b.index
	return a.time > b.time

static func sort_event_func_asc(a: Event, b: Event):
	if a.time == b.time:
		return a.index < b.index
	return a.time < b.time

static func sort_branch_func(a: Branch, b: Branch):
	if a.time == b.time:
		return a.index > b.index
	return a.time > b.time

static func sort_segment_func(a: BeatSegment, b: BeatSegment):
	if a.time == b.time:
		return a.index > b.index
	return a.time > b.time

static func sort_every_fucking_note_ever_func(a: Note, b: Note):
	if a.time == b.time:
		if a.index == b.index:
			if a.section == b.section:
				return a.branch > b.branch
			return a.section > b.section
		return a.index > b.index
	return a.time > b.time

func set_beat_positions():
	for note in notes:
		note.set_beat_position(bpm_segments)
	for barline in barlines:
		barline.set_beat_position(bpm_segments)
	for branch in branches:
		branch.set_beat_positions(bpm_segments)
	bpm_segments.sort_custom(sort_segment_func)

func sort_everything():
	notes.sort_custom(sort_note_func)
	events.sort_custom(sort_event_func)
	# branches.sort_custom(sort_branch_func)
	for branch in branches:
		branch.sort_everything()

func add_drawables():
	drawable_notes.append_array(notes)
	drawable_barlines.append_array(barlines)
	for branch in branches:
		drawable_notes.append_array(branch.normal_notes)
		drawable_notes.append_array(branch.expert_notes)
		drawable_notes.append_array(branch.master_notes)
		drawable_barlines.append_array(branch.normal_barlines)
		drawable_barlines.append_array(branch.expert_barlines)
		drawable_barlines.append_array(branch.master_barlines)
	# Are you getting tired of sorting yet?
	drawable_notes.sort_custom(sort_every_fucking_note_ever_func)
	for i in drawable_notes.size():
		drawable_notes[i].draw_index = i
	for i in drawable_barlines.size():
		drawable_barlines[i].draw_index = i

func create_beat_segments():
	bpm_events.sort_custom(sort_event_func_asc)
	bpm_segments.clear()
	var current_beat: float = 0.0
	for i in bpm_events.size():
		var event: Event = bpm_events[i]
		var segment: BeatSegment = BeatSegment.new()
		segment.time = event.time
		segment.bpm = event.value1 # bpm
		if i > 0:
			var prev: BeatSegment = bpm_segments[i - 1]
			current_beat += (segment.time - prev.time) * prev.bpm / 60.0
		segment.beat = current_beat
		segment.index = i
		bpm_segments.push_back(segment)
	#bpm_segments.sort_custom(sort_segment_func)

static func _search_beat(segments: Array[Chart.BeatSegment], _time: float):
	if segments.size() <= 1: return segments[0]
	var low: int = 0
	var high: int = segments.size() - 1
	while low < high:
		var mid: int = (low + high + 1) / 2
		if segments[mid].time <= _time:
			low = mid
		else:
			high = mid - 1
	return segments[low]

static func _find_bpm_event(event: Event, expected: float) -> bool:
	var rounded_time: float = floorf(event.time * 1000) / 1000
	var rounded_expected: float = floorf(expected * 1000) / 1000
	return is_equal_approx(rounded_time, rounded_expected)

func push_bpm_event(time: float, bpm: float):
	# In Jiro, when two BPMCHANGEs are defined at the same millisecond, only the last BPMCHANGE has an effect, even if its at a different beat position.
	if song and (song.compatibility_mode == Song.ChartCompatibility.JIRO1 or song.compatibility_mode == Song.ChartCompatibility.JIRO2):
		# print("Testing jiro behavior")
		var idx: int = bpm_events.find_custom(_find_bpm_event.bind(time))
		if idx > -1: 
			bpm_events[idx].value1 = bpm
			print("Found duplicate bpm event here: %f (%.2f BPM)" % [time, bpm])
			# create_beat_segments()
			return
	bpm_events.push_back(Event.new(Event.CommandType.BPMCHANGE, time, bpm))
	# create_beat_segments()
