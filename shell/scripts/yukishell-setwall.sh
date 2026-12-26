#!/bin/sh
# yukishell-setwall.sh <file>            the wallpaper for every monitor (a picture, or a video played by mpvpaper)
#   --restore                            play the saved video again (login, a monitor plugged in)
#   --prepare <video> | --prepare-all <video>...   only build the cached copies
#   --stop-video                         stop the every-monitor video (monitors with their own wallpaper keep theirs)
#   --every <picture> [awww options]     draw a picture on every monitor that has no wallpaper of its own
#   --keep <picture>                     keep a copy of it; when it is gone, print the copy's path
# A wallpaper for ONE monitor, on top of the every-monitor one (the picker's Left / Right):
#   --output <OUTPUT> <file>             set it (prints the still image)
#   --outputs-clear                      drop them all (the caller then sets the every-monitor wallpaper)
#   --outputs-restore                    put them back (login, after the every-monitor wallpaper changed, a monitor plugged in)
#   --outputs-list                       "<OUTPUT>\t<still image>\t<file>" per monitor that has its own (for the glass)
state="$HOME/.config/hypr-yukishell/yukishell/wallpaper-video"
wodir="$HOME/.config/hypr-yukishell/yukishell/wall-out"   # <OUTPUT> = its file, <OUTPUT>.still = its picture or video frame
cache="$HOME/.cache/yukishell"
kept="${XDG_STATE_HOME:-$HOME/.local/state}/hypr-yukishell/wallpaper"
mkdir -p "$HOME/.config/hypr-yukishell/yukishell" "$cache/frames" "$cache/anim"

igpu=""
for n in /dev/dri/renderD*; do
    [ "$(basename "$(readlink -f "/sys/class/drm/$(basename "$n")/device/driver")")" = i915 ] && { igpu="$n"; break; }
    [ "$(basename "$(readlink -f "/sys/class/drm/$(basename "$n")/device/driver")")" = xe ] && { igpu="$n"; break; }
done
# An Intel iGPU decodes (VA-API), so a hybrid laptop's dGPU can sleep. Without one, VA-API alone fails on NVIDIA unless
# nvidia-vaapi-driver is there, and mpv silently decodes on the CPU: try NVDEC first (lighter than that driver too), then VA-API (AMD)
if [ -n "$igpu" ]; then hwdec="hwdec=vaapi vaapi-device=$igpu"; else hwdec="hwdec=nvdec,vaapi"; fi
MPV_OPTS="no-audio load-scripts=no loop-file=inf profile=fast panscan=1.0 $hwdec vd-lavc-threads=2 framedrop=vo video-sync=display-resample interpolation=yes tscale=oversample"

is_video() { case "$(printf %s "$1" | tr 'A-Z' 'a-z')" in *.mp4|*.webm|*.mkv|*.mov|*.m4v) return 0 ;; esac; return 1; }
key_of() { printf '%s:%s' "$1" "$(stat -c %Y "$1" 2>/dev/null)" | md5sum | cut -c1-16; }

# A copy of a video (the same file in two wallpaper folders) reuses the other's encodes: the cache is keyed by path, so
# each copy was encoded again from scratch (minutes at full CPU after adding a folder)
content_id() { printf '%s-%s' "$(stat -c %s "$1" 2>/dev/null)" "$(head -c 65536 "$1" 2>/dev/null | md5sum | cut -c1-16)"; }
link_outputs() {
    for f in "$cache"/frames/"$1"* "$cache"/thumbs/"$1"* "$cache"/anim/"$1"* "$cache"/glass/"$1"*; do
        case "$f" in *.lock|*.part.*) continue ;; esac
        [ -s "$f" ] || continue
        n="${f%/*}/$2${f##*/$1}"
        [ -e "$n" ] || ln "$f" "$n" 2>/dev/null || cp "$f" "$n"
    done
}
share_copy() {
    mkdir -p "$cache/ids"; id=$(content_id "$1"); src=$(cat "$cache/ids/$id" 2>/dev/null)
    if [ -z "$src" ] || [ "$src" = "$1" ] || [ ! -f "$src" ] || [ "$(content_id "$src")" != "$id" ]; then
        printf '%s' "$1" > "$cache/ids/$id"; return 0
    fi
    link_outputs "$(key_of "$src")" "$(key_of "$1")"
    link_outputs "$(proxy_key "$src")" "$(proxy_key "$1")"
    link_outputs "$(key_of "$(anim_path "$src")")" "$(key_of "$(anim_path "$1")")"
}

