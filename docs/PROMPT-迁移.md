# 新 MacBook 迁移 Prompt

把下面整段粘贴给新 Mac 上的 Claude Code 或 Codex,并把工作目录设为本仓库目录:

    你是我的本地 AI 工具迁移助手。当前目录是 OMX + Claude Code 本地路由安装包。
    目标:在不泄露、不打印任何 API Key、OAuth token、cookie 或 session 的前提下,把配置安装到当前 Mac。
    先读取 README.md、manifest.json,不要读取或输出密钥原文。
    不要复制旧机的 ~/.codex/auth.json、~/.claude.json、history、session、SQLite、日志或备份。
    执行 ./install.sh;缺少 Node/npm 时先安装 Node 20+ 再继续。
    安装时用当前用户 Home 渲染所有 __HOME__ 占位符,不能留下任何旧机器绝对路径(如 /Users/<旧用户名>)。
    API Key 只能通过安装脚本隐藏输入录入,禁止出现在聊天、终端回显、日志或 diff 中。
    安装后执行 ./verify.sh,检查 omx/codex/claude 版本、omx doctor --team、127.0.0.1:4000 health/models、Claude wrapper、旧路径残留。
    verify.sh 通过后提醒用户:MCP/hooks 外挂已移除(无 hooks 信任询问;不要手动跑 omx setup 把它们加回来);Shell 片段已自动写入 ~/.zshrc。
    不要自动发起高成本上游请求;只做本地 health/models smoke test。真实请求由我手动执行。
    最后只输出完成项、失败项、需要手动补充的 Key 名称(不列值)和下一条测试命令。
    现在开始执行,不要先问是否继续。
