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

# Removes the test lab containers and network that start.sh created. Safe to run twice.
set -euo pipefail

engine="${CONTAINER_ENGINE:-docker}"
network=studio-testlab

for name in kerby openldap fedora389ds; do
  if "$engine" container inspect "$network-$name" >/dev/null 2>&1; then
    "$engine" rm -f "$network-$name" >/dev/null
  fi
done
if "$engine" network inspect "$network" >/dev/null 2>&1; then
  "$engine" network rm "$network" >/dev/null
fi
