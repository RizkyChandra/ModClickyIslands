#!/usr/bin/env bash
set -euo pipefail

mod_dir=$(dirname -- "$(realpath -- "${BASH_SOURCE[0]}")")
game_dir=${CLICKY_DIR:-"$HOME/.local/share/Steam/steamapps/common/Clicky Islands"}
stats_only=false
if [[ ${1:-} == --stats-only ]]; then
    stats_only=true
    shift
fi
if [[ ! -r "$game_dir/Clicky Islands.pck" || ! -x "$game_dir/Clicky Islands.x86_64" ]]; then
    printf 'Could not find the Linux version of Clicky Islands in %s\n' "$game_dir" >&2
    exit 1
fi

write_override() {
    if ! "$stats_only"; then
        printf '[application]\nconfig/custom_user_dir_name="Karrot Games/Clicky Islands Mod"\n'
    fi
    printf '[autoload]\nClickyStats="*%s/click_stats.gd"\n' "$mod_dir"
    if ! "$stats_only"; then
        printf 'GodotSteam="*%s/local_profile.gd"\n' "$mod_dir"
        printf 'LeaderboardsManager="*%s/local_scores.gd"\n' "$mod_dir"
        printf 'IslandsMod="*%s/islands_mod.gd"\n' "$mod_dir"
    fi
}

# Normal Steam launches use the original pack, so Godot reads this file
# next to the executable. Never replace another mod's configuration.
override="$game_dir/override.cfg"
if [[ ${1:-} == --enable-steam || ${1:-} == --disable-steam ]]; then
    if "$stats_only" || [[ $# != 1 ]]; then
        printf 'Use --enable-steam or --disable-steam on its own.\n' >&2
        exit 2
    fi
    if [[ -e "$override" || -L "$override" ]]; then
        if [[ -L "$override" || ! -f "$override" ]] || ! cmp -s "$override" <(write_override); then
            printf 'A different configuration already exists. Left %s unchanged.\n' "$override" >&2
            exit 1
        fi
        if [[ $1 == --disable-steam ]]; then
            unlink -- "$override"
        fi
    fi
    if [[ $1 == --disable-steam ]]; then
        printf 'Steam will launch Clicky Islands without the mod.\n'
        exit 0
    fi
fi

scripts=(click_stats.gd)
if ! "$stats_only"; then
    scripts+=(islands_mod.gd island_tools.gd menu.gd resource_editor.gd save_picker.gd backups.gd local_profile.gd local_scores.gd)
fi
for script in "${scripts[@]}"; do
    if [[ ! -r "$mod_dir/$script" ]]; then
        printf 'Missing mod script at %s/%s\n' "$mod_dir" "$script" >&2
        exit 1
    fi
done
if [[ ${1:-} == --enable-steam ]]; then
    if [[ ! -e "$override" ]]; then
        (set -o noclobber; write_override > "$override")
    fi
    printf 'Steam will launch Clicky Islands with the mod enabled.\n'
    exit 0
fi
pack=$(realpath -- "$game_dir/Clicky Islands.pck")

# Steam can supply its own launch command (including the Steam Linux Runtime).
if [[ $# == 0 || $1 == -* ]]; then
    cd -- "$game_dir"
    set -- "$PWD/Clicky Islands.x86_64" "$@"
    export SteamAppId=4178790
fi

# Godot reads override.cfg next to the path passed to --main-pack.
# Keep both the temporary config and the symlink outside the installation.
mkdir -p -- "$HOME/.cache"
run_dir=$(mktemp -d "$HOME/.cache/clicky-stats.XXXXXXXX")
cleanup() {
    if [[ -L "$run_dir/Clicky Islands.pck" ]]; then
        unlink -- "$run_dir/Clicky Islands.pck"
    fi
    if [[ -f "$run_dir/override.cfg" ]]; then
        unlink -- "$run_dir/override.cfg"
    fi
    rmdir -- "$run_dir"
}
trap cleanup EXIT
ln -s -- "$pack" "$run_dir/Clicky Islands.pck"
write_override > "$run_dir/override.cfg"

"$@" --main-pack "$run_dir/Clicky Islands.pck"
