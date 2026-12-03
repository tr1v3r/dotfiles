# dsh/ — DeepSeek Harness 配置

本目录是 **DeepSeek Harness（dsh）** 的机器配置（`DSH_HOME=~/.config/dsh`），
属于 dotfiles 仓库（`tr1v3r/dotfiles`，主分支 `master`，活跃分支 `dev`）的一部分。
根目录 `AGENTS.md` 描述整个仓库；本文件描述 dsh 特有机制、坑与维护约定。

## 这是什么

`dsh` 是 DeepSeek Harness 的 CLI（npm 包 `@deepseek-ai/dsh`，本机 **0.2.1-rc.2**，全局安装在
fnm 的 node 版本目录下）。它不是单体应用，而是 **profile 启动器**：每个 profile 是
一组插件组合包（bundle）按顺序 patch 叠加出来的 Cordis 插件树。

```sh
dsh --profile tui                      # 交互式 TUI（本机主要入口）
dsh --profile headless "task"          # 一次性任务，打印答案退出
dsh --profile web                      # Web 界面（dsh web 别名）
dsh --profile <name> --dump-config     # 打印组合后的配置树（不启动）
dsh --profile <name> --dump-default-config
dsh plugin --profile <name> <pnpm args> # 管理 profile 的插件（pnpm 转发）
```

## 目录结构

```
dsh/
├── FIRECRAWL.md           # 本地部署、MCP 接入、使用与排障
├── settings.yaml          # 全局设置文档（热加载，见下）
├── cordis.patch.yml       # home 级 patch 层（本机当前为空）
├── .gitignore             # 秘密/运行时状态忽略规则（见「git 约定」）
├── profiles/
│   ├── tui/               # 交互式 TUI profile（@deepseek-harness-tui/dsh-tui）
│   ├── headless/          # 一次性任务 profile（官方 @deepseek-ai/dsh-headless）
│   └── web/               # Web profile（第三方 @linxin666/dsh-web-ui-all 等）
├── sessions/              # 会话日志（jsonl.zstd，已忽略）
├── storages/ memory/ task-board/ attachments/ …  # 运行时状态（已忽略）
├── dsh-auth/              # ⚠️ OAuth 令牌存储（已忽略，见下）
└── skills/                # 外部 skill（从上游仓库克隆，已忽略）
```

Firecrawl 本地服务已于 2026-11-19 停用；历史部署和恢复用法保留在 [`FIRECRAWL.md`](FIRECRAWL.md)。

## Profile 机制

本机交互 profile 名为 `tui`（2026-11-19 从 `dsh-tui` 改名），source 与 live
均为实际目录，不保留旧 profile 软链接。插件包名仍是
`@deepseek-harness-tui/dsh-tui`，插件 ID、认证目录及 `~/.dsh-tui/` 设置目录不改名。
Shell 的 `dsh-tui` 别名、Ctrl+T、Kitty 与 Yazi 均显式加载 `--profile tui`。

升级使用 `dsh plugin --profile tui update --latest @deepseek-harness-tui/dsh-tui`。
0.20.2 的独立启动器硬编码 `PROFILE = 'dsh-tui'`，因此不要通过上游独立的
`dsh-tui update` 更新此 profile；TUI 内 `/update` 通过 `dsh --profile tui`
启动时可识别当前 profile。0.20.2 的 profile 检测只读取 `--profile` 参数，
直接 `dsh tui` 的短语法虽能启动，但无法识别 profile，`/update` 不可用。
不要为绕过此限制修改已安装包；需要升级时使用显式 profile 命令。

- 每个 profile 目录有 `package.json`（含 `dsh.profile.bundles` 列表）、`cordis.yml`
  （空根，占位用，**不要编辑**）、`cordis.patch.yml`（用户的 patch 层，**编辑这个**；
  2026-09-08 起源文件是 `cordis.patch.yml.tmpl`——chezmoi 模板渲染 `{{ .chezmoi.homeDir }}`，
  目标部署为渲染后的真实文件**而非 symlink**：改源后要 `chezmoi apply`，直接改 live
  文件会与源漂移）。
- 配置树叠加顺序：`bundles` 各组合包的 patch → profile 的 `cordis.patch.yml` →
  home 级 `$DSH_HOME/cordis.patch.yml` → `--patch` 覆盖层。
- bundle 解析：先找 dsh 安装目录（`@deepseek-ai/dsh-base`、`@deepseek-ai/dsh-headless` 等），
  再找 profile 自身 `node_modules`。
- patch 按 `id` 定位行、**整体替换 `config`**（不做字段级合并）；后写的赢。
- tui profile bundles：`@deepseek-ai/dsh-base` + `@deepseek-harness-tui/dsh-tui` +
  `@tr1v3r/dsh-ltm`。版本以 source/live 各自的 `package.json` 与实际安装包为准，
  两者可能漂移；验证 patch 时须对照实际运行的 bundle。
- `profiles/*/cordis.yml`、`pnpm-lock.yaml`、`node_modules/` 都被 gitignore（dsh/.gitignore），
  不要尝试提交。

## settings.yaml — 全局设置文档

由 `@deepseek-ai/dsh-settings-file` 插件读取（默认路径 `$DSH_HOME/settings.yaml`），
**watcher 热加载**，外部编辑即生效（多数 namespace 为 `applies: live`）。
文档按 namespace 分节；各消费方插件注册自己的 schema，组合 base（entry config）之上
叠加用户层。当前分节：

| namespace | 消费方 | 说明 |
|---|---|---|
| `agent-default-model` | dsh-agent-default-model | 新会话默认模型 `{provider, model, reasoningEffort}` |
| `llm-pi-ai` | dsh-llm-pi-ai | 多提供方适配器的 providers 字典（核心！） |
| `llm-deepseek` | dsh-llm-deepseek | DeepSeek 官方适配器（本机只覆盖 `maxTokens`，**不写 models**，见下） |
| `dsh-tui` / `dsh-better-sidebar` / `dsh-ssh` / `pet` | TUI 相关 | 界面/宠物/终端字体 |

