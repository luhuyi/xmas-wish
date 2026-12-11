# 星愿圣诞树

一个手机竖屏的圣诞小页面：星尘聚成的圣诞树、星空与雪、逐段文案、点星许愿的流星、八音盒 BGM。写给刘老师，2026.12.11。

- 线上地址：https://luhuyi.github.io/xmas-wish/ （部署后生效）
- 单文件、零外部请求：`index.html` 直接双击也能完整运行（声音需先点「点亮星愿」）。

## 本地预览

直接双击 `index.html`，或在目录里：

```bash
python -m http.server 8000
# 手机与电脑同一 Wi-Fi 时，打开 http://<电脑局域网IP>:8000/
```

## 自检

```bash
bash tools/verify.sh
```

用无头 Chrome 跑页面内置的 `?selftest=1`，断言文案、日期、树粒子、交互状态机、音频降级、布局溢出等；`selftest=1&reduce=1` 再跑一遍低动效分支。截图辅助脚本：`bash tools/shot.sh <名字> "?demo=lit" 390 844`（`demo` 可选 `gather` / `lit` / `text` / `ending`）。

## 改文案

所有文字集中在 `index.html` 里的 `COPY` 常量：

- `greeting`：开场标题与副标题
- `segments`：五段正文（每段两行）
- `wishPrompt` / `wishLine`：许愿引导与许愿后的那句
- `ending`：结尾卡（`{n}` 会替换成距圣诞的天数）
- `signature` / `dateLine`：落款与日期

改完重跑 `tools/verify.sh`，里面的文案断言会提醒你同步（若有意改动，连同断言一起改）。

## 部署

1. GitHub 新建 **public** 仓库 `xmas-wish`（不要勾选 README）。
2. 推送：

```bash
export GIT_SSH_COMMAND='ssh -F "C:/Users/陆宝丽/.ssh/config" -i "C:/Users/陆宝丽/.ssh/id_ed25519" -o UserKnownHostsFile="C:/Users/陆宝丽/.ssh/known_hosts"'
git remote add origin git@github.com:luhuyi/xmas-wish.git
git push -u origin main
```

3. 仓库 Settings → Pages → Source: `Deploy from a branch` → `main` / `/ (root)` → Save，等 1 分钟左右。

## 说明

- 页面内容公开，拿到链接的人都能访问。
- 不收集任何数据；音频是 WebAudio 现场合成，不加载外部文件。
- `shots/`、`.chrome*/` 是本地验收产物，已在 `.gitignore` 中排除。
