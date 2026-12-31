#!/usr/bin/env bash
# EX-100 submit wrapper. There is NO executable broadcast for this NO-GO finding:
# verifyRollup is onlyProver and the authorized prover/validator service is offline.
# This wrapper delegates to run.sh --broadcast, which refuses unless explicit acknowledgement
# env vars are set and then still aborts without sending any transaction.
set -euo pipefail
cd "$(dirname "$0")"
exec ./run.sh --broadcast "$@"
