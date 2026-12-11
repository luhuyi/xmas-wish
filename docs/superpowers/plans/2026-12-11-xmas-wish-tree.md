# 星愿圣诞树 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 交付一个单文件、零外部依赖的手机竖屏圣诞页面：Canvas 粒子星愿树、雪花星空、逐段文案、点星许愿、八音盒 BGM，并部署到 GitHub Pages 供微信直接打开。

**Architecture:** 一个 `index.html`，内联 CSS/JS。单个全屏 canvas 分层绘制（星空 → 雪 → 树 → 流星/爆炸 → 光晕），DOM 覆盖层承载文字与按钮。所有文案集中在 `COPY` 常量。页面内置 `?selftest=1` 自检模式，把断言结果写入 `<title>` 与 `<pre id="selftest">`，供无头浏览器 `--dump-dom` 读取。

**Tech Stack:** 原生 HTML/CSS/JS（ES2020，无模块打包）、Canvas 2D、WebAudio、Chrome/Edge headless（`--dump-dom` / `--screenshot`）做自动验收、Git + GitHub Pages。

**Spec:** `D:\Temp\xmas_gift\design.md`

## Global Constraints

- 单文件 `D:\Temp\xmas_gift\index.html`；运行时零外部请求（无 CDN、无外链字体/音频/图片）。
- 文案逐字使用本计划 Task 1 中 `COPY` 的值，不得改动，除非用户另行确认。
- 基准视口 390×844，支持 320 宽到 430 宽；无横向滚动。
- `devicePixelRatio` 上限按 2 使用；低端机自适应降粒子。
- 移动端：`viewport-fit=cover`、safe-area、`touch-action:none`、禁止滚动回弹、无点击高亮。
- 微信内：音频只在用户手势后初始化，失败静默降级；不依赖自动播放。
- 任何情况下无未捕获异常、无控制台 error。
- 提交身份（仅本仓库）：`luhuyi <luhuyi@users.noreply.github.com>`。
- 验证输出目录 `D:\Temp\xmas_gift\shots\`、临时浏览器目录 `D:\Temp\xmas_gift\.chrome\`，两者进 `.gitignore`。

## Review Focus

1. **旧版微信 X5 内核**：不支持 `CanvasRenderingContext2D.roundRect`、`ctx.letterSpacing`、`structuredClone` 等较新 API 时页面会直接抛错白屏——每个新 API 要么不用，要么特性检测后降级。
2. **微信内视口高度**：地址栏/工具栏收放导致 `100vh` 偏大、底部按钮被遮——用 `100dvh` 并回退 `innerHeight`，在 `visualViewport` 变化时重算画布与安全区。
3. **点击语义冲突**：文字未推进完时点屏幕应翻页，推进完后点屏幕应许愿；两个行为不能同时触发，也不能出现“点了没反应”。
4. **音频手势与挂起**：iOS 微信首次调用 `AudioContext` 必须是真实用户手势内；`state === 'suspended'` 时要 `resume()`，`resume` 被拒绝不得影响页面其余部分。
5. **低端机性能**：3000 粒子 + 雪花 + 星空在千元机上掉帧；帧率连续低于 45fps 时自动降粒子数，标签页隐藏时暂停 rAF，恢复时续上。

---

### Task 1: 页面骨架 + 文案数据 + 自检模式

**Files:**
- Create: `D:\Temp\xmas_gift\index.html`
- Create: `D:\Temp\xmas_gift\tools\verify.sh`
- Create: `D:\Temp\xmas_gift\.gitignore`

**Interfaces:**
- Produces：
  - `COPY: { greeting: string[], segments: {a:string,b:string}[], wishPrompt: string, wishLine: string, ending: string[], signature: string, dateLine(now: Date): string }`
  - `daysUntilChristmas(now: Date): number`（返回整数；圣诞当天及以后 ≤ 0）
  - `state: { stage: 'gather'|'lit'|'ending', textIndex: number, wishCount: number, muted: boolean }`
  - `lightUp(): void`、`advanceText(): void`、`spawnWish(x:number,y:number): void`（本任务先做状态迁移与计数，视觉后补）
  - `window.__xmas` 暴露以上对象，供自检与无头断言使用
  - `?selftest=1` 时运行 `runSelfTest()`，把 `SELFTEST PASS n/n` 或 `SELFTEST FAIL ...` 写入 `document.title` 与 `#selftest`
  - `?demo=lit|wish|ending` 用于截图时预置状态

