#!/usr/bin/env bash
# Commits nothing: waits for the CI run of HEAD and prints its failures.
sha=$(git rev-parse HEAD)
for _ in $(seq 1 19); do
  r=$(gh api "repos/hvndal/Tyst/commits/$sha/check-runs" --jq '.check_runs[0] | "\(.status) \(.conclusion) \(.id)"')
  case "$r" in completed*) break;; esac
  sleep 30
done
echo "$r"
gh api "repos/hvndal/Tyst/check-runs/${r##* }/annotations?per_page=100" \
  --jq '.[] | select(.title|test("^sheet")|not) | select(.annotation_level!="notice" or (.title|test("passed"))) | "[\(.annotation_level)] \(.title)\n\(.message)"' \
  | grep -v "Node.js 20" | cut -c1-240 | head -60
