#!/usr/bin/env bash
# Commits nothing: waits for every CI job of HEAD and prints its failures.
sha=$(git rev-parse HEAD)
for _ in $(seq 1 19); do
  runs=$(gh api "repos/hvndal/Tyst/commits/$sha/check-runs" --jq '.check_runs[] | "\(.id) \(.status) \(.conclusion) \(.name)"')
  if [ -n "$runs" ] && ! grep -qv " completed " <<<"$runs"; then break; fi
  sleep 30
done
echo "$runs"
while read -r id _ _ name; do
  echo "== $name"
  gh api "repos/hvndal/Tyst/check-runs/$id/annotations?per_page=100" </dev/null \
    --jq '.[] | select(.title|test("^sheet")|not) | select(.annotation_level!="notice" or (.title|test("passed"))) | select(.message|length>0) | "[\(.annotation_level)] \(.title)\n\(.message)"' \
    | grep -v "Node.js 20" | cut -c1-240 | head -40
done <<<"$runs"
