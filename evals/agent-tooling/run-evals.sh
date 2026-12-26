#!/usr/bin/env bash
# Run the agent-tooling eval tasks with Claude Code against one checkout.
# Usage: evals/agent-tooling/run-evals.sh <checkout-dir> <out-dir> [repeats] [model]
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CHECKOUT="$1"; OUT="$2"; REPEATS="${3:-2}"; MODEL="${4:-sonnet}"
mkdir -p "$OUT"
tail -n +2 "$HERE/tasks.tsv" | while IFS=$'\t' read -r id prompt; do
  for n in $(seq 1 "$REPEATS"); do
    log="$OUT/$id-$n.jsonl"
    (cd "$CHECKOUT" && timeout 300 claude -p "$prompt" --model "$MODEL" --output-format stream-json --verbose \
      --allowedTools "Read" "Grep" "Glob" "Bash(ls:*)" "Bash(cat:*)" "Bash(git log:*)" "Bash(xcodebuild -list:*)" "Bash(xcslot commands:*)" \
      < /dev/null > "$log" 2>/dev/null) || true
    python3 -I "$HERE/score.py" "$id" "$log"
  done
done
