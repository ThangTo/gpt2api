param(
  [switch] $UseCodexAuth,
  [string] $CodexAuthPath = "$env:USERPROFILE\.codex\auth.json",
  [string] $AdminBaseUrl = "http://127.0.0.1:17188",
  [string] $UserBaseUrl = "http://127.0.0.1:17180",
  [string] $AdminUser = "admin",
  [string] $AdminPassword = "admin123",
  [string] $LocalUser = "local@gpt2api.test",
  [string] $LocalPassword = "gpt2api-local-123",
  [string] $AccountName = "chatgpt-local",
  [string] $ClientID = "app_EMoamEEZ73f0CkXaXp7hrann"
)

$ErrorActionPreference = "Stop"

Set-Location -LiteralPath $PSScriptRoot

function ConvertTo-PlainText([securestring] $secure) {
  if ($null -eq $secure) { return "" }
  $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
  try {
    return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)
  } finally {
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
  }
}

function Invoke-Gpt2ApiJson {
  param(
    [string] $Method,
    [string] $Uri,
    [hashtable] $Body,
    [hashtable] $Headers = @{}
  )

  $json = $null
  if ($null -ne $Body) {
    $json = $Body | ConvertTo-Json -Depth 20
  }

  try {
    if ($null -ne $json) {
      return Invoke-RestMethod -Method $Method -Uri $Uri -Headers $Headers -ContentType "application/json" -Body $json
    }
    return Invoke-RestMethod -Method $Method -Uri $Uri -Headers $Headers
  } catch {
    $detail = $_.Exception.Message
    if ($_.Exception.Response -and $_.Exception.Response.GetResponseStream()) {
      $reader = New-Object System.IO.StreamReader($_.Exception.Response.GetResponseStream())
      $raw = $reader.ReadToEnd()
      if ($raw) { $detail = $raw }
    }
    throw "Request failed: $Method $Uri`n$detail"
  }
}

function Get-CodexTokens([string] $Path) {
  if (-not (Test-Path -LiteralPath $Path)) {
    throw "Codex auth file not found: $Path"
  }
  $auth = Get-Content -Raw -LiteralPath $Path | ConvertFrom-Json
  $tokens = $auth.tokens
  if ($null -eq $tokens) { $tokens = $auth }
  return @{
    access_token = [string] $tokens.access_token
    refresh_token = [string] $tokens.refresh_token
    session_token = [string] $tokens.id_token
  }
}

$accessToken = ""
$refreshToken = ""
$sessionToken = ""

if ($UseCodexAuth) {
  $tokens = Get-CodexTokens -Path $CodexAuthPath
  $accessToken = $tokens.access_token
  $refreshToken = $tokens.refresh_token
  $sessionToken = $tokens.session_token
  if (-not $refreshToken -and -not $accessToken) {
    throw "No access_token or refresh_token found in $CodexAuthPath"
  }
  Write-Host "Loaded OpenAI OAuth tokens from Codex auth file."
} else {
  Write-Host "Paste OpenAI/ChatGPT OAuth tokens. For Google login, email/password is not enough."
  $accessToken = ConvertTo-PlainText (Read-Host "access_token (optional if you have refresh_token)" -AsSecureString)
  $refreshToken = ConvertTo-PlainText (Read-Host "refresh_token (recommended)" -AsSecureString)
  $sessionToken = ConvertTo-PlainText (Read-Host "session_token / id_token (optional)" -AsSecureString)
  if (-not $accessToken -and -not $refreshToken) {
    throw "You must provide at least access_token or refresh_token."
  }
}

Write-Host "Logging into GPT2API admin..."
$adminLogin = Invoke-Gpt2ApiJson `
  -Method "POST" `
  -Uri "$AdminBaseUrl/admin/api/v1/auth/login" `
  -Body @{ account = $AdminUser; password = $AdminPassword }

$adminToken = [string] $adminLogin.data.token.access_token
if (-not $adminToken) { throw "Admin login succeeded but no access token was returned." }

Write-Host "Creating GPT OAuth upstream account..."
$accountBody = @{
  provider = "gpt"
  name = $AccountName
  auth_type = "oauth"
  access_token = $accessToken
  refresh_token = $refreshToken
  session_token = $sessionToken
  client_id = $ClientID
  weight = 10
  remark = "local GPT2API account"
}

$account = Invoke-Gpt2ApiJson `
  -Method "POST" `
  -Uri "$AdminBaseUrl/admin/api/v1/accounts" `
  -Headers @{ Authorization = "Bearer $adminToken" } `
  -Body $accountBody

$accountId = [string] $account.data.id
Write-Host "GPT account created. ID: $accountId"

if ($accountId) {
  try {
    Write-Host "Testing/refreshing GPT account..."
    $test = Invoke-Gpt2ApiJson `
      -Method "POST" `
      -Uri "$AdminBaseUrl/admin/api/v1/accounts/$accountId/test" `
      -Headers @{ Authorization = "Bearer $adminToken" } `
      -Body @{}
    Write-Host ("Account test response: " + ($test | ConvertTo-Json -Depth 10 -Compress))
  } catch {
    Write-Warning $_
    Write-Warning "The account was created, but the live test failed. You can retry from the admin panel after checking the token/quota."
  }
}

Write-Host "Creating or logging into the local GPT2API user..."
try {
  $userLogin = Invoke-Gpt2ApiJson `
    -Method "POST" `
    -Uri "$UserBaseUrl/api/v1/auth/register" `
    -Body @{ account = $LocalUser; password = $LocalPassword }
} catch {
  $userLogin = Invoke-Gpt2ApiJson `
    -Method "POST" `
    -Uri "$UserBaseUrl/api/v1/auth/login" `
    -Body @{ account = $LocalUser; password = $LocalPassword }
}

$userToken = [string] $userLogin.data.token.access_token
if (-not $userToken) { throw "User login/register succeeded but no access token was returned." }

Write-Host "Creating local OpenAI-compatible API key..."
$keyResp = Invoke-Gpt2ApiJson `
  -Method "POST" `
  -Uri "$UserBaseUrl/api/v1/keys" `
  -Headers @{ Authorization = "Bearer $userToken" } `
  -Body @{ name = "local-openai"; scope = "chat,image,video"; rpm_limit = 60 }

$apiKey = [string] $keyResp.data.plain
if (-not $apiKey) { throw "API key creation succeeded but no plain key was returned." }

$localDir = Join-Path $PSScriptRoot ".local"
New-Item -ItemType Directory -Force -Path $localDir | Out-Null
$keyPath = Join-Path $localDir "openai-compatible-api-key.txt"
Set-Content -LiteralPath $keyPath -Value $apiKey -NoNewline

Write-Host ""
Write-Host "GPT2API local setup is ready."
Write-Host "  OpenAI-compatible base URL: http://127.0.0.1:17200/v1"
Write-Host "  API key saved to: $keyPath"
Write-Host "  Model for image generation: gpt-image-2"
Write-Host ""
Write-Host "Example:"
Write-Host '  $key = Get-Content -Raw .\.local\openai-compatible-api-key.txt'
Write-Host '  curl.exe http://127.0.0.1:17200/v1/models -H "Authorization: Bearer $key"'
