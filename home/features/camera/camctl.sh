view="$state_dir/view"
hw="$state_dir/hardware"
service="gui/$(id -u)/org.nix-community.home.go2rtc"

rotate=0
flip=off
zoom=1
x=0.5
y=0.5
# shellcheck source=/dev/null
[[ -f "$view" ]] && source "$view"

usage() {
  cat <<EOF
usage: camctl <command>
  status                    show view settings and camera hardware controls
  json                      the same as JSON
  rotate DEGREES            any angle clockwise, e.g. 180 or -2.5 to level a tilt
  flip on|off               mirror horizontally
  zoom FACTOR [X Y]         crop zoom 1-8, X/Y pan position 0-1 (0.5 = center)
  exposure auto|MS          auto, or fixed exposure 0.1-500 ms
  gain 0-100                sensor gain, mainly useful with fixed exposure
  wb auto|KELVIN            white balance, 2800-6500 K
  set NAME VALUE|default    any hardware control listed by status
  apply                     re-apply saved hardware controls (after replugging)
  reset                     view and hardware back to defaults
  snap [FILE]               save a JPEG of the current view, prints its path
  restart | logs
EOF
  exit 2
}

in_range() {
  [[ "$1" =~ ^-?[0-9]+(\.[0-9]+)?$ ]] && awk -v v="$1" -v lo="$2" -v hi="$3" 'BEGIN { exit !(v >= lo && v <= hi) }'
}

require_range() {
  in_range "$2" "$3" "$4" || { echo "$1 must be between $3 and $4" >&2; exit 2; }
}

filters() {
  awk -v deg="$rotate" -v zoom="$zoom" -v x="$x" -v y="$y" -v flip="$flip" 'BEGIN {
    pi = atan2(0, -1)
    d = deg % 360; if (d < 0) d += 360
    quarter = int((d + 45) / 90)
    fine = d - quarter * 90
    quarter %= 4
    n = 0
    if (fine != 0) {
      a = (fine < 0 ? -fine : fine) * pi / 180
      fill = cos(a) + 16 / 9 * sin(a)
      f[n++] = sprintf("rotate=%.6f", fine * pi / 180)
      f[n++] = sprintf("crop=iw/%.6f:ih/%.6f", fill, fill)
    }
    if (zoom != 1) f[n++] = sprintf("crop=iw/%s:ih/%s:(iw-iw/%s)*%s:(ih-ih/%s)*%s", zoom, zoom, zoom, x, zoom, y)
    if (n) f[n++] = "scale=1280:720"
    if (quarter == 1) f[n++] = "transpose=clock"
    if (quarter == 2) f[n++] = "hflip,vflip"
    if (quarter == 3) f[n++] = "transpose=cclock"
    if (flip == "on") f[n++] = "hflip"
    for (i = 0; i < n; i++) printf "%s%s", (i ? "," : ""), f[i]
  }'
}

save_view() {
  mkdir -p "$state_dir"
  printf 'rotate=%s\nflip=%s\nzoom=%s\nx=%s\ny=%s\n' "$rotate" "$flip" "$zoom" "$x" "$y" >"$view"
  local raw="$default_raw" vf
  vf="$(filters)"
  [[ -n "$vf" ]] && raw+=" -vf $vf"
  printf '{"streams":{"camera":"%s#raw=%s"}}\n' "$camera_source" "$raw" >"$state_dir/stream.yaml"
  launchctl kickstart -k "$service"
  echo "rotate=$rotate flip=$flip zoom=$zoom x=$x y=$y"
}

hw_unset() {
  mkdir -p "$state_dir"
  touch "$hw"
  { grep -v "^$1 " "$hw" || true; } >"$hw.tmp"
  mv "$hw.tmp" "$hw"
}

hw_set() {
  uvcctl "$1" "$2"
  hw_unset "$1"
  echo "$1 $(uvcctl "$1")" >>"$hw"
}

hw_apply() {
  [[ -f "$hw" ]] || return 0
  for _ in $(seq 30); do uvcctl ae_mode >/dev/null 2>&1 && break; sleep 2; done
  local name value
  while read -r name value; do
    if [[ "$name" == ae_mode || "$name" == wb_auto ]]; then uvcctl "$name" "$value"; fi
  done <"$hw"
  while read -r name value; do
    if [[ "$name" != ae_mode && "$name" != wb_auto ]]; then uvcctl "$name" "$value"; fi
  done <"$hw"
}

case "${1:-status}" in
  status)
    echo "rotate=$rotate flip=$flip zoom=$zoom x=$x y=$y"
    uvcctl list ;;
  json)
    uvcctl list | awk -v rotate="$rotate" -v flip="$flip" -v zoom="$zoom" -v x="$x" -v y="$y" '
      BEGIN { printf "{\"view\":{\"rotate\":%s,\"flip\":\"%s\",\"zoom\":%s,\"x\":%s,\"y\":%s},\"hardware\":{", rotate, flip, zoom, x, y }
      { gsub(/[(),]/, ""); printf "%s\"%s\":{\"value\":%s,\"min\":%s,\"max\":%s,\"default\":%s}", (NR > 1 ? "," : ""), $1, $2, $4, $6, $8 }
      END { print "}}" }' ;;
  rotate)
    require_range rotate "${2:-}" -360 360
    rotate=$2 && save_view ;;
  flip)
    [[ "${2:-}" =~ ^(on|off)$ ]] || usage
    flip=$2 && save_view ;;
  zoom)
    require_range zoom "${2:-}" 1 8
    zoom=$2 x=${3:-0.5} y=${4:-0.5}
    require_range X "$x" 0 1
    require_range Y "$y" 0 1
    save_view ;;
  exposure)
    if [[ "${2:-}" == auto ]]; then
      hw_set ae_mode 8
      hw_unset exposure_time
    else
      require_range exposure "${2:-}" 0.1 500
      hw_set ae_mode 1
      hw_set exposure_time "$(awk -v ms="$2" 'BEGIN { printf "%d", ms * 10 + 0.5 }')"
    fi ;;
  gain)
    require_range gain "${2:-}" 0 100
    hw_set gain "$2" ;;
  wb)
    if [[ "${2:-}" == auto ]]; then
      hw_set wb_auto 1
      hw_unset wb_temp
    else
      require_range wb "${2:-}" 2800 6500
      hw_set wb_auto 0
      hw_set wb_temp "$2"
    fi ;;
  set)
    [[ $# -eq 3 ]] || usage
    hw_set "$2" "$3" ;;
  apply) hw_apply ;;
  reset)
    rm -f "$view" "$hw" "$state_dir/stream.yaml"
    uvcctl list | awk '$1 != "ae_mode" && $1 != "wb_auto" { print $1 }' | while read -r name; do uvcctl "$name" default 2>/dev/null || true; done
    uvcctl ae_mode default
    uvcctl wb_auto default
    launchctl kickstart -k "$service"
    echo "reset to defaults" ;;
  snap)
    file="${2:-$PWD/camera-$(date +%Y%m%d-%H%M%S).jpg}"
    curl -fsS --max-time 30 -o "$file" "http://127.0.0.1:1984/api/frame.jpeg?src=camera"
    echo "$file" ;;
  restart) launchctl kickstart -k "$service" ;;
  logs) tail -n 50 -f "$HOME/Library/Logs/go2rtc.log" ;;
  *) usage ;;
esac
