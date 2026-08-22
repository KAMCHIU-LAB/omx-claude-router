# Security Policy

## 密钥策略

- 本仓库**不含任何真实 API Key / OAuth token / cookie**。仓库中出现的 `sk-proxy-local` 是本地路由器(127.0.0.1)与客户端之间的本地约定 key,仅对本机有意义
- 真实密钥由 `install.sh` 在目标机器上**隐藏输入**,只写入本机 `~/.config/omx-claude-router/secrets.env`(权限 600)
- 安装后检查:`stat -f "%Lp" ~/.config/omx-claude-router/secrets.env` 应为 `600`

## 上报漏洞

请通过 GitHub Issues 或邮件私下联系维护者,不要公开披露细节。发现本仓库历史记录或任何文件中出现真实密钥,请立即上报。

## 安装脚本信任边界

`install.sh` / `verify.sh` 会执行:备份目标机既有配置、npm 全局安装(registry 指向 npmmirror)、写入 `~/.zshrc` 片段、注册 LaunchAgent。使用前请先阅读脚本,确认无异议再执行。
