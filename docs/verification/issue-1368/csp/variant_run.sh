#!/bin/bash
# Usage: run.sh <name> <script-src sources>
# Serves a copy of build/web with the documented CSP (script-src replaced)
# and screenshots it in headless Chrome, logging console output.
set -euo pipefail
name=$1; script_src=$2; port=$3
here=$(cd "$(dirname "$0")" && pwd)
site=$here/site-$name
rm -rf "$site"; cp -R /Users/nguyenanhkiet/Playground/flutter-starter/build/web "$site"
csp="default-src 'self'; script-src $script_src; style-src 'self' 'unsafe-inline'; img-src 'self' data: https:; font-src 'self' data: https://fonts.gstatic.com; connect-src 'self' https://api.example.com https://www.gstatic.com https://fonts.gstatic.com;"
python3 - "$site/index.html" "$csp" <<'PY'
import sys
p, csp = sys.argv[1], sys.argv[2]
s = open(p).read()
meta = '<meta http-equiv="Content-Security-Policy" content="%s">\n  <meta name="referrer" content="strict-origin-when-cross-origin">\n' % csp
s = s.replace('<meta charset="UTF-8">', '<meta charset="UTF-8">\n  ' + meta, 1)
open(p, 'w').write(s)
PY
grep -n "Content-Security-Policy" "$site/index.html" > "$here/$name-meta.txt"
(cd "$site" && python3 -m http.server "$port" --bind 127.0.0.1 >/dev/null 2>&1) &
server=$!
trap 'kill $server' EXIT
sleep 1
profile=$here/profile; mkdir -p "$profile"
"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new \
  --user-data-dir="$profile" --no-first-run --enable-unsafe-swiftshader \
  --window-size=1200,800 --virtual-time-budget=60000 \
  --enable-logging=stderr --v=0 \
  --screenshot="$here/$name.png" "http://127.0.0.1:$port/" 2> "$here/$name-chrome.log" || true
: keep the warm cache
grep -E "CONSOLE|Content Security Policy|Refused" "$here/$name-chrome.log" > "$here/$name-console.log" || true
echo "$name: $(wc -l < "$here/$name-console.log") console lines"