- [ ] **Step 1: 写验收脚本（此时页面尚不存在，应失败）**

`tools/verify.sh`（bash，UTF-8，无 BOM）：

```bash
#!/usr/bin/env bash
set -euo pipefail
ROOT="D:/Temp/xmas_gift"
CHROME="/c/Program Files/Google/Chrome/Application/chrome.exe"
URL="file:///${ROOT}/index.html?selftest=1"
OUT="$("$CHROME" --headless=new --disable-gpu --hide-scrollbars \
  --user-data-dir="${ROOT}/.chrome" --autoplay-policy=no-user-gesture-required \
  --virtual-time-budget=2000 --dump-dom "$URL" 2>"${ROOT}/shots/chrome.log")"
echo "$OUT" | grep -o 'SELFTEST[^<]*' | head -1
echo "$OUT" | grep -q 'SELFTEST PASS' || { echo "SELFTEST FAILED"; exit 1; }
if grep -qE 'Uncaught|CONSOLE.*ERROR' "${ROOT}/shots/chrome.log"; then
  echo "CONSOLE ERRORS:"; grep -E 'Uncaught|CONSOLE.*ERROR' "${ROOT}/shots/chrome.log"; exit 1
fi
echo OK
```
先 `mkdir -p D:/Temp/xmas_gift/{tools,shots}`，再 `bash tools/verify.sh`，预期 `grep: SELFTEST not found` 并退出码 1。

- [ ] **Step 2: 写页面骨架与文案**

`index.html` 结构：`<meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no,viewport-fit=cover">`、`<canvas id="scene">`、`<div id="overlay">`（含 `#titleBlock`、`#btnLight`、`#textBlock`、`#endingBlock`、`#muteBtn`）、`<pre id="selftest" hidden>`。CSS 用 `100dvh`（回退 `100vh`）、`env(safe-area-inset-*)`、`touch-action:none`、`overscroll-behavior:none`。

`COPY` 逐字如下：

```js
const COPY = {
  greeting: ['星愿圣诞树', '12 月 11 日 · 写给刘老师'],
  segments: [
    { a: '12 月 11 日，刘老师。', b: '今天降温了，出门记得把围巾系紧。' },
    { a: '最近我总在想一个无解的问题——', b: '为什么所有的快乐，都以你为自变量。' },
    { a: '如果心动也有 beta，', b: '那它大概只随你一个人波动。' },
    { a: '别人在等圣诞行情，', b: '我其实一直在等你。' },
    { a: '愿你期末像牛市，一路向上；', b: '愿你心情像复利，越滚越暖。' },
  ],
  wishPrompt: '点一颗星星，替我许个愿。',
  wishLine: '其实我许的愿，和你有关。',
  ending: ['Merry Christmas，刘老师。', '距离圣诞还有 {n} 天，我想和你一起过。', '如果你也愿意，回我一个字就好。'],
  signature: '—— 喜欢你的小陆',
  dateLine: '2026.12.11',
};
```

`daysUntilChristmas`：`Math.ceil((new Date(y,11,25) - startOfDay(now)) / 86400000)`，按本地时区；≤0 时结尾第二行替换为「圣诞快乐，刘老师。」。

