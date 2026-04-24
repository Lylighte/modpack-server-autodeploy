# modpack-server-autodeploy

这是一个用于整合包服务端自动部署的最小化仓库。目前仅用于没提供服务端部署，且客户端**有完整二进制文件和配置文件**的整合包。

很显然，全量整合包不符合“不得二次分发”的要求。项目不提供任何下载内容，用户需要自行准备客户端包并放置在仓库根目录。脚本会从客户端全量包中提取模组和配置，并部署到服务端。

本项目为作者临时起意写的部署脚本自用，不会做更多维护。

类似的项目：https://github.com/brokestar233/mc-auto-server-builder

## 仓库范围
仓库核心包含：
- deploy.bat
- deploy.sh

另外包含配置与模板：
- project-config.txt
- server.properties.example

其余整合包运行产物、下载内容、解压内容和本地环境文件默认由 Git 忽略。

## 使用前准备
1. 请先自行导入全量客户端包（zip 文件）到仓库根目录。
   默认包名为 `client-import.zip`。如果你的文件名不同，请将你的包重命名为 client-import.zip，或修改 project-config.txt 里的 ZIP_NAME。
2. 客户端模组检测规则位于 project-config.txt 中的 CLIENT_MOD_PATTERN，可按需新增或删除。
3. 若要指定加载器，请在 project-config.txt 调整 MOD_LOADER（forge 或 neoforge）以及对应版本字段。
4. 可在项目根目录维护 server.properties.example，脚本会在确认加载器后、解压前展示模板内容并询问是否导入。

## 目前脚本会做什么
- 解压客户端导入包中的 overrides 内容。
- 按 project-config.txt 中配置下载并安装 forge 或 neoforge 服务端。
- 先检查客户端包是否存在，再在解压前尝试读取包内 manifest.json 并应用加载器配置。
- 若未检测到可用 manifest 加载器配置，则回退使用 project-config.txt 中的加载器配置；若最终加载器配置为空则退出。
- 将纯客户端模组从 .jar 重命名为 .jar.disabled（禁用而非删除）。
- 在确认加载器配置后、解压前展示 server.properties.example 的待导入条目，并询问是否导入（Y/n）。
- 在最终安装确认前展示 Forge / NeoForge 的完整下载链接和安装包名。
- 禁用模组时默认确认（Y/n，回车即继续禁用）。
- 在解压前进行最终安装确认（y 继续，N 退出脚本）。
- 如果检测到 eula.txt，脚本会直接拒绝继续执行，避免重复跑 deploy。
- 无论是否导入都生成 server.properties。
- 最终强制写入 motd，优先使用 manifest 的 name-version-author-autoDeploy，否则使用 MOTD_DEFAULT。
- 首次启动生成 eula.txt。

## 交互流程
1. 展示加载器配置并确认是否继续解压（y/N）。
2. 展示 server.properties.example 的可导入条目并询问：
   - Y（或直接回车）：导入模板
   - n：不导入，使用游戏默认 properties
3. 最终确认是否继续安装：
   - 先显示完整下载链接和安装包名
   - y：继续执行部署
   - N（或直接回车）：退出脚本

## 运行方式
### Windows
直接运行：

```bat
deploy.bat
```

建议安装 7-Zip 并将 7z 加入 PATH，可显著提升解压速度；未安装时脚本会回退到 PowerShell 解压。

### Linux/macOS
运行：

```bash
chmod +x deploy.sh
./deploy.sh
```

提示：Linux/macOS 下若要自动解析 manifest.json，建议确保系统可用 python3。

## 注意事项
- project-config.txt 使用 KEY=VALUE 格式，空行和 # 注释行会被忽略。
- CLIENT_MOD_PATTERN 可重复多行，每行一个匹配规则，支持通配符。
- MOTD 会优先使用 manifest 生成（name-version-author-autoDeploy）；若不可用则使用 MOTD_DEFAULT。
- 若导入了 server.properties.example，脚本会保留其其他配置，仅更新或补充 motd。
- Forge / NeoForge 的安装包名与下载地址会在加载 manifest 或 config 后再拼接，避免出现空版本导致的安装包名错误。
- 首次启动后，请将 eula.txt 中的 eula=false 改为 eula=true，再正式开服。
- 之后不要再重复执行 deploy；请直接运行 run.bat 或 ./run.sh。
- 重复执行部署脚本不会对同一模组禁用两次，因为 .jar.disabled 不会再匹配 .jar 规则。
