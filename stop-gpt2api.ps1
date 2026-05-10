$ErrorActionPreference = "Stop"

Set-Location -LiteralPath $PSScriptRoot

$env:COMPOSE_PROJECT_NAME = "gpt2api"
$compose = @(
  "-f", ".\deploy\docker-compose.server.yml",
  "-f", ".\deploy\docker-compose.local.override.yml"
)

docker compose @compose down
Write-Host "GPT2API stopped."
