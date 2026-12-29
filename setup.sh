# Sightora: puts the program on this Linux server by itself and connects it (the page sightora.si/setup hands out the one line).
#
#   curl -fsSL https://sightora.si/setup.sh | sudo env SIGHTORA_CODE=ABCD-EFGH SIGHTORA_LANG=az bash
#
# What it does, in this order: looks at the computer, gets the program from Sightora against the one-time setup code and compares its
# SHA-256, gets the AI models and compares each one, installs, and waits until the program is connected.
# It sends nothing about this computer anywhere and opens no port.

# started with sh instead of bash: say so before the shell meets anything it does not know
if [ -z "${BASH_VERSION:-}" ]; then
  echo "Sightora: run this with bash, not sh (curl ... | sudo env SIGHTORA_CODE=... bash)" >&2
  exit 1
fi
set -euo pipefail

# every sentence on the screen: az, ru, en
t3() { case "$LANG_" in ru) printf '%s' "$2" ;; en) printf '%s' "$3" ;; *) printf '%s' "$1" ;; esac; }
words() {
  case "$1" in
    title) t3 'Sightora bu serverdə qurulur' 'Sightora устанавливается на этот сервер' 'Setting up Sightora on this server' ;;
    look) t3 '1/5  Kompüter yoxlanır' '1/5  Проверяем компьютер' '1/5  Looking at the computer' ;;
    load) t3 '2/5  Proqram yüklənir' '2/5  Скачиваем программу' '2/5  Downloading the program' ;;
    models) t3 '3/5  Süni intellekt modelləri yüklənir və yoxlanır (%s MB), bir neçə dəqiqə çəkə bilər' '3/5  Скачиваем и проверяем модели ИИ (%s МБ), это может занять несколько минут' '3/5  Downloading and checking the AI models (%s MB), this can take a few minutes' ;;
    install) t3 '4/5  Proqram qurulur, pəncərəni bağlamayın' '4/5  Устанавливаем программу, не закрывайте окно' '4/5  Installing, please keep this window open' ;;
    connect) t3 '5/5  Sightora-ya qoşulur' '5/5  Подключаемся к Sightora' '5/5  Connecting to Sightora' ;;
    done) t3 'Hazırdır. Bu kompüter qoşuldu: %s' 'Готово. Этот компьютер подключён: %s' 'Done. This computer is connected: %s' ;;
    keep) t3 'Kompüteri söndürməyin: o işləməsə, kameralara heç kim baxmır. Bu pəncərəni bağlaya bilərsiniz.' 'Не выключайте компьютер: без него за камерами никто не следит. Это окно можно закрыть.' 'Keep the computer on: without it nobody watches the cameras. You can close this window.' ;;
    manage) t3 'Kameralar və onların parolları Sightora-dan (Super Admin) idarə olunur. Proqramın səhifəsi bu kompüterdə: http://localhost:8765' 'Камеры и их пароли настраиваются из Sightora (Super Admin). Страница программы на этом компьютере: http://localhost:8765' 'Cameras and their passwords are managed from Sightora (Super Admin). The page of the program on this computer: http://localhost:8765' ;;
    noCode) t3 'Quraşdırma kodu yoxdur və ya səhvdir. Sizə göndərilən linki yenidən açın.' 'Кода установки нет или он неверный. Откройте присланную ссылку ещё раз.' 'The setup code is missing or wrong. Open the link you were sent again.' ;;
    noAdmin) t3 'İcazə yoxdur. Sətri sudo ilə birlikdə tam köçürüb yenidən başladın.' 'Нет прав. Скопируйте всю строку вместе с sudo и запустите ещё раз.' 'No permission. Copy the whole line, sudo included, and start again.' ;;
    noLinux) t3 'Bu kompüter uyğun deyil: systemd ilə işləyən 64 bitlik Linux (x86_64 və ya aarch64) lazımdır.' 'Этот компьютер не подходит: нужен 64-битный Linux (x86_64 или aarch64) с systemd.' 'This computer does not fit: it needs 64-bit Linux (x86_64 or aarch64) with systemd.' ;;
    noPython) t3 'Python 3.10 və ya daha yenisi lazımdır. Daha yeni Linux qurun, məsələn Ubuntu 22.04.' 'Нужен Python 3.10 или новее. Поставьте более новый Linux, например Ubuntu 22.04.' 'Python 3.10 or newer is needed. Use a newer Linux, for example Ubuntu 22.04.' ;;
    noRoom) t3 'Diskdə yer azdır: ən azı %s GB boş yer lazımdır, indi %s GB var.' 'Мало места на диске: нужно не меньше %s ГБ, сейчас %s ГБ.' 'The disk is nearly full: %s GB must be free, now there are %s GB.' ;;
    noNet) t3 'Yükləmək olmadı. İnterneti yoxlayın və yenidən başladın. Şirkət şəbəkəsində sightora.si, github.com, *.githubusercontent.com, pypi.org və files.pythonhosted.org ünvanları 443 portu ilə açıq olmalıdır.' 'Не удалось скачать. Проверьте интернет и запустите ещё раз. В сети компании должны быть открыты адреса sightora.si, github.com, *.githubusercontent.com, pypi.org и files.pythonhosted.org, порт 443.' 'The download failed. Check the internet and start again. A company network must allow sightora.si, github.com, *.githubusercontent.com, pypi.org and files.pythonhosted.org on port 443.' ;;
    wait) t3 'Çox sayda cəhd oldu. 15 dəqiqə gözləyib yenidən başladın.' 'Слишком много попыток. Подождите 15 минут и запустите ещё раз.' 'Too many tries. Wait 15 minutes and start again.' ;;
    noFile) t3 'Yüklənən fayl düzgün deyil və silindi. Yenidən başladın.' 'Скачанный файл повреждён и удалён. Запустите ещё раз.' 'The downloaded file is not right and was removed. Start again.' ;;
    noConf) t3 'Proqramın ayar faylı zədələnib: %s. Bu faylı bizə göndərin.' 'Файл настроек программы повреждён: %s. Пришлите нам этот файл.' 'The settings file of the program is damaged: %s. Send us this file.' ;;
    noSetup) t3 'Proqram qurulmadı (kod %s). Bu faylı bizə göndərin: %s' 'Программа не установилась (код %s). Пришлите нам этот файл: %s' 'The program was not installed (code %s). Send us this file: %s' ;;
    used) t3 'Bu kod artıq istifadə olunub və ya vaxtı keçib. Yeni link istəyin.' 'Этот код уже использован или устарел. Попросите новую ссылку.' 'This code was already used or is too old. Ask for a new link.' ;;
    slow) t3 'Proqram qurulub, amma hələ qoşulmayıb. İnternet olan kimi özü qoşulacaq. Vəziyyəti bu kompüterdə görmək olar: http://localhost:8765' 'Программа установлена, но ещё не подключилась. Она подключится сама, когда появится интернет. Состояние видно на этом компьютере: http://localhost:8765' 'The program is installed but not connected yet. It connects by itself as soon as there is internet. See its state on this computer: http://localhost:8765' ;;
  esac
}
say() { local key="$1"; shift; printf "  $(words "$key")\n" "$@"; }
stop() { echo >&2; say "$@" >&2; exit 1; }

