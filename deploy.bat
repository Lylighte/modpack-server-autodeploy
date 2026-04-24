@echo off
chcp 65001 >nul
setlocal enabledelayedexpansion

set "CONFIG_FILE=project-config.txt"
if not exist "%CONFIG_FILE%" (
    echo 错误: 找不到项目配置文件 %CONFIG_FILE%
    pause
    exit /b 1
)

set "ZIP_NAME="
set "MOD_LOADER="
set "MC_VERSION="
set "LOADER_VERSION="
set "MOTD_DEFAULT=AutoDeploy"
set "PATTERNS="

for /f "usebackq eol=# tokens=1,* delims==" %%A in ("%CONFIG_FILE%") do (
    if not "%%~A"=="" (
        set "CFG_KEY=%%~A"
        set "CFG_VAL=%%~B"
        if /i "!CFG_KEY!"=="ZIP_NAME" set "ZIP_NAME=!CFG_VAL!"
        if /i "!CFG_KEY!"=="MOD_LOADER" set "MOD_LOADER=!CFG_VAL!"
        if /i "!CFG_KEY!"=="MC_VERSION" set "MC_VERSION=!CFG_VAL!"
        if /i "!CFG_KEY!"=="LOADER_VERSION" set "LOADER_VERSION=!CFG_VAL!"
        if /i "!CFG_KEY!"=="MOTD_DEFAULT" set "MOTD_DEFAULT=!CFG_VAL!"
        if /i "!CFG_KEY!"=="CLIENT_MOD_PATTERN" set "PATTERNS=!PATTERNS! !CFG_VAL!"
    )
)

if "%ZIP_NAME%"=="" (
    echo 错误: 配置项 ZIP_NAME 不能为空
    pause
    exit /b 1
)
if "%PATTERNS%"=="" (
    echo 错误: 至少需要一个 CLIENT_MOD_PATTERN
    pause
    exit /b 1
)

if not exist "%ZIP_NAME%" (
    echo 错误: 找不到客户端包 %ZIP_NAME%
    echo 请先将客户端导入包放到当前目录，并确保文件名与 ZIP_NAME 一致。
    pause
    exit /b 1
)

if exist "eula.txt" (
    echo 错误: 检测到 eula.txt，说明服务器已经完成过首次部署。
    echo 请先修改 eula.txt 中的 eula=false 为 eula=true，然后直接运行 run.bat。
    pause
    exit /b 1
)

set "MANIFEST_TMP=%TEMP%\manifest_info_%RANDOM%.txt"
set "MANIFEST_MC_VERSION="
set "MANIFEST_LOADER_ID="
set "MANIFEST_PACK_VERSION="
set "MANIFEST_PACK_NAME="
set "MANIFEST_PACK_AUTHOR="
set "MANIFEST_MOD_LOADER="
set "MANIFEST_LOADER_VERSION="
set "MOTD=%MOTD_DEFAULT%"

powershell -NoProfile -Command "$ErrorActionPreference='SilentlyContinue'; Add-Type -AssemblyName System.IO.Compression.FileSystem; $zip=[IO.Path]::GetFullPath('%ZIP_NAME%'); if (-not (Test-Path $zip)) { exit 0 }; $a=[IO.Compression.ZipFile]::OpenRead($zip); $entry=$null; foreach ($e in $a.Entries) { if ($e.FullName -ieq 'manifest.json') { $entry=$e; break } }; if ($entry -ne $null) { $sr=New-Object IO.StreamReader($entry.Open()); $json=$sr.ReadToEnd(); $sr.Close(); $m=ConvertFrom-Json -InputObject $json; $loader=''; if ($m.minecraft -and $m.minecraft.modLoaders) { foreach ($ml in $m.minecraft.modLoaders) { if ($ml.primary -eq $true -and -not $loader) { $loader=$ml.id } }; if (-not $loader) { $loader=$m.minecraft.modLoaders[0].id } }; if ($m.minecraft -and $m.minecraft.version) { Write-Output ('MC_VERSION=' + $m.minecraft.version) }; if ($loader) { Write-Output ('LOADER_ID=' + $loader) }; if ($m.version) { Write-Output ('PACK_VERSION=' + $m.version) }; if ($m.name) { Write-Output ('PACK_NAME=' + $m.name) }; if ($m.author) { Write-Output ('PACK_AUTHOR=' + $m.author) } }; $a.Dispose()" > "!MANIFEST_TMP!" 2>nul

