#!/bin/bash
# Oscillate makes no network requests. This is the check that backs that claim.
set -uo pipefail
cd "$(dirname "$0")/.."
fail=0
check() {
  local label="$1" pattern="$2"
  local hits
  hits=$(grep -rnE "$pattern" Oscillate --include='*.swift' \
         | grep -vE '\.font\(|Font\.system|^\s*//|///' || true)
  if [ -n "$hits" ]; then
    echo "FAIL  $label"; echo "$hits" | sed 's/^/      /'; fail=1
  else
    echo "ok    $label"
  fi
}
check "no URL loading"  '\b(URLSession|URLRequest|NSURLConnection|dataTask|downloadTask|uploadTask)\b'
check "no sockets"      '\b(NWConnection|NWListener|NWPathMonitor|CFSocket|CFStream|getaddrinfo|popen)\b'
check "no web views"    '\b(WKWebView|WebView)\b'
check "no subprocesses" '\b(Process\(|NSTask|posix_spawn|execvp?|NSAppleScript)\b'

# Speech must be pinned on-device; cloud recognition would send audio to Apple.
if grep -q 'requiresOnDeviceRecognition = true' Oscillate/Dictation/DictationEngine.swift; then
  echo "ok    dictation pinned on-device"
else
  echo "FAIL  dictation is not pinned to on-device recognition"; fail=1
fi

urls=$(grep -rnoE 'https?://[A-Za-z0-9./_#-]+' Oscillate --include='*.swift' || true)
if [ -n "$urls" ]; then echo "FAIL  outbound urls"; echo "$urls" | sed 's/^/      /'; fail=1
else echo "ok    no outbound urls"; fi

echo
[ "$fail" -eq 0 ] && echo "PASS — no network paths in the source." || echo "FAILURES ABOVE"
exit $fail
