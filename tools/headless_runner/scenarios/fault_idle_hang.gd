extends SceneTree

const HeartbeatReporter = preload("res://tools/headless_runner/heartbeat_reporter.gd")

var reporter := HeartbeatReporter.new()


func _init() -> void:
	reporter.configure_from_user_args(OS.get_cmdline_user_args())
	reporter.mark_stage("stage_01_boot", {
		"scenario": "fault_idle_hang",
	})
	print("IDLE_HANG_SCENARIO_STARTED")
	while true:
		OS.delay_msec(250)
