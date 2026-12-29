#!/usr/bin/env bash
# The setup on a real Linux server with systemd, with the line of the page and the real model files. PASS or FAIL per check.
set -uo pipefail; bad=0; cd "$(dirname "$0")"
say() { echo "$(date +%H:%M:%S) $*"; }
check() { local t="$1"; shift; if "$@" >/dev/null 2>&1; then say "PASS $t"; else say "FAIL $t"; bad=$((bad + 1)); fi; }
state() { curl -s --max-time 5 http://127.0.0.1:8765/status.json; }
phase() { state | jq -r .phase; }
till() { local want="$1" end=$((SECONDS + $2)); while [ $SECONDS -lt $end ]; do [ "$(phase)" = "$want" ] && return 0; sleep 2; done; return 1; }
said() { grep -q "$1" said.txt; }
line() { local t0=$SECONDS; curl -fsSL http://localhost:9180/setup.sh | sudo env SIGHTORA_CODE="$1" SIGHTORA_LANG=az SIGHTORA_FROM=http://localhost:9180 bash > said.txt 2>&1; RC=$?; say "the line ran $((SECONDS - t0)) s, ended with $RC and said:"; tr '\r' '\n' < said.txt | grep -vE '^[ #=O.0-9%-]*$' | tail -12; }
. /etc/os-release; say "== $PRETTY_NAME, $(uname -m), $(python3 -V), $(systemctl --version | head -1)"

# a camera: a moving test picture over RTSP, on the address of this machine
IP=$(hostname -I | awk '{print $1}'); sudo apt-get update -qq >/dev/null 2>&1; sudo apt-get install -y -qq ffmpeg >/dev/null 2>&1
docker run -d --name cam --network host bluenviron/mediamtx:1.9.3 >/dev/null 2>&1; sleep 4
nohup ffmpeg -nostdin -loglevel error -re -f lavfi -i testsrc2=size=1280x720:rate=10 -c:v libx264 -preset ultrafast -g 20 -pix_fmt yuv420p -f rtsp -rtsp_transport tcp rtsp://127.0.0.1:8554/cam > pic.log 2>&1 &
sleep 5; check 'the test camera itself gives a picture' timeout 20 ffprobe -v error -rtsp_transport tcp -show_streams "rtsp://$IP:8554/cam"
# a fresh Ubuntu Server has Python without its venv part: the setup must bring it
sudo apt-get remove -y -qq python3-venv "$(python3 -c 'import sys; print("python3.%d-venv" % sys.version_info[1])')" >/dev/null 2>&1; say "Python can make environments before the setup: $(python3 -c 'import ensurepip, venv; print("yes")' 2>/dev/null || echo no)"
CAM="rtsp://$IP:8554/cam" nohup python3 site.py >/dev/null 2>&1 & sleep 3
check 'the stand-in site answers' curl -fs http://localhost:9180/api/setup

say '== 1. a code the site does not know'
line ZZZZ-9999; check 'it says the code does not work' said 'artıq istifadə olunub'; check 'it ends with an error' test "$RC" -ne 0; check 'nothing was installed' test ! -e /opt/sightora-edge; check 'nothing is left behind' bash -c '! ls -d /var/tmp/sightora-setup.*'

say '== 2. the right code, the line of the page'
line ABCD-2345; check 'it says done, with the company and the place' said 'Hazırdır.*Sınaq şirkəti, Sınaq obyekti'; check 'it ends well' test "$RC" -eq 0
check 'connected' test "$(phase)" = connected; check 'the service runs' systemctl is-active sightora-edge; check 'it starts with the computer' systemctl is-enabled sightora-edge
check 'it runs as its own user, not as root' bash -c '[ "$(ps -o user= -p "$(systemctl show -p MainPID --value sightora-edge)")" = sightora ]'
check 'only that user reads the settings' bash -c '[ "$(sudo stat -c "%a %U" /etc/sightora-edge/edge.json)" = "600 sightora" ]'
check 'the key is kept, the code is not' sudo python3 -I -c 'import json; d=json.load(open("/etc/sightora-edge/edge.json")); assert d["site_key"].startswith("sk_") and not d.get("setup_code")'
check 'no code and no key in the logs' bash -c '! { sudo cat /var/log/sightora-setup.log; sudo journalctl -u sightora-edge --no-pager; } | grep -qE "ABCD-?2345|sk_[0-9a-zA-Z_]{12}"'
check 'nothing is left behind' bash -c '! ls -d /var/tmp/sightora-setup.* && ! sudo test -e /var/cache/sightora-setup'
check 'the 8 models are there' bash -c '[ "$(ls /opt/sightora-edge/sightora_edge/models/*.onnx | wc -l)" = 8 ]'
end=$((SECONDS + 150)); while [ $SECONDS -lt $end ]; do state | jq -e '.cameras[0].online == true and .ppe.ready and .fire.ready' >/dev/null && break; sleep 3; done; sleep 20
state | jq -c '{version, phase, fire: .fire.ready, helmet: .ppe.ready, counting: .counting.ready, camera: (.cameras[0] | {online, checks, note, error, fps, watching}), load}'
check 'the models are ready' bash -c 'curl -s http://127.0.0.1:8765/status.json | jq -e ".fire.ready and .ppe.ready and .counting.ready"'
check 'the camera is on' bash -c 'curl -s http://127.0.0.1:8765/status.json | jq -e ".cameras[0].online == true"'
sudo tail -12 /var/log/sightora-setup.log

say '== 3. the program is killed, then the service starts again'
sudo kill -9 "$(systemctl show -p MainPID --value sightora-edge)"; sleep 8; check 'it comes back by itself' till connected 90
sudo systemctl restart sightora-edge; sleep 3; check 'connected after a restart' till connected 90

say '== 4. the same server once more with a new code'
line BCDE-3456; check 'it says done' said 'Hazırdır'; check 'no model is downloaded again' said '(0 MB)'; check 'connected' till connected 60
[ "$bad" -eq 0 ] || { say 'the last lines of the program:'; sudo journalctl -u sightora-edge --no-pager -n 40 | cut -c1-220; echo 'test camera:'; tail -5 pic.log; docker logs cam 2>&1 | tail -8; }
say 'what the site was asked:'; tail -8 site.log | cut -c1-420
say "== $([ "$bad" -eq 0 ] && echo GREEN || echo "RED, $bad failed")"; exit "$bad"
