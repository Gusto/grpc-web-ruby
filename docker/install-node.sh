#!/usr/bin/env bash
# What https://deb.nodesource.com/setup_26.x does, but with apt-get: apt warns when scripted.
set -euo pipefail

NODE_MAJOR=26

apt-get update
apt-get install -y ca-certificates curl gnupg

curl -fsSL https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key \
  | gpg --dearmor -o /usr/share/keyrings/nodesource.gpg

cat > /etc/apt/sources.list.d/nodesource.sources <<EOF
Types: deb
URIs: https://deb.nodesource.com/node_${NODE_MAJOR}.x
Suites: nodistro
Components: main
Architectures: $(dpkg --print-architecture)
Signed-By: /usr/share/keyrings/nodesource.gpg
EOF

# Debian has its own, older nodejs package. Prefer NodeSource's.
cat > /etc/apt/preferences.d/nodejs <<EOF
Package: nodejs
Pin: origin deb.nodesource.com
Pin-Priority: 600
EOF

apt-get update
apt-get install -y nodejs
