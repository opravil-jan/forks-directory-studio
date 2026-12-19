#!/usr/bin/env bash
# Licensed to the Apache Software Foundation (ASF) under one
# or more contributor license agreements.  See the NOTICE file
# distributed with this work for additional information
# regarding copyright ownership.  The ASF licenses this file
# to you under the Apache License, Version 2.0 (the
# "License"); you may not use this file except in compliance
# with the License.  You may obtain a copy of the License at
#
#   http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing,
# software distributed under the License is distributed on an
# "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY
# KIND, either express or implied.  See the License for the
# specific language governing permissions and limitations
# under the License.

# Builds the build image for a JDK and runs run-tests.sh (or the given command) in it, on the test
# lab network, with the caller's uid. Start the servers with start.sh first.
#
#   tools/testlab/run.sh <jdk> [command...]     e.g. tools/testlab/run.sh 17
#
# CONTAINER_ENGINE selects docker (default) or podman. MAVEN_REPO is the local Maven repository
# to mount (default ~/.m2/repository).
set -euo pipefail

if [[ $# -lt 1 || ! "$1" =~ ^[0-9]+$ ]]; then
  printf 'usage: %s <jdk> [command...]\n' "$0" >&2
  exit 2
fi
jdk="$1"; shift

engine="${CONTAINER_ENGINE:-docker}"
repo="$(cd "$(dirname "$0")/../.." && pwd)"
maven_repo="${MAVEN_REPO:-$HOME/.m2/repository}"
image="directory-studio-build:jdk-$jdk"
command=("$@")
if [[ ${#command[@]} -eq 0 ]]; then
  command=(tools/testlab/run-tests.sh)
fi

mkdir -p -- "$maven_repo"
"$engine" build -q --build-arg "JDK=$jdk" -t "$image" "$repo/tools/testlab/build-image" >/dev/null

exec "$engine" run --rm --init -u "$(id -u):$(id -g)" --network studio-testlab \
  -w "$repo" -v "$repo:$repo:z" -v "$maven_repo:/m2:z" -e MAVEN_ARGS=-Dmaven.repo.local=/m2 \
  -v "$repo/tools/testlab/krb5.conf:/etc/krb5.conf:ro,z" \
  -e OPENLDAP_HOST=openldap.example.com -e OPENLDAP_PORT=389 -e OPENLDAP_PORT_SSL=636 \
  -e FEDORA_389DS_HOST=fedora389ds.example.com -e FEDORA_389DS_PORT=3389 -e FEDORA_389DS_PORT_SSL=3636 \
  "$image" "${command[@]}"
