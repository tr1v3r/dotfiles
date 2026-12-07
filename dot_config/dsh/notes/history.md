# dsh 历史记录与事故日志

本文件是 [`../AGENTS.md`](../AGENTS.md) 的附录：**只记录已过去的事**——按日期的事故、
版本 saga、已退役的流程、已移除的补丁。当前有效的规则一律写在 AGENTS.md，这里的内容
**不是操作指令**，引用前先核对版本是否仍然适用。

- 2026-12-07 从 AGENTS.md 拆出（当时 499 行），正文基本逐字保留。
- 目录：settings.yaml 事故 · 桌面版 DSH_HOME 迁移 · dsh CLI 升级 saga · 第三方插件
（quote-followup / configForms）· TUI 本地补丁（已移除）· 模型目录变迁 · llm-deepseek

## 1. settings.yaml 被桌面版导入器没收（2026-09-28）

⚠️ 历史事故（2026-09-28）：桌面版 settings 导入器会吃掉 settings.yaml（GLM 消失）。桌面
0.1.7-rc.2 起 `@deepseek-ai/dsh-settings` 把 legacy settings.yaml 视为待导入文档——
**每次** app-boot/config-reload 时只要文件存在就无条件 `rename` 成
`settings.yaml.imported` 再按 entry 体系吸收（改名即唯一的"只导入一次"守卫；组合不认
的分节只留在改名文件里；0.1.7 不回写 legacy 文件）。CLI 0.1.5 的 web/tui/headless
仍只读 legacy 分节 → 文件被吃后 zai/GLM 提供方从 picker 消失。当时将 zai/traex、
llm-deepseek maxTokens 和默认模型迁入三个 CLI profile 的 entry 层作为兜底。

桌面版对 `settings.yaml` 的态度随版本翻转：0.1.6 不读（未挂 `dsh-settings-file`）；
**0.1.7-rc.2 起主动导入并没收**。它的配置全部落在
`~/.config/dsh/profiles/desktop/cordis.patch.yml`。

> 2026-12-07 复核：live 的 `settings.yaml` 再次被改名——现在是 `~/.config/dsh/settings.yaml.imported`
> （指向 source 的 symlink 被整体 rename），`settings.yaml` 本体不存在。
>
> **收尾（2026-12-07）**：读 `app.asar` 内 `@deepseek-ai/dsh-settings/lib/index.js` 确认
> `importLegacyDocument()` 无条件执行、没有任何开关；CLI 的 tui/headless 组合树同样挂载该插件，
> 所以 `chezmoi apply` 复活文件只会被下一个启动的 profile 再吃一次，并把分节写进**它的** live patch
> （tui live 末尾的 `agent-default-model` 条目就是这么来的）。逐段核对后 settings 已无任何仍在
> 生效的独有内容（见 AGENTS.md「配置持久化」），遂从 source 删除 `settings.yaml` 并清掉 live 的
> `.imported` 悬空链接；历史内容在 git（`8480c95` 及之前）。

## 2. 桌面版 DSH_HOME 统一与 `~/.dsh` 迁移（2026-09-27 / 2026-11-18）

背景与机制见 AGENTS.md「桌面版 DSH_HOME」。迁移已完成：

- **本机目录迁移已完成（2026-11-18 复核）**：`~/.dsh` 已是指向
    `~/.config/dsh` 的软链接，一次性迁移脚本及对应测试已删除。未来其他机器若仍有
    `~/.dsh` 实目录，先退出桌面版、备份并审查两边状态，再部署链接；不要直接覆盖
    旧目录，也不要混装 profile 依赖或合并 SQLite 数据库。已有备份与凭据不在本次
    脚本清理范围内。回滚目录时须同时处理 chezmoi 链接规则，仅清除 `DSH_HOME`
    不会改变默认 home 链接。

## 3. dsh CLI 升级 saga（2026-09 ～ 2026-10）

> 现状：dsh **0.2.2-rc.5**、TUI **0.20.2**（2026-12-07 核对）。下面是走到这里的路。

### 3.1 0.1.2-rc.1：`--dump-config` 全绿但 web 起不来

`--dump-config` 只验证**配置组合**、不 import 插件模块——官方包（dsh-settings/dsh-llm 等）的
导出面在 0.1.2-rc.1 变了，dump 全绿但 `dsh web` 起不来（插件 import 即炸）。
验证法（**至今仍是升级后的必做项**）：web 直接 `dsh web` 看监听 URL；TUI 用伪 TTY
`timeout 15 script -q /dev/null dsh --profile tui`（渲染出横幅即通过）；headless 跑一句话。

### 3.2 0.1.5-rc.1：TUI 未跟上、模型线路不读 settings（2026-09-10）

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

### 3.3 0.2.0-rc.1 的四个坑（2026-09-29）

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

### 3.4 已知未适配插件

