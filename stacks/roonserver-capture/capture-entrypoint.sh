#!/usr/bin/env bash
# Starts the official Roon Server entrypoint behind the capture proxy
# (README "Roon Capture"):
# 1. Trusts mitmproxy's CA, so Roon sees no certificate errors to report.
# 2. Points the two clients that ignore proxies at mitmproxy's reverse proxies,
#    with RoonServer's -metadataserver and -identifierserver arguments. Their
#    request signature covers the path, not the host.
# 3. Passes ROON_CAPTURE_ARGS (for example -forceupdatemetadata) as well.
# The official entrypoint starts RoonServer without arguments, so a copy of it
# that forwards them is run instead; this fails if that line ever changes.
set -euo pipefail

ca=/capture/mitmproxy-ca-cert.pem
if ! test -s "$ca"; then
  echo "roon-capture: $ca is missing; mitm must start first" >&2
  exit 1
fi
cp "$ca" /usr/local/share/ca-certificates/atlas-roon-capture.crt
update-ca-certificates >/dev/null
echo "roon-capture: trusting the mitmproxy CA"

original='exec "${ROON_APP_DIR}/RoonServer/start.sh"'
if ! grep -qxF "$original" /entrypoint.sh; then
  echo "roon-capture: /entrypoint.sh no longer ends with: $original" >&2
  exit 1
fi
launcher=/tmp/roon-capture-entrypoint.sh
awk -v line="$original" '$0 == line { print line " \"$@\""; next } { print }' \
  /entrypoint.sh >"$launcher"

set -- \
  "-metadataserver=${ROON_CAPTURE_METADATA_URL:?}" \
  "-identifierserver=${ROON_CAPTURE_IDENTIFIER_URL:?}"
# Word splitting is intended: ROON_CAPTURE_ARGS is a space-separated list.
# shellcheck disable=SC2086
set -- "$@" ${ROON_CAPTURE_ARGS:-}
echo "roon-capture: RoonServer arguments: $*"
exec bash "$launcher" "$@"
