# dsh/ — DeepSeek Harness 配置

本目录是 **DeepSeek Harness（dsh）** 的机器配置（`DSH_HOME=~/.config/dsh`），属于
dotfiles 仓库（`tr1v3r/dotfiles`，活跃分支 `dev`）的一部分。根目录 `AGENTS.md` 描述整个
仓库；本文件只写**当前有效的规则**。按日期的事故、版本 saga、已退役流程与已移除补丁在
[`notes/history.md`](notes/history.md)——那里不是操作指令，引用前核对版本。
版本现状（2026-12-23 核对）：dsh **0.3.0-rc.3**（桌面 app 自带 runtime）——CLI 与桌面 app
是同一份安装（`/Applications/DeepSeek Harness.app`，CLI 入口在其
`Resources/runtime/cli/bin/dsh`，插件包在 `app.asar`；fnm 下已无全局 dsh）；
TUI **0.21.3**（经精确版本豁免跑在 0.3.0-rc.3 上，见「升级与验证」）、hooks **0.3.0-rc.3**、
claude-agent-sdk **0.3.287**。web profile 的依赖在 2026-11-26 重装机器后一直缺失，
**2026-12-07 已重装并真实验证**（全部条目激活）。

## 这是什么

dsh 不是单体应用，而是 **profile 启动器**：每个 profile 是一组插件组合包（bundle）按顺序
patch 叠加出来的 Cordis 插件树。本机四个 profile：`tui`（主入口）、`web`、`headless`、
`desktop`（桌面 app，配置全在 `profiles/desktop/cordis.patch.yml`）。

```sh
dsh --profile tui | web | headless "task"
dsh --profile <name> --dump-config     # 打印组合后的配置树（不启动）
dsh plugin --profile <name> <pnpm args> # 管理 profile 插件（原样转发 pnpm；没有 clean 子命令）
```

## 目录结构

```
dsh/
├── AGENTS.md / notes/history.md       # 本文件 + 历史附录
├── FIRECRAWL.md                       # 已停用（2026-11-19）服务的恢复文档
├── skin-center-active.json            # 皮肤状态（source 普通文件、live symlink）
├── profiles/{tui,web,headless,desktop}/   # package.json + pnpm-workspace.yaml + cordis.patch.yml[.tmpl]
└── .gitignore                         # 秘密/运行时状态忽略规则（见「git 约定」）
```

运行时状态（`sessions/`、`storages/`、`memory/`、`dsh-auth/`、`.credentials.yaml` 等）全部
gitignore 且在根 `.chezmoiignore` 镜像，**不要 `git add`**。home 级 `~/.config/dsh/cordis.patch.yml`
当前由 **Orca** 管理（`orca-agent-hooks` 块），不在 source 中，不要手改。

## Profile 机制

- 每个 profile 目录有 `package.json`（`dsh.profile.bundles` 列表）、`cordis.yml`（空根占位，
  **不要编辑**）、`cordis.patch.yml`（用户 patch 层，**编辑这个**）。CLI 三个 profile 的源文件是
  `cordis.patch.yml.tmpl`（chezmoi 渲染 `{{ .chezmoi.homeDir }}`），live 是**渲染副本不是 symlink**：
  改源后要 `chezmoi apply`，直接改 live 会与源漂移（**但 live 也会被 DSH 自己改写**，见
  「配置持久化」）。desktop 的源文件也是 `cordis.patch.yml.tmpl`；live 仍是普通文件（GUI 会直接写 live）。
- 叠加顺序：各 bundle 的 patch → profile 的 `cordis.patch.yml` → `$DSH_HOME/cordis.patch.yml`
  → `--patch`。patch 按 `id` 定位、**整体替换 `config`**（无字段级合并），后写的赢；因此 bundle
  默认字段（如 TUI 的 preset / workspace / sessionId / backend 启动变量映射）必须显式保留。
- ⚠️ 顶层 `- id:` 只能定位**已有条目**，id 不存在时整条静默丢弃，`--dump-config` 头部只留一行
  `patch: entry "xxx" not found`。新增插件实例必须写进 `- insert:`；改完 `--dump-config | head`
  必查该警告。
