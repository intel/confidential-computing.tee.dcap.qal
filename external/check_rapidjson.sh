#!/usr/bin/env bash
#
# Copyright(c) 2026 Intel Corporation
#
# SPDX-License-Identifier: BSD-3-Clause
#
# Verifies a RapidJSON copy against the manifest of the copy vendored here.
# QAL carries RapidJSON verbatim from the DCAP QVL tree, whose copy is not a
# clean upstream snapshot; run this from DCAP CI against QVL to catch drift
# that would silently change generated code (and the enclave measurement).
#
# Usage: check_rapidjson.sh [<rapidjson-root>]   (default: the vendored copy)

set -u
here="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
manifest="$here/rapidjson.sha256"
target="${1:-$here/rapidjson}"

if [ ! -f "$manifest" ]; then
    echo "missing manifest: $manifest" >&2
    exit 2
fi
if [ ! -d "$target" ]; then
    echo "missing RapidJSON copy: $target" >&2
    exit 2
fi

if ( cd "$target" && sha256sum -c --quiet "$manifest" ); then
    echo "RapidJSON matches the vendored copy."
    exit 0
fi

echo "RapidJSON DRIFT: $target differs from the copy vendored in QAL." >&2
echo "Re-sync both trees deliberately - a mismatch changes generated code." >&2
exit 1