`runSelfTest()` 断言（全部为真才算 PASS）：
- `daysUntilChristmas(new Date(2026,11,11)) === 14`
- `daysUntilChristmas(new Date(2026,11,25)) === 0`
- `daysUntilChristmas(new Date(2026,11,26)) < 0`
- `COPY.segments.length === 5`
- `COPY.greeting.join('').includes('刘老师')`
- `COPY.signature.includes('喜欢你的小陆')`
- `COPY.ending.join('').includes('一起过')`
- `document.body.innerText.includes('星愿圣诞树')`（骨架渲染后）
- 初始 `state.stage === 'gather'`
- `lightUp()` 后 `state.stage === 'lit' && state.textIndex === 0`
- 连续 `advanceText()` 5 次后 `state.stage === 'ending'`
- `spawnWish(100,100)` 使 `state.wishCount` +1
- 无 `script[src]`/`link[href]`/`img[src]`/`audio[src]` 指向 `http(s)://`

- [ ] **Step 3: 运行验收，全部通过**

Run: `bash D:/Temp/xmas_gift/tools/verify.sh`
Expected: 打印 `SELFTEST PASS 13/13`（数量以实际断言为准）与 `OK`。

- [ ] **Step 4: 初始化仓库并提交**

```bash
cd /d/Temp/xmas_gift && git init -b main
git config user.name luhuyi && git config user.email luhuyi@users.noreply.github.com
printf '.chrome/\nshots/\n' > .gitignore
git add index.html tools/verify.sh .gitignore design.md docs && git commit -m "feat: page skeleton, copy data, selftest harness"
```

---

### Task 2: 夜空层——星空与雪

**Files:**
- Modify: `D:\Temp\xmas_gift\index.html`

**Interfaces:**
- Produces：`skyStars: {x,y,r,phase,speed}[]`（120 个）、`snowflakes: {x,y,r,vy,vx,phase}[]`（140 个）、`resize(): void`、`frame(t:number): void`，`window.__xmas` 增加 `skyStars`、`snowflakes`。

- [ ] **Step 1: 在自检中加失败断言**

新增：`skyStars.length === 120`、`snowflakes.length === 140`、`canvas.width === Math.min(devicePixelRatio,2) * innerWidth`（取整容差 ±1）、`snowflakes.every(f => f.y >= 0 && f.y <= innerHeight)`。运行 expected FAIL。

- [ ] **Step 2: 实现夜空层**

- 预渲染 3 档径向光点精灵（4px/8px/16px）到离屏 canvas，`drawImage` 绘制，`globalCompositeOperation='lighter'` 仅在树/流星层开启，雪用普通混合。
- 星空：深蓝渐变底（`#060a18→#131f3a`），星点独立正弦闪烁。
- 雪：竖直慢速下落 + 轻微横向摆动，出屏从顶部回收；半径 0.6–2.2px，透明度 0.25–0.7。
- `resize()` 监听 `resize` 与 `visualViewport.resize`，DPR 上限 2；`rAF` 主循环 `frame(t)`。

- [ ] **Step 3: 验收**

Run: `bash D:/Temp/xmas_gift/tools/verify.sh` → PASS。
截图：`tools/shot.sh open`（内部用 `--window-size=390,844 --force-device-scale-factor=2 --screenshot=shots/open.png --virtual-time-budget=1200`），人工确认有星空、雪、深蓝底。

- [ ] **Step 4: 提交** `git commit -m "feat: night sky with stars and snow"`

---

### Task 3: 星尘聚成树

**Files:**
- Modify: `D:\Temp\xmas_gift\index.html`

**Interfaces:**
- Produces：`treePoints: {tx,ty,x,y,vx,vy,size,phase,ornament}[]`、`buildTree(n:number): void`、`gatherProgress(): number`。
- 树形：锥形螺旋。树顶 `y=0.12H`，底 `y=0.78H`，底半径 `0.30*min(W,H*0.75)`；第 i 个点 `t=i/n`，`r=maxR*(0.06+0.94*t)`，角度 `t*Math.PI*2*11 + jitter`，`y=topY+(bottomY-topY)*t`，径向抖动 ±6%。约 8% 为装饰星（半径 2.2–3.2px，玫瑰金/薄荷绿），其余暖白。

