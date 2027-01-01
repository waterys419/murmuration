extends AudioStreamPlayer
## Generated sound: marsh air, the rush of many wings, distant chatter. Off until switched on.

const RATE := 22050.0

var city := false
var lake := false
var loon_time := -1.0
var loon_phase := 0.0
var lap := 0.0
var lap_t := 0.0
var rain := 0.0
var bell_time := -1.0
var on := false
var hush := false  # by the moon there is no marsh air and no chatter, only the wings
var volume := 0.6
var whoosh := 0.0   # how loud the wings are
var pan := 0.0
var gust := 0.0
var chatter := 0.3
var pb: AudioStreamGeneratorPlayback
var b1 := 0.0
var b2 := 0.0
var w1 := 0.0
var w2 := 0.0
var w3 := 0.0
var g1 := 0.0
var cur_whoosh := 0.0
var cur_gust := 0.0
var chirps: Array = []  # [phase, freq, sweep, life, len, pan, amp]
var rng := RandomNumberGenerator.new()

# The calm places. Their sounds are all quiet and slow, and nothing in them is sudden.
var calm := ""  # which calm place we are in, or nothing
var height := 0.0  # 0 low down, 1 high up: warm and muffled below, wide and airy above
var notes: Array = []  # [phase, freq, age, amp, kind]  kind 0 = a pond note, 1 = a far chime
const MAX_VOICES := 4
var _crickets: Array[PackedFloat32Array] = []
var _cricket_pos := PackedInt32Array([0, 0, 0])
var _cricket_pan := PackedFloat32Array([-0.6, 0.15, 0.7])
var _frog := PackedFloat32Array()
var _frog_pos := -1
var _frog_wait := 9.0
var _creak := PackedFloat32Array()
var _creak_pos := -1
var _creak_wait := 14.0
var _chime_wait := 6.0
var _calm_t := 0.0
var _cur_h := 0.0
var _lp_l := 0.0
var _lp_r := 0.0
var _hi := 0.0
var sleigh := 0.0  # Santa is in the air: how near his bells are
var fire := 0.0  # how near the village fire is
var _jingle := 0.0
var _cur_sleigh := 0.0
var _cur_fire := 0.0
var _spark := 0.0
var _spark_lp := 0.0
var _p1 := 0.0
var _p2 := 0.0
var _wide := 0.0
const CHIME := [783.99, 880.0, 1046.5, 1174.66, 1318.51]


func _ready() -> void:
	_make_calm_sounds()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = RATE
	gen.buffer_length = 0.2
	stream = gen
	volume_db = -80.0


func set_on(v: bool) -> void:
	on = v
	if on:
		if not playing:
			play()
			pb = get_stream_playback()
	else:
		stop()
		pb = null


func _process(dt: float) -> void:
	if not on or pb == null:
		return
	volume_db = linear_to_db(maxf(volume, 0.001)) - 4.0
	var frames := pb.get_frames_available()
	if calm != "":
		_process_calm_timers(dt)
	if calm != "" or lake:
		var k := notes.size() - 1
		while k >= 0:
			if notes[k][2] > 6.0:
				notes.remove_at(k)
			k -= 1
	if frames <= 0:
		return
	if not hush and rng.randf() < dt * (0.6 + chatter * 5.0):
		chirps.append([0.0, rng.randf_range(2200.0, 4200.0), rng.randf_range(-1.0, 1.0), 0.0,
				rng.randf_range(0.04, 0.16), rng.randf_range(-0.8, 0.8), rng.randf_range(0.02, 0.06)])
	var buf := PackedVector2Array()
	buf.resize(frames)
	var inv := 1.0 / RATE
	for i in frames:
		var wn := rng.randf() * 2.0 - 1.0
		# low marsh air
		b1 += (wn - b1) * 0.02
		b2 += (b1 - b2) * 0.05
		var air := b2 * 0.9 if not hush else 0.0
		# wings: band of noise that swells with the flock
		cur_whoosh += (whoosh - cur_whoosh) * 0.0004
		w1 += (wn - w1) * 0.18
		w2 += (w1 - w2) * 0.18
		w3 += (w1 - w2 - w3) * 0.3
		var wing := w3 * cur_whoosh * 2.2
		cur_gust += (gust - cur_gust) * 0.0006
		g1 += (wn - g1) * 0.06
		var gs := g1 * cur_gust * 1.4
		# Two distant strikes. Inharmonic partials fade faster than the hum.
		if city:
			bell_time += inv
			if bell_time > 38.0:
				bell_time = -1.0
			if bell_time > 0.0 and bell_time < 11.0:
				air += _bell(bell_time, 196.0)
				if bell_time > 2.4:
					air += _bell(bell_time - 2.4, 246.94) * 0.65
		air += wn * rain * 0.075
		# The lake: small waves on the stones, and now and then a loon far across the water.
		if lake:
			lap_t += inv
			if not notes.is_empty():
				air += _play_notes(inv) * 1.5
			lap += (wn - lap) * 0.035
			var swell := 0.5 + 0.5 * sin(lap_t * 2.1 + sin(lap_t * 0.37) * 3.0)
			air += lap * swell * swell * swell * 0.5
			loon_time += inv
			if loon_time > 46.0:
				loon_time = -1.0
			air += _loon(loon_time)
		var l := air
		var r := air
		if calm != "":
			var lr := _calm_sample(wn, inv, air)
			l = lr.x
			r = lr.y
		l += gs + wing * (0.5 - pan * 0.4)
		r += gs + wing * (0.5 + pan * 0.4)
		for c in chirps:
			c[3] += inv
			var life: float = c[3] / c[4]
			if life < 1.0:
				c[1] += c[2] * 9000.0 * inv
				c[0] += c[1] * inv * TAU
				var env: float = sin(life * PI) * c[6]
				var s: float = sin(c[0] + sin(c[0] * 0.5) * 0.8) * env
				l += s * (1.0 - c[5]) * 0.5
				r += s * (1.0 + c[5]) * 0.5
		buf[i] = Vector2(clampf(l, -1, 1), clampf(r, -1, 1))
	var k := chirps.size() - 1
	while k >= 0:
		if chirps[k][3] >= chirps[k][4]:
			chirps.remove_at(k)
		k -= 1
	pb.push_buffer(buf)