- stdio MCP 的 `command` 一律用 fnm 绝对路径（`.tmpl` 渲染 homeDir，**不得写死用户名**）：
  launchd 拉起的进程 PATH 无 fnm，裸 `npx` 会 spawn 失败。GUI/launchd 进程读不到 `~/.zshenv`
  的 API key，受影响 MCP 会在 `tools/list` 才报 401。
- `profiles/*/cordis.yml`、`pnpm-lock.yaml`、`node_modules/` 均 gitignore。source 与 live 的
  `package.json` 可能漂移，验证前对照实际安装的 bundle。tui bundles：`@deepseek-ai/dsh-base`
  + `@deepseek-harness-tui/dsh-tui` + `@tr1v3r/dsh-ltm`。
- 交互 profile 名为 `tui`（包名仍是 `@deepseek-harness-tui/dsh-tui`，ID 与 `~/.dsh-tui/` 不改）。
  TUI 0.20.2 只认 `--profile` 参数，所有入口显式写 `--profile tui`；不要改已安装包绕过限制。
- tui entry 里的 `dsh-tui.vimKeys` 段目前是**无效键**：提供该机制的本地补丁已移除，TUI
  0.20.2 的包里没有任何 `vimKeys` 标识，Colemak 改键实际不生效（schema 静默忽略）。
  **用户有意保留该段**（2026-12-07 确认），不要删，也不要当成在生效的配置去调试。
- CLI 与桌面 app 共用 `/Applications/DeepSeek Harness.app` 自带的 runtime（2026-12-07 确认
  是有意为之）：不要在 fnm 下另装全局 `@deepseek-ai/dsh`，也不要把这条改回去。

## 配置持久化（`settings.yaml` 已退役）

- **不要再创建 `$DSH_HOME/settings.yaml`，也不要 `chezmoi apply` 复活它**（2026-12-07 从 source
  删除）。0.2.2 的 `@deepseek-ai/dsh-settings` 对它只有一个动作：任一 profile（含 CLI 的
  tui/headless）boot 时只要文件存在就无条件 rename 成 `.imported`，再把各分节写进**该 profile
  的 live patch**——没有开关。个人配置一律写 profile entry 层（`cordis.patch.yml`）。
- 各 profile 的 live patch 都是**运行时写入文件**：TUI 的 `/model`、`/effort`、配置编辑器会把
  选择持久化到 live（追加 `agent-default-model` 条目、`retryPolicy` 等），桌面 GUI 同理。
  ⚠️ 对 tui/desktop 执行 `chezmoi apply` 会用源**覆盖这些已保存的选择**；apply 前先做语义
  diff（格式会被写盘器重排，不能只看文本），把 live 独有的有意改动先迁回源。
- 语义（写 entry 时同样适用）：`llm-pi-ai.providers` 是字典，`models` 列表**整体替换**该路由的
  内置 catalog。`llm-deepseek` 分节只有 `models`（数组）是整体替换，校验失败则**注册即抛错、
  整棵树 fail loud**，改完先 `Config(mergeLayers(base, section))` 验证。
- `llm-deepseek` **不写 models**（内置目录含 `deepseek-flash` 与退役兼容名，手写会丢
  `systemPromptUpdate`），只保留 `maxTokens: 393216`（官方上限 384K）；不复制 bundle 的
  thinking / `reasoningEffort: max`，未显式指定强度的新会话跟随模型默认值。
- 退役前 settings 里仅剩的独有内容都已失效：`dsh-ssh.terminalFontFamily` 指向的插件在
  web-all 0.4.16 里是 `web-ui-ssh` 且默认禁用；`dsh-better-sidebar` 未安装；`pet`/`ui-theme`/
  `locale`/`ui-onboarding` 是 GUI 自动持久化状态，桌面版已导入自己的 live patch。

## LLM 适配器与路由归属

三个适配器共存，路由**必须互不重叠**（含 settings / home 级 patch 追加的）。官方适配器批量
注册遇到冲突会拒绝整批，不要依赖加载顺序、不要两边都声明同一路由作回退。

