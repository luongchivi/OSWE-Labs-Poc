#!/usr/bin/env bash
# Backward-compatible helper; the real implementation lives in lab_run.sh.
exec "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/lab_run.sh" logs
