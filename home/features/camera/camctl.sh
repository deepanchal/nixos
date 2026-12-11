state="$state_dir/view"
service="gui/$(id -u)/org.nix-community.home.go2rtc"

rotate=0
flip=off
zoom=1
x=0.5
y=0.5
brightness=0
contrast=1
# shellcheck source=/dev/null
[[ -f "$state" ]] && source "$state"

usage() {
  cat <<EOF
usage: camctl <command>
  status                    show current view settings
  rotate 0|90|180|270       rotate clockwise
  flip on|off               mirror horizontally
  zoom FACTOR [X Y]         crop zoom 1-8, X/Y pan position 0-1 (0.5 = center)
  brightness -1..1          default 0
  contrast 0..3             default 1
  reset                     back to defaults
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

save() {
  mkdir -p "$state_dir"
  printf 'rotate=%s\nflip=%s\nzoom=%s\nx=%s\ny=%s\nbrightness=%s\ncontrast=%s\n' \
    "$rotate" "$flip" "$zoom" "$x" "$y" "$brightness" "$contrast" >"$state"
  local raw="$default_raw" vf
  vf="$(filters)"
  [[ -n "$vf" ]] && raw+=" -vf $vf"
  printf '{"streams":{"camera":"%s#raw=%s"}}\n' "$camera_source" "$raw" >"$state_dir/stream.yaml"
  launchctl kickstart -k "$service"
  status
}

status() {
  echo "rotate=$rotate flip=$flip zoom=$zoom x=$x y=$y brightness=$brightness contrast=$contrast"
}

filters() {
  local f=()
  if [[ "$zoom" != 1 ]]; then
    f+=("crop=iw/$zoom:ih/$zoom:(iw-iw/$zoom)*$x:(ih-ih/$zoom)*$y" "scale=1280:720")
  fi
  if [[ "$brightness" != 0 || "$contrast" != 1 ]]; then
    f+=("eq=brightness=$brightness:contrast=$contrast")
  fi
  case "$rotate" in
    90) f+=("transpose=clock") ;;
    180) f+=("hflip,vflip") ;;
    270) f+=("transpose=cclock") ;;
  esac
  [[ "$flip" == on ]] && f+=("hflip")
  local IFS=,
  echo "${f[*]}"
}

case "${1:-status}" in
  status) status ;;
  rotate)
    [[ "${2:-}" =~ ^(0|90|180|270)$ ]] || usage
    rotate=$2 && save ;;
  flip)
    [[ "${2:-}" =~ ^(on|off)$ ]] || usage
    flip=$2 && save ;;
  zoom)
    require_range zoom "${2:-}" 1 8
    zoom=$2 x=${3:-0.5} y=${4:-0.5}
    require_range X "$x" 0 1
    require_range Y "$y" 0 1
    save ;;
  brightness)
    require_range brightness "${2:-}" -1 1
    brightness=$2 && save ;;
  contrast)
    require_range contrast "${2:-}" 0 3
    contrast=$2 && save ;;
  reset)
    rm -f "$state" "$state_dir/stream.yaml"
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
