extends Node
## A small GPU copy feeds a bounded, rolling MJPEG buffer. Only the main thread
## owns the ring and job lists. The writer shares immutable compressed frames.

signal saved(ok: bool, path: String)
signal low_memory

const SECONDS := 15.0
const FPS := 24.0
const MAX_SIZE := Vector2i(1280, 720)
const MAX_FRAMES := int(SECONDS * FPS)
const MAX_BYTES := 64 * 1024 * 1024
const MIN_AVAILABLE := 1536 * 1024 * 1024
const MAX_IN_FLIGHT := 3
const QUALITY := 0.78
const SETTINGS := "user://clips.cfg"

var enabled := true
var stopped := false
var frames: Array = []  # [index, capture time, JPEG, width, height]
var frame_bytes := 0
var reads := {}
var jobs := {}
var acc := 0.0
var counter := 0
var clock := 0.0
var saving := false
var save_thread: Thread
var out_dir := ""
var rd: RenderingDevice
var async_ok := true
var paused := false
var capture: SubViewport
var output_size := Vector2i.ZERO
var next_check := 0


func _ready() -> void:
	var env_dir := OS.get_environment("MURMUR_CLIP_DIR")
	if env_dir != "":
		out_dir = env_dir
	elif OS.has_feature("template"):
		out_dir = OS.get_executable_path().get_base_dir().path_join("Murmuration Clips")
	else:
		out_dir = ProjectSettings.globalize_path("user://Murmuration Clips")
	rd = RenderingServer.get_rendering_device()
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS) == OK:
		enabled = cfg.get_value("clips", "enabled", true)
	if DisplayServer.get_name() == "headless":
		enabled = false


func set_recording(on: bool) -> void:
	enabled = on
	stopped = false
	next_check = 0
	if not on:
		_clear()
	var cfg := ConfigFile.new()
	cfg.set_value("clips", "enabled", on)
	cfg.save(SETTINGS)


func _clear() -> void:
	frames.clear()
	frame_bytes = 0
	reads.clear()
	output_size = Vector2i.ZERO
	if capture:
		capture.queue_free()
		capture = null


func _memory_ok(available: int) -> bool:
	if available < 0 or available >= MIN_AVAILABLE:
		return true
	enabled = false
	stopped = true
	_clear()
	low_memory.emit()
	return false


func _notification(what: int) -> void:
	if what == NOTIFICATION_OS_MEMORY_WARNING and enabled:
		_memory_ok(0)


func _scaled_size(source: Vector2i) -> Vector2i:
	if source.x < 2 or source.y < 2:
		return Vector2i.ZERO
	var scale := minf(1.0, minf(float(MAX_SIZE.x) / source.x, float(MAX_SIZE.y) / source.y))
	return Vector2i(maxi(2, roundi(source.x * scale / 2) * 2), maxi(2, roundi(source.y * scale / 2) * 2))


func _prepare(source: Texture2D) -> void:
	var size := _scaled_size(Vector2i(source.get_size()))
	if size == output_size:
		return
	_clear()
	if size == Vector2i.ZERO:
		return
	output_size = size
	capture = SubViewport.new()
	capture.disable_3d = true
	capture.size = size
	capture.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var copy := TextureRect.new()
	copy.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	copy.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	copy.texture = source
	copy.size = size
	capture.add_child(copy)
	add_child(capture)


func _process(dt: float) -> void:
	_reap()
	if not enabled:
		return
	var now := Time.get_ticks_msec()
	if now >= next_check:
		next_check = now + 1000
		if not _memory_ok(OS.get_memory_info().get("available", -1)):
			return
		for idx in reads.keys():
			if now - reads[idx] > 2000:
				reads.erase(idx)
				async_ok = false
	if paused or DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MINIMIZED:
		return
	clock += dt
	acc += dt
	if acc < 1.0 / FPS:
		return
	acc = fmod(acc, 1.0 / FPS)
	if reads.size() + jobs.size() >= MAX_IN_FLIGHT:
		return
	_prepare(get_viewport().get_texture())
	if not capture:
		return
	counter += 1
	reads[counter] = now
	capture.render_target_update_mode = SubViewport.UPDATE_ONCE
	RenderingServer.frame_post_draw.connect(_read.bind(counter, clock), CONNECT_ONE_SHOT)


func _read(idx: int, t: float) -> void:
	if not reads.has(idx):
		return
	var tex := capture.get_texture()
	if rd != null and async_ok:
		var rid := RenderingServer.texture_get_rd_texture(tex.get_rid())
		if rid.is_valid():
			if rd.texture_get_data_async(rid, 0, _on_data.bind(idx, t, output_size)) == OK:
				return
			async_ok = false
	reads.erase(idx)
	_queue(tex.get_image(), idx, t)


func _on_data(data: PackedByteArray, idx: int, t: float, size: Vector2i) -> void:
	_accept.call_deferred(data, idx, t, size)


func _accept(data: PackedByteArray, idx: int, t: float, size: Vector2i) -> void:
	if not reads.erase(idx):
		return
	if size != output_size or data.size() != size.x * size.y * 4:
		async_ok = false
		return
	_queue(Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, data), idx, t)


func _queue(img: Image, idx: int, t: float) -> void:
	if img == null or img.is_empty() or img.get_size() != output_size:
		return
	var frame := [idx, t, PackedByteArray(), output_size.x, output_size.y]
	var id := WorkerThreadPool.add_task(_encode.bind(img, frame))
	if id >= 0:
		jobs[id] = frame


