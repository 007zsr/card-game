param(
	[int]$DocumentMaxCount = 10,
	[int]$RuntimeMaxCount = 10,
	[switch]$DocumentsOnly,
	[switch]$RuntimeOnly
)

$projectRoot = Resolve-Path (Join-Path $PSScriptRoot "..\..")
$scriptPath = Join-Path $PSScriptRoot "repo_retention_runtime.py"

if ($DocumentsOnly -and $RuntimeOnly) {
	Write-Error "DocumentsOnly and RuntimeOnly cannot both be set."
	exit 1
}

$arguments = @(
	$scriptPath,
	"--project-root", $projectRoot,
	"--document-max-count", $DocumentMaxCount,
	"--runtime-max-count", $RuntimeMaxCount
)

if ($DocumentsOnly) {
	$arguments += "--documents-only"
}

if ($RuntimeOnly) {
	$arguments += "--runtime-only"
}

python @arguments

exit $LASTEXITCODE