⚠️ 关键语义（踩过坑）：`llm-pi-ai.providers` 是**字典**，`models` 列表**整体替换**
该路由的 pi-ai 内置 catalog（不是追加）；分节 schema 校验失败时 settings seam 保留
上一份可用值并告警，不写盘。

⚠️ 历史事故（2026-09-28）：桌面版 settings 导入器会吃掉 settings.yaml（GLM 消失）。桌面
0.1.7-rc.2 起 `@deepseek-ai/dsh-settings` 把 legacy settings.yaml 视为待导入文档——
**每次** app-boot/config-reload 时只要文件存在就无条件 `rename` 成
`settings.yaml.imported` 再按 entry 体系吸收（改名即唯一的"只导入一次"守卫；组合不认
的分节只留在改名文件里；0.1.7 不回写 legacy 文件）。CLI 0.1.5 的 web/tui/headless
仍只读 legacy 分节 → 文件被吃后 zai/GLM 提供方从 picker 消失。当时将 zai/traex、
llm-deepseek maxTokens 和默认模型迁入三个 CLI profile 的 entry 层作为兜底。
**当前 TUI（2026-11-18）**保留个人路由、认证分工、搜索偏好、输出预算、按键和 MCP，
已移除个人默认模型及固定推理强度，不再复制旧版 bundle 的默认字段；启动变量映射
仍须显式保留，因为 patch 的 config 是整体替换。已有 settings 与 `/effort` 选择保留，
不能假定其内容与 entry 层等值。桌面侧配置在 `profiles/desktop/cordis.patch.yml`。
`settings.yaml` 当前是 source 普通文件、live symlink；维护规则见下方「git 约定」。

## LLM 适配器体系与 ⚠️ 路由注册冲突（重要）

TUI 树里同时存在三个 LLM 适配器：

1. **`llm-deepseek`**（`@deepseek-ai/dsh-llm-deepseek`）— 原生 DeepSeek 适配器，
   独占路由 `deepseek-official`，key 走 `DEEPSEEK_API_KEY`。TUI bundle 把它设为
   默认（`thinking: enabled, reasoningEffort: max`）。
2. **`llm-pi-ai`**（`@deepseek-ai/dsh-llm-pi-ai`）— 多提供方适配器。路由来自
   profile 的 entry 层 `providers` 字典（settings 同名分节按 provider 合并）。
   注册是**整批 all-or-nothing**：任一路由与已有注册冲突，整批被拒（保留旧注册）。
3. **`dsh-tui-auth`**（`@deepseek-harness-tui/dsh-tui/oauth`，**第三方**，见下）— 启用，
   `providers` 显式仅限定为 `anthropic`，提供 TUI 内的 Claude `/auth` 登录入口。

### 订阅路由归属（2026-12-02 按 provider 共存）

TUI 的 Claude 订阅由 `dsh-tui-auth` 注册；Codex、Copilot、zai 与 traex 由官方
`llm-pi-ai` 注册。Codex 已经用户确认切回官方适配器：第三方插件的 `modelOverrides`
只允许更改已收录模型容量，不能添加 GPT-6.2。xAI 在两边均未声明，保持关闭。
DeepSeek 原生账号与 API Key
路由仍由 DSH 官方服务管理；TUI 的 `/auth login deepseek-account` 委托官方账号服务。

- 两边的 `providers` 必须互不重叠，包括 settings 或 home 级 patch 追加的路由。
  TUI 0.19.0 逐条注册并记录同名冲突；官方适配器批量更新时遇到冲突会拒绝整批，
  因此不要依赖加载顺序决定路由归属，也不要把两边都声明同一路由作为回退机制。
- Claude 使用 TUI `/auth login anthropic`，凭据存 `$DSH_HOME/dsh-auth/credentials.json`。
  Codex 使用官方 authorization 服务（与桌面版共用官方登录态），凭据记录为
  `.credentials.yaml` 的 `llm-pi-ai/openai-codex`。两套现有凭据均保留，不迁移、
  不做软链接、不自动互通；不能再用第三方 `/auth login openai-codex` 给当前路由登录。
- web profile 本就没有 dsh-auth；其 `cordis.patch.yml` 可以自行声明官方 codex 路由，
  并使用官方凭据库中的登录态。
- Copilot 使用官方 authorization 服务的设备码 OAuth 登录，凭据记录位于
  `.credentials.yaml` 的 `llm-pi-ai/github-copilot`，由 pi-ai 兑换并刷新推理访问 token。
  路由保持空对象，不强制 `apiKeyEnv`。当前 `COPILOT_GITHUB_TOKEN` 原生路径会把值
  直接用于推理，不执行 GitHub token 兑换；GitHub PAT 在此端点返回 400，不能作为
  这条路由的配置方案。不要从 Copilot CLI 支持 PAT 推断本适配器也支持，更不要
  手工维护会过期的 Copilot 访问 token。登录入口应调用官方授权服务，无需保留本地脚本。

### dsh-tui-auth 是谁的插件？

**不是 DeepSeek 官方（deepseek-ai）的**，也**不是独立 npm 包**：0.16+ 起它折进了
**dsh-TUI 作者 ccch1mneyyy** 的 `@deepseek-harness-tui/dsh-tui`，以 `./oauth` 子路径
导出（`lib/types/oauth.js`）。TUI 包**自带的** `cordis.patch.yml` 用
`- insert: - id: dsh-tui-auth` 挂载 `@deepseek-harness-tui/dsh-tui/oauth`。
功能：ChatGPT/Codex、Claude Pro/Max、SuperGrok 订阅账号 OAuth 登录（`/auth` 命令），
token 存 `$DSH_HOME/dsh-auth/credentials.json` —— **敏感文件，已被 gitignore**。
⚠️ 代码在 TUI 包内，**无法单独卸载**；要停用只能在 profile patch 里
`- id: dsh-tui-auth / disabled: true`（彻底移除需给 bundle patch 再打一层补丁，不值）。
**2026-12-02 本机仅挂载 Claude**，Codex 已改用官方适配器；两套现有凭据均保留。
不要省略 `providers`，否则插件默认还会挂载 Codex、xAI 等路由，造成注册冲突。

## 模型目录（pi-ai）

