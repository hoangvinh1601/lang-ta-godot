#!/bin/bash
# The checks of this repo, one by one or all together; CI runs the same lines.
#   tools/gate.sh rules | screens | pictures <part>/<of> <out> | look <out> | scan <out> | touch <out> | export <folder> | play <folder> <out> | heavy <folder> | games <folder> <out> | rounds <folder> <out> | sounds <folder> <out>
# GODOT names the 4.3 binary (default: godot). A script error in the log fails the step even when Godot exits with 0.
set -euo pipefail; cd "$(dirname "$0")/.."; G=${GODOT:-godot}
KNOWN='resources still in use|ObjectDB instances leaked|Parameter "m" is null|MIME type|V-Sync'
run() { # run Godot, show the log, fail on any error line that is not a known harmless one
  local log; log=$(mktemp); [ "$1" = screen ] || set -- timeout 400 "$@" # a test that breaks half way never ends by itself
  "$@" 2>&1 | tee "$log"
  if grep -E '^(SCRIPT )?ERROR|Parse Error|Assertion failed' "$log" | grep -Ev "$KNOWN"; then echo "HỎNG: có lỗi trong log"; exit 1; fi
}
screen() { timeout 900 xvfb-run -a -s "-screen 0 1280x720x24" "$G" --audio-driver Dummy --rendering-driver opengl3 --rendering-method gl_compatibility --path . "$@"; }
screens() { # the whole game by touch at four sizes of window, side by side, each with a save of its own
  local d w=() i; d=$(mktemp -d); for i in 0 1 2 3; do (XDG_DATA_HOME=$d/$i run "$G" --headless --path . --fixed-fps 60 -s tests/screens.gd -- $i > "$d/$i.txt") & w+=($!); done
  local bad=0; for i in 0 1 2 3; do wait "${w[$i]}" || bad=1; cat "$d/$i.txt"; done; return $bad
}
import() { "$G" --headless --path . --import > /dev/null 2>&1 || true; }
case ${1:-} in
  rules) import; python3 tools/publish_test.py; python3 tools/layers.py
    run "$G" --headless --path . -s tests/run_tests.gd
    run "$G" --headless --path . --fixed-fps 60 -s tests/rooms.gd
    run "$G" --headless --path . -s tests/closing.gd
    run "$G" --headless --path . --fixed-fps 60 -s tests/press.gd # every button does what it says
    run "$G" --headless --path . --fixed-fps 60 -- --smoke
    run "$G" --headless --path . -s tests/slow.gd
    "$G" --headless --path . --script tests/shader_kinds.gd -- --max=12 | tail -1
    run screen --resolution 640x360 --script tests/village_smoke.gd; screens ;;
  screens) import; screens ;;
  pictures) import; run screen --fixed-fps 30 --resolution 960x540 --script tests/visual/shoot.gd -- "$3" "$2" ;;
  touch) import; for i in 0 1 2; do screen --fixed-fps 30 --resolution 640x400 --script tests/visual/touch.gd -- "$2" $i/3 & sleep 1; done; wait; ls "$2" | wc -l ;;
  scan) import; for i in 0 1 2; do screen --fixed-fps 30 --resolution 480x270 --script tests/visual/scan.gd -- "$2" $i/3 | grep "chỗ\|che" & sleep 1; done; wait; ls "$2"/scan{0,1,2}.json ;; # over the limit is written there: such a build is not released
  look) python3 tests/visual/check.py "$2" ;;
  export) import; rm -rf "$2"; mkdir -p "$2/music" "$2/sfx" "$2/tai-ve" build/win; touch "$2/.gdignore" # or the editor imports the package into the game, and now and then crashes on it
    "$G" --headless --path . --export-release "Web" "$2/index.html"; cp web/camera.js "$2/"; cp assets/audio/music/*.mp3 "$2/music/"; cp assets/audio/sfx/*.{mp3,wav} "$2/sfx/"
    "$G" --headless --path . --export-release "Windows Desktop" build/win/LangTa.exe; (cd build/win && zip -q -9 "$OLDPWD/$2/tai-ve/LangTa-Windows.zip" LangTa.exe)
    rm "$2/.gdignore"; test -s "$2/index.pck" ;;
  play) [ -d tests/visual/node_modules ] || npm --prefix tests/visual i --no-audit --no-fund -s; node tests/visual/smooth.mjs "$2" "$3" ;;
  heavy) for l in 1 3; do LEVEL=$l node tests/perf/play.mjs godot "$2" tests/visual; done ;; # what weak machines get, and the full look
  games|rounds|sounds) import; r=$(mktemp); run "$G" --headless --path . -s tests/perf/route.gd -- "$r"; [ "$1" != sounds ] || node tests/perf/tabs.mjs "$2" "$r"; node tests/perf/games.mjs "$1" "$2" "$r" "$3" ;; # how smooth each game is; two tabs and their save, and the sounds
  *) sed -n 2,5p "$0"; exit 2 ;;
esac
