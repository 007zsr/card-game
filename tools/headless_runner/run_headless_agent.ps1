param(
	[Parameter(Mandatory = $true)]
	[string]$Script,

	[string]$GodotPath = "E:\godot\Godot_v4.6.2-stable_win64_console.exe",
	[string]$ProjectPath = "",
	[string]$Label = "headless_run",
	[string]$LogsRoot = "logs/headless_runs",
	[double]$TotalTimeoutSec = 60,
	[double]$IdleTimeoutSec = 20,
	[double]$HeartbeatTimeoutSec = 15,
	[double]$GracePeriodSec = 3,

	[Parameter(ValueFromRemainingArguments = $true)]
	[string[]]$ScriptArgs
)

$repoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
if ([string]::IsNullOrWhiteSpace($ProjectPath)) {
	$ProjectPath = $repoRoot
}

$pythonArgs = @(
	(Join-Path $PSScriptRoot "headless_run_agent.py"),
	"--godot", $GodotPath,
	"--project-path", $ProjectPath,
	"--script", $Script,
	"--label", $Label,
	"--logs-root", $LogsRoot,
	"--total-timeout-sec", $TotalTimeoutSec,
	"--idle-timeout-sec", $IdleTimeoutSec,
	"--heartbeat-timeout-sec", $HeartbeatTimeoutSec,
	"--grace-period-sec", $GracePeriodSec
)

foreach ($scriptArg in $ScriptArgs) {
	$pythonArgs += @("--script-arg", $scriptArg)
}

& python @pythonArgs
exit $LASTEXITCODE
