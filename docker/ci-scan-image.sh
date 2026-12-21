#!/usr/bin/env bash
# Fails when a local image has a critical or high vulnerability with a fixed version available.
# Runs Trivy as a container on an exported archive, so the scan needs no third-party action, no registry account
# and no access to the Docker socket.
set -euo pipefail

image="${1:?usage: ci-scan-image.sh <local image>}"
trivy='aquasec/trivy:0.77.0@sha256:6c905f47039ccead7e05e9c452b9a880e02d5a410d7eb6b70fa71fd9f7f54a36'

workdir="$(mktemp -d)"
trap 'rm -rf "$workdir"' EXIT
docker save --output "$workdir/image.tar" "$image"
chmod -R a+rX "$workdir"

docker run --rm --volume "$workdir:/scan:ro" "$trivy" image \
  --input /scan/image.tar --scanners vuln --severity CRITICAL,HIGH --ignore-unfixed --exit-code 1 --no-progress
