#!/usr/bin/env bash
set -eu
dir="${BASH_SOURCE[0]}"
source_dir=$(builtin cd "$(dirname "$dir")" >/dev/null && pwd)
versions=('latest' 'lts')
echo "Versions under test: ${versions[*]}"
for vut in "${versions[@]}"; do
	(
		test_dir="$(mktemp -d)"
		trap 'rm -rf "$test_dir"' EXIT
		"$source_dir/run_test.sh" "$vut" "$test_dir"
	)
done
