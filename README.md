# ferry — 内外网文件摆渡仓

一个通用中转站：**外网构建机 → GitHub Release → 内网机**。所有"内外网文件同步"
都走这里，不再为每个项目单开通道。

## 规矩（三条）

1. **大文件放 Release 附件**（单个 ≤ 2GB），git 仓库本体只放说明和脚本——绕开
   git 100MB 单文件限制。
2. **一次交付 = 一个 Release**，tag 命名 `<项目>-<版本>`，如 `pg-foundation-v1`。
   同一 tag 的资产可重传覆盖（脚本处理幂等）。
3. 每个大文件自动带 `.sha256`，内网下载后先校验再使用。

## 上传（外网机，Git Bash）

```bash
bash upload.sh <tag> <文件...>
# 例：
bash upload.sh pg-foundation-v1 \
    ../pg-foundation/dist/pg-foundation-pg18-v1.tar.gz \
    ../pg-foundation/dist/内网部署指导书.md
```

token 自动从 `git credential` 取（就是平时 push GitHub 用的那个），不用手填。

## 内网下载

```bash
TOKEN=<fzl194的PAT>   # 私有仓需要；问构建机要，或 GitHub Settings→Tokens 生成
BASE=https://github.com/fzl194/ferry/releases/download

curl -L -H "Authorization: token $TOKEN" \
     -o pg-foundation-pg18-v1.tar.gz \
     $BASE/pg-foundation-v1/pg-foundation-pg18-v1.tar.gz
sha256sum -c pg-foundation-pg18-v1.tar.gz.sha256
```

拉不动 GitHub 时可临时套 ghproxy 前缀（应急用，别依赖）：

```bash
https://ghproxy.net/https://github.com/fzl194/ferry/releases/download/...
```

## 已发交付清单

| Release | 内容 | 时间 |
|---|---|---|
| `pg-foundation-v1` | PG18 底座镜像（519M）+ compose v2 + seccomp 策略 + 部署指导书 | 2026-12-17 |