valid_video() { [ -s "$1" ] && [ "$(ffprobe -v error -select_streams v:0 -show_entries stream=codec_type -of csv=p=0 "$1" 2>/dev/null | head -n1)" = video ]; }
with_lock() {
    l="$1"; shift
    if command -v flock >/dev/null 2>&1; then ( flock 8; "$@" ) 8>"$l"; else "$@"; fi
}

frame_for() {
    out="$cache/frames/$(key_of "$1").png"
    if [ ! -s "$out" ]; then
        tmp="$out.$$.part.png"
        { ffmpeg -loglevel error -y -ss 1 -i "$1" -frames:v 1 "$tmp" </dev/null \
            || ffmpeg -loglevel error -y -i "$1" -frames:v 1 "$tmp" </dev/null; } && mv -f "$tmp" "$out" || rm -f "$tmp"
    fi
    printf '%s' "$out"
}

preview_for() {
    k=$(key_of "$1"); mkdir -p "$cache/thumbs"
    t="$cache/thumbs/$k.jpg"; w="$cache/thumbs/$k.webp"
    if [ ! -s "$t" ]; then
        ffmpeg -loglevel error -y -ss 1 -i "$1" -frames:v 1 -vf "scale=480:-2" "$t.$$.part.jpg" </dev/null && mv -f "$t.$$.part.jpg" "$t" || rm -f "$t.$$.part.jpg"
    fi
    if [ ! -s "$w" ]; then
        nice -n 15 ffmpeg -loglevel error -y -t 4 -i "$1" -an -vf "fps=12,scale=360:-2:flags=lanczos" \
            -c:v libwebp_anim -lossless 0 -q:v 60 -loop 0 "$w.$$.part.webp" </dev/null && mv -f "$w.$$.part.webp" "$w" || rm -f "$w.$$.part.webp"
    fi
}

build_glass() {
    [ -s "$2" ] && return 0
    tmp="$2.$$.part.webp"
    nice -n 15 ionice -c3 ffmpeg -loglevel error -y -i "$1" -an -vf "fps=15,scale=480:-2:flags=bilinear" \
        -c:v libwebp_anim -lossless 0 -q:v 45 -compression_level 3 -loop 0 "$tmp" </dev/null && mv -f "$tmp" "$2" || rm -f "$tmp"
}
glass_for() {
    k=$(key_of "$1"); g="$cache/anim/$k-glass.webp"
    with_lock "$g.lock" build_glass "$1" "$g"
    printf '%s' "$g"
}

proxy_key() { printf '%s:%s:%s:%s' "$1" "$(stat -c %Y "$1" 2>/dev/null)" 720 60 | md5sum | cut -c1-16; }   # YukiBar builds the same key
proxy_for() {
    d="$cache/glass"; mkdir -p "$d"
    k=$(proxy_key "$1")
    o="$d/$k.mp4"; [ -s "$o" ] && return 0
    t="$d/$k.$$.part.mp4"
    nice -n 15 ionice -c3 ffmpeg -loglevel error -y -threads 2 -i "$1" -an -sn -dn -vf "scale='min(720,iw)':-2" -fpsmax 60 -c:v libx264 -preset veryfast \
        -threads 2 -crf 30 -pix_fmt yuv420p -g 60 -movflags +faststart -f mp4 "$t" </dev/null && mv -f "$t" "$o" || rm -f "$t"
}

target_width() {
    w=$(hyprctl -j monitors 2>/dev/null | jq '[.[] | (.width / .scale)] | max | floor' 2>/dev/null)
    case "$w" in ''|null|*[!0-9]*) w=1920 ;; esac
    [ "$w" -lt 1280 ] && w=1280
    printf '%s' "$w"
}