for /f "usebackq tokens=1,* delims==" %%A in ("!MANIFEST_TMP!") do (
    if /i "%%~A"=="MC_VERSION" set "MANIFEST_MC_VERSION=%%~B"
    if /i "%%~A"=="LOADER_ID" set "MANIFEST_LOADER_ID=%%~B"
    if /i "%%~A"=="PACK_VERSION" set "MANIFEST_PACK_VERSION=%%~B"
    if /i "%%~A"=="PACK_NAME" set "MANIFEST_PACK_NAME=%%~B"
    if /i "%%~A"=="PACK_AUTHOR" set "MANIFEST_PACK_AUTHOR=%%~B"
)
del /q "!MANIFEST_TMP!" >nul 2>&1

if defined MANIFEST_LOADER_ID (
    if /i "!MANIFEST_LOADER_ID:~0,6!"=="forge-" (
        set "MANIFEST_MOD_LOADER=forge"
        set "MANIFEST_LOADER_VERSION=!MANIFEST_LOADER_ID:~6!"
    ) else if /i "!MANIFEST_LOADER_ID:~0,9!"=="neoforge-" (
        set "MANIFEST_MOD_LOADER=neoforge"
        set "MANIFEST_LOADER_VERSION=!MANIFEST_LOADER_ID:~9!"
    )
)

if defined MANIFEST_MOD_LOADER (
    set "MOD_LOADER=!MANIFEST_MOD_LOADER!"
    if /i "!MOD_LOADER!"=="forge" if defined MANIFEST_MC_VERSION set "MC_VERSION=!MANIFEST_MC_VERSION!"
    if defined MANIFEST_LOADER_VERSION set "LOADER_VERSION=!MANIFEST_LOADER_VERSION!"
    echo 已从 manifest.json 应用加载器配置: !MANIFEST_LOADER_ID! ^(MC=!MANIFEST_MC_VERSION!, 包版本=!MANIFEST_PACK_VERSION!^)
) else (
    echo 未检测到可用 manifest 加载器配置，使用 project-config.txt 中定义的加载器配置。
)

if defined MANIFEST_PACK_NAME if defined MANIFEST_PACK_VERSION if defined MANIFEST_PACK_AUTHOR (
    set "MOTD=!MANIFEST_PACK_NAME! - !MANIFEST_PACK_VERSION! - !MANIFEST_PACK_AUTHOR! - autoDeploy"
)

echo 解析后的加载器配置：MOD_LOADER=%MOD_LOADER%，MC_VERSION=%MC_VERSION%，LOADER_VERSION=%LOADER_VERSION%

if not defined MOD_LOADER (
    echo 错误: 加载器配置为空。请在 manifest.json 或 project-config.txt 中提供 MOD_LOADER。
    pause
    exit /b 1
)
if not defined LOADER_VERSION (
    echo 错误: 加载器版本为空。请在 manifest.json 或 project-config.txt 中提供 LOADER_VERSION。
    pause
    exit /b 1
)

if /i "%MOD_LOADER%"=="forge" (
    if not defined MC_VERSION (
        echo 错误: 使用 forge 时，配置项 MC_VERSION 不能为空
        pause
        exit /b 1
    )
    set "INSTALL_COORD=%MC_VERSION%-%LOADER_VERSION%"
) else if /i "%MOD_LOADER%"=="neoforge" (
    set "INSTALL_COORD=%LOADER_VERSION%"
) else (
    echo 错误: MOD_LOADER 仅支持 forge 或 neoforge，当前值为 %MOD_LOADER%
    pause
    exit /b 1
)

