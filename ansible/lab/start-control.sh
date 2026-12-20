#!/bin/sh
# Make an SSH key the first time, and give the PUBLIC half to the servers.
set -e
mkdir -p /root/.ssh
[ -f /root/.ssh/id_ed25519 ] || ssh-keygen -q -t ed25519 -N "" -f /root/.ssh/id_ed25519
cp /root/.ssh/id_ed25519.pub /keys/id_ed25519.pub
exec sleep infinity