func _bell(t: float, frequency: float) -> float:
	var phase := TAU * t * frequency
	var tail := exp(-t * 0.62)
	var harmonics := sin(phase) + 0.38 * sin(phase * 0.501)
	harmonics += tail * (0.6 * sin(phase * 1.195) + 0.32 * sin(phase * 2.01) + 0.23 * sin(phase * 2.74))
	return 0.082 * minf(t * 45.0, 1.0) * tail * harmonics


func _loon(t: float) -> float:
	if t < 0.0 or t > 3.4:
		return 0.0
	var freq := 610.0 + 390.0 * smoothstep(0.0, 0.55, t) - 150.0 * smoothstep(2.1, 3.2, t)
	loon_phase = fmod(loon_phase + TAU * freq / RATE, TAU * 2.0)
	var swell := minf(t * 5.0, 1.0) * (1.0 - smoothstep(2.5, 3.4, t)) * (0.85 + 0.15 * sin(t * 33.0))
	return (sin(loon_phase) + 0.22 * sin(loon_phase * 2.0)) * swell * 0.03


# ---------------------------------------------------------------- the calm places

# The pond notes and far chimes, one sample of them.
func _play_notes(inv: float) -> float:
	var clear := 0.0
	for v in notes:
		v[2] += inv
		var age: float = v[2]
		v[0] = fmod(v[0] + TAU * v[1] * inv, TAU * 8.0)
		var ph: float = v[0]
		if v[4] == 0:
			var env := minf(age / 0.05, 1.0) * exp(-age * 1.15)
			clear += (sin(ph) + 0.22 * sin(ph * 2.0) * exp(-age * 3.0)) * env * 0.035 * v[3]
		else:
			var env := minf(age / 0.01, 1.0) * exp(-age * 0.6)
			clear += (sin(ph) + 0.35 * sin(ph * 2.76) * exp(-age * 1.2) + 0.2 * sin(ph * 5.4) * exp(-age * 2.0)) * env * 0.008 * v[3]
	return clear


# One quiet note for a ring on the pond. A few at most ring together, each a little softer.
func note(freq: float, amp := 1.0, kind := 0) -> void:
	while notes.size() >= MAX_VOICES:
		notes.pop_front()
	notes.append([0.0, freq, 0.0, amp, kind])


# The short sounds are made once, here, and only played back later.
func _make_calm_sounds() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 7
	for k in 3:
		var period := r.randf_range(0.8, 1.35)
		var buf := PackedFloat32Array()
		buf.resize(int(period * RATE))
		var carrier := r.randf_range(4100.0, 4900.0)
		var pulses := r.randi_range(3, 4)
		for pi_ in pulses:
			var start := int((0.04 + pi_ * 0.045) * RATE)
			var length := int(0.02 * RATE)
			for j in length:
				var u := float(j) / length
				buf[start + j] = sin(TAU * carrier * j / RATE) * sin(PI * u)
		_crickets.append(buf)
	# a far frog: two low, buzzy croaks
	_frog.resize(int(0.75 * RATE))
	for j in _frog.size():
		var t := float(j) / RATE
		var env := 0.0
		for c in [0.0, 0.32]:
			var u: float = (t - c) / 0.2
			if u > 0.0 and u < 1.0:
				env = maxf(env, sin(PI * u) * (1.0 - u * 0.4))
		var f := 190.0 + 40.0 * sin(t * 9.0)
		var buzz := 0.6 + 0.4 * sin(TAU * 28.0 * t)
		_frog[j] = (sin(TAU * f * t) + 0.4 * sin(TAU * f * 2.0 * t)) * env * buzz
	# a tree creaking somewhere in the cold
	_creak.resize(int(0.9 * RATE))
	var ph := 0.0
	for j in _creak.size():
		var t := float(j) / RATE
		var f := 95.0 + 30.0 * sin(t * 5.0) + r.randf_range(-8.0, 8.0)
		ph = fmod(ph + f / RATE, 1.0)
		var env := sin(PI * t / 0.9) * (0.7 + 0.3 * sin(t * 47.0))
		_creak[j] = (ph * 2.0 - 1.0) * env * 0.6 + sin(TAU * ph * 2.0) * env * 0.3


