#!/bin/sh
# Runs the tests against a throwaway Cloudreve; the container is removed on exit.
set -eu
name=cp-e2e-server
docker run -d --rm --name $name -p 127.0.0.1:5213:5212 cloudreve/cloudreve:4.20.0 >/dev/null
trap 'docker stop $name >/dev/null' EXIT
url=http://localhost:5213/api/v4
i=0
until curl -sf $url/site/config/basic >/dev/null; do
  i=$((i + 1)); [ $i -lt 60 ] || { echo "Cloudreve did not start" >&2; exit 1; }
  sleep 1
done
# The first registered user; Cloudreve answers 200 even on errors, so check the code.
curl -sf $url/user -H 'Content-Type: application/json' \
  -d '{"email":"e2e@example.com","password":"e2e-password","language":"en-US"}' | grep -q '"code":0'
E2E_TELEMETRY_DISABLED=1 e2e run --target android "$@"