- [ ] **Step 1: 自检断言（先失败）**

`treePoints.length` 在 1600–3200；所有点 `Number.isFinite(tx)&&Number.isFinite(ty)`；树顶/底范围断言（`min(ty) >= 0.10H`，`max(ty) <= 0.80H`）；`gatherProgress()` 初始 ≥0 且 ≤1。

- [ ] **Step 2: 实现**

- `?demo=lit` 等模式直接以聚合成品出现。
- 开场：粒子从屏幕四周随机位置以弹簧/缓动飞向目标点，约 2.4s 完成；`state.stage` 在完成后切到 `'gather'`（未点亮），显示「点亮星愿」按钮。
- 呼吸：整体亮度 `0.75+0.25*sin(t*0.9)`，每点叠加独立相位闪烁；未点亮时颜色压暗至暖灰。
- 手指划过（`pointermove`）时 40px 半径内粒子被轻推开，离手 300ms 内回弹。

- [ ] **Step 3: 验收** 自检 PASS；`tools/shot.sh gather` 截图确认锥形树形完整、无散点飞到屏外。

- [ ] **Step 4: 提交** `git commit -m "feat: stardust gathers into tree"`

---

### Task 4: 点亮仪式与逐段文案

**Files:**
- Modify: `D:\Temp\xmas_gift\index.html`

**Interfaces:**
- Produces：`showText(i:number): void`、`showEnding(): void`、`#textBlock`/`#endingBlock` 的 DOM 状态；`lightUp()` 完整实现（树亮、BGM 请求、文案 0）。
- 点击规则：`state.stage==='lit' && textIndex < segments.length` 时，点击推进文案；`textIndex === segments.length-1` 且已停留该段时，下一次点击进入 `wishPrompt`；`wishPrompt` 后点击结束文案区，进入自由许愿 + 结尾卡。

- [ ] **Step 1: 自检断言（先失败）**

- `lightUp()` 后 `#btnLight` 隐藏、`#textBlock` 可见且包含第 1 段 a/b。
- 5 次 `advanceText()` 后 `#textBlock` 包含 `wishPrompt`。
- 再 1 次后 `state.stage === 'ending'` 且 `#endingBlock` 包含 `喜欢你的小陆` 与 `我想和你一起过`。
- `daysUntilChristmas` 变体：用 `?selftest=1&date=2026-12-25` 覆盖「今天」时，结尾出现「圣诞快乐」而非「距离圣诞」。

- [ ] **Step 2: 实现**

- 点亮：树体颜色从暖灰过渡到暖白金，径向光晕从树顶扩散 600ms；给树整体叠加一次亮度脉冲。
- 文案：每段两行，`opacity/translateY` 400ms 淡入；段间轻触推进；底部提示「轻触继续」在前 3 段显示，之后隐藏。
- 文案层加半透明暗角（radial-gradient）保证可读性。
- 结尾卡：三段 + 落款 + 日期，按钮「再许一个愿」保留。

- [ ] **Step 3: 验收** 自检 PASS；`shot.sh lit`、`shot.sh ending` 各截图，确认文字不压树顶、不溢出、按钮在安全区内。

- [ ] **Step 4: 提交** `git commit -m "feat: lighting ceremony and staged copy"`

---

### Task 5: 点星许愿——流星与爆炸

**Files:**
- Modify: `D:\Temp\xmas_gift\index.html`

**Interfaces:**
- Produces：`wishes: {x0,y0,x1,y1,t,dur,seed}[]`、`bursts: {x,y,t,parts:{a,v,size,hue}[]}[]`、`spawnWish(x,y)` 生成流星与树顶爆炸；`state.wishCount` 只在 `stage==='ending'` 或文案结束后递增。
- 首次许愿后浮现 `COPY.wishLine`（仅一次）。

- [ ] **Step 1: 自检断言（先失败）**

