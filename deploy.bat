@echo off
chcp 65001 >nul
setlocal enabledelayedexpansion

set "ZIP_NAME=client-import-package.zip"
set "FORGE_URL=https://maven.minecraftforge.net/net/minecraftforge/forge/1.20.1-47.4.13/forge-1.20.1-47.4.13-installer.jar"
set "FORGE_JAR=forge-1.20.1-47.4.13-installer.jar"

echo ========== 1. 解压客户端导入包 ==========
if not exist "%ZIP_NAME%" (
    echo 错误: 找不到文件 %ZIP_NAME%
    echo 请先将客户端导入包放到当前目录，并确保文件名与 ZIP_NAME 一致。
    pause
    exit /b 1
)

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

echo ========== 2. 下载并安装 Forge 服务端 ==========
if not exist "%FORGE_JAR%" (
    echo 正在下载 Forge 安装程序...
    curl -L -o "%FORGE_JAR%" "%FORGE_URL%"
    if errorlevel 1 (
        echo 下载失败，请检查网络连接
        pause
        exit /b 1
    )
)
echo 正在安装 Forge 服务端...
java -jar "%FORGE_JAR%" --installServer
if errorlevel 1 (
    echo Forge 安装失败
    pause
    exit /b 1
)
echo Forge 安装完成。

echo ========== 3. 禁用纯客户端模组 ==========
if not exist "mods\" (
    echo 错误: mods 目录不存在，请检查解压是否完整。
    pause
    exit /b 1
)

cd mods

:: 定义要匹配的通配符列表
set PATTERNS=oculus*.jar NekosEnchantedBooks*.jar forgeautofish*.jar enhanced_boss_bars*.jar LegendaryTooltips*.jar zergatul.freecam*.jar jecharacters*.jar LegendaryTooltipsPre-Prism*.jar ItemBorders*.jar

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
    set /p CONFIRM="是否确认禁用？(y/N): "
    if /i "!CONFIRM!"=="y" (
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
(
echo server-port=25565
echo online-mode=false
echo motd=Chapter of Yuusha 3 - AutoDeploy
echo level-seed=
) > server.properties
echo server.properties 已创建。

echo ========== 5. 首次启动生成 eula.txt ==========
echo 正在启动服务器以生成 eula.txt ...
if exist "run.bat" (
    call run.bat --nogui
) else if exist "libraries\net\minecraftforge\forge\1.20.1-47.4.13\win_args.txt" (
    java @libraries\net\minecraftforge\forge\1.20.1-47.4.13\win_args.txt --nogui
) else (
    echo 错误: 找不到启动脚本，请手动运行 run.bat 或对应的 java 命令。
    pause
    exit /b 1
)
echo 服务器已退出，eula.txt 已生成。

echo ========== 部署完成 ==========
echo 请编辑 eula.txt 将 eula=false 改为 eula=true，然后运行 run.bat 启动服务器。
pause