- pi-ai（`@earendil-works/pi-ai`）当前为 **1.5.2**（2026-11-18 本机核对），位于
  全局 dsh 安装树的 `node_modules/@earendil-works/pi-ai`；TUI 使用官方
  `dsh-llm-pi-ai` 解析到的这一份目录。旧的 0.87.x 换装与目录回填脚本已退役，
  不再作为升级后的必做步骤。
- 本地 Codex 策略：目录的 `thinkingLevelMap.off` 设为 `null` 表示不支持 off；
  profile 的 `reasoningEfforts` 若显式声明能力，须省略 `off`，写 `off: null`
  反而会提供关闭选项。桌面使用独立目录，按其 profile 配置禁用 off。
- 内置 catalog 提供方列表可用 `node -e` 读 `dist/providers/all.js` 的
  `getBuiltinProviders()` / `getBuiltinModels('<route>')` 查看。
- `zai-coding-cn` 是 catalog 路由（`https://open.bigmodel.cn/api/coding/paas/v4`，
  openai-completions，thinkingFormat zai）。⚠️ 0.82.1 的目录只到 **glm-5v-turbo**，
  那时 glm-5.3 / glm-5.3-flash 只能手写进 settings.yaml（maxTokens 必须显式写
  131072，否则落兜底 32768）；0.87.1 起目录自带 glm-5.3 系（含 low/high/max 与
  compat 修正），本机 settings 的 zai 段因此只剩 apiKeyEnv（细节见下「pi-ai 升级后」）。
- 模型选择器/`/provider` 向导的数据来自 `ctx.llm` 注册表 + settings seam，不联网。

## 搜索偏好

- TUI、Web、Headless 的 `cordis.patch.yml.tmpl` 均显式选择
  `web.searchProvider: deepseek-search-api`，`fetchProvider: http` 保留本地 HTTP 抓取。
- TUI bundle 默认禁用 `tool-web`，个人层用 `disabled: false` 解禁；只改 disabled，
  保留 bundle 的 `fetch: true` 和 `searchTimeoutMs: 60000`。
- profile 的 `system-prompt.personaSuffix` 要求优先使用 `web_search`，不可用、失败
  或结果不足时再使用智谱搜索等已配置的 MCP 工具。该规则是模型选工具的指令，不是程序自动回退。
  `personaPrefix` 保留 `DSH_TUI_PERSONA` 或 bundle 默认的 coding-agent 身份。
- 当前 DSH 0.2.2-rc.3 base 已挂载 `web-deepseek-api`，无需再 insert；调用需要有效
  DeepSeek 凭据。改后精确 apply 对应的 live 模板并重启相应 profile。
- Web 已移除 `@liustack/modsearch` bundle 及依赖；三个 profile 均不再注册 Firecrawl MCP。

## 调试技巧

- 组合树：`dsh --profile tui --dump-config`。
- **运行时 probe**（settings seam 生效与否只能运行时看）：用 `@deepseek-ai/dsh-app-boot`
  的 `boot()` 手动 boot profile（patches 用 `loadProfile` + bundle layers 拼），
  需伪造 `process.stdout.isTTY = true`（TUI 要求 TTY）、provide
  `DSH_LAUNCH_ENVIRONMENT_KEY` 与 `provideCmdline`。可查
  `ctx.llm.listProviders()` / `listModels(provider)` / `ctx.agentDefaultModel.currentSelection()`
  / `ctx.settings.describe()`。
- 想看是谁注册/拒绝路由：用 `--experimental-loader` 包装 `dsh-llm-pi-ai/lib/index.js`
  源码，在 `registerAdapter` 处打日志 + 堆栈（dsh-auth 就是这么定位的）。
- 会话日志在 `sessions/<workspace-hash>/session.jsonl.zstd`（zstd 压缩，
  用 `/opt/homebrew/bin/zstdcat` 解压），可查实际请求的 provider/model。

## git 约定

- 活跃分支 `dev`；提交遵循 Conventional Commits（`chore(dsh/…)`、`fix(dsh)` 等）。
- `dsh/.gitignore`：秘密与运行时状态一律忽略（`.credentials.yaml`、`sessions/`、
  `storages/`、`memory/`、`task-board/`、`attachments/`、`dsh-builtin-browser-host/`、
  `llm-deepseek/`、`dsh-auth/`、`skills/`、`bin/`、`.dsh-module-fallback/`、
  `profiles/*/cordis.yml`、`profiles/*/package.json.bak`、lockfile、node_modules）。
- chezmoi 不读取这里的 `.gitignore`；新增运行时路径时必须同步根目录
  `.chezmoiignore`。ignore 只阻止以后管理，不会拆除已经部署的 source symlink；若曾被
  管理，先停 DSH、保全状态，再把目标物化为本机文件并清理 source 中的运行时副本。
- `settings.yaml` 和 `skin-center-active.json` 没有模板变量，按仓库约定保持普通 source
  文件并部署为 symlink；DSH 的运行时写入会直接反映到 source，提交前必须审查 diff。
- ⚠️ gitignore 行内不支持 `#` 尾注释（会导致模式不匹配），要注释就单独一行。
- 新增的 dsh 运行时目录出现为 `??` 时，先判断是不是状态目录 → 补进 dsh/.gitignore，
  **不要**随手 `git add`。

## 维护备忘

- **⚠️ cordis.patch.yml 顶层 `- id:` ≠ 新增条目（2026-09-08 踩坑，勿回退）**：顶层
  `- id:` 是按 id 定位**组合树里已有条目**的 patch，id 不存在时整条被静默丢弃，
  `--dump-config` 只在输出头部留一行 `patch: entry "xxx" not found` 警告。新增插件
  实例（如 `mcp-zai-*` GLM MCP server）必须写进 `- insert:` 列表——它们曾以
  顶层 `- id:` 形式存在，dsh TUI/web 从未加载过 GLM MCP（`--dump-config | head`
  必查 not found 警告）。同批修复：stdio `command` 一律用 fnm 绝对路径
  （`~/.local/share/fnm/aliases/default/bin/npx`，源 `.tmpl` 由 chezmoi 渲染
  homeDir——**绝对路径不得写死 macOS 用户名**，2026-09-08 隐私审查：用户名即
  雇主名，公开仓库会坐实身份关联）——launchd 拉起的
  `com.dsh.doctor` PATH 无 fnm，裸 `npx` spawn 失败。GUI/launchd 进程读不到
  `~/.zshenv` 导出的 `ZAI_CODING_CN_API_KEY`，bigmodel MCP 会在 `tools/list`
  拿应用层 401（传输层 initialize 不鉴权，健康检查到 tools/list 才炸）；曾以
  LaunchAgent `local.env-secrets`（`launchctl setenv` 注入 GUI 域）解决，
  2026-09-08 移除，替代方案待定。
