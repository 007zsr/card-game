param(
	[string]$GodotPath = "E:\godot\Godot_v4.6.2-stable_win64_console.exe"
)

$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
$retentionScript = Join-Path $PSScriptRoot "run_repo_retention.ps1"
$refreshScript = "res://tools/automation/refresh_summary_reports.gd"

if (-not (Test-Path -LiteralPath $GodotPath)) {
	Write-Error "DOC_REFRESH_ALL_SUMMARIES: Godot console executable not found at '$GodotPath'."
	exit 1
}

Write-Host "DOC_REFRESH_ALL_SUMMARIES: step 1/3 prechecking headless retention (max 10 per run label)."
& $retentionScript -RuntimeOnly -RuntimeMaxCount 10
if ($LASTEXITCODE -ne 0) {
	Write-Error "DOC_REFRESH_ALL_SUMMARIES: runtime retention precheck failed."
	exit $LASTEXITCODE
}

Write-Host "DOC_REFRESH_ALL_SUMMARIES: step 2/3 refreshing 7 manual summary reports from active-chain sources."
& $GodotPath --headless --path $projectRoot -s $refreshScript
if ($LASTEXITCODE -ne 0) {
	Write-Error "DOC_REFRESH_ALL_SUMMARIES: summary report refresh failed."
	exit $LASTEXITCODE
}

Write-Host "DOC_REFRESH_ALL_SUMMARIES: step 3/3 running governed document retention postcheck (max 10 per category)."
& $retentionScript -DocumentsOnly -DocumentMaxCount 10
if ($LASTEXITCODE -ne 0) {
	Write-Error "DOC_REFRESH_ALL_SUMMARIES: document retention postcheck failed."
	exit $LASTEXITCODE
}

Write-Host "DOC_REFRESH_ALL_SUMMARIES: completed."
exit 0
