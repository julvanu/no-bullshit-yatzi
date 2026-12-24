#!/usr/bin/env bash
# pre-push hook (installed by `pre-commit install`): refuse pushes to main.
# Changes reach main only through a merged pull request (docs/DEV_WORKFLOW.md).
set -euo pipefail

case "${PRE_COMMIT_REMOTE_BRANCH:-}" in
  refs/heads/main | main)
    echo "Refusing to push to main. Push a feature branch and open a pull request" >&2
    echo "(docs/DEV_WORKFLOW.md)." >&2
    exit 1
    ;;
esac