- **dsh-quote-followup 插件**（2026-09-07，独立仓库 `~/workspace/opensource/dsh-quote-followup`
  （github.com/tr1v3r/dsh-quote-followup，master 分支），仅 Web profile 依赖 npm 版
  `^0.2.8`，要求 DSH `>=0.1.2-rc.1`）：「选中对话内容→针对性追问」。0.2.1 起
  Web-only，TUI profile 已移除。0.2.3 通过 `inputTriggers` 注册 codec-only source，复用
  composer 已注册的 `ReferenceChipNode`，以原生对话 chip 展示引用；发送时 codec 再展开为
  模型可读 Markdown，旧 host 缺少 chip 能力时降级到纯文本。0.2.4 同时注入 `locale`，按钮、
  序列化引用框架随 DSH 中英文切换；chip 视觉标签只保留摘录正文，去掉冗余角色前缀。
  ⚠️ 版本线：0.2.5 给序列化引用挂 turn provenance + 补 CI（测试矩阵、tag 门控发布）；
  0.2.6（#4）把角色标签按 locale 本地化（zh/en，不再硬编码英文）、`decodeQuote` 对畸形/
  旧引用返回 null 而非抛错（发送路径降级为空投影，不炸 send）；0.2.7（#8）按钮改用 DSH
  设计 token；0.2.8 = #9（跨消息选区不再冒领起始行的 role/turn，插入失败时恢复选区并给
  localized 提示）+ #10（插入改走 session 级 `scope.get("conversation").input.for(scope)`
  的 `insertReference`，不再读 `_nodes`/`_nodeMap`/`_pendingEditorState`——这是 0.2.8 前
  「quote 完全失效」的真因：插件读了未声明 inject 的 `sessions`，`ctx.sessions` 取值即抛
  「cannot get property "sessions" without inject」，故 `inject` 补 `sessions`；被 admission
  拒绝的编辑不走文本兜底，仅缺 facade 时降级）。
  ⚠️ 四个运行时坑：① 不可直接
  改 contenteditable DOM；② Firefox 的合成 `ClipboardEvent` 可能丢 `clipboardData`，文本
  后备必须从 `__lexicalEditor._commands` 解析 `PASTE_COMMAND`；③ 旧页/hot swap 会残留
  mounted 锁和共用按钮，新 client 要用 versioned state + button ownership 接管；④ Web
  服务在 boot 时缓存 client bundle，更新包后必须同时**重启服务并刷新/重开旧页面**。
  回归：`npm test`；真实验证同时查 chip/DOM 与 `__lexicalEditor.getEditorState()`，并覆盖
  系统 Firefox。发布后改 profile 版本号（chezmoi source 与 runtime 的 package.json 都要改：
  runtime 那份是普通副本不是 symlink，两边会各自漂移，只改一边等于没改），再在
  **实际 runtime target** 跑 `dsh plugin --profile web install --no-frozen-lockfile`；不要只在
  chezmoi source profile 跑 pnpm（两边 ignored node_modules 是两套目录）。⚠️ `dsh plugin`
  只是把参数转发给 pnpm，`clean` 不是 pnpm 子命令（2026-09-24 实测无效，原约定里的
  `clean --lockfile` 已去掉）。
  自有 `@tr1v3r/*` 已改用 scope 通配，**不用再补 `minimumReleaseAgeExclude` 版本号**
  （见下「release-age 排除项」）；只有第三方包仍按需追加精确并集。
- ⚠️ **dsh CLI 升级必须真实 boot 三个 profile**（2026-09-06 教训）：`--dump-config`
  只验证**配置组合**、不 import 插件模块——官方包（dsh-settings/dsh-llm 等）的
  导出面在 0.1.2-rc.1 变了，dump 全绿但 `dsh web` 起不来（插件 import 即炸）。
  验证法：web 直接 `dsh web` 看监听 URL；TUI 用伪 TTY
  `timeout 15 script -q /dev/null dsh --profile tui`（渲染出横幅即通过）；
  headless 跑一句话。已知未适配：`dsh-at-file`（≤0.6.3，import
  `settingsNamespace`）与 `dsh-fetch-file`（≤0.1.2，import `CallId`），已在
  `profiles/web/cordis.patch.yml` 里 `disabled: true` 顶住，**上游发适配版后
  删那两行解禁**。（2026-09-10 复核：dsh 0.1.5-rc.1 的 `dsh-settings` 仍未导出
  `settingsNamespace`、`dsh-llm` 仍未导出 `CallId`，两行继续保留。）
- ⚠️ **dsh 0.1.5-rc.1 已装、TUI 尚未跟上**（2026-09-10 实测）：全局 dsh 与
  dsh-base/-headless/-llm-deepseek 都是 0.1.5-rc.1（headless 真实 boot 通过、
  TUI 横幅正常渲染），但 `@deepseek-harness-tui/dsh-tui@0.10.0` 只验证到
  **0.1.2-rc.1**，启动时横幅警告「engine newer than the UI is validated against」。
  要回到官方支持的组合：`npm i -g @deepseek-ai/dsh@0.1.2-rc.1`，或等 dsh-tui
  发新版。另：TUI 的模型线路**不读 settings.yaml 的 `agent-default-model`**，
  而是 `cordis.yml 完整对 → 持久化的 /model 选择 → 写死的 DEFAULT_MODEL_ROUTE
  (deepseek-official/deepseek-v4-flash)`（`lib/types/modelRoute.js`），所以 TUI
  横幅仍显示旧名 `deepseek-v4-flash`；要在 TUI 用 `deepseek-flash` 得在 TUI 内
  `/model` 选一次（会持久化）。
  （2026-09-29 已完成升级：`npm i -g @deepseek-ai/dsh@0.2.0-rc.1`；npm i -g 会把 pi-ai
  整树重建回 0.85.1，当时手工换回 0.87.1（该旧版补救流程已退役）；TUI 0.11.2 真实 boot
  通过、版本横幅警告消失，headless 一句话 OK，web 组合到 listen 阶段（3080 被已在跑的
  旧实例占用 → EADDRINUSE，非升级问题）。升级途中 TUI 一度 startup failed，见下面
  「0.2.0-rc.1 的两个新坑」。）