已知未适配：`dsh-at-file`（≤0.6.3，import
`settingsNamespace`）与 `dsh-fetch-file`（≤0.1.2，import `CallId`），已在
`profiles/web/cordis.patch.yml` 里 `disabled: true` 顶住，**上游发适配版后
删那两行解禁**。（2026-09-10 复核：dsh 0.1.5-rc.1 的 `dsh-settings` 仍未导出
`settingsNamespace`、`dsh-llm` 仍未导出 `CallId`，两行继续保留。）

## 4. 第三方插件维护史

### 4.1 dsh-quote-followup（Web-only）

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

### 4.2 cordis.patch.yml 的 `- id:` 陷阱与 stdio 绝对路径（2026-09-08）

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

## 5. TUI 本地补丁（vimKeys + 行中 skill 手势）——已移除

> ⚠️ **补丁已不存在**：`b68cb31`（2026-11-18）移除了 TUI 0.16.1 的 patch override，
> source 与 live 的 `profiles/tui/patches/` 均为空，已装 TUI 0.20.2 的 `lib/` 中没有
> `vimKeys` / `vimCanonicalKey`。下面是设计意图与移植手法，**仅在重新引入本地补丁时参考**。

### 5.1 两个特性的设计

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

### 5.2 升级时重做补丁：流程与各基线记录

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

### 5.3 移植手法与安装坑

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

### 5.4 绝不对 dsh-tui 跑 `pnpm patch-commit`

- ⚠️ **绝不对这个包跑 `pnpm patch-commit`**：tarball 里的 vendored 嵌套 node_modules
（`vendor/dsh-std/**`，运行时 `plugin-spec/registry.js` 真的加载）在重新打包时会被
整体丢掉（补丁记为 deleted、装出来 `vendor/` 0B，TUI 变砖）。正确做法：按上面
「移植手法」用 `git diff --no-index` 手工生成单文件 diff（两棵树命名成 `a/`、`b/`
即可，无需事后修前缀）→ 放进 `patches/` + 挂 `patchedDependencies`（`pnpm patch`
只用来拿可编辑目录）。

## 6. 模型目录变迁

### 6.1 pi-ai 目录与 zai 段（2026-09-23）

- pi-ai 升级后：核对 `zai-coding-cn` 目录是否已含 glm-5.3+，若含则 settings.yaml 的
models 列表可精简为仅含 `id` 的对象列表（仍是整体替换语义；不能写裸字符串）。
**2026-09-23 已做且更进一步**：0.87.1 目录的 glm-5.3 系元数据（131072 maxTokens、
low/high/max、supportsReasoningEffort=true）不低于旧手写条目，还多出
supportsStrictMode / zaiToolStream 两个 compat 修正——settings 的 zai 段已整段
删除 models + 路由级 compat，只留 apiKeyEnv，整路由回落目录（不声明即用目录，
比"只列 id 的对象列表"更全，附赠 glm-5.3-highspeed / glm-4.6v）；boot 零告警。

### 6.2 pi-ai 换装退役（2026-11-18）

- **历史 pi-ai 换装已退役（2026-11-18）**：旧版 DSH 锁定 pi-ai 0.85.x 时，
曾通过物理换装和目录回填补齐模型；当前已使用 1.5.2，旧脚本及其升级后重跑要求
已移除。模型缺失时先检查官方目录和适配器配置，再评估受支持的依赖升级。

### 6.3 zai-coding-cn 目录的版本差异

`zai-coding-cn` 是 catalog 路由（`https://open.bigmodel.cn/api/coding/paas/v4`，
openai-completions，thinkingFormat zai）。⚠️ 0.82.1 的目录只到 **glm-5v-turbo**，
那时 glm-5.3 / glm-5.3-flash 只能手写进 settings.yaml（maxTokens 必须显式写
131072，否则落兜底 32768）；0.87.1 起目录自带 glm-5.3 系（含 low/high/max 与
compat 修正），本机 settings 的 zai 段因此只剩 apiKeyEnv（细节见下「pi-ai 升级后」）。

## 7. llm-deepseek：模型退役与 GUI 写盘重排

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

## 8. release-age 排除项的实测细节（2026-11-19，pnpm 11.24.0）

`minimumReleaseAgeExclude` 只接受①裸包名（= 该包**所有版本**免检）②scope 通配 `@org/*`③精确
版本并集 `1.2.3 || 1.2.4`；写 `^` / `*` / `>=` 直接
`ERR_PNPM_INVALID_MINIMUM_RELEASE_AGE_EXCLUDE` 中止安装。pnpm 11 内置默认冷却 24h
（`minimumReleaseAge: 1440`，未显式配置也生效）；命中新鲜版本时解析阶段报
`ERR_PNPM_NO_MATURE_MATCHING_VERSION`，锁文件复检阶段报
`ERR_PNPM_MINIMUM_RELEASE_AGE_VIOLATION`，两种情况都整批失败。本机 tui/web/desktop 三个 profile 已把自有 `@tr1v3r/*` 改成 scope 通配。

`minimumReleaseAgeExcludePrune: true`（11.24.0 支持）可在 install/update 时自动删掉锁文件
已不再解析的陈旧条目、保留注释与通配，能阻止长并集继续堆垃圾，但**省不了**写新版本号。
