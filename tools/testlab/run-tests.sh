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

# Runs the build and all tests, including the UI tests, inside the build image
# (tools/testlab/build-image). The test lab servers must be running and reachable under the
# host names and ports given by these environment variables:
#   OPENLDAP_HOST, OPENLDAP_PORT, OPENLDAP_PORT_SSL,
#   FEDORA_389DS_HOST, FEDORA_389DS_PORT, FEDORA_389DS_PORT_SSL
# Jenkins starts the servers itself; elsewhere use start.sh and run.sh.
set -euo pipefail

cd "$(dirname "$0")/../.."

for var in OPENLDAP_HOST OPENLDAP_PORT OPENLDAP_PORT_SSL FEDORA_389DS_HOST FEDORA_389DS_PORT FEDORA_389DS_PORT_SSL; do
  if [[ -z "${!var:-}" ]]; then
    printf 'run-tests.sh: %s is not set\n' "$var" >&2
    exit 2
  fi
done

# CI runs the container under the agent's uid, which has no (writable) home directory in the
# image. Maven and the Eclipse test runtime need one.
if [[ -z "${HOME:-}" || ! -w "${HOME}" ]]; then
  export HOME=/tmp/home
  mkdir -p "$HOME"
  export JAVA_TOOL_OPTIONS="${JAVA_TOOL_OPTIONS:+$JAVA_TOOL_OPTIONS }-Duser.home=$HOME"
fi
printf 'HOME=%s\n' "$HOME"

# dbus-daemon refuses to start for a uid without a passwd entry. Give it one through nss_wrapper
# instead of writing to /etc/passwd.
if ! getent passwd "$(id -u)" >/dev/null; then
  printf 'build:x:%s:%s:build:%s:/bin/bash\n' "$(id -u)" "$(id -g)" "$HOME" >"$HOME/passwd"
  printf 'build:x:%s:\n' "$(id -g)" >"$HOME/group"
  export NSS_WRAPPER_PASSWD="$HOME/passwd" NSS_WRAPPER_GROUP="$HOME/group" LD_PRELOAD=libnss_wrapper.so
fi

# The integration tests skip themselves when a server is not reachable, which would turn a
# broken test lab into a green build. Fail instead.
wait_for() {
  local host="$1" port="$2" deadline=$((SECONDS + 120))
  until (exec 3<>"/dev/tcp/$host/$port") 2>/dev/null; do
    if ((SECONDS >= deadline)); then
      printf 'run-tests.sh: testlab %s:%s not reachable\n' "$host" "$port" >&2
      exit 2
    fi
    sleep 2
  done
}
wait_for "$OPENLDAP_HOST" "$OPENLDAP_PORT"
wait_for "$OPENLDAP_HOST" "$OPENLDAP_PORT_SSL"
wait_for "$FEDORA_389DS_HOST" "$FEDORA_389DS_PORT"
wait_for "$FEDORA_389DS_HOST" "$FEDORA_389DS_PORT_SSL"

if [[ -f tools/i18n/CheckMessages.java ]]; then
  java tools/i18n/CheckMessages.java .
fi

mvn -B -V -U -f pom-first.xml clean install

# The UI tests need a display and a window manager. metacity needs a moment to take over the
# display before the first test opens a window.
xvfb-run -a -s "-screen 0 1920x1200x24" dbus-run-session -- \
  sh -c 'metacity --sm-disable --replace & sleep 2; exec mvn -B -V clean install -Dorg.eclipse.swtbot.search.timeout=20000 -Denable-ui-tests'