- ⚠️ **dsh 0.2.0-rc.1 的三个新坑**（2026-09-29 实测）：
  - **profile 依赖必须重装**：0.2.0-rc.1 下 dsh-tui 0.11.2 startup failed
    ——「profile-backed settings require @deepseek-ai/schemastery >= 3.18.3」，profile 里
    钉的是 3.18.2；`pnpm update @deepseek-ai/schemastery --depth 9999`（→ 3.18.4）才起得来。
    ⚠️ 该 update 会重跑 install，事后复查补丁三件事（标记 / vendor 1.1M / node --check）。
  - **新增 peer 兼容门禁**：bundles 里 peer 范围不含当前 engine 的插件会被
    `skipping profile bundle "<name>": Plugin … is incompatible with dsh 0.2.0-rc.1`
    **整包静默跳过**（不崩，功能消失）。（2026-10-12 复核）web profile 这批包已基本
    跟上：dshmarket@1.66.8、@nanmicoder/dsh-agent-teams@0.1.22（peer 含 0.2.0-rc.2）、
    dsh-builtin-browser@0.4.2、@tr1v3r/dsh-proxy@0.2.5、dsh-context@0.63.0、
    dsh-ltm@0.3.0、dsh-quote-followup@0.2.10；仍无适配版的只剩 dsh-fetch-file@0.1.2
    （需 `dsh plugin allow-version` 显式豁免或弃用）。是否真被门禁，以真 boot 日志里的
    `skipping profile bundle` 行为准。
  - ✅ **engine 已停在 0.2.0-rc.2（2026-10-12 复核）**：原先的「别升 rc.2」只对
    TUI 0.11.2 成立——0.14.0 的 peer 名单每条 `@deepseek-ai/dsh-*` 末尾都追加了
    `0.2.0-rc.2`，所以 rc.2 不再门禁 TUI。现状：`dsh --version` = 0.2.0-rc.2、
    TUI 0.14.0 真实 boot 出横幅、全局 pi-ai 实测 0.87.1（换装态未被 npm i -g 打回
    0.85.x）。历史（2026-09-29 决策）：0.11.2 名单止于 rc.1，当时停在 rc.1 等适配；
    当时的升级链路包含手工换装（现已退役）；当前应先核对官方依赖与目录，再做 TUI 升版、补丁移植及
    真 boot 三 profile。
  - ⚠️ **client 侧 `settingsScope` 服务已改名为 `configForms`**（2026-09-29 实测）：
    官方 `dsh-client-ui-settings` 现在 provide `ctx.configForms`（取用面是
    `ctx.configForms.get(entryId)`）；旧的 `settingsScope` 服务在 0.2.0-rc.1 已不存在
    （`@linxin666` 系只在服务对象上留了同名属性别名，救不了按服务名 `ctx.settingsScope`
    取用的代码）。第三方 client 模块若在**模块级 `inject` 里点 `settingsScope`，条目永久
    pending** → web UI 弹「Failed to load plugins / web boot: N entry did not activate」，
    本机 @tr1v3r/dsh-proxy **0.2.1 即此症，升 0.2.4 修掉**（其 #7 已把 inject 换成
    `configForms`；排查口诀：client 侧 pending 看该包 `lib/client.js` 的模块级 `inject`）。
    `dsh-context`（0.55.0）/`dshmarket` 只是内联 `ctx.inject(['settingsScope'],…)` 等它，
    不阻塞条目，但它们的设置卡片会静默不出现，等上游改名。
    改完版本号后 profile 依赖同样要**在 runtime target 重装**才生效（本机 package.json /
    pnpm-workspace.yaml 是 symlink，改 source 即改 runtime）。
    验证法：`dsh --profile web --port 0 --no-open` 另起一个探针实例（不抢 3080）看它能否
    起到 listen + 无 pending 报错；已跑的实例必须重启（client bundle 在 boot 时缓存）+
    硬刷新页面。
