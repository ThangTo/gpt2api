$ErrorActionPreference = "Stop"

Set-Location -LiteralPath $PSScriptRoot

$env:COMPOSE_PROJECT_NAME = "gpt2api"
$compose = @(
  "-f", ".\deploy\docker-compose.server.yml",
  "-f", ".\deploy\docker-compose.local.override.yml"
)
$services = @(
  "mysql",
  "redis",
  "flaresolverr",
  "api",
  "admin",
  "openai",
  "worker",
  "user-web",
  "admin-web"
)

function Test-DockerReady {
  try {
    docker info *> $null
    return $true
  } catch {
    return $false
  }
}

if (-not (Test-DockerReady)) {
  $dockerDesktop = "C:\Program Files\Docker\Docker\Docker Desktop.exe"
  if (Test-Path -LiteralPath $dockerDesktop) {
    Write-Host "Docker is not ready. Starting Docker Desktop..."
    Start-Process -FilePath $dockerDesktop -WindowStyle Hidden
    for ($i = 1; $i -le 90; $i++) {
      Start-Sleep -Seconds 2
      if (Test-DockerReady) { break }
    }
  }
}

if (-not (Test-DockerReady)) {
  throw "Docker is not ready. Open Docker Desktop, wait until it finishes starting, then run .\start-gpt2api.ps1 again."
}

docker compose @compose up -d --build @services

Write-Host ""
Write-Host "GPT2API is starting locally:"
Write-Host "  User web   : http://127.0.0.1:17080"
Write-Host "  Admin web  : http://127.0.0.1:17088"
Write-Host "  OpenAI API : http://127.0.0.1:17200/v1"
Write-Host "  Admin login: admin / admin123"
Write-Host ""
Write-Host "Next: run .\setup-gpt2api-local.ps1 after the web services are up."
