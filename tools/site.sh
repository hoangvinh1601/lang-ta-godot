#!/bin/bash
# Runs tools/publish.py on the gh-pages branch and pushes the result (used by the workflows; the same file in both repos).
# The branch keeps one commit: the builds on it never change, and older ones are kept as GitHub Releases.
set -euo pipefail
cmd=$1; shift; repo="https://x-access-token:${GH_TOKEN}@github.com/${GITHUB_REPOSITORY}.git"; here=$PWD; site=$(mktemp -d)
git clone -q --depth 1 -b gh-pages "$repo" "$site" 2>/dev/null || git init -q -b gh-pages "$site"
if [ "$cmd" = rollback ] && [ -n "${1:-}" ]; then # an old release that is no longer on the site comes back from GitHub Releases
  id=$(python3 -c "import json,sys; print(next((e['id'] for e in json.load(open('$site/phien-ban.json')) if e['version']==sys.argv[1]), ''))" "$1")
  if [ -n "$id" ] && [ ! -d "$site/b/$id" ]; then gh release download "v$1" -p 'lang-ta-*.zip' -O /tmp/old.zip && mkdir -p "$site/b/$id" && unzip -q /tmp/old.zip -d "$site/b/$id"; fi
fi
of() { python3 -c "import json,os,sys; p=sys.argv[1]; print(json.load(open(p)).get('id','') if os.path.exists(p) else '')" "$site/$1"; }
# The live build may hold a security fix: nothing that lacks its commit goes up, neither to try nor to play. A shallow checkout counts as lacking.
live=$(of ban.json); case $cmd in candidate) next=$2 ;; release) next=$(of thu/ban.json) ;; patch) next=$2 ;; *) next= ;; esac
if [ -n "$next" ] && [ -n "$live" ] && [ "$live" != cu ]; then git merge-base --is-ancestor "$live" "$next" 2>/dev/null || { echo "::error::Bản $next không chứa bản $live đang ở link chính (có thể thiếu bản vá an ninh). Gộp $live vào trước."; exit 1; }; fi
python3 tools/publish.py "$cmd" "$site" "$@" | tee /tmp/done.json
[ -n "${SHEET:-}" ] && cp "$SHEET" "$site/thu/anh.jpg"
cd "$site"; git checkout -q --orphan next; git add -A
git -c user.name=github-actions -c user.email=41898282+github-actions[bot]@users.noreply.github.com commit -qm "$cmd $*"
git push -q -f "$repo" next:gh-pages
[ "$cmd" != patch ] || set -- "$3"
if [ "$cmd" = release ] || [ "$cmd" = patch ]; then
  id=$(python3 -c "import json; print(json.load(open('ban.json'))['id'])"); (cd "b/$id" && zip -q -r "/tmp/lang-ta-$1.zip" .); cd "$here"
  gh release create "v$1" "/tmp/lang-ta-$1.zip" --target "$(git rev-parse "$id" 2>/dev/null || echo "$GITHUB_SHA")" --title "Bản $1" --notes "${NOTES:-Xem docs/PLAYTEST.md}"
fi
