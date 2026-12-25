#!/bin/bash
# Double-click to start tiktokeditor and open it in the browser. Close the window to stop it.
cd "$(dirname "$0")" || exit 1
url="http://localhost:${PORT:-7077}"

running() { curl -s -m 2 "$url" | grep -q '<title>tiktokeditor</title>'; }

# Safari cannot make the videos, so a browser that can is preferred.
show() {
  for browser in "Google Chrome" "Microsoft Edge" "Brave Browser"; do
    open -a "$browser" "$url" 2>/dev/null && return
  done
  open "$url"
}

if running; then
  echo "tiktokeditor is already running. Opening $url"
  show
  exit
fi

echo "Starting tiktokeditor. After a change this takes about half a minute."
echo "Keep this window open while you edit. Closing it stops the app."
# Opens the page once the app answers. Ends by itself if the app stops first.
(while kill -0 $$ 2>/dev/null; do running && { show; break; }; sleep 1; done) &
waiter=$!
./start.sh
code=$?
kill $waiter 2>/dev/null
# Control-C is a normal way to stop.
if [ $code -ne 0 ] && [ $code -ne 130 ]; then
  echo
  echo "tiktokeditor stopped because of the problem above."
  read -r -p "Press Return to close."
fi
