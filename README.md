# modpack-server-autodeploy

这是一个最小化管理的自动部署仓库。最初用于没提供服务端部署的整合包，如 CY3。

## 仓库范围
仓库核心仅包含两个部署脚本：
- deploy.bat
- deploy.sh
另外包含配置：
- project-config.txt

其余整合包运行产物、下载内容、解压内容和本地环境文件默认由 Git 忽略。

## 使用前准备
1. 请先自行导入客户端包（zip 文件）到仓库根目录。
2. 默认包名为 client-import-package.zip。
3. 如果你的文件名不同，请将你的包重命名为 client-import-package.zip，或修改 project-config.txt 里的 ZIP_NAME。
4. 客户端模组检测规则位于 project-config.txt 中的 CLIENT_MOD_PATTERN，可按需新增或删除。
5. 若后续切换加载器，请在 project-config.txt 调整 MOD_LOADER（forge 或 neoforge）以及对应版本字段。
6. 可在项目根目录维护 server.properties.example，脚本会询问是否导入该模板。

## 脚本会做什么
- 解压客户端导入包中的 overrides 内容。
- 按 project-config.txt 中配置下载并安装 forge 或 neoforge 服务端。
- 先检查客户端包是否存在，再在解压前尝试读取包内 manifest.json 并应用加载器配置。
- 若未检测到可用 manifest 加载器配置，则回退使用 project-config.txt 中的加载器配置；若最终加载器配置为空则退出。
- 将纯客户端模组从 .jar 重命名为 .jar.disabled（禁用而非删除）。
- 询问是否导入 server.properties.example，并无论是否导入都生成 server.properties。
- 最终强制写入 motd（manifest 生成优先，否则使用 MOTD_DEFAULT）。
- 首次启动生成 eula.txt。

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
- 若导入了 server.properties.example，脚本会保留其其他配置，仅更新/补充 motd。
- 首次启动后，请将 eula.txt 中的 eula=false 改为 eula=true，再正式开服。
- 重复执行部署脚本不会对同一模组禁用两次，因为 .jar.disabled 不会再匹配 .jar 规则。
