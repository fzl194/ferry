#!/usr/bin/env bash
# 通用上传：bash upload.sh <tag> <文件1> [文件2...]
# - token 自动从 git credential 取（host=github.com）
# - Release 不存在则建，存在则复用
# - 同名资产先删后传（幂等，可重跑）
# - 大文件自动补 .sha256 并一起传
set -euo pipefail
cd "$(dirname "$0")"
REPO="fzl194/ferry"
TAG="${1:?用法: bash upload.sh <tag> <文件...>}"
shift
[ $# -ge 1 ] || { echo "至少给一个文件"; exit 1; }

TOKEN=$(printf 'protocol=https\nhost=github.com\n\n' \
    | git credential fill 2>/dev/null | grep '^password=' | cut -d= -f2)
[ -n "$TOKEN" ] || { echo "!! git credential 里没有 github.com 的 token"; exit 1; }

api() { curl -fsS -H "Authorization: token $TOKEN" "$@"; }

# Release：有则复用，无则建
REL_ID=$(api "https://api.github.com/repos/$REPO/releases/tags/$TAG" \
    2>/dev/null | grep -o '"id":[[:space:]]*[0-9]*' | head -1 | grep -o '[0-9]*' || true)
if [ -z "$REL_ID" ]; then
    REL_ID=$(api -X POST -H "Content-Type: application/json" \
        -d "{\"tag_name\":\"$TAG\",\"name\":\"$TAG\"}" \
        "https://api.github.com/repos/$REPO/releases" \
        | grep -o '"id":[[:space:]]*[0-9]*' | head -1 | grep -o '[0-9]*')
fi
echo "release: $TAG (id=$REL_ID)"

# 同名资产删除（幂等重传）
del_asset() {
    local name="$1" ids
    ids=$(api "https://api.github.com/repos/$REPO/releases/$REL_ID/assets" \
        | awk -v want="$name" '
            /"id":/    {gsub(/[^0-9]/, "", $2); id = $2}
            /"name":/  {n = $0; gsub(/[" :,]/, "", n); sub(/^name/, "", n)
                        if (n == want) print id}')
    if [ -n "$ids" ]; then
        for id in $ids; do
            echo "  删除旧资产 $name (id=$id)"
            api -X DELETE "https://api.github.com/repos/$REPO/releases/assets/$id" || true
        done
    fi
}

upload_one() {
    local f="$1" name shafile
    name=$(basename "$f")
    [ -f "$f" ] || { echo "!! 文件不存在: $f"; return 1; }
    # 自动生成 sha256（没有的话）
    shafile="$f.sha256"
    if [ ! -f "$shafile" ]; then sha256sum "$f" > "$shafile"; fi
    del_asset "$name"; del_asset "$name.sha256"
    echo "== 上传 $name ($(du -m "$f" | cut -f1) MB) =="
    curl -fsS -X POST -H "Authorization: token $TOKEN" \
        -H "Content-Type: application/octet-stream" \
        --data-binary "@$f" \
        "https://uploads.github.com/repos/$REPO/releases/$REL_ID/assets?name=$name" \
        | grep -o '"browser_download_url": *"[^"]*"' || true
    echo "== 上传 $name.sha256 =="
    curl -fsS -X POST -H "Authorization: token $TOKEN" \
        -H "Content-Type: application/octet-stream" \
        --data-binary "@$shafile" \
        "https://uploads.github.com/repos/$REPO/releases/$REL_ID/assets?name=$name.sha256" \
        | grep -o '"browser_download_url": *"[^"]*"' || true
}

for f in "$@"; do upload_one "$f"; done
echo
echo "完成。内网下载地址形如："
echo "  https://github.com/$REPO/releases/download/$TAG/<文件名>"