| 路由 | 注册方 | 凭据 |
|---|---|---|
| `deepseek-official` | `llm-deepseek`（官方原生） | `DEEPSEEK_API_KEY` / 官方账号服务 |
| `anthropic`（Claude 订阅） | `dsh-tui-auth`（TUI 包内 `./oauth`，**第三方**） | `$DSH_HOME/dsh-auth/credentials.json` |
| `openai-codex`、`github-copilot`、`zai-coding-cn`、`traex` | `llm-pi-ai`（官方） | `.credentials.yaml` 的 `llm-pi-ai/<route>` |

- `traex` 只给 `hostProfile=work` 的主机：四个 profile 的 `traex` provider 段和 secrets 的 `TRAEX_BRIDGE_API_KEY` 导出都包在 `{{ if eq (.hostProfile | default "work") "work" }}` 模板条件里；personal 主机（如本机 Mac）渲染结果不含 traex。

- `dsh-tui-auth` 无法单独卸载，只能 `disabled: true`；**`providers` 必须显式限定为
  `[anthropic]`**，省略则默认还挂 Codex/xAI，造成冲突。xAI 两边都不声明。
- Claude 用 TUI `/auth login anthropic`；Codex 用官方 authorization 服务（与桌面版共用登录态），
  不能再用第三方 `/auth login openai-codex`。两套凭据保留，不迁移、不互通。
- Copilot 走官方设备码 OAuth，路由保持空对象、不设 `apiKeyEnv`；`COPILOT_GITHUB_TOKEN` 会把值
  直接用于推理且不兑换，GitHub PAT 在此端点 400，**不能**作为配置方案，也不要手工维护会过期的
  访问 token。web profile 可自行声明官方 codex 路由。
- 第三方插件的 `modelOverrides` 只能改已收录模型的容量，**不能添加新模型**；目录未知模型也
  不能用它。新模型通过 `llm-pi-ai.providers.<route>.models` 显式声明，不复制 catalog-only
  compat 字段（如 `supportsOpenAIGrammarTools`），否则官方适配器会拒绝。

## 模型目录（pi-ai）

- 内置 catalog 用 `node -e` 读 `dist/providers/all.js` 的 `getBuiltinProviders()` /
  `getBuiltinModels('<route>')`。选择器 / `/provider` 数据来自 `ctx.llm` 注册表 + settings seam，不联网。
- `zai-coding-cn`：**glm-5.4 尚未进入内置目录**，由 TUI/desktop 的 entry 层
  `zai-coding-cn.models` 显式声明（整体替换，只保留 5.4 / 5.3 / 5.3-Flash；Coding Plan 推荐
  512000 上下文、最大输出 128K），已收录模型继承元数据。旧的 pi-ai 物理换装与目录回填**已退役**；
  模型缺失先查官方目录与适配器配置。
- **Codex 模型列表（用户 2026-12-02 决定）**：TUI/desktop 通过 `openai-codex.models` 显式声明
  GPT-6.3 Astra、6.2 Sol/Astra、6.1 Terra/Sol、6 Astra/Sol/Luna 共 8 个；**GPT-6 以下一律不列出**。
  Web 也声明 6.3 Astra 并保留原有内置模型。新模型显式写 Codex 协议、text/image、128000 输出、
  `low/medium/high/xhigh/max`（DSH 0.3.0-rc.1 不提供 ultra、persistent 或音视频输入）。
  上下文以 Codex 缓存默认值为准（6.2 Sol / 6.1 Terra 500000，6.3 / 6.2 Astra 272000），不套公开 API 的值。
  profile 的 `reasoningEfforts` 须**省略 `off`**（写 `off: null` 反而会提供关闭选项）。
  `models` 是对象数组、整体替换；已收录模型继承元数据。desktop 的 source 与 live 是独立副本，
  部署时只同步 Codex 段与认证分工，**不得整份覆盖**其它运行时设置。

## 搜索偏好

- 三个 CLI profile 均选 `web.searchProvider: deepseek-search-api`、`fetchProvider: http`；TUI
  bundle 默认禁用 `tool-web`，个人层只改 `disabled: false`，保留 `fetch: true` 与
  `searchTimeoutMs: 60000`。base 已挂载 `web-deepseek-api`，无需 insert；调用需有效 DeepSeek 凭据。
