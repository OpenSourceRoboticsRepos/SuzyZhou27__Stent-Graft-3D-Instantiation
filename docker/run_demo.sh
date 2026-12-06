#!/bin/bash
# Default container command: headless evaluation of the upstream Demo.m pipeline.
set -o pipefail
mkdir -p /out
octave-cli --no-gui /opt/stent/docker/demo_eval.m 2>&1 | grep -v -E '^warning:|^ +(called from|PKG_ADD|load_packages|pkg at)'
