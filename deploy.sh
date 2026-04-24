#!/bin/bash

set -e  # 出错即停止

CONFIG_FILE="project-config.txt"
if [ ! -f "$CONFIG_FILE" ]; then
    echo "错误: 找不到项目配置文件 $CONFIG_FILE"
    exit 1
fi

ZIP_NAME=""
MOD_LOADER=""
MC_VERSION=""
LOADER_VERSION=""
MOTD_DEFAULT="AutoDeploy"
PATTERNS=()

while IFS= read -r line || [ -n "$line" ]; do
    line="${line%$'\r'}"
    if [[ -z "$line" || "$line" == \#* ]]; then
        continue
    fi

    key="${line%%=*}"
    value="${line#*=}"

    case "$key" in
        ZIP_NAME) ZIP_NAME="$value" ;;
        MOD_LOADER) MOD_LOADER="$value" ;;
        MC_VERSION) MC_VERSION="$value" ;;
        LOADER_VERSION) LOADER_VERSION="$value" ;;
        MOTD_DEFAULT) MOTD_DEFAULT="$value" ;;
        CLIENT_MOD_PATTERN) PATTERNS+=("$value") ;;
    esac
done < "$CONFIG_FILE"

if [ -z "$ZIP_NAME" ]; then
    echo "错误: project-config.txt 中 ZIP_NAME 不能为空"
    exit 1
fi
if [ ${#PATTERNS[@]} -eq 0 ]; then
    echo "错误: 至少需要一个 CLIENT_MOD_PATTERN"
    exit 1
fi

if [ ! -f "$ZIP_NAME" ]; then
    echo "错误: 找不到客户端包 $ZIP_NAME"
    echo "请先将客户端导入包放到当前目录，并确保文件名与 ZIP_NAME 一致。"
    exit 1
fi

if [ -f "eula.txt" ]; then
    echo "错误: 检测到 eula.txt，说明服务器已经完成过首次部署。"
    echo "请先修改 eula.txt 中的 eula=false 为 eula=true，然后直接运行 ./run.sh。"
    exit 1
fi

MANIFEST_MC_VERSION=""
MANIFEST_LOADER_ID=""
MANIFEST_PACK_VERSION=""
MANIFEST_PACK_NAME=""
MANIFEST_PACK_AUTHOR=""
MANIFEST_MOD_LOADER=""
MANIFEST_LOADER_VERSION=""
MOTD="$MOTD_DEFAULT"

if unzip -Z1 "$ZIP_NAME" 2>/dev/null | grep -qx "manifest.json"; then
    if command -v python3 >/dev/null 2>&1; then
        while IFS='=' read -r key value; do
            case "$key" in
                MC_VERSION) MANIFEST_MC_VERSION="$value" ;;
                LOADER_ID) MANIFEST_LOADER_ID="$value" ;;
                PACK_VERSION) MANIFEST_PACK_VERSION="$value" ;;
                PACK_NAME) MANIFEST_PACK_NAME="$value" ;;
                PACK_AUTHOR) MANIFEST_PACK_AUTHOR="$value" ;;
            esac
        done < <(unzip -p "$ZIP_NAME" manifest.json 2>/dev/null | python3 -c 'import sys,json; m=json.load(sys.stdin); mc=(m.get("minecraft") or {}); loaders=mc.get("modLoaders") or []; primary=next((x.get("id", "") for x in loaders if x.get("primary")), ""); lid=primary or (loaders[0].get("id", "") if loaders else ""); print("MC_VERSION=" + str(mc.get("version", ""))); print("LOADER_ID=" + str(lid)); print("PACK_VERSION=" + str(m.get("version", ""))); print("PACK_NAME=" + str(m.get("name", ""))); print("PACK_AUTHOR=" + str(m.get("author", "")))')
    else
        echo "提示: 检测到 manifest.json，但未找到 python3，跳过自动解析。"
    fi
fi

if [[ "$MANIFEST_LOADER_ID" == forge-* ]]; then
    MANIFEST_MOD_LOADER="forge"
    MANIFEST_LOADER_VERSION="${MANIFEST_LOADER_ID#forge-}"
elif [[ "$MANIFEST_LOADER_ID" == neoforge-* ]]; then
    MANIFEST_MOD_LOADER="neoforge"
    MANIFEST_LOADER_VERSION="${MANIFEST_LOADER_ID#neoforge-}"
fi

