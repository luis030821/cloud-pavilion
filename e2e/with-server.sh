#!/bin/sh
# Runs the tests against a throwaway Cloudreve; the container is removed on exit.
set -eu
id=$(docker run -d -p 127.0.0.1:5213:5212 cloudreve/cloudreve:4.20.0)
trap 'docker rm -fv $id >/dev/null' EXIT
url=http://localhost:5213/api/v4
i=0
until curl -sf $url/site/config/basic >/dev/null; do
  i=$((i + 1)); [ $i -lt 60 ] || { echo "Cloudreve did not start" >&2; exit 1; }
  sleep 1
done
# The first registered user; Cloudreve answers 200 even on errors, so check the code.
curl -sf $url/user -H 'Content-Type: application/json' \
  -d '{"email":"e2e@example.com","password":"e2e-password","language":"en-US"}' | grep -q '"code":0'
# Thumbnail links are built from the site URL, so it must be reachable from the emulator.
token=$(curl -sf $url/session/token -H 'Content-Type: application/json' \
  -d '{"email":"e2e@example.com","password":"e2e-password"}' | sed -n 's/.*"access_token":"\([^"]*\)".*/\1/p')
curl -sf -X PATCH $url/admin/settings -H "Authorization: Bearer $token" -H 'Content-Type: application/json' \
  -d '{"settings":{"siteURL":"http://10.0.2.2:5213"}}' | grep -q '"code":0'
E2E_TELEMETRY_DISABLED=1 e2e run --target android "$@"
