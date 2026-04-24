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
        CLIENT_MOD_PATTERN) PATTERNS+=("$value") ;;
    esac
done < "$CONFIG_FILE"

if [ -z "$ZIP_NAME" ] || [ -z "$MOD_LOADER" ] || [ -z "$LOADER_VERSION" ]; then
    echo "错误: project-config.txt 中 ZIP_NAME / MOD_LOADER / LOADER_VERSION 不能为空"
    exit 1
fi
if [ ${#PATTERNS[@]} -eq 0 ]; then
    echo "错误: 至少需要一个 CLIENT_MOD_PATTERN"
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

# 颜色输出
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${GREEN}========== 1. 解压客户端导入包 ==========${NC}"
if [ ! -f "$ZIP_NAME" ]; then
    echo -e "${RED}错误: 找不到文件 $ZIP_NAME${NC}"
    echo -e "${YELLOW}请先将客户端导入包放到当前目录，并确保文件名与 ZIP_NAME 一致。${NC}"
    exit 1
fi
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
    read -p "是否确认禁用？(y/N): " CONFIRM
    if [[ "$CONFIRM" =~ ^[Yy]$ ]]; then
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
cat > server.properties <<EOF
server-port=25565
online-mode=false
motd=Chapter of Yuusha 3 - AutoDeploy
EOF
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
echo "请编辑 eula.txt 将 eula=false 改为 eula=true，然后运行 ./run.sh 启动服务器。"
