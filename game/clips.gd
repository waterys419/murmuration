extends Node
## Keeps the last stretch of the evening in memory and saves it as a video on request.
## Frames are read back from the GPU without stalling when possible, shrunk and
## compressed on worker threads, and written out on a separate thread.

signal saved(ok: bool, path: String)

const SECONDS := 15.0
const FPS := 24.0
const OUT_H := 720
const MAX_IN_FLIGHT := 3
const QUALITY := 0.78

var enabled := true
var frames: Array = []        # [index, time, PackedByteArray jpeg]
var mutex := Mutex.new()
var in_flight := 0
var acc := 0.0
var counter := 0
var clock := 0.0
var saving := false
var save_thread: Thread
var out_dir := ""
var rd: RenderingDevice
var async_ok := true
var paused := false            # set while the menu is open, so clips stay clean


func _ready() -> void:
	var env_dir := OS.get_environment("MURMUR_CLIP_DIR")
	if env_dir != "":
		out_dir = env_dir
	elif OS.has_feature("template"):
		out_dir = OS.get_executable_path().get_base_dir().path_join("Murmuration Clips")
	else:
		out_dir = ProjectSettings.globalize_path("user://Murmuration Clips")
	rd = RenderingServer.get_rendering_device()
	# nothing is drawn in headless runs, so there is nothing to keep
	enabled = DisplayServer.get_name() != "headless"


func _process(dt: float) -> void:
	clock += dt
	if not enabled or paused:
		return
	acc += dt
	if acc < 1.0 / FPS:
		return
	acc = fmod(acc, 1.0 / FPS)
	mutex.lock()
	var busy := in_flight >= MAX_IN_FLIGHT
	if not busy:
		in_flight += 1
	mutex.unlock()
	if busy:
		return
	var vp := get_viewport()
	var tex := vp.get_texture()
	if tex == null:
		_release()
		return
	var idx := counter
	var t := clock
	counter += 1
	if rd != null and async_ok:
		var rid := RenderingServer.texture_get_rd_texture(tex.get_rid())
		if rid.is_valid():
			var w := int(tex.get_width())
			var h := int(tex.get_height())
			var err := rd.texture_get_data_async(rid, 0, _on_data.bind(idx, t, w, h))
			if err == OK:
				return
			async_ok = false
	# fallback: plain read back (costs a little more on the main thread)
	var img := tex.get_image()
	if img == null or img.is_empty():
		_release()
		return
	WorkerThreadPool.add_task(_encode.bind(img, idx, t))


func _on_data(data: PackedByteArray, idx: int, t: float, w: int, h: int) -> void:
	if data.size() != w * h * 4:
		async_ok = false
		_release()
		return
	WorkerThreadPool.add_task(_encode_raw.bind(data, w, h, idx, t))


func _encode_raw(data: PackedByteArray, w: int, h: int, idx: int, t: float) -> void:
	var img := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data)
	_encode(img, idx, t)


func _encode(img: Image, idx: int, t: float) -> void:
	if img.get_format() != Image.FORMAT_RGB8:
		img.convert(Image.FORMAT_RGB8)
	var h := mini(OUT_H, img.get_height())
	var w := int(round(img.get_width() * float(h) / img.get_height() / 2.0)) * 2
	if h != img.get_height():
		img.resize(w, h, Image.INTERPOLATE_BILINEAR)
	var jpg := img.save_jpg_to_buffer(QUALITY)
	mutex.lock()
	frames.append([idx, t, jpg, w, h])
	var cutoff := t - SECONDS - 1.0
	while frames.size() > 0 and frames[0][1] < cutoff:
		frames.pop_front()
	in_flight -= 1
	mutex.unlock()


func _release() -> void:
	mutex.lock()
	in_flight -= 1
	mutex.unlock()


func clip_ready() -> bool:
	return frames.size() > int(FPS)


func save_clip() -> bool:
	if saving:
		return false
	mutex.lock()
	var snap := frames.duplicate()
	mutex.unlock()
	snap.sort_custom(func(a, b): return a[0] < b[0])
	if snap.size() < 2:
		return false
	# keep only frames that share the latest size (the window may have changed)
	var lw: int = snap[-1][3]
	var lh: int = snap[-1][4]
	var keep: Array = []
	var last_t: float = snap[-1][1]
	for f in snap:
		if f[3] == lw and f[4] == lh and f[1] >= last_t - SECONDS:
			keep.append(f)
	if keep.size() < 2:
		return false
	saving = true
	var stamp := Time.get_datetime_string_from_system(false, true).replace(":", ".")
	var base := out_dir.path_join("Murmuration " + stamp)
	save_thread = Thread.new()
	save_thread.start(_write.bind(keep, lw, lh, base))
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
	return code == 0 and FileAccess.file_exists(dst) and FileAccess.get_file_as_bytes(dst).size() > 1000


func _done(ok: bool, path: String) -> void:
	if save_thread:
		save_thread.wait_to_finish()
		save_thread = null
	saving = false
	saved.emit(ok, path)


func _exit_tree() -> void:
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
