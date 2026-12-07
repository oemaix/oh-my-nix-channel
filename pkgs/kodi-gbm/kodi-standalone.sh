#!/bin/sh
# Restarts Kodi the way the upstream standalone script did, without joining
# arguments into one string. --standalone is a real Kodi flag.
set -eu

kodi=@kodi@
LOOP=1
CRASHCOUNT=0
LASTSUCCESSFULSTART=$(@date@ +%s)

while [ "$LOOP" -eq 1 ]; do
  set +e
  "$kodi" --standalone "$@"
  RET=$?
  set -e
  NOW=$(@date@ +%s)
  if [ "$RET" -ge 64 ] && [ "$RET" -le 66 ] || [ "$RET" -eq 0 ]; then
    LOOP=0
  else
    DIFF=$((NOW - LASTSUCCESSFULSTART))
    if [ "$DIFF" -gt 60 ]; then
      LASTSUCCESSFULSTART=$NOW
      CRASHCOUNT=0
    else
      CRASHCOUNT=$((CRASHCOUNT + 1))
      if [ "$CRASHCOUNT" -ge 3 ]; then
        LOOP=0
        echo "kodi-standalone: exited in an unclean state 3 times" >&2
      fi
    fi
  fi
done
exit "$RET"
