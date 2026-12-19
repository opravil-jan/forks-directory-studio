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

# Build image for the tests: Maven, a JDK, and GTK, Xvfb and a window manager for the SWTBot UI
# tests. Without a window manager no shell is active after a dialog closes and UI tests fail.
# The GSSAPI tests call /usr/bin/kinit from krb5-user.
#
#   docker build --build-arg JDK=17 -t directory-studio-build:jdk-17 tools/testlab/build-image
#
# JDK is the Temurin feature release: 11, 17 or 21.
ARG JDK=21
FROM maven:3.9.16-eclipse-temurin-${JDK}-noble

RUN apt-get -q update \
  && DEBIAN_FRONTEND=noninteractive apt-get -q install -y --no-install-recommends \
       libgtk-3-0t64 libxtst6 xvfb xauth metacity dbus dbus-x11 fonts-dejavu-core krb5-user libnss-wrapper \
  && rm -rf /var/lib/apt/lists/*

# The Maven image's entrypoint copies settings into $HOME/.m2. CI runs the container under the
# agent's uid, which has no home directory here, so the entrypoint is not used.
ENTRYPOINT []
CMD ["bash"]
