#!/usr/bin/env sh
# Run from any directory with a Godot 4.7 executable in PATH (or set GODOT).
set -eu
project_dir=$(CDPATH='' cd -- "$(dirname -- "$0")/../.." && pwd)
profile=$(mktemp -d)
trap 'rm -rf "$profile"' EXIT
export XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config" XDG_CACHE_HOME="$profile/cache"
export VEILFALL_FLOW_TMP="$XDG_DATA_HOME"
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
godot_cmd=${GODOT:-godot}
run_checked() {
	if ! "$godot_cmd" --headless --path "$project_dir" "$@" > "$profile/godot.log" 2>&1; then
		cat "$profile/godot.log"
		return 1
	fi
	cat "$profile/godot.log"
	if grep -Eq '^(SCRIPT ERROR|ERROR):' "$profile/godot.log"; then
		return 1
	fi
}
run_checked --editor --import
for phase in play continue recruited surveyed approach checkpoint scout_retry scout_cleared gatehouse tavern after_tavern briefing reported forest trace forest_return cave_trail cave_tutorial_quit cave_fight cave_cell cave_return ledger greyhaven_return chapter_complete crypt_trail crypt_west crypt_east crypt_open captain captain_orders captain_orders_continue crypt_return approach_return back bond_reload cave_legacy cave_respawn cave_rescue cave_rescue_reload cave_legacy_capture save_interrupted save_primary_continue save_backup_continue save_unreadable save_numeric_fallback reward_settlement reward_continue reward_retry potion_quit potion_retry potion_continue no_grind_route solo_route battle_keys battle_grab_hints battle_grab_choices battle_restore level_earned level_continue capture_result_quit capture_result_resume freya_drink freya_absent cave_retreat; do
	run_checked --scene res://tests/manual/greyhaven_flow_smoke_test.tscn -- "$phase"
done

# Keep economy checks in the same disposable profile.
run_checked --scene res://tests/manual/shop_sell_smoke_test.tscn

# Battle mechanics mutate inventory and set RNG seeds. Run independently of
# the multi-restart flow so neither suite can depend on the other's saves.
(
	export XDG_DATA_HOME="$profile/battle/data" XDG_CONFIG_HOME="$profile/battle/config" XDG_CACHE_HOME="$profile/battle/cache"
	unset VEILFALL_FLOW_TMP
	mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
	run_checked --scene res://tests/manual/greyhaven_battle_smoke_test.tscn
)