- `system-prompt.personaSuffix` 要求优先 `web_search`，不可用/失败/不足再用智谱搜索等 MCP——
  这是给模型的指令，不是程序回退。`personaPrefix` 保留 `DSH_TUI_PERSONA` 或 bundle 默认身份。
- 改 patch 后精确 apply 对应 live 模板并重启 profile。Firecrawl MCP 与 `@liustack/modsearch`
  已全部移除。

## 升级与验证

- ⚠️ **dsh CLI 升级后必须真实 boot 各 profile**：`--dump-config` 只验证配置组合、不 import
  插件模块。web：`dsh --profile web --port 0 --no-open` 探针看 listen 且无 pending；TUI：
  `timeout 15 script -q /dev/null dsh --profile tui` 出横幅；headless 跑一句话。改了 web 依赖后
  已跑实例必须重启 + 硬刷新（client bundle 在 boot 时缓存）。
- TUI 升级：`dsh plugin --profile tui update --latest @deepseek-harness-tui/dsh-tui </dev/null`
  （`</dev/null` 防无 TTY 时 pnpm 挂死）或 TUI 内 `/update`。升级后检查新版 bundle 是否新增
  路由/namespace 冲突，并核对 `allowBuilds` / `minimumReleaseAgeExclude`（无头命令不走 TUI 预置）。
- **peer 兼容门禁（0.2.2 起是硬拒绝）**：`dsh plugin … install` 只要有一个 bundle 的
  peer/`engines.dsh` 不含当前 engine，就**整批回滚**并逐条打印
  `dsh plugin --profile <p> allow-version <pkg@ver> --dsh-version <ver> --accept-risk`。
  启动时同样拒载（`skipping profile bundle`，UI 报 `N entries did not activate`），以真 boot 日志为准。
  豁免落在各 profile 的 **`compatibility.json`**（live 运行时文件，不进 source；desktop 已有 dsh-im，
  web 当前为空）。`dsh-quote-followup` **0.2.12 起 engines 覆盖整条 0.2.2 线**（`<0.2.3-0`），不再需要
  豁免；0.2.3+ 需重新验证后发版。`dsh-at-file` / `download`（= dsh-fetch-file）在 web patch 里
  `disabled: true` 顶住，fetch-file 启动时仍会报一行 skipping，属预期；上游发适配版后再处理。
- ⚠️ **当前 TUI 0.21.3 在 dsh 0.3.0-rc.3 上是精确版本豁免态（2026-12-23）**：TUI 0.21.3 的
  peer 只声明到 `0.3.0-rc.2`，上游 issue ccch1mneyyy/dsh-TUI#2246 仍 open；tui 的 live
  `compatibility.json` 记录了 `@deepseek-harness-tui/dsh-tui@0.21.3` → `0.3.0-rc.3` 的豁免
  （live 运行时文件，不进 source；dsh 再升级会失效）。真实 PTY boot 通过（`dsh-tui v0.21.3` /
  `dsh-core v0.3.0-rc.3` 横幅），`--dump-config` 只剩 TUI bundle 自带的 `tool-ralph` /
  `tool-subagent-list-agents` 两条 `entry not found` 警告。上游发布支持 rc.3 的版本后升级并删掉豁免。
- ⚠️ **被拒绝的 `dsh plugin` 操作会把 profile 的 `package.json` symlink 物化成普通副本**（它用
  快照回滚），之后改源不再生效、两边各自漂移。任何 `dsh plugin` 失败后必查
  `ls -la ~/.config/dsh/profiles/<p>/package.json` 还是 symlink，不是就
  `chezmoi apply --force` 该文件再重跑。
- 第三方 bundle 的 peer 要看清楚再升：`@linxin666/dsh-web-all` **≥0.4.22 要求 dsh ≥0.2.3-alpha**，
  0.2.2-rc.x 上只能钉 ≤0.4.21（web 现为 0.4.21）；`@nanmicoder/dsh-agent-teams` ≥0.1.32 peer 已放开。
  web 的 `autoInstallPeers: false`：官方插件的 peer 必须显式写进 `package.json`
  （如 `dsh-hook-protocol` 之于 `dsh-hooks-claude-code`，与 tui 保持一致）。