- ⚠️ **升级 TUI 时必须重做 vimKeys 补丁**：改 `profiles/tui/package.json` 版本后跑
  `dsh plugin --profile tui install`（pnpm），并检查新版 bundle 是否新增
  路由/namespace（dsh-auth 这类第三方插件可能再次引入冲突）；然后把
  `patches/@deepseek-harness-tui__dsh-tui@<旧版>.patch` 对新基线重生成（文件名、
  `pnpm-workspace.yaml` 的 `patchedDependencies` 键同步改版本），`pnpm install` 验证
  三件事：补丁标记在、`vendor/` 仍为 ~1.1M、`node --check` 过。
  - ✅ **0.11.2 基线已重做**（2026-09-29）：补丁与键改名为 `...@0.11.2.patch`，5 个文件
    原 hunks 只有 1 处上下文漂移（`plugin.js` schema 尾部 `}));` → `}), () => {`，
    其余靠 `patch --fuzz` 原样套上）；重生成后再验证三件事全过。
  - ✅ **0.13.0 / 0.14.0 基线已重做**（2026-10-06 / 2026-10-12，提交 dd8037c / 55bbf48；
    惯例是 bump 与补丁放**同一个 commit**）：这两次 `--fuzz` 都套不干净，必须手工补
    `.rej`。0.14.0 的上游漂移点：caret 被拆成独立片类型（`caretCell` 绘制、pieces 多
    一个 `caret` 字段，两处 `pieces.map` 渲染链都变了）、卡片标题从 JSX 挪进局部
    `title` 常量、keymap.js 现在只 import `actionMatches`（补丁的 `vimCanonicalKey`
    并进同一行）。PromptInput 22 个 hunk 里 6 个 + CommandSuggestions 2 个进 `.rej`；
    逐条改写后 accent 分支排在 caret/chip 之后（accent 只升级 plain 格）、`title` 成为
    真 prop 喂 `heading`、Esc 的 skill 浮层分支补回。
  - ✅ **0.15.0 基线已重做**（2026-10-14，提交 ccc8238）：31 个 hunk 只有 1 个落
    `.rej`（PromptInput 末尾 piece 构造）。上游漂移点：blank-caret piece 的
    inverse/caret 加了 `!nativeCursor &&` 守卫；改写时保留守卫、补上两个 accent
    字段（while 循环里 `accent: kind === ACCENT` 与空 caret piece 的
    `accent: false`，同一 rej hunk 连带丢了前者）。白拷贝零 `.rej` 且逐字节一致；
    验收全过（lockfile `patch_hash` = 补丁 sha256 `d17c1b06…`、vendor 1.1M、
    `node --check`×5、真 boot 出 v0.15.0 横幅）。
  - **移植手法（2026-10-12 定稿）**：① 把 live 已装的包整份拷两份到临时目录作
    orig/mod；② 在 mod 里 `patch -p1 --fuzz=3 < 旧补丁`（fuzz 只容忍上下文漂移，改动行
    不匹配就落 `.rej`）；③ 逐条读 `.rej` 对照上游新代码改写，**别硬套**；④ 生成补丁：
    两棵树改名成 `a/`、`b/` 后 `git diff --no-index --src-prefix= --dst-prefix= a b`
    —— 直接得到 `a/lib/... b/lib/...`，不必事后修前缀；⑤ 白拷贝上 `patch -p1 --dry-run`
    验零 `.rej` 且结果与 mod 逐字节相同；⑥ 换 `patchedDependencies` 键 + 给
    `@deepseek-harness-tui/dsh-tui` 补 `minimumReleaseAgeExclude` 精确并集（自有
    `@tr1v3r/*` 已通配免检，不必动）。
  - ⚠️ **新补丁文件必须先 `chezmoi apply`**（2026-10-12 踩坑）：pnpm 解析补丁路径是
    **相对 profile 目录**（`~/.config/dsh/profiles/tui/patches/`），而该 live 目录归
    chezmoi 管（文件是 symlink），不先
    `chezmoi apply --exclude=scripts ~/.config/dsh/profiles/tui/patches` 就直接
    `ENOENT … patches/@…@<新版>.patch`。随后在 **live profile** 跑
    `dsh plugin --profile tui install --no-frozen-lockfile`（`~/.config` 在 DSH
    workspace 之外，沙箱下要 danger-full-access）。验收：三件事 + 真 boot（`timeout 15
    script -q /dev/null dsh --profile tui` 出横幅）+ 锁文件里 `patch_hash` 等于新
    补丁的 sha256；已在跑的 TUI 加载的是旧模块，要重启才生效。
  - **无头升级 TUI 命令（备查）**：
    `dsh plugin --profile tui update --latest @deepseek-harness-tui/dsh-tui </dev/null`
    —— `dsh plugin` 只是转发 pnpm（`update --latest` 无视 semver range 拉最新并改写
    package.json），是 TUI 内 `/update` 的脚本化替代；结尾 `</dev/null` 必须带：堵住
    stdin，防 pnpm 交互确认在无 TTY 场景挂死。与 `/update` 不同，它**不走**
    `updateTui()` 的 allowBuilds/release-age 预置，跑前自查这两项；同样吃下条补丁键
    坑（`allowUnusedPatches: true` 已常开兜底），跑完仍按「移植手法」重做补丁。
  - ⚠️ **`/update` 会因旧补丁键整批失败**（2026-09-09 实测）：键按精确版本锁定，
    `/update` 换版本后旧键匹配不到任何依赖，pnpm 11 抛 `ERR_PNPM_UNUSED_PATCH` 中止
    **整个安装**（manifest/node_modules 保持原样，只有 `minimumReleaseAgeExclude` 被
    TUI 预置成新版本）→ 打印 resume 命令后退出。`updateTui()` 只预置
    allowBuilds/release-age，不会改写 patch 键。已给 profile 的 `pnpm-workspace.yaml`
    加 `allowUnusedPatches: true`：这类升级先装上去（仅 `[WARN] patches were not used`，
    期间 TUI 跑原版），补丁按上面的流程事后移植；也可用
    `--config.allowUnusedPatches=true` 临时绕过一次。
  - ⚠️ **allowBuilds 重复键会整批崩**（2026-09-29 实测）：预置是盲追加——`@google/genai`
    若已在 `allowBuilds` 里（上次升级加过），`/update` 会再插一行同名键，pnpm 报
    `[ERROR] duplicated mapping key` 直接退出（manifest/node_modules 原样，只有
    release-age exclude 被预置）。修复：删掉重复行，再手工 bump 版本 + `pnpm install`。
    **0.11.2 的 `ensureProfileAllowBuilds` 已按 present 查重**，之后不会再犯。
- ⚠️ **绝不对这个包跑 `pnpm patch-commit`**：tarball 里的 vendored 嵌套 node_modules
  （`vendor/dsh-std/**`，运行时 `plugin-spec/registry.js` 真的加载）在重新打包时会被
  整体丢掉（补丁记为 deleted、装出来 `vendor/` 0B，TUI 变砖）。正确做法：按上面
  「移植手法」用 `git diff --no-index` 手工生成单文件 diff（两棵树命名成 `a/`、`b/`
  即可，无需事后修前缀）→ 放进 `patches/` + 挂 `patchedDependencies`（`pnpm patch`
  只用来拿可编辑目录）。
