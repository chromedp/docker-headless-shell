#!/bin/bash

set -ex

# headless-shell listens only on 127.0.0.1, and ignores
# --remote-debugging-address. One socket with ipv6only=0 accepts IPv6 and IPv4.
# A container without IPv6 gets only the IPv4 socket.
{
  socat TCP6-LISTEN:9222,fork,ipv6only=0 TCP4:127.0.0.1:9223 \
    || socat TCP4-LISTEN:9222,fork TCP4:127.0.0.1:9223
} &

exec /headless-shell/headless-shell \
  --no-sandbox \
  --use-gl=angle \
  --use-angle=swiftshader \
  --remote-debugging-port=9223 \
  $@