- **pnpm release-age**（pnpm 11）：`minimumReleaseAgeExclude` 只接受裸包名、scope 通配
  `@org/*`、或精确版本并集；`^`/`*`/`>=` 直接报错中止。自有 `@tr1v3r/*` 已通配免检；第三方包
  升级时按需追加精确版本。⚠️ dsh 插件管理器在 install 时会为命中 24h 冷却的新解析版本**自动
  追加**精确排除项到 `pnpm-workspace.yaml`（symlink → 直达 source）；升级若回退，这些条目就成了
  垃圾，要手动清掉（2026-12-07 一次 0.4.23 尝试留下 18 条）。自有插件刚 publish 的几分钟内，
  pnpm 可能仍按缓存的 packument 解析到旧版且不报错（2026-12-07 实测）；隔几分钟重试，或一次性
  `--config.minimumReleaseAge=0` 完成升级，排除项的 `||` 并集写法本身有效。tui 的 `allowUnusedPatches: true`
  常开兜底。本地 patch 已于 2026-11-18 全部移除；若重新引入 TUI 补丁，先读 `notes/history.md` §5
  （含「绝不跑 `pnpm patch-commit`」与移植手法）。
- **第三方 web client 插件 pending**（「N entry did not activate」）：看该包 `lib/client.js` 的
  模块级 `inject` 是否点了已改名的 `settingsScope`（现为 `configForms`）。profile 依赖要在
  **live runtime target** 重装才生效；`dsh plugin` 只是转发 pnpm。发布自有插件后 source 与
  runtime 的 `package.json` 都要改（runtime 那份是普通副本会各自漂移）。
- 桌面版 DSH_HOME：`~/.dsh → ~/.config/dsh`（chezmoi `symlink_dot_dsh.tmpl`）+
  LaunchAgent `local.dsh.home-env` 注入 `launchctl setenv DSH_HOME`。GUI 进程不继承 shell
  环境；`launchctl getenv` 在 DSH 自己的 shell 里读不到，用 `launchctl print gui/$(id -u)/
  local.dsh.home-env` 的 `inherited environment` 验证。

## 调试技巧

- 组合树：`dsh --profile tui --dump-config`。运行时 probe：用 `@deepseek-ai/dsh-app-boot` 的
  `boot()` 手动 boot（伪造 `process.stdout.isTTY = true`，provide `DSH_LAUNCH_ENVIRONMENT_KEY`
  与 `provideCmdline`），查 `ctx.llm.listProviders()` / `listModels()` /
  `ctx.agentDefaultModel.currentSelection()` / `ctx.settings.describe()`。
- 查路由注册/拒绝来源：`--experimental-loader` 包装 `dsh-llm-pi-ai/lib/index.js`，在
  `registerAdapter` 打日志 + 堆栈。
- 会话日志：`sessions/<workspace-hash>/session.jsonl.zstd`（`/opt/homebrew/bin/zstdcat` 解压），
  可查实际请求的 provider/model。官方文档在安装包内：`@deepseek-ai/dsh/README.zh.md` 及各插件
  `README.zh.md`；上游 https://github.com/deepseek-ai/deepseek-harness 、
  https://github.com/ccch1mneyyy/dsh-TUI 。

## git 约定

- 活跃分支 `dev`；提交遵循 Conventional Commits（`chore(dsh/…)`、`fix(dsh)`）。
- 秘密与运行时状态一律走 `dsh/.gitignore`；**chezmoi 不读它**，新增运行时路径必须同步根
  `.chezmoiignore`（两者当前语义等价，只是 glob 写法不同）。ignore 只阻止以后管理，不会拆除已部署的 symlink；若曾被
  管理，先停 DSH、保全状态，再物化目标并清理 source 副本。gitignore 行内不支持 `#` 尾注释。
- `skin-center-active.json` 是 source 普通文件、部署为 symlink，DSH 运行时写入会直接反映到
  source。新增的运行时目录出现为 `??` 时先判断是否状态目录 → 补 ignore，
  **不要随手 `git add`**。绝对路径不得写死 macOS 用户名（用户名即雇主名，公开仓库）。