func _process_calm_timers(dt: float) -> void:
	_calm_t += dt
	if calm == "firefly meadow":
		_frog_wait -= dt
		if _frog_wait <= 0.0:
			_frog_wait = rng.randf_range(18.0, 38.0)
			_frog_pos = 0
	elif calm == "winter wonderland":
		_chime_wait -= dt
		if _chime_wait <= 0.0:
			_chime_wait = rng.randf_range(7.0, 15.0)
			note(CHIME[rng.randi() % CHIME.size()], 1.0, 1)
	elif calm == "snowy forest":
		_creak_wait -= dt
		if _creak_wait <= 0.0:
			_creak_wait = rng.randf_range(22.0, 48.0)
			_creak_pos = 0


# The ambience of one sample in a calm place, as left and right. Wind and air go through a
# filter that opens as you climb; small clear sounds (crickets, notes, a creak) sit on top.
func _calm_sample(wn: float, inv: float, air: float) -> Vector2:
	_cur_h += (height - _cur_h) * 0.00008
	var t := _calm_t
	var amb := 0.0
	var clear := 0.0
	var spread := 0.0
	var far := lerpf(1.0, 0.55, _cur_h)
	if calm == "firefly meadow":
		# soft warm wind that slowly comes and goes
		amb = air * (0.55 + 0.3 * sin(t * 0.21) * sin(t * 0.13))
		for k in 3:
			var buf: PackedFloat32Array = _crickets[k]
			var pos := _cricket_pos[k]
			var near := 0.6 + 0.4 * sin(t * (0.05 + k * 0.03) + k * 2.0)
			var c := buf[pos] * 0.009 * near * far
			clear += c
			spread += c * _cricket_pan[k]
			_cricket_pos[k] = (pos + 1) % buf.size()
		if _frog_pos >= 0:
			amb += _frog[_frog_pos] * 0.03
			_frog_pos += 1
			if _frog_pos >= _frog.size():
				_frog_pos = -1
	elif calm == "winter wonderland":
		# quiet snow air
		_hi += (wn - _hi) * 0.45
		amb = air * 0.3
		clear = (wn - _hi) * 0.006 * (0.6 + 0.4 * sin(t * 0.17))
		# faraway sleigh bells: a soft shake, over and over, that swells and fades
		_cur_sleigh += (sleigh - _cur_sleigh) * 0.00004
		if _cur_sleigh > 0.004:
			_jingle = fmod(_jingle + inv, 1000.0)
			var beat := fmod(_jingle * 4.6, 1.0)
			var shake := minf(beat * 14.0, 1.0) * exp(-beat * 4.5) * (0.6 + 0.4 * sin(_jingle * 0.7))
			clear += (sin(_jingle * 26640.0) + 0.7 * sin(_jingle * 32170.0) + 0.5 * sin(_jingle * 39900.0)) * shake * 0.0045 * _cur_sleigh
		# a crackling fire: a low murmur and small soft snaps
		_cur_fire += (fire - _cur_fire) * 0.0001
		if _cur_fire > 0.004:
			if rng.randf() < 0.00045:
				_spark = rng.randf_range(0.25, 1.0)
			_spark *= 0.9965
			_spark_lp += (wn * _spark * _spark - _spark_lp) * 0.35
			clear += _spark_lp * 0.05 * _cur_fire
			amb += air * 0.6 * _cur_fire
	elif calm == "snowy forest":
		# the muffled quiet of snow, and a soft wind in the pines
		_p1 += (wn - _p1) * 0.13
		_p2 += (_p1 - _p2) * 0.13
		var swell := 0.5 + 0.5 * sin(t * 0.11) * sin(t * 0.07 + 1.0)
		amb = air * 0.35 + (_p1 - _p2) * 0.4 * swell
		if _creak_pos >= 0:
			amb += _creak[_creak_pos] * 0.02
			spread += _creak[_creak_pos] * 0.006
			_creak_pos += 1
			if _creak_pos >= _creak.size():
				_creak_pos = -1
	clear += _play_notes(inv)
	# warm and muffled down low, wide and airy up high
	var open := lerpf(0.09, 0.5, _cur_h)
	_wide += (wn - _wide) * 0.3
	var w := (wn - _wide) * 0.01 * _cur_h
	_lp_l += (amb + w - _lp_l) * open
	_lp_r += (amb - w - _lp_r) * open
	return Vector2(_lp_l + clear + spread, _lp_r + clear - spread) * 1.5
