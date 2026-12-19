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

# Saves the state and logs of the test lab containers to the directory given as the first
# argument, so that a failed CI run shows why a server stopped answering. Run it before stop.sh.
set -euo pipefail

[[ $# -eq 1 ]] || { printf 'usage: logs.sh <output-directory>\n' >&2; exit 2; }
engine="${CONTAINER_ENGINE:-docker}"
network=studio-testlab
out="$1"
mkdir -p -- "$out"

for name in kerby openldap fedora389ds; do
  container="$network-$name"
  if ! "$engine" container inspect "$container" >/dev/null 2>&1; then
    printf 'logs.sh: container %s not found\n' "$container" >&2
    continue
  fi
  "$engine" container inspect --format \
    'status={{.State.Status}} exitCode={{.State.ExitCode}} oomKilled={{.State.OOMKilled}} restarts={{.RestartCount}} startedAt={{.State.StartedAt}} finishedAt={{.State.FinishedAt}}' \
    "$container" >"$out/$name.state"
  "$engine" logs --timestamps "$container" >"$out/$name.log" 2>&1
done

# 389ds writes its error and access logs to files, not to the container output. cp also works on
# a stopped container. The access log is buffered, so its last entries may be missing.
for log in errors access; do
  "$engine" cp "$network-fedora389ds:/data/logs/$log" "$out/fedora389ds-$log.log" ||
    printf 'logs.sh: cannot copy the 389ds %s log\n' "$log" >&2
done