if [ -n "$MANIFEST_MOD_LOADER" ]; then
    MOD_LOADER="$MANIFEST_MOD_LOADER"
    if [ "$MOD_LOADER" = "forge" ] && [ -n "$MANIFEST_MC_VERSION" ]; then
        MC_VERSION="$MANIFEST_MC_VERSION"
    fi
    if [ -n "$MANIFEST_LOADER_VERSION" ]; then
        LOADER_VERSION="$MANIFEST_LOADER_VERSION"
    fi
    echo "已从 manifest.json 应用加载器配置: $MANIFEST_LOADER_ID (MC=$MANIFEST_MC_VERSION, 包版本=$MANIFEST_PACK_VERSION)"
else
    echo "未检测到可用 manifest 加载器配置，使用 project-config.txt 中定义的加载器配置。"
fi

if [ -n "$MANIFEST_PACK_NAME" ] && [ -n "$MANIFEST_PACK_VERSION" ] && [ -n "$MANIFEST_PACK_AUTHOR" ]; then
    MOTD="$MANIFEST_PACK_NAME - $MANIFEST_PACK_VERSION - $MANIFEST_PACK_AUTHOR - autoDeploy"
fi

echo "解析后的加载器配置: MOD_LOADER=$MOD_LOADER, MC_VERSION=$MC_VERSION, LOADER_VERSION=$LOADER_VERSION"

if [ -z "$MOD_LOADER" ]; then
    echo "错误: 加载器配置为空。请在 manifest.json 或 project-config.txt 中提供 MOD_LOADER。"
    exit 1
fi
if [ -z "$LOADER_VERSION" ]; then
    echo "错误: 加载器版本为空。请在 manifest.json 或 project-config.txt 中提供 LOADER_VERSION。"
    exit 1
fi

if [ "$MOD_LOADER" = "forge" ]; then
    if [ -z "$MC_VERSION" ]; then
        echo "错误: 使用 forge 时，MC_VERSION 不能为空"
        exit 1
    fi
    INSTALL_COORD="$MC_VERSION-$LOADER_VERSION"
    LOADER_URL="https://maven.minecraftforge.net/net/minecraftforge/forge/$INSTALL_COORD/forge-$INSTALL_COORD-installer.jar"
    LOADER_JAR="forge-$INSTALL_COORD-installer.jar"
    UNIX_ARGS_PATH="libraries/net/minecraftforge/forge/$INSTALL_COORD/unix_args.txt"
elif [ "$MOD_LOADER" = "neoforge" ]; then
    INSTALL_COORD="$LOADER_VERSION"
    LOADER_URL="https://maven.neoforged.net/releases/net/neoforged/neoforge/$INSTALL_COORD/neoforge-$INSTALL_COORD-installer.jar"
    LOADER_JAR="neoforge-$INSTALL_COORD-installer.jar"
    UNIX_ARGS_PATH="libraries/net/neoforged/neoforge/$INSTALL_COORD/unix_args.txt"
else
    echo "错误: MOD_LOADER 仅支持 forge 或 neoforge，当前值为 $MOD_LOADER"
    exit 1
fi

if [ "$LOADER_JAR" = "forge--installer.jar" ]; then
    echo "错误: Forge 安装坐标解析失败，请检查 manifest.json 或 project-config.txt 中的 MC_VERSION 和 LOADER_VERSION。"
    exit 1
fi

if [ "$LOADER_JAR" = "neoforge--installer.jar" ]; then
    echo "错误: NeoForge 安装坐标解析失败，请检查 manifest.json 或 project-config.txt 中的 LOADER_VERSION。"
    exit 1
fi

echo "========== 配置确认 =========="
echo "当前加载器: $MOD_LOADER"
if [ "$MOD_LOADER" = "forge" ]; then
    echo "Minecraft 版本: $MC_VERSION"
fi
echo "加载器版本: $LOADER_VERSION"
echo "客户端包: $ZIP_NAME"
read -p "确认以上加载器配置并继续解压？(y/N): " CONFIRM_LOADER
if [[ ! "$CONFIRM_LOADER" =~ ^[Yy]$ ]]; then
    echo "已取消，脚本退出。"
    exit 1
fi

SP_EXAMPLE="server.properties.example"
IMPORT_SP="y"
if [ -f "$SP_EXAMPLE" ]; then
    echo "========== server.properties 导入确认 =========="
    echo "待导入的 properties 条目:"
    awk 'NF && $0 !~ /^#/' "$SP_EXAMPLE"
    echo
    read -p "是否导入以上条目？(Y/n): " IMPORT_SP_INPUT
    if [[ "$IMPORT_SP_INPUT" =~ ^[Nn]$ ]]; then
        IMPORT_SP="n"
    fi
