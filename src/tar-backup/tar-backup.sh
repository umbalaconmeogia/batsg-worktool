#!/bin/bash
# Backup một thư mục có rất nhiều file nhỏ sang máy khác bằng luồng tar qua SSH
# (không tạo file nén trung gian).
#
# Quy tắc gom: folder chứa .git = 1 đối tượng; nếu không thì đào xuống tối đa level 3.
# File lẻ nằm ngoài các đối tượng được gom riêng theo từng folder (loại F).
#
# Cách dùng (Git Bash trên Windows, hoặc Linux; SSH phải đăng nhập được bằng key):
#   SRC=/d/my-projects HOST=my-server DEST=projects-backup bash tar-backup.sh
#   bash tar-backup.sh --list         chỉ liệt kê các đối tượng, không copy
#   bash tar-backup.sh --only REGEX   chỉ copy các đối tượng khớp REGEX
# Biến môi trường:
#   SRC      thư mục cần backup
#   HOST     máy đích (tên trong ~/.ssh/config hoặc user@host)
#   DEST     thư mục đích, tính từ home của user trên máy đích
#   JOBS     số luồng chạy song song (mặc định 4)
#   EXCLUDE  tên cần bỏ qua, cách nhau bằng dấu cách, vd "node_modules .venv"
#   STATE    nơi lưu log và đánh dấu đã xong (mặc định: folder state cạnh script)
#
# Lưu ý:
#   - Không xóa gì ở cả hai máy, nhưng file trùng tên trong DEST sẽ bị ghi đè.
#   - Chạy lại sẽ bỏ qua đối tượng đã xong, kể cả khi file bên trong đã thay đổi.
#     Muốn copy lại từ đầu, hoặc đổi SRC/HOST/DEST, thì dùng STATE khác.
#   - Folder rỗng ở level 1-2 không được tạo lại ở máy đích.
#   - Folder state chứa tên file của bạn, đừng công khai nó.
SRC=${SRC:-/d/my-projects}; HOST=${HOST:-my-server}; DEST=${DEST:-projects-backup}
JOBS=${JOBS:-4}; EXCLUDE=${EXCLUDE:-}; HERE=$(cd "$(dirname "$0")" && pwd); STATE=${STATE:-$HERE/state}
export SRC HOST DEST EXCLUDE STATE; set -o pipefail
[ -d "$SRC" ] || { echo "Không tìm thấy thư mục SRC: $SRC" >&2; exit 1; }
remote() { ssh -o BatchMode=yes -o ConnectTimeout=15 -o ServerAliveInterval=30 -o ClearAllForwardings=yes "$HOST" "$@"; }

one() {
  local kind="${1%%:*}" p="${1#*:}" id t0=$SECONDS ex=() x n m rc
  id=$(printf '%s' "$1" | md5sum | cut -c1-16); [ -e "$STATE/done/$id" ] && return 0
  for x in $EXCLUDE; do ex+=(--exclude="$x"); done
  cd "$SRC" || return 1
  if [ "$kind" = F ]; then
    find "$p" -maxdepth 1 -mindepth 1 ! -type d -print0 | tar cvf - --null -T - 2>"$STATE/log/$id.err" 3>&1
  else
    tar cvf - "${ex[@]}" -- "$p" 2>"$STATE/log/$id.err"
  fi | gzip -1 | remote "mkdir -p '$DEST' && tar xzvf - -C '$DEST' | wc -l" > "$STATE/log/$id.n"
  rc=("${PIPESTATUS[@]}"); m=$(tr -d ' \r\n' < "$STATE/log/$id.n")
  # với "cvf -" danh sách file in ra stderr; dòng bắt đầu bằng "tar:" là cảnh báo/lỗi
  n=$(grep -vcE '^(/usr/bin/)?tar: ' "$STATE/log/$id.err")
  grep -E '^(/usr/bin/)?tar: ' "$STATE/log/$id.err" > "$STATE/log/$id.warn" || rm -f "$STATE/log/$id.warn"
  if [ "${rc[0]}" -le 1 ] && [ "${rc[1]}" = 0 ] && [ "${rc[2]}" = 0 ] && [ "$n" = "$m" ]; then
    printf '%s\n' "$1" > "$STATE/done/$id"; rm -f "$STATE/log/$id.err" "$STATE/log/$id.n"
    echo "$(date +%T) OK   $1  entries=$n  $((SECONDS-t0))s$([ -e "$STATE/log/$id.warn" ] && echo "  (có cảnh báo: log/$id.warn)")"
  else echo "$(date +%T) FAIL $1  rc=${rc[*]} local=$n remote=$m  xem log/$id.err"; fi
}
walk() {
  local d="$1" l="$2" x
  for x in $EXCLUDE; do [[ "${d##*/}" == $x ]] && return; done
  if [ -e "$SRC/$d/.git" ] || [ "$l" -ge 3 ]; then printf 'D:%s\0' "$d"; return; fi
  [ -n "$(find "$SRC/$d" -maxdepth 1 -mindepth 1 ! -type d -print -quit)" ] && printf 'F:%s\0' "$d"
  while IFS= read -r -d '' x; do walk "${d#.}${d:+$([ "$d" = . ] || echo /)}$x" $((l+1)); done \
    < <(find "$SRC/$d" -maxdepth 1 -mindepth 1 -type d -printf '%f\0' | sort -z)
}
if [ "$1" = --one ]; then one "$2"; exit; fi
mkdir -p "$STATE/done" "$STATE/log"
only='.'; [ "$1" = --only ] && only="$2"
walk . 0 | grep -zE "$only" > "$STATE/objects"
[ "$1" = --list ] && { tr '\0' '\n' < "$STATE/objects"; exit; }
echo "$(date +%T) $(tr -cd '\0' < "$STATE/objects" | wc -c) đối tượng -> $HOST:~/$DEST (JOBS=$JOBS, EXCLUDE='$EXCLUDE')"
xargs -0 -P "$JOBS" -n 1 bash "$0" --one < "$STATE/objects" | tee -a "$STATE/backup.log"
todo=0; while IFS= read -r -d '' o; do [ -e "$STATE/done/$(printf '%s' "$o" | md5sum | cut -c1-16)" ] || { echo "CHƯA XONG: $o"; todo=$((todo+1)); }; done < "$STATE/objects"
echo "$(date +%T) Kết thúc. Còn lại: $todo"