sha() { if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | cut -d' ' -f1; else shasum -a 256 "$1" | cut -d' ' -f1; fi; }
good() { [ -f "$1" ] && [ "$(sha "$1")" = "$2" ]; }           # FILE SHA256
bytes() { if [ -f "$1" ]; then wc -c < "$1" | tr -d ' '; else echo 0; fi; }
pause() { [ -n "$ROOT_" ] || sleep "$1"; }                    # no waiting between tries in our own test

has_nvidia() {
  [ "${SIGHTORA_GPU:-auto}" != "0" ] || return 1
  command -v nvidia-smi >/dev/null 2>&1 && return 0
  local d
  for d in "$ROOT_"/sys/bus/pci/devices/*; do
    case "$(cat "$d/class" 2>/dev/null || true)" in 0x03*) ;; *) continue ;; esac
    [ "$(cat "$d/vendor" 2>/dev/null || true)" != "0x10de" ] || return 0
  done
  return 1
}

# one model into the cache. A broken download goes on where it stopped; a wrong file is thrown away
model() {                                                     # SHA256 BYTES
  local file="$CACHE/$1.onnx" part="$CACHE/$1.onnx.part" try rc wrong=0
  for try in 1 2 3 4 5; do
    if [ "$(bytes "$part")" -lt "$2" ]; then
      rc=0; curl -fL --progress-bar --connect-timeout 30 --speed-limit 1000 --speed-time 60 -C - -o "$part" "$BASE/$1.onnx" </dev/null || rc=$?
      case "$rc" in 33|36) rm -f -- "$part" ;; esac           # this server cannot go on in the middle
    fi
    if good "$part" "$1"; then mv -f -- "$part" "$file"; return 0; fi
    if [ "$(bytes "$part")" -ge "$2" ]; then
      rm -f -- "$part"; wrong=$((wrong + 1))
      [ "$wrong" -lt 2 ] || break
    fi
    pause $((3 * try))
  done
  [ "$wrong" -eq 0 ] || stop noFile
  stop noNet
}

cleanup() {                                                   # only ever the folder mktemp made
  case "${WORK:-}" in
    "$ROOT_"/var/tmp/sightora-setup.??????) cd /; rm -rf -- "$WORK" ;;
  esac
}

main() {
  LANG_=az; case "${SIGHTORA_LANG:-}" in ru|en) LANG_="$SIGHTORA_LANG" ;; esac
  ROOT_="${SIGHTORA_TEST_ROOT:-}"                             # for our own test only: stands in front of /opt, /etc, /var
  local site=https://sightora.si from="" code
  if [[ "${SIGHTORA_FROM:-}" =~ ^(https://[a-z0-9.-]+|http://(localhost|127\.0\.0\.1)(:[0-9]+)?)$ ]]; then from="$SIGHTORA_FROM"; site="$from"; fi
  BASE=https://github.com/Shaheed-N/sightora-updates/releases/download/models
  [ -z "$ROOT_" ] || BASE="${SIGHTORA_MODELS_BASE:-$BASE}"
  code="$(printf '%s' "${SIGHTORA_CODE:-}" | tr '[:lower:]' '[:upper:]' | tr -d ' \t\r\n-')"
  unset SIGHTORA_CODE                                         # no program started from here inherits it
  umask 022                                                   # the service runs as another user and must read its program

  echo; say title; echo
  [[ "$code" =~ ^[23456789ABCDEFGHJKMNPQRSTUVWXYZ]{8}$ ]] || stop noCode
  [ "$(id -u)" = "0" ] || stop noAdmin

  say look
  [ "$(uname -s)" = "Linux" ] || stop noLinux
  case "$(uname -m)" in x86_64|aarch64) ;; *) stop noLinux ;; esac
  { command -v systemctl >/dev/null 2>&1 && [ -d "$ROOT_/run/systemd/system" ]; } || stop noLinux
  command -v python3 >/dev/null 2>&1 || command -v apt-get >/dev/null 2>&1 || stop noPython
  local need=5 free where="$ROOT_/opt"
  ! has_nvidia || need=12                                     # the card's engine is large (engine.sh)
  [ -d "$where" ] || where="${ROOT_:-/}"
  free="$(df -Pm "$where" | awk 'NR==2 {print $4}')"
  [ "${free:-0}" -ge $((need * 1024)) ] || stop noRoom "$need" "$((${free:-0} / 1024))"
  export DEBIAN_FRONTEND=noninteractive
  if ! command -v python3 >/dev/null 2>&1; then
    { apt-get update -qq && apt-get install -y -qq python3 python3-venv; } </dev/null >/dev/null 2>&1 || stop noNet
  fi
  python3 -c 'import sys; sys.exit(0 if sys.version_info >= (3, 10) else 1)' </dev/null || stop noPython

  say load
  mkdir -p "$ROOT_/var/tmp"
  WORK="$(mktemp -d "$ROOT_/var/tmp/sightora-setup.XXXXXX")"
  trap cleanup EXIT
  trap 'exit 1' INT TERM HUP
  cd "$WORK"                                                  # nothing is started from a folder others can write to
  local status want proto='=https'
  case "$site" in http://*) proto='=http' ;; esac
  # the code goes to curl through a pipe, never on a command line that other programs can read
  status="$(printf '{"code":"%s"}' "$code" | curl -sS --proto "$proto" --connect-timeout 30 --max-time 300 -H 'Content-Type: application/json' \
    --data-binary @- -D head -o code.tgz -w '%{http_code}' "$site/api/edge/linux")" || status=000
  case "$status" in
    200) ;;
    404) if grep -q '"code_unknown"' code.tgz 2>/dev/null; then stop used; fi; stop noNet ;;
    429) stop wait ;;
    *) stop noNet ;;
  esac
  want="$(tr -d '\r' < head | awk 'tolower($1)=="x-sightora-sha256:" {print tolower($2)}')"
  { [ -n "$want" ] && good code.tgz "$want"; } || stop noFile
  mkdir pack && tar -xzf code.tgz -C pack || stop noFile
  [ -f pack/models.txt ] && [ -f pack/install/linux/install.sh ] || stop noFile

  # models: the ones an earlier try or an earlier setup already has are not downloaded again
  CACHE="$ROOT_/var/cache/sightora-setup"
  mkdir -p "$CACHE" && chmod 700 "$CACHE"
  local hash size name old missing=0
  while read -r hash size name <&3; do
    [[ "$hash" =~ ^[0-9a-f]{64}$ && "$size" =~ ^[0-9]+$ && "$name" =~ ^[A-Za-z0-9_-]+\.onnx$ ]] || stop noFile
    old="$ROOT_/opt/sightora-edge/sightora_edge/models/$name"
    good "$CACHE/$hash.onnx" "$hash" || { good "$old" "$hash" && cp -- "$old" "$CACHE/$hash.onnx"; } || missing=$((missing + size))
  done 3< pack/models.txt
  say models "$(((missing + 999999) / 1000000))"
  mkdir -p pack/sightora_edge/models
  while read -r hash size name <&3; do
    good "$CACHE/$hash.onnx" "$hash" || model "$hash" "$size"
    ln "$CACHE/$hash.onnx" "pack/sightora_edge/models/$name" 2>/dev/null || cp -- "$CACHE/$hash.onnx" "pack/sightora_edge/models/$name"
  done 3< pack/models.txt

  say install
  local conf="$ROOT_/etc/sightora-edge" log="$ROOT_/var/log/sightora-setup.log" rc=0 port
  mkdir -p "$conf" "$ROOT_/var/log"
  # the code and the address go into the settings file; what is there already stays
  NEW_CODE="$code" NEW_URL="$from" python3 -I - "$conf/edge.json" <<'PY' || stop noConf "$conf/edge.json"
import json, os, sys, tempfile
path = sys.argv[1]
data = {}
if os.path.exists(path):
    with open(path, encoding="utf-8-sig") as f:
        data = json.loads(f.read() or "{}")
    if not isinstance(data, dict):
        sys.exit(1)
data["setup_code"] = os.environ["NEW_CODE"]
if os.environ.get("NEW_URL"):
    data["url"] = os.environ["NEW_URL"]
fd, tmp = tempfile.mkstemp(dir=os.path.dirname(path), prefix=".edge-", suffix=".json")   # made with mode 600
with os.fdopen(fd, "w", encoding="utf-8") as f:
    json.dump(data, f, indent=2)
os.replace(tmp, path)
PY
  chmod 600 "$conf/edge.json"
  # on a first setup the user does not exist yet: install.sh makes it and gives it the folder
  ! id sightora >/dev/null 2>&1 || chown sightora: "$conf/edge.json"
  bash "$WORK/pack/install/linux/install.sh" </dev/null >"$log" 2>&1 || rc=$?
  [ "$rc" -eq 0 ] || stop noSetup "$rc" "$log"
  case "$CACHE" in "$ROOT_/var/cache/sightora-setup") rm -rf -- "$CACHE" ;; esac   # the models are installed now

  say connect
  port="$(python3 -I -c 'import json,sys; print(int(json.load(open(sys.argv[1], encoding="utf-8-sig")).get("status_port") or 8765))' "$conf/edge.json" </dev/null 2>/dev/null)" || port=8765
  local at="" phase="" who="" till=$((SECONDS + 240))
  while [ "$SECONDS" -lt "$till" ]; do
    at="$(curl -s --noproxy '*' --max-time 5 "http://127.0.0.1:$port/status.json" </dev/null |
      PYTHONIOENCODING=utf-8 python3 -I -c '
import json, sys
s = json.loads(sys.stdin.buffer.read().decode("utf-8"))
site = s.get("site") or {}
who = ", ".join(str(x) for x in (site.get("company"), site.get("name")) if x)
print(s.get("phase", ""))
print("".join(c for c in who if c.isprintable()))
' 2>/dev/null)" || at=""
    phase="${at%%$'\n'*}"; who="${at#*$'\n'}"
    case "$phase" in connected|code_used|code_expired|code_unknown) break ;; esac
    sleep 2
  done
  case "$phase" in
    connected) echo; say done "$who"; say keep; say manage; echo ;;
    code_used|code_expired|code_unknown) stop used ;;
    *) stop slow ;;
  esac
}

# the last line: a script that arrived only in part does nothing
main "$@"
