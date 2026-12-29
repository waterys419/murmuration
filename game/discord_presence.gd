extends Node

# Use the Murmuration application. Its registered name is the displayed title.
const DISCORD_APP_ID := "1585194690913898608"
const ADDON := "res://addons/discord_rich_presence/discord_rich_presence.gd"
const RETRY_SECONDS := 20.0

var _app_id := DISCORD_APP_ID
var started_at := int(Time.get_unix_time_from_system())
var last_activity := {}
var client: Node
var _addon_path := ADDON
var _retry_left := 0.0


func _ready() -> void:
	var testing := "--selftest" in OS.get_cmdline_user_args() or "--calmtest" in OS.get_cmdline_user_args() or "--westtest" in OS.get_cmdline_user_args() or "--moontest" in OS.get_cmdline_user_args() or "--edgetest" in OS.get_cmdline_user_args() or "--lottest" in OS.get_cmdline_user_args()
	if ProjectSettings.get_setting("application/config/name") != "Murmuration" and not testing:
		_app_id = ""  # a test build keeps quiet about what is in it
	if _app_id.is_empty():
		set_process(false)
		print("Discord IPC: disabled, no application ID")
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	print("Discord IPC: adapter ready pid=", OS.get_process_id(), " os=", OS.get_name(),
		" display=", DisplayServer.get_name())
	_start_client()


func _start_client() -> void:
	print("Discord IPC: loading addon")
	var addon: Script = load(_addon_path) if ResourceLoader.exists(_addon_path) else null
	if addon == null or not addon.can_instantiate():
		print("Discord IPC: addon unavailable, retry in 20s")
		_retry_left = RETRY_SECONDS
		set_process(true)
		return
	client = addon.new()
	client.app_id = _app_id
	add_child(client)
	set_process(false)
	print("Discord IPC: addon started")
	if not last_activity.is_empty():
		client.set_activity(last_activity)


func _process(delta: float) -> void:
	_retry_left -= delta
	if _retry_left <= 0.0:
		_start_client()


func update_activity(sky: String, state: String) -> void:
	var activity := {
		"details": sky, "state": state, "timestamps": {"start": started_at},
		"assets": {"large_image": "https://raw.githubusercontent.com/waterys419/murmuration/master/art/logo-512.png", "large_text": "Murmuration"},
	}
	if last_activity == activity:
		return
	last_activity = activity
	if _app_id.is_empty():
		return
	if client == null:
		print("Discord IPC: activity deferred until addon is available")
		return
	print("Discord IPC: activity queued ", sky, " / ", state)
	client.set_activity(activity)
