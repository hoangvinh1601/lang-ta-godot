#!/bin/bash
# tools/patch.sh <branch> <version>   a security fix with the same look goes live without waiting for a new look (workflow va-an-ninh).
# Refused unless the branch grew from the live commit, leaves pictures, assets and checks alone, and every check on it is green:
# the checks compare its pictures with those approved for the live build. The same file in both repos.
set -euo pipefail; no() { echo "::error::$1"; exit 1; }
sha=$(git rev-parse -q --verify "refs/remotes/origin/$1^{commit}") || no "Không có nhánh $1"
live=$(git show origin/gh-pages:ban.json | python3 -c "import json,sys; print(json.load(sys.stdin)['id'])")
[ "$live" != cu ] || no "Bản ở link chính có trước quy trình này nên không so hình được. Đi đường release."
git merge-base --is-ancestor "$live" "$sha" || no "Nhánh $1 không tách từ bản $live đang ở link chính."
touched=$(git diff --name-only "$live" "$sha" -- tests/visual tests/perf assets .github tools/dist.sh tools/gate.sh)
[ -z "$touched" ] || no "Nhánh này còn đổi hình, đồ vật hoặc chốt kiểm: $(echo $touched). Đi đường release."
run=$(gh api "repos/$GITHUB_REPOSITORY/actions/workflows/ci.yml/runs?head_sha=$sha&event=push&status=success" --jq '.workflow_runs[0].id // empty')
[ -n "$run" ] || no "Chốt tự động của ${sha::7} chưa xanh."
dist=$(mktemp -d)/dist
if [ -f tools/dist.sh ]; then code=$(mktemp -d); git worktree add -q --detach "$code" "$sha"; "$code/tools/dist.sh" "$dist"; git worktree remove --force "$code"
else gh run download "$run" -n dist -D "$dist"; fi # the very package that was checked
tools/site.sh patch "$dist" "${sha::7}" "$2"