else
    echo "未找到 $SP_EXAMPLE，将创建新的 server.properties。"
    IMPORT_SP="n"
fi

if [[ "$IMPORT_SP" =~ ^[Nn]$ ]]; then
    echo "已选择使用游戏默认 properties。"
else
    echo "已确认导入 $SP_EXAMPLE。"
fi

echo "========== 下载链接预览 =========="
echo "安装包名: $LOADER_JAR"
echo "完整下载链接: $LOADER_URL"

read -p "最终确认是否继续安装？(y/N): " CONFIRM_INSTALL
if [[ ! "$CONFIRM_INSTALL" =~ ^[Yy]$ ]]; then
    echo "已取消安装，脚本退出。"
    exit 1
fi

# 颜色输出
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${GREEN}========== 1. 解压客户端导入包 ==========${NC}"
unzip -o "$ZIP_NAME" -d . > /dev/null
if [ ! -d "overrides" ]; then
    echo -e "${RED}错误: 解压后未找到 overrides 目录${NC}"
    exit 1
fi
cp -rf overrides/* ./
echo "解压完成，overrides 内容已复制到当前目录。"

echo -e "${GREEN}========== 2. 下载并安装 $MOD_LOADER 服务端 ==========${NC}"
if [ ! -f "$LOADER_JAR" ]; then
    echo "正在下载 $MOD_LOADER 安装程序..."
    wget -q "$LOADER_URL" -O "$LOADER_JAR"
fi
echo "正在安装 $MOD_LOADER 服务端..."
java -jar "$LOADER_JAR" --installServer
echo "$MOD_LOADER 安装完成。"

echo -e "${GREEN}========== 3. 禁用纯客户端及问题模组 ==========${NC}"
if [ ! -d "mods" ]; then
    echo -e "${RED}错误: mods 目录不存在，请检查解压是否完整。${NC}"
    exit 1
fi

cd mods

# 收集实际匹配的文件
declare -a DELETE_FILES=()
for pattern in "${PATTERNS[@]}"; do
    for file in $pattern; do
        if [ -f "$file" ]; then
            DELETE_FILES+=("$file")
        fi
    done
done

if [ ${#DELETE_FILES[@]} -eq 0 ]; then
    echo "没有找到需要禁用的模组文件，跳过禁用步骤。"
else
    echo -e "${YELLOW}将禁用以下模组文件（追加 .disabled 后缀）：${NC}"
    for file in "${DELETE_FILES[@]}"; do
        echo "  $file"
    done
    echo
    read -p "是否确认禁用？(Y/n): " CONFIRM
    if [[ ! "$CONFIRM" =~ ^[Nn]$ ]]; then
        echo "正在禁用..."
        for file in "${DELETE_FILES[@]}"; do
            if [ -e "$file.disabled" ]; then
                echo "已存在 $file.disabled，跳过 $file"
            else
                mv "$file" "$file.disabled"
            fi
        done
        echo "禁用完成。"
    else
        echo -e "${RED}取消禁用，脚本退出。${NC}"
        cd ..
        exit 1
    fi
fi

cd ..

echo -e "${GREEN}========== 4. 写入 server.properties ==========${NC}"
if [[ "$IMPORT_SP" =~ ^[Yy]$ ]]; then
    cp -f "$SP_EXAMPLE" server.properties
else
    : > server.properties
fi

awk -v motd="$MOTD" 'BEGIN { done=0 } { if (!done && $0 ~ /^[[:space:]]*motd=/) { print "motd=" motd; done=1 } else { print } } END { if (!done) print "motd=" motd }' server.properties > server.properties.tmp
mv server.properties.tmp server.properties
echo "server.properties 已创建。"

echo -e "${GREEN}========== 5. 首次启动生成 eula.txt ==========${NC}"
echo "正在启动服务器以生成 eula.txt ..."
if [ -x "run.sh" ]; then
    ./run.sh --nogui
elif [ -f "$UNIX_ARGS_PATH" ]; then
    java @"$UNIX_ARGS_PATH" --nogui
else
    echo -e "${RED}错误: 找不到启动脚本，请手动运行 run.sh 或对应的 java 命令。${NC}"
    exit 1
fi
echo "服务器已退出，eula.txt 已生成。"
echo -e "${GREEN}========== 部署完成 ==========${NC}"
echo "请编辑 eula.txt 将 eula=false 改为 eula=true，然后运行 ./run.sh。"
