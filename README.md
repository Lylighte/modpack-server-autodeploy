# CY3-Server-AutoDeploy

这是一个最小化管理的自动部署仓库。

## 仓库范围
仓库核心仅包含两个部署脚本：
- deploy.bat
- deploy.sh

其余整合包运行产物、下载内容、解压内容和本地环境文件默认由 Git 忽略。

## 使用前准备
1. 请先自行导入客户端包（zip 文件）到仓库根目录。
2. 默认包名为 client-import-package.zip。
3. 如果你的文件名不同，请修改 deploy.bat 与 deploy.sh 顶部的 ZIP_NAME。

## 脚本会做什么
- 解压客户端导入包中的 overrides 内容。
- 下载并安装 Forge 服务端。
- 将纯客户端模组从 .jar 重命名为 .jar.disabled（禁用而非删除）。
- 写入 server.properties。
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

## 注意事项
- 首次启动后，请将 eula.txt 中的 eula=false 改为 eula=true，再正式开服。
- 重复执行部署脚本不会对同一模组禁用两次，因为 .jar.disabled 不会再匹配 .jar 规则。