static func _encode(img: Image, frame: Array) -> void:
	if img.get_format() != Image.FORMAT_RGB8:
		img.convert(Image.FORMAT_RGB8)
	frame[2] = img.save_jpg_to_buffer(QUALITY)


func _reap(all := false) -> void:
	# Completed tasks keep their bound image until explicitly collected, even
	# after the callable returns. Drain during pauses and before exiting too.
	for id in jobs.keys():
		if all or WorkerThreadPool.is_task_completed(id):
			var err := WorkerThreadPool.wait_for_task_completion(id)
			if not all and err == OK:
				_store(jobs[id])
			jobs.erase(id)


func _store(frame: Array) -> void:
	var bytes: int = frame[2].size()
	if bytes == 0 or bytes > MAX_BYTES or Vector2i(frame[3], frame[4]) != output_size:
		return
	# Encoders can finish out of order. Evict the oldest capture first.
	var pos := frames.size()
	while pos > 0 and frames[pos - 1][0] > frame[0]:
		pos -= 1
	frames.insert(pos, frame)
	frame_bytes += bytes
	while frames.size() > MAX_FRAMES or frame_bytes > MAX_BYTES or frames[0][1] < frames[-1][1] - SECONDS:
		frame_bytes -= frames.pop_front()[2].size()


func save_clip() -> bool:
	if saving or frames.size() < 2 or not _memory_ok(OS.get_memory_info().get("available", -1)):
		return false
	saving = true
	var stamp := Time.get_datetime_string_from_system(false, true).replace(":", ".")
	var base := out_dir.path_join("Murmuration " + stamp)
	save_thread = Thread.new()
	if save_thread.start(_write.bind(frames.duplicate(), output_size.x, output_size.y, base)) != OK:
		save_thread = null
		saving = false
		return false
	return true


func _write(keep: Array, w: int, h: int, base: String) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	var dur: float = keep[-1][1] - keep[0][1]
	var fps := clampf((keep.size() - 1) / maxf(dur, 0.01), 5.0, 60.0)
	var avi := base + ".avi"
	var ok := AviWriter.write(avi, keep, w, h, fps)
	var final := avi
	if ok and OS.get_name() == "Windows":
		var mp4 := base + ".mp4"
		if _to_mp4(avi, mp4):
			DirAccess.remove_absolute(avi)
			final = mp4
	call_deferred("_done", ok, final)


func _to_mp4(src: String, dst: String) -> bool:
	# Windows' own video converter; no extra files shipped. Falls back to the .avi on failure.
	var script := ProjectSettings.globalize_path("user://to_mp4.ps1")
	var f := FileAccess.open(script, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(MP4_SCRIPT)
	f.close()
	var out: Array = []
	var code := OS.execute("powershell.exe", ["-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
			"-WindowStyle", "Hidden", "-File", script, src, dst], out, true, false)
	var output := FileAccess.open(dst, FileAccess.READ) if code == 0 else null
	return output != null and output.get_length() > 1000


func _done(ok: bool, path: String) -> void:
	if save_thread:
		save_thread.wait_to_finish()
		save_thread = null
	saving = false
	saved.emit(ok, path)


func _exit_tree() -> void:
	_reap(true)
	if save_thread:
		save_thread.wait_to_finish()


const MP4_SCRIPT := """
param([string]$src, [string]$dst)
$ErrorActionPreference = 'Stop'
try {
  Add-Type -AssemblyName System.Runtime.WindowsRuntime
  $asTask = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' })[0]
  $asTaskP = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncActionWithProgress`1' })[0]
  function Await($op, [Type]$t) { $task = $asTask.MakeGenericMethod($t).Invoke($null, @($op)); $task.Wait(-1) | Out-Null; $task.Result }
  [Windows.Storage.StorageFile, Windows.Storage, ContentType = WindowsRuntime] | Out-Null
  [Windows.Media.Transcoding.MediaTranscoder, Windows.Media.Transcoding, ContentType = WindowsRuntime] | Out-Null
  [Windows.Media.MediaProperties.MediaEncodingProfile, Windows.Media.MediaProperties, ContentType = WindowsRuntime] | Out-Null
  $dir = [System.IO.Path]::GetDirectoryName($dst)
  $name = [System.IO.Path]::GetFileName($dst)
  $in = Await ([Windows.Storage.StorageFile]::GetFileFromPathAsync($src)) ([Windows.Storage.StorageFile])
  $folder = Await ([Windows.Storage.StorageFolder]::GetFolderFromPathAsync($dir)) ([Windows.Storage.StorageFolder])
  $out = Await ($folder.CreateFileAsync($name, [Windows.Storage.CreationCollisionOption]::ReplaceExisting)) ([Windows.Storage.StorageFile])
  $profile = [Windows.Media.MediaProperties.MediaEncodingProfile]::CreateMp4([Windows.Media.MediaProperties.VideoEncodingQuality]::HD720p)
  $profile.Audio = $null
  $tc = New-Object Windows.Media.Transcoding.MediaTranscoder
  $prep = Await ($tc.PrepareFileTranscodeAsync($in, $out, $profile)) ([Windows.Media.Transcoding.PrepareTranscodeResult])
  if (-not $prep.CanTranscode) { exit 2 }
  $task = $asTaskP.MakeGenericMethod([double]).Invoke($null, @($prep.TranscodeAsync()))
  $task.Wait(-1) | Out-Null
  exit 0
} catch { Write-Output $_; exit 1 }
"""
