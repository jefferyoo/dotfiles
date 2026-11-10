# Region capture backend for the Hyprland screenshot binds

note() { notify-send -a capture "$@"; }

# Notification bodies are rendered as markup by dunst
escape() { sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g'; }

# Freeze the screen, select a region, write it as PNG to $1; fails if cancelled
grab() {
  hyprshot -m region -z -s --raw >"$1"
  [ -s "$1" ]
}

# $1: label, $2: recognized text
copy_result() {
  if [ -z "$2" ]; then
    note "$1: nothing recognized"
    return
  fi
  printf '%s' "$2" | wl-copy
  note "$1 copied" "$(printf '%s' "$2" | head -c 500 | escape)"
}

scan() {
  local img text
  img=$(mktemp --suffix .png)
  trap 'rm -f "$img"' RETURN
  grab "$img" || return 0
  case "$1" in
  ocr)
    # tesseract misreads small screen text (e.g. `--` as `—`); 2x upscale fixes it
    text=$(magick "$img" -resize 200% png:- | tesseract - - -l eng -c page_separator= 2>/dev/null) || true
    copy_result "Text" "$text"
    ;;
  qr)
    # exits nonzero when no code is found
    text=$(zbarimg --quiet --raw "$img") || true
    copy_result "QR code" "$text"
    ;;
  esac
}

menu() {
  local choice
  choice=$(printf '%s\n' 'Screenshot: copy' 'Screenshot: save' 'Text (OCR)' 'QR code' |
    rofi -dmenu -i -p Capture) || return 0
  case "$choice" in
  'Screenshot: copy') hyprshot -m region -z -s --clipboard-only ;;
  'Screenshot: save') hyprshot -m region -z -s ;;
  'Text (OCR)') scan ocr ;;
  'QR code') scan qr ;;
  esac
}

case "${1:-}" in
copy) hyprshot -m region -z -s --clipboard-only ;;
save) hyprshot -m region -z -s ;;
ocr | qr) scan "$1" ;;
menu) menu ;;
*)
  echo "usage: capture copy|save|ocr|qr|menu" >&2
  exit 1
  ;;
esac
