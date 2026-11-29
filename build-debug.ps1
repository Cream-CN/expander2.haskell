try {
  & "$PSScriptRoot\build.ps1" -Mode debug @args
} catch {
  Write-Host $_
  exit 1
}
exit $LASTEXITCODE
