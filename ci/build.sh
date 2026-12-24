#!/bin/bash
set -euo pipefail
echo "Node: $NODE_NAME"
id -un
test "$NODE_NAME" = df-docker-agent
docker info --format '{{.SecurityOptions}}' | grep rootless
git clone --depth 1 --branch main http://192.168.56.20:3000/developer/deployflow.git "sample-$BUILD_NUMBER"
cd "sample-$BUILD_NUMBER"
git rev-parse HEAD
test "$(git rev-parse HEAD)" = fcf6033aa5dc4a406fc48f2a91011f1a27d02e03
chmod 0644 server.py index.html
docker build --progress=plain -t deployflow-practice:fcf6033 .
docker image inspect deployflow-practice:fcf6033 --format '{{.Id}}'