- **release-age 排除项：`minimumReleaseAgeExclude` 不接受版本范围**（2026-11-19 实测
  pnpm 11.24.0）：只接受①裸包名（= 该包**所有版本**免检）②scope 通配 `@org/*`③精确
  版本并集 `1.2.3 || 1.2.4`；写 `^` / `*` / `>=` 直接
  `ERR_PNPM_INVALID_MINIMUM_RELEASE_AGE_EXCLUDE` 中止安装。pnpm 11 内置默认冷却 24h
  （`minimumReleaseAge: 1440`，未显式配置也生效）；命中新鲜版本时解析阶段报
  `ERR_PNPM_NO_MATURE_MATCHING_VERSION`，锁文件复检阶段报
  `ERR_PNPM_MINIMUM_RELEASE_AGE_VIOLATION`，两种情况都整批失败。本机 tui/web/
  desktop 三个 profile 已把自有 `@tr1v3r/*` 改成 scope 通配，升级自建包**永不需要再补
  版本号**；其余第三方包（`@deepseek-harness-tui/dsh-tui`、`@linxin666/*`、`dsh-context`
  等）仍是精确并集，升级时按需追加。TUI 的 `ensureProfileReleaseAgeExclude` 只重写
  `@deepseek-harness-tui/dsh-tui@…` 那一条（通配行被当 foreign 原样保留），所以 dsh-tui
  的条目仍随 `/update` 漂移，属正常。可选 `minimumReleaseAgeExcludePrune: true`
  （11.24.0 支持）：install/update 时自动删掉锁文件已不再解析的陈旧条目、保留注释与
  通配，能阻止长并集继续堆垃圾，但**省不了**写新版本号。
- ⚠️ **settings.yaml 目标是 symlink**（settings seam 会运行时改写它，
  `ui-onboarding`/`pet`/`skin-*` 等分节即其持久化状态）。改 dsh 设置可直接改
  `~/.config/dsh/settings.yaml`（热加载立即生效），变更会同步落到 chezmoi source；
  提交前必须审查并区分有意配置与 GUI 自动持久化状态。
- **`llm-deepseek`（2026-09-10 起本机只配 `maxTokens`）**：settings 分节按字段覆盖
  entry 配置，只有 `models` 是**数组、整体替换**。dsh **0.1.5-rc.1** 的内置目录已含
  `deepseek-flash`（= DeepSeek-V4.1-Flash：1M ctx、text+image、带 0.1.5 新增的
  `systemPromptUpdate: in-history`）+ 三条退役兼容名（`deepseek-v4-flash` /
  `deepseek-v4-pro` / `deepseek-v4-flash-vision-exp`），所以**不要再手写 models**：
  手写会连带丢掉 `systemPromptUpdate`（agent loop 靠它决定系统提示词改动是否按
  in-history 提交，丢了就只有首位 system 消息生效）。本机因此只保留
  `llm-deepseek.maxTokens: 393216`——内置条目没写 maxTokens，会落路由默认 256000，
  而官方上限是 384K=393216（API 实测回显 `max_tokens` 合法区间 `[1, 393216]`）。
  ⚠️ 版本差异：0.1.2-rc.1 的内置目录还是旧三条、**没有** `deepseek-flash`（那时只能
  手写补上），0.1.5-rc.1 起才免维护。
  另：V4-Flash / V4-Flash-Vision-Exp 已于 2026-09-10 下线、V4 Pro 于 09-14 12:00
  起被路由到 V4.1 Flash；退役名（含内测名 `deepseek-v4.1-flash-expires-on-0910`）
  实测仍被路由到 `deepseek-flash`，所以老会话照跑，只是不该再新选。
  ⚠️ 与 pi-ai 不同：分节 schema 校验失败不是「保留旧值」而是**注册即抛错、整棵树
  fail loud**，改完先按 `Config(mergeLayers(base, section))` 验证再让 watcher 加载。
  ⚠️ **GUI 写盘会重排整个文件**：Models 页/模型选择器写 `agent-default-model` 时，
  settings writer 按内存里的旧文档回写，会重现**过时注释**（2026-09-10 实测：新写在
  `agent-default-model` 下的注释被昨天的旧注释覆盖，同时 description 被按 80 列折行）。
  改完这个分节要复查文本，别只看值。
  **TUI 个人覆盖已精简（2026-11-18）**：`llm-deepseek` 仅保留
  `maxTokens: 393216`，不再复制 bundle 的 thinking / `reasoningEffort: max`。
  `max` 本身仍有效；本机选择让未显式指定强度的新会话跟随模型默认值。
  同时移除个人 `agent-default-model` 覆盖和 TUI 的固定 effort，保留用户已保存的
  `/effort` 与设置选择。TUI config 整体替换 bundle，需显式保留 preset / workspace /
  sessionId / backend 四项启动变量映射，以及个人 vimKeys。不要恢复旧版“补抄 max”做法。
- vimKeys 机制：本地 pnpm patch 给 `/vim` NORMAL 态加了逐动作改键（settings
  `dsh-tui.vimKeys` 分节，colemak 键位见 settings.yaml；补丁只含机制零键位）。
  上游提案 https://github.com/ccch1mneyyy/dsh-TUI/discussions/777 ，认可后提 PR
  （fork 分支 `tr1v3r/dsh-TUI:feat/vim-normal-keys`）；合入后可撤本地补丁改用
  官方设置。（#777 正文 2026-09-06 已修复——首次发帖时 `--body-file` 误存了
  字面量占位符，勿再犯：GraphQL 传正文用 `-F body=@file`。）
- **行中 skill 手势补全/高亮**（2026-09-06，同一个 patch 文件里叠加）：
  内核 dsh-tool-skill 的 pre-step 钩子本来就注入用户消息里**所有**空白边界的
  `/name` token（SKILL_GESTURE，`matchAll`），所以 `/a /b 一句话` 或
  `请用 /a 和 /b …` 天然多 skill 同调；缺的只是输入侧 UX。patch 给
  PromptInput.js 加了 `skillGestureAtCaret`（镜像 @mention 的 caret-token 机制，
  offset-0 除外——那是命令浮层领地）+ 行中浮层（**只列 skill**，Enter/Tab 只替换
  该 token 不发送）+ 已知 skill 名的 accent 高亮（`rowHighlightPieces` 三段式，
  选区/caret 反显优先）。CommandSuggestions.js/.d.ts 加了可选 `title` prop
  （浮层标题显示「技能」）。上游提案 https://github.com/ccch1mneyyy/dsh-TUI/discussions/780 。
  升级 TUI 重生成
  patch 时**两个特性都要重做**（vimKeys + 本特性，改 5 个文件：
  PromptInput.js、CommandSuggestions.js/.d.ts、dsh-adapter/plugin.js、
  utils/keymap.js）。
