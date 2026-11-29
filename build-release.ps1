try {
  & "$PSScriptRoot\build.ps1" -Mode release @args
} catch {
  Write-Host $_
  exit 1
}
exit $LASTEXITCODE