build_anim() {
    valid_video "$2" && return 0
    rm -f "$2"
    tmp="$2.$$.part.mp4"
    nice -n 15 ionice -c3 ffmpeg -loglevel error -y -threads 2 -i "$1" -an \
        -vf "scale='min($3,iw)':-2:flags=lanczos" -fpsmax 60 \
        -c:v libx264 -threads 2 -preset faster -crf 21 -pix_fmt yuv420p -g 60 -movflags +faststart "$tmp" </dev/null \
        && valid_video "$tmp" && mv -f "$tmp" "$2" || rm -f "$tmp"
}
anim_path() { printf '%s' "$cache/anim/$(key_of "$1")-$(target_width)-f60.mp4"; }
anim_for() {
    tw=$(target_width)
    out=$(anim_path "$1")
    valid_video "$out" || with_lock "$out.lock" build_anim "$1" "$out" "$tw"
    valid_video "$out" || { printf '%s' "$1"; return; }
    printf '%s' "$out"
}

awww_ready() {
    awww query >/dev/null 2>&1 && return 0
    pgrep -x awww-daemon >/dev/null || { setsid awww-daemon >/dev/null 2>&1 & }
    for i in 1 2 3 4 5 6 7 8 9 10; do awww query >/dev/null 2>&1 && return 0; sleep 0.3; done
    return 1
}

supfile="$cache/wallsup.pid"
# sh has no local variables: the helpers below use _names, so they never overwrite the caller's $f, $o or $p
player_out() { tr '\0' '\n' 2>/dev/null < "/proc/$1/cmdline" | sed -n 's|.*/yukishell-mpv-\(.*\)\.sock$|\1|p' | head -n1; }
all_players() { for _p in $(pgrep -x mpvpaper); do _o=$(player_out "$_p"); [ -n "$_o" ] && [ -e "$wodir/$_o" ] && continue; echo "$_p"; done; }
players_on() { for _p in $(pgrep -x mpvpaper); do [ "$(player_out "$_p")" = "$1" ] && echo "$_p"; done; }
kill_pids() {   # "$@" = the function that lists them
    _k=$("$@"); [ -n "$_k" ] || return 0
    kill -CONT $_k 2>/dev/null; kill -TERM $_k 2>/dev/null
    for _i in 1 2 3 4 5; do [ -n "$("$@")" ] || return 0; sleep 0.1; done
    _k=$("$@"); [ -n "$_k" ] && kill -KILL $_k 2>/dev/null
    return 0
}
stop_video() {
    if [ -f "$supfile" ]; then
        while read -r g; do
            [ -n "$g" ] && tr '\0' ' ' 2>/dev/null < "/proc/$g/cmdline" | grep -q ' wallsup ' && kill -TERM -- "-$g" 2>/dev/null
        done < "$supfile"
        rm -f "$supfile"
    fi
    kill_pids all_players
}

video_running() {
    [ "$(cat "$state" 2>/dev/null)" = "$1" ] && [ -f "$supfile" ] || return 1
    for o in $(hyprctl -j monitors 2>/dev/null | jq -r '.[].name' 2>/dev/null); do   # a monitor plugged in later has no player yet
        [ -e "$wodir/$o" ] && continue
        [ -S "${XDG_RUNTIME_DIR:-/tmp}/yukishell-mpv-$o.sock" ] || return 1
    done
    while read -r g; do
        [ -n "$g" ] && tr '\0' ' ' 2>/dev/null < "/proc/$g/cmdline" | grep -q ' wallsup ' && pgrep -x mpvpaper >/dev/null && return 0
    done < "$supfile"
    return 1
}