- `spawnWish` 后 `wishes.length` +1、`state.wishCount` +1。
- 流星位置 `t` 从 0→1 后转入 `bursts`，`bursts[0].parts.length >= 40`。
- 文案推进期间调用 `spawnWish` 不增加 `wishCount`（应转为 `advanceText`）。

- [ ] **Step 2: 实现**

- 点击点选最近的发光点（阈值 48px），否则取点击点。
- 流星：二次贝塞尔曲线自点击点升到树顶，尾迹用 8 段渐隐光点，颜色 `#ffe9b0`。
- 爆炸：40–64 个粒子径向扩散 + 重力/阻尼，800ms 消散；树整体亮度脉冲一次。
- 连点：同一时间最多 6 条流星，超出丢弃最旧的；`wishCount` 无上限。

- [ ] **Step 3: 验收** 自检 PASS；`shot.sh wish` 截图确认流星尾迹与爆炸可见、树未被完全覆盖。

- [ ] **Step 4: 提交** `git commit -m "feat: tap-to-wish shooting stars"`

---

### Task 6: 八音盒 BGM 与静音

**Files:**
- Modify: `D:\Temp\xmas_gift\index.html`

**Interfaces:**
- Produces：`audio: {ctx, master, muted, initialized}`、`initAudio(): Promise<void>`、`startBGM(): void`、`toggleMute(): void`；`#muteBtn` 固定在右上安全区。

- [ ] **Step 1: 自检断言（先失败）**

- `lightUp()` 后（headless 带 `--autoplay-policy=no-user-gesture-required`）`audio.initialized === true`。
- `toggleMute()` 两次后 `state.muted` 回到初值，且 `master.gain.value` 相应变化或为 0。
- 模拟 `AudioContext` 构造函数抛错时，`lightUp()` 仍完成，`state.stage==='lit'`（用 try/catch 包裹）。

- [ ] **Step 2: 实现**

- WebAudio：三角波 + 快速衰减包络（music-box 音色），旋律为公版《Jingle Bells》主歌，慢速 76BPM，每音 0.28s，循环；总音量 ≤0.18。
- `initAudio()` 在「点亮星愿」点击回调内同步创建并 `resume()`；失败则 `state.muted=true` 且按钮显示「已静音」。
- 静音按钮 44×44px，`aria-label="静音"`，点击切换 `master.gain` 0/目标值。
- 页面隐藏（`visibilitychange`）时暂停调度器，回前台续播。

- [ ] **Step 3: 验收** 自检 PASS；人工用 `shot.sh lit` + 本机扬声器听 10 秒，确认音色轻、不刺耳、循环无缝；点静音立即无声。

- [ ] **Step 4: 提交** `git commit -m "feat: music-box BGM with mute"`

---

### Task 7: 移动端打磨、性能与兼容

**Files:**
- Modify: `D:\Temp\xmas_gift\index.html`
- Modify: `D:\Temp\xmas_gift\tools\verify.sh`（增加多视口断言）

**Interfaces:**
- Produces：`quality: 'high'|'mid'|'low'`、`applyQuality()`；`?reduce=1` 强制低动效；横屏时显示 `#rotateHint`。

- [ ] **Step 1: 多视口自检（先失败）**

`verify.sh` 增加两次运行：`--window-size=320,568` 与 `--window-size=430,932`，断言 `document.documentElement.scrollWidth <= innerWidth + 1`、`#btnLight` 的 rect 完全在视口内、`#muteBtn` 不与 `#titleBlock` 重叠。

- [ ] **Step 2: 实现**

- `dvh` + `visualViewport` 监听；键盘/工具栏变化不引起布局跳动。
- 帧率采样：连续 90 帧平均 <45fps → 降一档（3000→2000→1400），只降不升。
- `prefers-reduced-motion` 或 `?reduce=1`：关闭闪烁、雪减半、流星改为淡入。
- 横屏（`innerWidth>innerHeight`）显示「请竖屏观看」，不销毁场景。
- 触控：`touch-action:none`、`-webkit-tap-highlight-color:transparent`、`overscroll-behavior:none`；`pointerdown` 只绑定一次，避免微信双触发。
- 特性检测：`ctx.roundRect` 等未用；若用 `structuredClone` 等则先检测。