if /i "%MOD_LOADER%"=="forge" (
    set "LOADER_URL=https://maven.minecraftforge.net/net/minecraftforge/forge/!INSTALL_COORD!/forge-!INSTALL_COORD!-installer.jar"
    set "LOADER_JAR=forge-!INSTALL_COORD!-installer.jar"
    set "WIN_ARGS_PATH=libraries\net\minecraftforge\forge\!INSTALL_COORD!\win_args.txt"
) else (
    set "LOADER_URL=https://maven.neoforged.net/releases/net/neoforged/neoforge/!INSTALL_COORD!/neoforge-!INSTALL_COORD!-installer.jar"
    set "LOADER_JAR=neoforge-!INSTALL_COORD!-installer.jar"
    set "WIN_ARGS_PATH=libraries\net\neoforged\neoforge\!INSTALL_COORD!\win_args.txt"
)

echo ========== 配置确认 ==========
echo 当前加载器: %MOD_LOADER%
if /i "%MOD_LOADER%"=="forge" (
    echo Minecraft 版本: %MC_VERSION%
)
echo 加载器版本: %LOADER_VERSION%
echo 客户端包: %ZIP_NAME%
set /p CONFIRM_LOADER="确认以上加载器配置并继续解压？(y/N): "
if /i not "%CONFIRM_LOADER%"=="y" (
    echo 已取消，脚本退出。
    pause
    exit /b 1
)

set "SP_EXAMPLE=server.properties.example"
set "IMPORT_SP=y"
if exist "%SP_EXAMPLE%" (
    echo ========== server.properties 导入确认 ==========
    echo 待导入的 properties 条目:
    for /f "usebackq tokens=* delims=" %%L in ("%SP_EXAMPLE%") do (
        if not "%%L"=="" if not "%%L:~0,1"=="#" echo   %%L
    )
    echo.
    set /p IMPORT_SP="是否导入以上条目？(Y/n): "
) else (
    echo 未找到 %SP_EXAMPLE%，将创建新的 server.properties。
    set "IMPORT_SP=n"
)

if /i "%IMPORT_SP%"=="n" (
    echo 已选择使用游戏默认 properties。
) else (
    echo 已确认导入 %SP_EXAMPLE%。
)

echo ========== 下载链接预览 ==========
echo 安装包名: %LOADER_JAR%
echo 完整下载链接: %LOADER_URL%

set /p CONFIRM_INSTALL="最终确认是否继续安装？(y/N): "
if /i not "%CONFIRM_INSTALL%"=="y" (
    echo 已取消安装，脚本退出。
    pause
    exit /b 1
)

echo ========== 1. 解压客户端导入包 ==========
:: 尝试使用 7z 解压（速度更快）
set "USE_7Z="
where 7z >nul 2>&1
if %errorlevel% equ 0 (
    set "USE_7Z=1"
    echo 检测到 7z，使用 7-Zip 解压...
    :: 解压整个 zip 到临时目录
    set "TEMP_DIR=%TEMP%\forge_deploy_%RANDOM%"
    mkdir "!TEMP_DIR!" >nul 2>&1
    7z x "%ZIP_NAME%" -o"!TEMP_DIR!" -y >nul
    if exist "!TEMP_DIR!\overrides\" (
        xcopy /E /Y "!TEMP_DIR!\overrides\*" ".\" >nul
        echo 解压完成，overrides 内容已复制到当前目录。
        rmdir /S /Q "!TEMP_DIR!" >nul 2>&1
        goto :after_extract
    ) else (
        echo 警告: 使用 7z 解压后未找到 overrides 目录，尝试备用方案...
        rmdir /S /Q "!TEMP_DIR!" >nul 2>&1
    )
)
if not defined USE_7Z (
    echo 提示: 建议在 Windows 安装 7-Zip 并将 7z 加入 PATH，以获得更快解压速度。
)

