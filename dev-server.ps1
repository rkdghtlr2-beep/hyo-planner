# 개발용 로컬 서버 — http://localhost:5500 에서 이 폴더의 파일을 보여줍니다.
# index.html 은 파일이 바뀌면 열려 있는 창을 자동으로 새로고침합니다 (localhost 에서만 동작).
# 실행: VS Code 터미널에서  .\dev-server.ps1   (끄기: Ctrl + C)
param([int]$Port = 5500)

$root = $PSScriptRoot
$types = @{
  ".html" = "text/html; charset=utf-8"; ".js" = "text/javascript; charset=utf-8"; ".css" = "text/css; charset=utf-8"
  ".json" = "application/json; charset=utf-8"; ".svg" = "image/svg+xml"; ".png" = "image/png"; ".jpg" = "image/jpeg"
  ".ico" = "image/x-icon"; ".webmanifest" = "application/manifest+json"
}

$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://localhost:$Port/")
try { $listener.Start() } catch { Write-Host "포트 $Port 를 열 수 없어요. 이미 서버가 켜져 있는지 확인하세요." -ForegroundColor Red; exit 1 }
Write-Host "개발 서버 실행 중: http://localhost:$Port  (끄기: Ctrl + C)" -ForegroundColor Green

try {
  while ($listener.IsListening) {
    $ctx = $listener.GetContext()
    $req = $ctx.Request; $res = $ctx.Response
    try {
      $rel = [Uri]::UnescapeDataString($req.Url.AbsolutePath.TrimStart("/"))
      if ($rel -eq "") { $rel = "index.html" }
      $path = [IO.Path]::GetFullPath((Join-Path $root $rel))
      if (-not $path.StartsWith($root, [StringComparison]::OrdinalIgnoreCase) -or -not (Test-Path $path -PathType Leaf)) {
        $res.StatusCode = 404; $bytes = [Text.Encoding]::UTF8.GetBytes("Not found")
      } else {
        $info = Get-Item $path
        $ext = $info.Extension.ToLower()
        $res.ContentType = if ($types[$ext]) { $types[$ext] } else { "application/octet-stream" }
        $res.Headers["Cache-Control"] = "no-store"
        # 파일이 바뀌었는지 페이지가 알 수 있도록 수정 시각+크기를 ETag 로 보냅니다
        $res.Headers["ETag"] = '"' + $info.LastWriteTimeUtc.Ticks + "-" + $info.Length + '"'
        $bytes = if ($req.HttpMethod -eq "HEAD") { @() } else { [IO.File]::ReadAllBytes($path) }
      }
      if ($bytes.Length) { $res.ContentLength64 = $bytes.Length; $res.OutputStream.Write($bytes, 0, $bytes.Length) }
    } catch { $res.StatusCode = 500 } finally { $res.Close() }
  }
} finally { $listener.Stop() }
