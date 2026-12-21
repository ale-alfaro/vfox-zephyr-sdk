# shellcheck shell=bash
# SOURCE ONLY
#
BOLD=$'\033[1m'
RESET=$'\033[0m'
title() {

	printf '%sTesting tool: %s with version %s\n%s' "$BOLD" "${1?}" "${2?}" "$RESET"
}
check_toolchain() {
	variant="${1?}"
	bdir="build_${variant/\//_}"
	twister_out="twister_out_${variant/\//_}"

	eval "$(mise env -s bash)"
	printf '%sTesting toolchain variant: %s\n%s' "$BOLD" "${variant:-zephyr}" "$RESET"
	if [[ "$variant" =~ ^zephyr ]]; then
		[[ -d "${ZEPHYR_SDK_INSTALL_DIR:?}" ]] || {
			echo "ZEPHYR_SDK_INSTALL_DIR does not exist"; exit 1
		}
	else
		toolchain_path_var="${variant^^}_TOOLCHAIN_PATH"
		[[ -d "${!toolchain_path_var:?}" ]] || {
			echo "$toolchain_path_var does not exist"; exit 1
		}

	fi

	ZEPHYR_TOOLCHAIN_VARIANT="${variant}" west build \
		-p -b reel_board \
		zephyr/samples/hello_world \
		-d "$bdir"
	ZEPHYR_TOOLCHAIN_VARIANT="${variant}" west twister \
		-vv --inline-logs -p reel_board \
		-T zephyr/samples/subsys/testsuite/pytest/shell \
		-T zephyr/samples/sysbuild/with_mcuboot \
		-s sample.pytest.shell \
		-O "$twister_out"
}

bin_name() {

	case "${1:?}" in
	arm) echo "arm-zephyr-eabi-gcc" ;;
	gnuarmemb) echo "arm-none-eabi-gcc" ;;
	*) echo "$1" ;;
	esac

}

smoke() {

	tool="${1:-${MISE_TASK_FILE##*/}}"
	vut="${MISE_ENV?}"
	title "$tool" "${vut}"
	mise ls-remote "test-plugin:${tool}"

	"$(bin_name "$tool")" --version
}
