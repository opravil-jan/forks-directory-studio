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

# Starts the test lab servers on the container network "studio-testlab" and waits until they
# answer: Kerby (kerby.example.com), OpenLDAP (openldap.example.com) and 389ds
# (fedora389ds.example.com). The options match inTestLab in the Jenkinsfile.
# CONTAINER_ENGINE selects docker (default) or podman. Stop the servers with stop.sh.
set -euo pipefail

engine="${CONTAINER_ENGINE:-docker}"
lab="$(cd "$(dirname "$0")" && pwd)"
network=studio-testlab

command -v "$engine" >/dev/null || { printf 'start.sh: %s not found\n' "$engine" >&2; exit 1; }

for name in kerby openldap fedora389ds; do
  if "$engine" container inspect "$network-$name" >/dev/null 2>&1; then
    printf 'start.sh: container %s exists; run stop.sh first\n' "$network-$name" >&2
    exit 1
  fi
done
"$engine" network inspect "$network" >/dev/null 2>&1 || "$engine" network create "$network" >/dev/null

run() {
  local name="$1"; shift
  "$engine" run -d --name "$network-$name" --network "$network" \
    --network-alias "$name.example.com" -h "$name.example.com" "$@" >/dev/null
}

krb5=(-v "$lab/ldap.keytab:/etc/krb5.keytab:ro,z" -v "$lab/krb5.conf:/etc/krb5.conf:ro,z")

run kerby -v "$lab/kerby-data:/kerby-data:z" coheigea/kerby
run openldap "${krb5[@]}" -e LDAP_TLS_VERIFY_CLIENT=never osixia/openldap:1.5.0
# The 389ds image lacks the DIGEST-MD5 and GSSAPI SASL plugins, so they are installed at start.
# openSUSE rotated its signing key in 2026: import the current key first, otherwise zypper skips
# every repository. The plugins pull in current glibc and OpenSSL 3, whose files conflict with
# OpenSSL 1.1 in this older image, hence --replacefiles. 389ds stays on 2.2: 2.4 and later return
# noSuchObject instead of a referral for entries below a referral entry
# (https://github.com/389ds/389-ds-base/issues/8196).
run fedora389ds "${krb5[@]}" -e DS_DM_PASSWORD=admin 389ds/dirsrv:2.2 bash -c '
  rpm --import https://download.opensuse.org/tumbleweed/repo/oss/repodata/repomd.xml.key
  zypper --non-interactive install --no-recommends --replacefiles cyrus-sasl-crammd5 cyrus-sasl-digestmd5 cyrus-sasl-gssapi
  set -m
  /usr/lib/dirsrv/dscontainer -r &
  # The health check can pass while the instance setup still restarts the server, so retry the
  # backend creation until the suffix exists; wait_until below gives up after its deadline.
  until /usr/sbin/dsconf localhost backend suffix list 2>/dev/null | grep -qi "dc=example,dc=org"; do
    /usr/sbin/dsconf localhost backend create --suffix dc=example,dc=org --be-name example || sleep 5
  done
  fg'

# Waits until a command succeeds in a container, for up to 300 seconds.
wait_until() {
  local name="$1" deadline=$((SECONDS + 300)); shift
  until "$engine" exec "$network-$name" "$@" >/dev/null 2>&1; do
    if ((SECONDS >= deadline)); then
      printf 'start.sh: %s did not become ready; last log lines:\n' "$name" >&2
      "$engine" logs --tail 30 "$network-$name" >&2 || true  # best effort, the error is reported anyway
      exit 1
    fi
    sleep 5
  done
  printf '%s ready\n' "$name"
}

wait_until kerby bash -c 'exec 3<>/dev/tcp/127.0.0.1/60088'
wait_until openldap ldapsearch -x -H ldap://localhost -b '' -s base namingContexts
wait_until fedora389ds bash -c '/usr/sbin/dsconf localhost backend suffix list | grep -qi "dc=example,dc=org"'
