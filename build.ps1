# ================================================================
#  1. 收集源文件
# ================================================================
$sources = Get-ChildItem -Path pipira -Filter *.java -Recurse | Select-Object -ExpandProperty FullName

# ================================================================
#  2. 编译
# ================================================================
javac -source 8 -target 8 -encoding UTF-8 `
  -cp "lib/snakeyaml-1.21.jar;lib/flatlaf-3.4.jar;lib/flatlaf-extras-3.4.jar" `
  -d out/classes `
  -Xlint:none `
  @sources 2>&1 | tee compile.log

# 检查编译是否成功
if ($LASTEXITCODE -ne 0) {
    Write-Host "`n编译失败，请查看 compile.log" -ForegroundColor Red
    exit $LASTEXITCODE
}

Write-Host "`n编译成功，开始打包..." -ForegroundColor Green

# ================================================================
#  3. 复制资源文件
# ================================================================

# 复制 assets 目录
if (Test-Path "assets") {
    Copy-Item -Path "assets" -Destination "out/classes/assets" -Recurse -Force
    Write-Host "  assets/ -> out/classes/assets/"
}

# 复制 META-INF 目录
if (Test-Path "META-INF") {
    Copy-Item -Path "META-INF" -Destination "out/classes/META-INF" -Recurse -Force
    Write-Host "  META-INF/ -> out/classes/META-INF/"
}

# 复制根目录 .png 文件
Get-ChildItem -Path . -Filter *.png -File | ForEach-Object {
    Copy-Item -Path $_.FullName -Destination "out/classes/" -Force
    Write-Host "  $($_.Name) -> out/classes/"
}

# ================================================================
#  4. 生成 MANIFEST.MF
# ================================================================

# 确保 out 目录存在
if (-not (Test-Path "out")) {
    New-Item -Path "out" -ItemType Directory | Out-Null
}

# jar 的 MANIFEST.MF 要求: 每行不超过 72 字节，最后一行后必须有换行
# PowerShell 的 here-string 保留格式，直接写入即可
$manifest = @"
Manifest-Version: 1.0
Main-Class: pipira.MIDIPlayer.MIDIPlayerMain
Class-Path: lib/snakeyaml-1.21.jar lib/flatlaf-3.4.jar lib/flatlaf-extras-3.4.jar
Splashscreen-Image: dont_change_me_pls.png
Implementation-Title: development
Implementation-Version: 1.7.2

"@
# ↑ 最后一行空行是 MANIFEST.MF 规范要求的，不能省

$manifest | Out-File -FilePath "out/MANIFEST.MF" -Encoding ASCII -NoNewline
# ↑ jar 要求 MANIFEST.MF 用 ASCII 编码，不能有 BOM
# ↑ -NoNewline 配合上面的空行，确保文件以单个换行结尾

Write-Host "  已生成 out/MANIFEST.MF"

# ================================================================
#  5. 打包 JAR
# ================================================================
& jar cfm UMP.jar out/MANIFEST.MF -C out/classes .

if ($LASTEXITCODE -ne 0) {
    Write-Host "`n打包失败" -ForegroundColor Red
    exit $LASTEXITCODE
}

# ================================================================
#  6. 结果
# ================================================================
$jarSize = (Get-Item "UMP.jar").Length / 1MB
Write-Host "`n打包完成: UMP.jar ($([math]::Round($jarSize, 2)) MB)" -ForegroundColor Green

# 验证 MANIFEST
Write-Host "`n--- MANIFEST 内容 ---"
& jar xf UMP.jar META-INF/MANIFEST.MF
Get-Content "META-INF/MANIFEST.MF"
Remove-Item -Recurse -Force "META-INF"
