extends SceneTree

const HeartbeatReporter = preload("res://tools/headless_runner/heartbeat_reporter.gd")

var reporter := HeartbeatReporter.new()


func _init() -> void:
	reporter.configure_from_user_args(OS.get_cmdline_user_args())
	reporter.mark_stage("stage_01_boot", {
		"scenario": "fault_total_timeout",
	})
	var iteration := 0
	while true:
		iteration += 1
		reporter.heartbeat("stage_02_loop", {
			"iteration": iteration,
		})
		print("TOTAL_TIMEOUT_LOOP_%s" % iteration)
		OS.delay_msec(500)