:: 备用方案：使用 PowerShell
echo 使用 PowerShell 解压...
powershell -command "Expand-Archive -Path '%ZIP_NAME%' -DestinationPath . -Force"
if errorlevel 1 (
    echo 解压失败，请检查是否安装了 PowerShell 或 7z
    pause
    exit /b 1
)
if not exist "overrides\" (
    echo 错误: 解压后未找到 overrides 目录
    pause
    exit /b 1
)
xcopy /E /Y "overrides\*" ".\" >nul
echo 解压完成，overrides 内容已复制到当前目录。

:after_extract

echo ========== 2. 下载并安装 %MOD_LOADER% 服务端 ==========
if not exist "%LOADER_JAR%" (
    echo 正在下载 %MOD_LOADER% 安装程序...
    curl -L -o "%LOADER_JAR%" "%LOADER_URL%"
    if errorlevel 1 (
        echo 下载失败，请检查网络连接
        pause
        exit /b 1
    )
)
echo 正在安装 %MOD_LOADER% 服务端...
java -jar "%LOADER_JAR%" --installServer
if errorlevel 1 (
    echo %MOD_LOADER% 安装失败
    pause
    exit /b 1
)
echo %MOD_LOADER% 安装完成。

echo ========== 3. 禁用纯客户端模组 ==========
if not exist "mods\" (
    echo 错误: mods 目录不存在，请检查解压是否完整。
    pause
    exit /b 1
)

cd mods

:: 收集所有匹配的文件
set DELETE_FILES=
for %%p in (%PATTERNS%) do (
    for %%f in (%%p) do (
        if exist "%%f" (
            set DELETE_FILES=!DELETE_FILES! "%%f"
        )
    )
)

if "!DELETE_FILES!"=="" (
    echo 没有找到需要禁用的模组文件，跳过禁用步骤。
) else (
    echo 将禁用以下模组文件（追加 .disabled 后缀）：
    for %%f in (!DELETE_FILES!) do echo   %%f
    echo.
    set /p CONFIRM="是否确认禁用？(Y/n): "
    if /i not "!CONFIRM!"=="n" (
        echo 正在禁用...
        for %%f in (!DELETE_FILES!) do (
            if exist "%%~f.disabled" (
                echo 已存在 %%~f.disabled，跳过 %%f
            ) else (
                ren "%%f" "%%~nxf.disabled" >nul 2>&1
            )
        )
        echo 禁用完成。
    ) else (
        echo 取消禁用，脚本退出。
        cd ..
        pause
        exit /b 1
    )
)

cd ..

echo ========== 4. 写入 server.properties ==========
if /i "%IMPORT_SP%"=="y" (
    copy /Y "%SP_EXAMPLE%" "server.properties" >nul
    if errorlevel 1 (
        echo 导入 %SP_EXAMPLE% 失败。
        pause
        exit /b 1
    )
) else (
    type nul > server.properties
)

powershell -NoProfile -Command "$path='server.properties'; $motd=$env:MOTD; $lines=@(); if (Test-Path $path) { $lines=Get-Content -Path $path }; $done=$false; for ($i=0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match '^\s*motd=') { $lines[$i]='motd=' + $motd; $done=$true; break } }; if (-not $done) { $lines += ('motd=' + $motd) }; Set-Content -Path $path -Value $lines -Encoding ASCII"
echo server.properties 已创建。

echo ========== 5. 首次启动生成 eula.txt ==========
echo 正在启动服务器以生成 eula.txt ...
if exist "run.bat" (
    call run.bat --nogui
) else if exist "%WIN_ARGS_PATH%" (
    java @%WIN_ARGS_PATH% --nogui
) else (
    echo 错误: 找不到启动脚本，请手动运行 run.bat 或对应的 java 命令。
    pause
    exit /b 1
)
echo 服务器已退出，eula.txt 已生成。

echo ========== 部署完成 ==========
echo 请编辑 eula.txt 将 eula=false 改为 eula=true，然后运行 run.bat。
pause