start_video() {
    src="$1"; play="$2"
    valid_video "$play" || play="$src"
    stop_video
    printf '%s\n' "$play" > "$HOME/.config/hypr-yukishell/yukishell/wallpaper-video-play"
    outs=$(hyprctl -j monitors 2>/dev/null | jq -r '.[].name' 2>/dev/null); [ -n "$outs" ] || outs=ALL
    run="${XDG_RUNTIME_DIR:-/tmp}"
    setsid sh -c '
        echo $$ >> "$5"
        src="$1"; play="$2"; state="$3"; opts="$4"; run="$6"; pausebin="$7"; shift 7
        playfile="$HOME/.config/hypr-yukishell/yukishell/wallpaper-video-play"
        for out in "$@"; do
            (
                fails=0; own="$HOME/.config/hypr-yukishell/yukishell/wall-out/$out"
                while [ "$(cat "$state" 2>/dev/null)" = "$src" ] && [ "$fails" -lt 5 ] && [ ! -e "$own" ]; do
                    t=$(date +%s)
                    rm -f "$run/yukishell-mpv-$out.sock"      # a stale socket (player was killed) would fool the wait below
                    # a fresh player starts playing, but the shell only sends "pause" when ITS state changes: if the desktop is already
                    # covered, tell the new player as soon as its socket exists (the shell lists the covered outputs in this file)
                    (
                        n=0; while [ ! -S "$run/yukishell-mpv-$out.sock" ] && [ "$n" -lt 40 ]; do n=$((n + 1)); sleep 0.25; done
                        grep -qx "$out" "$run/yukishell-wallpaused" 2>/dev/null && "$pausebin" "$out" pause
                    ) >/dev/null 2>&1 </dev/null &
                    hz=$(hyprctl -j monitors 2>/dev/null | jq -r --arg o "$out" ".[] | select(.name == \$o) | .refreshRate" 2>/dev/null | head -n1)
                    case "$hz" in [0-9]*) hzopt=" display-fps-override=$hz" ;; *) hzopt="" ;; esac
                    # a restart plays the file the wallpaper switched to last (the optimized copy, once swap_video moved to it)
                    p=$(cat "$playfile" 2>/dev/null); [ -s "$p" ] || p="$play"
                    mpvpaper -o "$opts$hzopt input-ipc-server=$run/yukishell-mpv-$out.sock" "$out" "$p" >/dev/null 2>&1 </dev/null
                    [ "$(cat "$state" 2>/dev/null)" = "$src" ] || exit 0
                    [ -e "$own" ] && exit 0
                    [ $(( $(date +%s) - t )) -lt 10 ] && fails=$((fails + 1)) || fails=0
                    sleep 1
                done
            ) &
        done
        wait
    ' wallsup "$src" "$play" "$state" "$MPV_OPTS" "$supfile" "$run" "$(dirname "$(readlink -f "$0")")/yukishell-wallpause.sh" $outs >/dev/null 2>&1 </dev/null 8>&- &
}
swap_video() {   # $1 file; $2 = only that monitor's own player
    if [ -n "$2" ]; then printf '%s\n' "$1" > "$wodir/$2.play"; else printf '%s\n' "$1" > "$HOME/.config/hypr-yukishell/yukishell/wallpaper-video-play"; fi
    command -v python3 >/dev/null 2>&1 || return 0
    for sock in "${XDG_RUNTIME_DIR:-/tmp}"/yukishell-mpv-*.sock; do
        [ -S "$sock" ] || continue
        _o=${sock##*/yukishell-mpv-}; _o=${_o%.sock}
        if [ -n "$2" ]; then [ "$_o" = "$2" ] || continue; else [ -e "$wodir/$_o" ] && continue; fi
        python3 -I - "$sock" "$1" <<'PY' >/dev/null 2>&1
import json, socket, sys
s = socket.socket(socket.AF_UNIX)
s.settimeout(1)
buf = b""
def ask(cmd, rid):
    global buf
    s.sendall((json.dumps({"command": cmd, "request_id": rid}) + "\n").encode())
    while True:                                  # mpv also writes events on the socket: wait for our own answer
        while b"\n" not in buf:
            buf += s.recv(4096)
        line, buf = buf.split(b"\n", 1)
        try:
            o = json.loads(line)
        except ValueError:
            continue
        if o.get("request_id") == rid:
            return o.get("data")
try:
    s.connect(sys.argv[1])
    pos = ask(["get_property", "time-pos"], 1) or 0
    paused = ask(["get_property", "pause"], 2) is True
    ask(["loadfile", sys.argv[2], "replace", -1, "start=%.3f,pause=%s" % (pos, "yes" if paused else "no")], 3)
except (OSError, ValueError):
    pass
PY
    done
}

change_video() { with_lock "$cache/wallpaper-start.lock" "$@"; }

# The glass, the lock screen and the next login open the picture again, so one that was moved or deleted has to live on
keep() {        # $1 picture, $2 = the monitor it is for: prints the copy to use when the picture is gone
    _kd="$kept/${2:-all}"; _k="$_kd/${1##*/}"
    if [ "$1" = "$_k" ] || is_video "$1"; then return 0; fi
    [ -f "$1" ] || { [ -f "$_k" ] && printf '%s\n' "$_k"; return 0; }
    cmp -s -- "$1" "$_k" && return 0
    mkdir -p "$_kd" && cp --reflink=auto -- "$1" "$_kd/.new" && mv -f -- "$_kd/.new" "$_k" || { rm -f -- "$_kd/.new"; return 0; }
    ls -1t "$_kd" | tail -n +3 | while IFS= read -r _o; do rm -f -- "${_kd:?}/${_o:?}"; done     # two: a light and dark pair
}

# ── one monitor's own wallpaper ──
out_list() { for _p in "$wodir"/*; do [ -f "$_p" ] || continue; case "$_p" in *.still|*.play) continue ;; esac; basename "$_p"; done; }
out_connected() { hyprctl -j monitors 2>/dev/null | jq -e --arg o "$1" 'any(.[]; .name == $o)' >/dev/null; }
out_alive() {
    _g=$(cat "$cache/wallsup-$1.pid" 2>/dev/null); case "$_g" in ""|*[!0-9]*) return 1 ;; esac
    tr '\0' ' ' 2>/dev/null < "/proc/$_g/cmdline" | grep -q ' wallsup-out '
}
out_stop() {    # its supervisor, then its player
    out_alive "$1" && kill -TERM -- "-$(cat "$cache/wallsup-$1.pid")" 2>/dev/null
    rm -f -- "${cache:?}/wallsup-${1:?}.pid"
    kill_pids players_on "$1"
    rm -f -- "${XDG_RUNTIME_DIR:-/tmp}/yukishell-mpv-${1:?}.sock"   # a stale socket would make the every-monitor video look running there
}
out_start() {   # $1 output, $2 file, $3 file to play: a player that comes back if it dies, while $2 is that monitor's wallpaper
    printf '%s\n' "$3" > "$wodir/$1.play"
    setsid sh -c '
        echo $$ > "$1"; own="$2"; src="$3"; opts="$4"; run="$5"; out="$6"; pausebin="$7"; fails=0
        while [ "$(cat "$own" 2>/dev/null)" = "$src" ] && [ "$fails" -lt 5 ]; do
            t=$(date +%s)
            rm -f -- "${run:?}/yukishell-mpv-${out:?}.sock"
            (
                n=0; while [ ! -S "$run/yukishell-mpv-$out.sock" ] && [ "$n" -lt 40 ]; do n=$((n + 1)); sleep 0.25; done
                grep -qx "$out" "$run/yukishell-wallpaused" 2>/dev/null && "$pausebin" "$out" pause
            ) >/dev/null 2>&1 </dev/null &
            hz=$(hyprctl -j monitors 2>/dev/null | jq -r --arg o "$out" ".[] | select(.name == \$o) | .refreshRate" 2>/dev/null | head -n1)
            case "$hz" in [0-9]*) hzopt=" display-fps-override=$hz" ;; *) hzopt="" ;; esac
            p=$(cat "$own.play" 2>/dev/null); [ -s "$p" ] || p="$src"
            mpvpaper -o "$opts$hzopt input-ipc-server=$run/yukishell-mpv-$out.sock" "$out" "$p" >/dev/null 2>&1 </dev/null
            [ "$(cat "$own" 2>/dev/null)" = "$src" ] || exit 0
            [ $(( $(date +%s) - t )) -lt 10 ] && fails=$((fails + 1)) || fails=0
            sleep 1
        done
    ' wallsup-out "$cache/wallsup-$1.pid" "$wodir/$1" "$2" "$MPV_OPTS" "${XDG_RUNTIME_DIR:-/tmp}" "$1" "$(dirname "$(readlink -f "$0")")/yukishell-wallpause.sh" >/dev/null 2>&1 </dev/null 8>&- &
}
out_video() {   # $1 output, $2 video: play it now (the optimized copy once it exists)
    [ "$(cat "$wodir/$1" 2>/dev/null)" = "$2" ] || return 0      # another wallpaper was picked meanwhile
    out_stop "$1"
    _c=$(anim_path "$2"); if valid_video "$_c"; then out_start "$1" "$2" "$_c"; else out_start "$1" "$2" "$2"; fi
}
out_apply() {   # $1 output, $2 file, $3 = restore: a video that is still playing stays as it is
    _ao="$1"; _af="$2"
    if is_video "$_af"; then
        share_copy "$_af"
        _as=$(frame_for "$_af")
        printf '%s\n' "$_as" > "$wodir/$_ao.still"
        awww_ready && [ -s "$_as" ] && awww img -o "$_ao" "$_as" --transition-type grow --transition-duration 0.8 >/dev/null 2>&1
        printf '%s\n' "$_as"
        [ "$3" = restore ] && out_alive "$_ao" && [ -n "$(players_on "$_ao")" ] && return 0
        (
            change_video out_video "$_ao" "$_af"
            _ac=$(anim_path "$_af"); valid_video "$_ac" && exit 0
            _ac=$(anim_for "$_af")
            [ "$(cat "$wodir/$_ao" 2>/dev/null)" = "$_af" ] && [ "$_ac" != "$_af" ] && change_video swap_video "$_ac" "$_ao"
        ) >/dev/null 2>&1 </dev/null &
    else
        change_video out_stop "$_ao"
        rm -f -- "${wodir:?}/${_ao:?}.play"
        printf '%s\n' "$_af" > "$wodir/$_ao.still"
        awww_ready && awww img -o "$_ao" "$_af" --transition-type grow --transition-duration 0.9 >/dev/null 2>&1
        printf '%s\n' "$_af"
    fi
}
awww_every() {  # $1 picture, then awww options: every monitor without a wallpaper of its own that isn't showing it already
    _f="$1"; shift
    _q=$(awww query 2>/dev/null)
    [ -n "$_q" ] || { awww img "$_f" "$@"; return; }        # lines look like ": HDMI-A-1: 1920x1080, ... image: <path>"
    _l=$(printf '%s\n' "$_q" | while IFS= read -r _r; do
            _o=${_r#: }; _o=${_o%%:*}; [ -n "$_o" ] || continue
            [ -e "$wodir/$_o" ] && continue
            [ "${_r##*image: }" = "$_f" ] && continue
            printf '%s,' "$_o"
        done)
    [ -n "$_l" ] || return 0
    awww img -o "${_l%,}" "$_f" "$@"
}

case "$1" in
    --output)
        o="$2"; f="$3"
        [ -f "$f" ] || { echo "no such file: $f" >&2; exit 1; }
        case "$o" in ""|*/*|.*) echo "bad monitor name: $o" >&2; exit 1 ;; esac
        out_connected "$o" || { echo "no such monitor: $o" >&2; exit 1; }
        mkdir -p "$wodir"
        printf '%s\n' "$f" > "$wodir/$o"      # first, so the every-monitor player stands down there
        keep "$f" "$o"
        out_apply "$o" "$f"; exit 0 ;;
    --outputs-clear)
        for o in $(out_list); do rm -f -- "${wodir:?}/${o:?}" "${wodir:?}/${o:?}.still" "${wodir:?}/${o:?}.play"; rm -rf -- "${kept:?}/${o:?}"; change_video out_stop "$o"; done
        exit 0 ;;
    --outputs-restore)
        for o in $(out_list); do
            f=$(cat "$wodir/$o"); g=$(keep "$f" "$o"); [ -n "$g" ] && { f="$g"; printf '%s\n' "$f" > "$wodir/$o"; }
            [ -f "$f" ] || continue
            out_connected "$o" && out_apply "$o" "$f" restore >/dev/null
        done
        exit 0 ;;
    --outputs-list)
        for o in $(out_list); do printf '%s\t%s\t%s\n' "$o" "$(cat "$wodir/$o.still" 2>/dev/null)" "$(cat "$wodir/$o")"; done; exit 0 ;;
    --keep) keep "$2"; exit 0 ;;
    --every)
        shift; awww_ready && awww_every "$@"; exit $? ;;
    --stop-video)
        rm -f -- "$state" "$HOME/.config/hypr-yukishell/yukishell/wallpaper-video-play" "$HOME/.config/hypr-yukishell/yukishell/wallpaper-video-glass"
        change_video stop_video; exit 0 ;;
