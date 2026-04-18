extends SceneTree

const HeartbeatReporter = preload("res://tools/headless_runner/heartbeat_reporter.gd")

var reporter := HeartbeatReporter.new()


func _init() -> void:
	reporter.configure_from_user_args(OS.get_cmdline_user_args())
	reporter.mark_stage("stage_01_boot", {
		"scenario": "fault_heartbeat_lost",
	})
	for iteration in range(3):
		reporter.heartbeat("stage_02_healthy", {
			"iteration": iteration + 1,
		})
		print("HEARTBEAT_HEALTHY_%s" % (iteration + 1))
		OS.delay_msec(400)

	reporter.mark_stage("stage_03_output_without_heartbeat", {})
	var steady_iteration := 0
	while true:
		steady_iteration += 1
		print("OUTPUT_ONLY_%s" % steady_iteration)
		OS.delay_msec(400)