- [ ] **Step 3: 验收** `verify.sh` 三视口全 PASS；截图 390×844、320×568 各一张，确认无横向滚动、文字不截断、按钮可点。

- [ ] **Step 4: 提交** `git commit -m "feat: mobile polish, adaptive quality, a11y"`

---

### Task 8: 部署 GitHub Pages 与真机验收

**Files:**
- Modify: `D:\Temp\xmas_gift\README.md`（部署说明、链接、如何改文案）

**Interfaces:**
- 公开仓库名：`xmas-wish`；Pages 地址 `https://luhuyi.github.io/xmas-wish/`。

- [ ] **Step 1: 建公开仓库（需用户一步操作，或提供 PAT）**

本机无 `gh`、无 token。二选一：
1. 用户打开 https://github.com/new 建 **public** 仓库 `xmas-wish`（不要勾 README），然后本会话执行 push；
2. 用户提供 `repo` 权限的 PAT，`curl -X POST https://api.github.com/user/repos -H "Authorization: Bearer $TOKEN" -d '{"name":"xmas-wish","public":true}'`。
未完成前不得开始 Step 2。

- [ ] **Step 2: 推送**

```bash
export GIT_SSH_COMMAND='ssh -F "C:/Users/陆宝丽/.ssh/config" -i "C:/Users/陆宝丽/.ssh/id_ed25519" -o UserKnownHostsFile="C:/Users/陆宝丽/.ssh/known_hosts"'
cd /d/Temp/xmas_gift
git remote add origin git@github.com:luhuyi/xmas-wish.git
git push -u origin main
```

- [ ] **Step 3: 开启 Pages 并等待发布**

仓库 Settings → Pages → Source: `Deploy from a branch` → `main` / `/ (root)` → Save。或 PAT 调 `POST /repos/luhuyi/xmas-wish/pages -d '{"source":{"branch":"main","path":"/"}}'`。轮询 `curl -sI https://luhuyi.github.io/xmas-wish/` 直到 200（通常 30–90s）。

- [ ] **Step 4: 线上验收**

- `curl -s https://luhuyi.github.io/xmas-wish/ | grep -c '喜欢你的小陆'` ≥1。
- 无头截图线上地址 390×844，确认与本地一致。
- 用户用手机微信打开链接：点「点亮星愿」有声音与文字，点星许愿有流星，滑到结尾看到落款；截图反馈。
- 若 github.io 在本机网络打不开，按设计文档备选 Cloudflare Pages 镜像（同一 `index.html`）。

- [ ] **Step 5: 提交并推送** `git add README.md && git commit -m "docs: deployment and customization" && git push`

---

## Self-Review

- **Spec coverage：** 视觉/配色（Task 2/3/7）、文案与结构（Task 1/4/5/8）、交互（Task 3/4/5）、音乐（Task 6）、性能与兼容（Task 7）、托管（Task 8）、验收标准（Task 1/4/7/8 的 verify 与截图）。设计文档第 7 节 6 条验收标准均有对应任务。
- **Step scan：** 每个 Task 的 Step 1 都是可失败的断言，Step 2 是实现，Step 3 是命令与预期输出；没有 TBD。
- **Type consistency：** `state.stage` 仅取 `'gather'|'lit'|'ending'`；`treePoints`、`wishes`、`bursts` 字段在各 Task 引用一致；`window.__xmas` 暴露项在 Task 1 声明、后续只增不删。
- **Review Focus：** 5 条均落到 Task 7/6/4 的断言：旧 API（Task 7 特性检测 + 无头跑通）、视口（Task 7 多视口）、点击冲突（Task 5 断言）、音频（Task 6 断言）、性能（Task 7 帧率降档）。
- **Proportion：** 计划约 1.5 倍于设计文档，未贴实现正文，只给签名、常量与断言。
