param(
	[string]$GodotPath = "E:\godot\Godot_v4.6.2-stable_win64_console.exe",
	[double]$TotalTimeoutSec = 45,
	[double]$IdleTimeoutSec = 15,
	[double]$HeartbeatTimeoutSec = 10,
	[double]$GracePeriodSec = 3
)

$runner = Join-Path $PSScriptRoot "run_headless_agent.ps1"
& $runner `
	-Script "res://tools/headless_runner/scenarios/validate_battle_framework_runtime.gd" `
	-GodotPath $GodotPath `
	-Label "battle_framework_validation" `
	-TotalTimeoutSec $TotalTimeoutSec `
	-IdleTimeoutSec $IdleTimeoutSec `
	-HeartbeatTimeoutSec $HeartbeatTimeoutSec `
	-GracePeriodSec $GracePeriodSec

exit $LASTEXITCODE
