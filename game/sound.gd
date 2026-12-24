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


func _ready() -> void:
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
	if frames <= 0:
		return
	if rng.randf() < dt * (0.6 + chatter * 5.0):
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
		var air := b2 * 0.9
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
			lap += (wn - lap) * 0.035
			var swell := 0.5 + 0.5 * sin(lap_t * 2.1 + sin(lap_t * 0.37) * 3.0)
			air += lap * swell * swell * swell * 0.5
			loon_time += inv
			if loon_time > 46.0:
				loon_time = -1.0
			air += _loon(loon_time)
		var l := air + gs + wing * (0.5 - pan * 0.4)
		var r := air + gs + wing * (0.5 + pan * 0.4)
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
