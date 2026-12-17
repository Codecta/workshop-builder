#!/bin/sh
# check-builder-clean: refuse to publish a builder image that holds anything of Workshop.
# Run inside the image before every push (the publishing workflow does). It fails when it finds:
#   - any file under /opt/harness (the release copies its own source there; the builder ships it empty),
#   - object files, static or shared libraries outside the system and /opt/deps,
#   - a CMake build tree (CMakeCache.txt) anywhere,
#   - a file naming Workshop's own source layout (harness-serve, src/api, connectors/acceptance).
set -eu
fail=0
report() { echo "check-builder-clean: $1" >&2; fail=1; }

if [ -n "$(find /opt/harness -mindepth 1 -print -quit 2>/dev/null)" ]; then
  report "/opt/harness is not empty"
fi
found=$(find / -xdev \( -path /proc -o -path /sys -o -path /usr -o -path /opt/deps -o -path /var/lib/dpkg \) -prune -o \
  -type f \( -name '*.o' -o -name '*.obj' -o -name '*.a' -o -name 'CMakeCache.txt' -o -name 'harness-serve' -o -name 'harness' \) \
  -print 2>/dev/null | head -20)
[ -z "$found" ] || report "build output found:
$found"
for marker in src/api/projects.cpp connectors/acceptance/templates.py deploy/release/Dockerfile.api; do
  hit=$(find / -xdev \( -path /proc -o -path /sys \) -prune -o -type f -path "*/$marker" -print 2>/dev/null | head -1)
  [ -z "$hit" ] || report "Workshop source found: $hit"
done
if [ "$fail" -ne 0 ]; then
  echo "check-builder-clean: FAILED; do not publish this image" >&2
  exit 1
fi
echo "check-builder-clean: no Workshop source, build tree or object files"
