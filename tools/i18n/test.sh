#!/usr/bin/env bash
# Licensed to the Apache Software Foundation (ASF) under one or more contributor license
# agreements. See the NOTICE file distributed with this work for additional information.
#
# Tests tools/i18n/CheckMessages.java against the fixtures in tools/i18n/testdata.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
check=(java "$here/CheckMessages.java")
failed=0

good_out="$("${check[@]}" "$here/testdata/good")" && good_rc=0 || good_rc=$?
if [[ $good_rc -ne 0 || -n "$good_out" ]]; then
  echo "FAIL good: exit $good_rc, output:"
  echo "$good_out"
  failed=1
fi

bad_out="$("${check[@]}" "$here/testdata/bad")" && bad_rc=0 || bad_rc=$?
if [[ $bad_rc -ne 1 ]]; then
  echo "FAIL bad: expected exit 1, got $bad_rc"
  failed=1
fi
if ! diff -u "$here/testdata/bad.expected" <(printf '%s\n' "$bad_out"); then
  echo "FAIL bad: output differs from testdata/bad.expected"
  failed=1
fi

if [[ $failed -eq 0 ]]; then
  echo "PASS"
fi
exit "$failed"