- pi-ai 升级后：核对 `zai-coding-cn` 目录是否已含 glm-5.3+，若含则 settings.yaml 的
  models 列表可精简为仅含 `id` 的对象列表（仍是整体替换语义；不能写裸字符串）。
  **2026-09-23 已做且更进一步**：0.87.1 目录的 glm-5.3 系元数据（131072 maxTokens、
  low/high/max、supportsReasoningEffort=true）不低于旧手写条目，还多出
  supportsStrictMode / zaiToolStream 两个 compat 修正——settings 的 zai 段已整段
  删除 models + 路由级 compat，只留 apiKeyEnv，整路由回落目录（不声明即用目录，
  比"只列 id 的对象列表"更全，附赠 glm-5.3-highspeed / glm-4.6v）；boot 零告警。
- **历史 pi-ai 换装已退役（2026-11-18）**：旧版 DSH 锁定 pi-ai 0.85.x 时，
  曾通过物理换装和目录回填补齐模型；当前已使用 1.5.2，旧脚本及其升级后重跑要求
  已移除。模型缺失时先检查官方目录和适配器配置，再评估受支持的依赖升级。
- **GPT 模型列表（2026-12-02）**：当前 app/CLI 为 DSH 0.2.2-rc.5，安装于
  app.asar，pi-ai 为 1.3.0（并非历史全局安装的 1.5.2）。TUI/desktop 均通过官方
  `llm-pi-ai.providers.openai-codex.models` 显式声明 GPT-6.2 Sol/Astra、6.1 Terra/Sol、
  6 Astra/Sol/Luna 共 7 个模型。**GPT-6 以下（GPT-5.x）一律不列出**（用户 2026-12-02 决定）。
  `models` 是对象数组、整体替换目录；已收录模型继承元数据。
  新模型显式声明 Codex 协议、text/image、128000 输出以及 low/medium/high/xhigh/max。
  Codex 2026-12-02 缓存的默认上下文：6.2 Sol / 6.1 Terra 为 500000，6.2 Astra 为
  272000；不直接套公开 API 的 1050000。当前 DSH 不支持 ultra，且省略 off 以禁用关闭
  推理选项。目录未知模型不能使用 `modelOverrides`。新模型不复制 catalog-only compat
  字段（例如 supportsOpenAIGrammarTools），官方适配器会拒绝这些手写字段。
  source/live 为独立副本，GUI 会写 live 文件；部署时仅同步 Codex 段及必要的认证分工，
  不得整份覆盖其它运行时设置。
- **桌面版（GUI）的 DSH_HOME（2026-09-27 起与 CLI 统一到 `~/.config/dsh`）**：桌面 app
  （`~/.dsh` 是它的默认 home）解析顺序是 *显式配置 > `$DSH_HOME` > `~/.dsh`*，且**没有 UI
  设置项也没有启动参数**；macOS GUI 进程不继承 shell 环境，所以 `.zsh/env.zsh` 里的
  `export DSH_HOME` 对它无效。**默认 home 另由 chezmoi 的 `symlink_dot_dsh.tmpl`
  管理为 `~/.dsh → ~/.config/dsh`**，即使 GUI 域环境变量未注入或登录项抢先启动，
  也会落到同一个物理目录。环境变量注入仍保留作为显式 home 设置，由 chezmoi 管理的
  `Library/LaunchAgents/local.dsh.home-env.plist.tmpl`（→ `~/Library/LaunchAgents/
  local.dsh.home-env.plist`，模板渲染 `{{ .chezmoi.homeDir }}`，**不写死用户名**）
  在登录时执行 `launchctl setenv DSH_HOME <homeDir>/.config/dsh`，之后从 Dock/Finder/
  Spotlight 启动的 app 都继承它；`open -a "DeepSeek Harness" --env DSH_HOME=...`
  只对单次启动有效（app 已在跑时参数被忽略，必须先 Cmd-Q）。
  - ⚠️ **`launchctl getenv DSH_HOME` 在 DSH 自己的 shell 里读不到**（与 GUI 域不是同一个
    bootstrap namespace，实测返回空但域里其实已生效）；可靠验证是 `launchctl print
    gui/$(id -u)/local.dsh.home-env` 的 `inherited environment`，或 GUI 启动的会话里
    `env | grep DSH_HOME`。
  - **本机目录迁移已完成（2026-11-18 复核）**：`~/.dsh` 已是指向
    `~/.config/dsh` 的软链接，一次性迁移脚本及对应测试已删除。未来其他机器若仍有
    `~/.dsh` 实目录，先退出桌面版、备份并审查两边状态，再部署链接；不要直接覆盖
    旧目录，也不要混装 profile 依赖或合并 SQLite 数据库。已有备份与凭据不在本次
    脚本清理范围内。回滚目录时须同时处理 chezmoi 链接规则，仅清除 `DSH_HOME`
    不会改变默认 home 链接。
  - 桌面版对 `settings.yaml` 的态度随版本翻转：0.1.6 不读（未挂 `dsh-settings-file`）；
    **0.1.7-rc.2 起主动导入并没收**（见上方 settings.yaml 节的事故记录）。它的配置
    全部落在 `~/.config/dsh/profiles/desktop/cordis.patch.yml`。
- settings.yaml 是热加载的，但 TUI 模型选择器建议重启后查看；`/model` 手动切模型。
- 官方文档在安装包内：`@deepseek-ai/dsh/README.zh.md`、各插件包 `README.zh.md`
  （`dsh-llm-pi-ai`、`dsh-settings-file`、`dsh-agent-default-model` 等）；
  上游仓库：https://github.com/deepseek-ai/deepseek-harness 、https://github.com/ccch1mneyyy/dsh-TUI 。
