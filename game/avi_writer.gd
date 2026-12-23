extends RefCounted
class_name AviWriter
## Minimal motion-JPEG AVI writer (plays in Windows' players and most others).


static func _fourcc(f: FileAccess, s: String) -> void:
	f.store_buffer(s.to_ascii_buffer())


static func write(path: String, frames: Array, w: int, h: int, fps: float) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	var n := frames.size()
	var movi_size := 4
	var maxf_ := 0
	for fr in frames:
		var sz: int = (fr[2] as PackedByteArray).size()
		movi_size += 8 + sz + (sz & 1)
		maxf_ = maxi(maxf_, sz)
	var hdrl_size := 4 + (8 + 56) + (8 + 4 + (8 + 56) + (8 + 40))
	var idx_size := 16 * n
	var riff_size := 4 + (8 + hdrl_size) + (8 + movi_size) + (8 + idx_size)
	var rate := int(round(fps * 1000.0))
	_fourcc(f, "RIFF"); f.store_32(riff_size); _fourcc(f, "AVI ")
	_fourcc(f, "LIST"); f.store_32(hdrl_size); _fourcc(f, "hdrl")
	_fourcc(f, "avih"); f.store_32(56)
	f.store_32(int(round(1000000.0 / fps)))
	f.store_32(int(maxf_ * fps))
	f.store_32(0)
	f.store_32(0x10)
	f.store_32(n)
	f.store_32(0)
	f.store_32(1)
	f.store_32(maxf_ + 8)
	f.store_32(w)
	f.store_32(h)
	for k in 4:
		f.store_32(0)
	_fourcc(f, "LIST"); f.store_32(4 + (8 + 56) + (8 + 40)); _fourcc(f, "strl")
	_fourcc(f, "strh"); f.store_32(56)
	_fourcc(f, "vids"); _fourcc(f, "MJPG")
	f.store_32(0)
	f.store_16(0); f.store_16(0)
	f.store_32(0)
	f.store_32(1000)
	f.store_32(rate)
	f.store_32(0)
	f.store_32(n)
	f.store_32(maxf_ + 8)
	f.store_32(0xFFFFFFFF)
	f.store_32(0)
	f.store_16(0); f.store_16(0); f.store_16(w); f.store_16(h)
	_fourcc(f, "strf"); f.store_32(40)
	f.store_32(40)
	f.store_32(w)
	f.store_32(h)
	f.store_16(1)
	f.store_16(24)
	_fourcc(f, "MJPG")
	f.store_32(w * h * 3)
	f.store_32(0); f.store_32(0); f.store_32(0); f.store_32(0)
	_fourcc(f, "LIST"); f.store_32(movi_size); _fourcc(f, "movi")
	var offsets := PackedInt32Array()
	var off := 4
	for fr in frames:
		var data: PackedByteArray = fr[2]
		offsets.append(off)
		_fourcc(f, "00dc"); f.store_32(data.size())
		f.store_buffer(data)
		if data.size() & 1:
			f.store_8(0)
		off += 8 + data.size() + (data.size() & 1)
	_fourcc(f, "idx1"); f.store_32(idx_size)
	for k in n:
		_fourcc(f, "00dc")
		f.store_32(0x10)
		f.store_32(offsets[k])
		f.store_32((frames[k][2] as PackedByteArray).size())
	var good := f.get_error() == OK
	f.close()
	return good
