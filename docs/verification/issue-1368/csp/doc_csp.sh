#!/bin/bash
# Extracts the CSP <meta> recipe verbatim from
# docs/guides/security/implementation.md, puts it into a copy of build/web
# (a `flutter build web --release` of this branch), serves it, and loads it in
# headless Chrome. Prints the policy used and any CSP violation.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
repo=/Users/nguyenanhkiet/Playground/flutter-starter
port=${1:-8790}
site=$here/site-doc
rm -rf "$site"; cp -R "$repo/build/web" "$site"
python3 - "$repo/docs/guides/security/implementation.md" "$site/index.html" > "$here/doc-meta.txt" <<'PY'
import re, sys
doc = open(sys.argv[1]).read()
block = re.search(r'```html\n<!-- web/index.html, inside <head> -->\n(.*?)```', doc, re.S).group(1)
p = sys.argv[2]
s = open(p).read()
s = s.replace('<meta charset="UTF-8">', '<meta charset="UTF-8">\n' + block, 1)
open(p, 'w').write(s)
print(block)
PY
(cd "$site" && python3 -m http.server "$port" --bind 127.0.0.1 >/dev/null 2>&1) &
server=$!
trap 'kill $server' EXIT
sleep 1
profile=$here/profile; mkdir -p "$profile"
"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new \
  --user-data-dir="$profile" --no-first-run --enable-unsafe-swiftshader \
  --window-size=1200,800 --virtual-time-budget=60000 \
  --enable-logging=stderr --v=0 \
  --screenshot="$here/doc-csp.png" "http://127.0.0.1:$port/" 2> "$here/doc-chrome.log" || true
echo "CSP violations: $(grep -ci 'content security policy' "$here/doc-chrome.log" || true)"
echo "console lines from the app: $(grep -c 'CONSOLE' "$here/doc-chrome.log" || true)"