esac

case "$1" in
    --prepare-all)
        shift
        exec 7>"$cache/prepare.lock"
        command -v flock >/dev/null 2>&1 && { flock -n 7 || exit 0; }
        for v do [ -f "$v" ] && is_video "$v" && { share_copy "$v"; preview_for "$v"; }; done
        for v do
            [ -f "$v" ] && is_video "$v" || continue
            frame_for "$v" >/dev/null; anim_for "$v" >/dev/null; proxy_for "$v"
        done
        exit 0 ;;
    --prepare) [ -f "$2" ] && is_video "$2" && { share_copy "$2"; preview_for "$2"; frame_for "$2" >/dev/null; a=$(anim_for "$2"); glass_for "$a" >/dev/null; }; exit 0 ;;
    --restore)
        [ -f "$state" ] || exit 0
        f=$(cat "$state")
        [ -f "$f" ] || { rm -f "$state"; exit 0; } ;;
    *) f="$1" ;;
esac
[ -f "$f" ] || { echo "no such file: $f" >&2; exit 1; }

if is_video "$f"; then
    share_copy "$f"
    still=$(frame_for "$f")
    if video_running "$f"; then printf '%s\n' "$still"; exit 0; fi
    printf '%s\n' "$f" > "$state"
    put_still() {
        if awww_ready && [ -s "$still" ] && ! { [ "$1" = --restore ] && awww query 2>/dev/null | grep -qF -- "$still"; }; then
            awww_every "$still" --transition-type grow --transition-duration 0.8 >/dev/null 2>&1
        fi
    }
    if [ "$1" = --restore ]; then put_still --restore >/dev/null 2>&1 </dev/null & else put_still; fi
    printf '%s\n' "$still"
    (
        copy=$(anim_path "$f")
        if valid_video "$copy"; then play="$copy"; else play="$f"; fi
        [ "$(cat "$state" 2>/dev/null)" = "$f" ] || exit 0
        change_video start_video "$f" "$play"
        if [ "$play" = "$f" ]; then
            play=$(anim_for "$f")
            [ "$(cat "$state" 2>/dev/null)" = "$f" ] || exit 0
            [ "$play" != "$f" ] && change_video swap_video "$play"
        fi
        g=$(glass_for "$play")
        [ "$(cat "$state" 2>/dev/null)" = "$f" ] && [ -s "$g" ] && printf '%s\n' "$g" > "$HOME/.config/hypr-yukishell/yukishell/wallpaper-video-glass"
    ) >/dev/null 2>&1 </dev/null &
else
    rm -f "$state" "$HOME/.config/hypr-yukishell/yukishell/wallpaper-video-play" "$HOME/.config/hypr-yukishell/yukishell/wallpaper-video-glass"
    change_video stop_video
    awww_ready && awww_every "$f" --transition-type grow --transition-duration 0.9 >/dev/null 2>&1
    printf '%s\n' "$f"
fi
# the login screen shows it too (a video's still frame)
if [ -x "$HOME/.local/bin/yuki-greeter-sync" ]; then
    if is_video "$f"; then w=$still; else w=$f; fi
    "$HOME/.local/bin/yuki-greeter-sync" "$w" >/dev/null 2>&1 </dev/null &
fi
