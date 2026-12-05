#!/usr/bin/env bash
# Fails if the generators no longer reproduce the level files byte for byte.
# Levels in the packs the generators write (gates/, power/, memory/, relay/,
# mill/ today) are generated: edit the generator (tools/levelgen/*.py), run
# it, and commit both.
set -eu
cd "$(dirname "$0")/../.."
tmp=$(mktemp -d)
trap 'rm -rf "${tmp:?}"' EXIT
status=0
for gen in tools/levelgen/mk*.py; do
	LEVELS_OUT="$tmp" python3 "$gen" >/dev/null
done
for f in $(cd "$tmp" && find . -name '*.json' | sort); do
	if ! cmp -s "$tmp/$f" "levels/$f"; then
		echo "LEVELGEN DRIFT: levels/${f#./} differs from its generator"
		status=1
	fi
done
# every pack a generator writes: a level file there needs a generator
for d in $(cd "$tmp" && find . -mindepth 1 -maxdepth 1 -type d | sed 's|^\./||' | sort); do
	[ -d "levels/$d" ] || continue
	for f in levels/$d/*.json; do
		[ -f "$tmp/${f#levels/}" ] || { echo "LEVELGEN DRIFT: $f has no generator"; status=1; }
	done
done
[ $status -eq 0 ] && echo "LEVELGEN OK: generators match the level files"
exit $status
