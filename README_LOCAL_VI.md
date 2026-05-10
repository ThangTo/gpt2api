# GPT2API local guide

Repo này dùng để chạy một gateway OpenAI-compatible cho tạo ảnh/video. Với GPT, repo hỗ trợ model `gpt-image-2` bằng account ChatGPT/OpenAI OAuth.

## Chạy service

```powershell
cd D:\Project\Deepseek\gpt2api
.\start-gpt2api.ps1
```

Các URL local:

- User web: http://127.0.0.1:17080
- Admin web: http://127.0.0.1:17088
- OpenAI-compatible API: http://127.0.0.1:17200/v1
- Admin mặc định: `admin` / `admin123`

Tắt service:

```powershell
.\stop-gpt2api.ps1
```

Xem trạng thái:

```powershell
.\status-gpt2api.ps1
```

## Về đăng nhập Google

Email/password Google không dùng trực tiếp được với repo này. `gpt2api` không đăng nhập Google thay bạn; nó cần token OAuth/phiên của ChatGPT/OpenAI, thường là:

- `refresh_token`: quan trọng nhất, dùng để tự refresh access token.
- `access_token`: có thể dùng ngay nhưng thường hết hạn.
- `session_token` hoặc `id_token`: tùy chọn.
- `client_id`: mặc định script dùng client id Codex CLI: `app_EMoamEEZ73f0CkXaXp7hrann`.

Nếu bạn đã từng đăng nhập OpenAI bằng Codex CLI, có thể thử import tự động:

```powershell
.\setup-gpt2api-local.ps1 -UseCodexAuth
```

Script này đọc file `$HOME\.codex\auth.json`, tạo account GPT trong admin, tạo user local, rồi sinh API key OpenAI-compatible.

Nếu không có Codex auth file, chạy thủ công và dán token:

```powershell
.\setup-gpt2api-local.ps1
```

API key sau khi tạo nằm ở:

```text
D:\Project\Deepseek\gpt2api\.local\openai-compatible-api-key.txt
```

## Dùng API

Base URL:

```text
http://127.0.0.1:17200/v1
```

Model tạo ảnh:

```text
gpt-image-2
```

Ví dụ kiểm tra models:

```powershell
$key = Get-Content -Raw .\.local\openai-compatible-api-key.txt
curl.exe http://127.0.0.1:17200/v1/models -H "Authorization: Bearer $key"
```

Ví dụ tạo ảnh:

```powershell
$key = Get-Content -Raw .\.local\openai-compatible-api-key.txt
$body = @{
  model = "gpt-image-2"
  prompt = "A cinematic product photo of a translucent mechanical keyboard on a desk"
  size = "1024x1024"
} | ConvertTo-Json

curl.exe http://127.0.0.1:17200/v1/images/generations `
  -H "Authorization: Bearer $key" `
  -H "Content-Type: application/json" `
  -d $body
```

## Import bằng giao diện admin

Nếu không dùng script, mở http://127.0.0.1:17088, đăng nhập `admin/admin123`, vào phần account/token, thêm account:

- Provider: `gpt`
- Auth type: `oauth`
- Dán `refresh_token`, hoặc `access_token + refresh_token`
- Client ID: `app_EMoamEEZ73f0CkXaXp7hrann`

Sau đó bấm test/refresh account. Khi account pass, API `/v1/images/generations` mới dùng được.
