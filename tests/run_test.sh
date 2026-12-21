#!/usr/bin/env bash
set -euo pipefail
vut="${1??Version under test not passed to test}"
test_dir="${2:-$(mktemp -d)}"

: "${MISE_GITHUB_TOKEN:? var not defined for mise to use Github token}"

dir="${BASH_SOURCE[0]}"
source_dir=$(builtin cd "$(dirname "$dir")" >/dev/null && pwd)
plugin_dir="$(dirname "$source_dir")"
mkdir -p "$test_dir/workspace/app" "$test_dir/workspace/.west" "$test_dir/workspace/mise-tasks"
cp -R "$source_dir/workspace" "$test_dir"
export MISE_ENV_CACHE=0
export MISE_YES=1
export MISE_CONFIG_DIR="$test_dir/config"
export MISE_SYSTEM_CONFIG_DIR="$test_dir/system"
export MISE_GLOBAL_CONFIG_FILE="$test_dir/global.toml"
export MISE_DATA_DIR="$test_dir/data"
export MISE_CACHE_DIR="$test_dir/cache"
export MISE_STATE_DIR="$test_dir/state"
mise plugins link test-plugin "$plugin_dir"
toolchains=('arm')
[[ "$vut" == 'latest' ]] && toolchains+=('gnuarmemb')
tools=("west" "toolchains")

for name in "${tools[@]}"; do

	# Check if the variable is an indexed (-a) or associative (-A) array
	if [[ "$(declare -p "$name" 2>/dev/null)" =~ ^declare\ -[aA] ]]; then
		# Create a nameref to the variable
		declare -n ref="$name"
		tests=("${ref[@]/#/tests:}")
		slice=("${tests[@]:0:${#tests[@]}-1}")
		args=()
		for item in "${slice[@]}"; do
			args+=("$item" ":::")
		done
		args+=("${tests[-1]}")

		mise -E "$vut" \
			-C "$test_dir/workspace" \
			"${args[@]}"
	else
		mise -E "$vut" \
			-C "$test_dir/workspace" \
			"tests:${name}"
	fi

	# Unset the nameref attribute before the next loop iteration
	unset -n ref
done
