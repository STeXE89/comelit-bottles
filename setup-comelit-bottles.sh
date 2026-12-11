#!/usr/bin/env bash
# =============================================================================
#  Comelit software on Bottles (Linux)
#  setup-comelit-bottles.sh
#  Installs and updates the Comelit Windows desktop programs VIP Manager,
#  Safe Manager and Simple Prog to use them on Linux, in Bottles (Flatpak).
#  Forks and contributions are welcome (see CONTRIBUTING.md and CHANGELOG.md).
#
#  Usage:
#    ./setup-comelit-bottles.sh [targets]                # install/update (default: all)
#    ./setup-comelit-bottles.sh --check                  # compare with Comelit Pro, no changes
#    ./setup-comelit-bottles.sh --status                 # bottles, runners, versions
#    ./setup-comelit-bottles.sh --diagnose <target>      # run with Wine debug log
#    ./setup-comelit-bottles.sh --com [targets]          # map connected serial devices to COM ports
#    ./setup-comelit-bottles.sh --desktop <0|1|WxH>      # Wine desktop window: off, screen size or a size
#    ./setup-comelit-bottles.sh --backup [targets]       # full backup of the bottle(s) now
#    ./setup-comelit-bottles.sh --restore <backup-file>  # restore a bottle (current one is kept aside)
#    ./setup-comelit-bottles.sh --net [target]           # network report: host interfaces and Wine adapters
#    ./setup-comelit-bottles.sh --version                # version, release date and authors
#    ./setup-comelit-bottles.sh --self-update            # check now for a new version of the script
#  Targets: vipmanager safemanager simpleprog
#
#  Default: one bottle "Comelit" (Windows 11, latest Wine runner) with all programs.
#  Re-running is safe: bottles, dependencies, data and settings are kept.
#  At start the script checks for a new release of itself on GitHub and, after
#  confirmation, updates its own files and restarts.
#  New versions are downloaded from Comelit Pro and installed in place after a full
#  backup of the bottle, keeping projects and settings.
#  The programs' own update windows are closed; VIP Manager's address changes go to NetworkManager.
#  Specific versions: put a program's zip or installer (Setup_*.exe, Setup.msi) in
#  versions/ to install, update, reinstall (same version, different installer) or
#  downgrade (asks first) to that version; remove it to follow Comelit Pro again (an
#  installed version newer than the official release asks whether to go back to it).
#
#  Options (environment):
#    SEPARATE_BOTTLES=1    one bottle per program instead of the shared "Comelit" bottle
#    OFFLINE=1             use local zips only
#    REINSTALL=1           run the installer even if the version did not change
#    ALLOW_DOWNGRADE=1     downgrade without asking (to versions/ or to the official release)
#    DEPS_ONLY="dotnet48"  install only these winetricks verbs
#    FORCE_DEPS=1          reinstall all dependencies
#    SKIP_DEPS=1           skip dependencies
#    SKIP_UPDATE=1         do not update Bottles/Flatpak runtimes
#    NO_BACKUP=1           no backup before updates
#    NO_DATA_GUARD=1       do not save and put back the program data around the installers
#    NO_UPDATE_GUARD=1     leave the programs' own update windows and updaters alone
#    NO_NET_BRIDGE=1       do not apply on Linux the network address changes of the programs
#    WINE_TIMEOUT=1800     seconds before a Wine step that does not end is stopped (dependencies: twice)
#    KEEP_BACKUPS=2        full backups kept per bottle
#    KEEP_ZIPS=2           installer zips kept per program
#    COM_DEV=/dev/ttyACM0  devices mapped to COM1.. (comma separated) instead of auto-detection
#    NO_MENU=1             do not create host application menu entries
#    SETUP_WIZARD=1        show the installers' wizards instead of installing unattended
#    VIRTUAL_DESKTOP=1     programs inside one Wine desktop window (1 = screen size, or WxH;
#                          default 0 = off, each program in its own window; remembered)
#    NOT_RESPONDING_TIMEOUT=60  seconds before GNOME/Cinnamon report a busy window as not responding (0 = never)
#    TAKE_FOCUS=1          Wine takes the focus of its windows (default: the window manager does)
#    DECORATED=1           windows framed by the window manager (default: only the Wine frame)
#    NO_SELF_UPDATE=1      do not check for new versions of the script
#    SELF_UPDATE=1         update the script without asking
# =============================================================================
set -Eeuo pipefail

TITLE="Comelit software on Bottles (Linux)"
VERSION="1.4.0"
RELEASE_DATE="2026-12-09"
AUTHORS="STeXE89 <8591354+STeXE89@users.noreply.github.com> and contributors (see AUTHORS)"
HOMEPAGE="https://github.com/STeXE89/comelit-bottles"

APP_ID="com.usebottles.bottles"
FLATHUB_URL="https://dl.flathub.org/repo/flathub.flatpakrepo"
WINETRICKS_URL="https://raw.githubusercontent.com/Winetricks/winetricks/master/src/winetricks"
PRO="https://pro.comelitgroup.com/it-it/downloads"
UA="Mozilla/5.0 (X11; Linux x86_64) setup-comelit-bottles"

DL_DIR="${DL_DIR:-$HOME/Downloads}"
WORK_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_DIR="$WORK_DIR/logs"
STATE_DIR="$WORK_DIR/state"
BACKUP_DIR="$WORK_DIR/backups"
CACHE_DIR="$WORK_DIR/cache"
PIN_DIR="$WORK_DIR/versions"
BOTTLES_DATA="$HOME/.var/app/$APP_ID/data/bottles"
BOTTLES_DIR="$BOTTLES_DATA/bottles"
RUNNERS_DIR="$BOTTLES_DATA/runners"
WT_CACHE="$HOME/.var/app/$APP_ID/cache/winetricks"
WINETRICKS="$BOTTLES_DATA/winetricks"
SHARE_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/comelit-bottles"
APPS_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
KEEP_BACKUPS="${KEEP_BACKUPS:-2}"
KEEP_ZIPS="${KEEP_ZIPS:-2}"
mkdir -p "$LOG_DIR" "$STATE_DIR" "$BACKUP_DIR" "$CACHE_DIR" "$PIN_DIR"

# -----------------------------------------------------------------------------
# Profiles
# -----------------------------------------------------------------------------
# .NET Framework apps (DevExpress UI): wine-mono is not enough -> dotnet48.
DEPS_DEFAULT="corefonts tahoma vcrun2022 gdiplus dotnet48"
WIN_VERSION="win11"
LATEST_RUNNER="kron4ek-wine-11.0-staging-amd64"
SHARED_BOTTLE="Comelit"
declare -A BOTTLE TITLE PAGE ZIP SETUP SERIAL NAME_RE RUNNER
profile() {  # key bottle title page zip-glob setup-glob serial name-regex [runner]
  BOTTLE[$1]=$2; TITLE[$1]=$3; PAGE[$1]=$4; ZIP[$1]=$5; SETUP[$1]=$6; SERIAL[$1]=$7; NAME_RE[$1]=$8; RUNNER[$1]=${9:-}
}
profile vipmanager  Comelit-VIPManager  "Comelit VIP Manager"  "$PRO/vip-sistema-ip-3/software-6/vip-manager" \
        'sw-vip-manager*.zip' 'Setup_VipManager*.exe' 0 'vip.?manager'
# Safe Manager reads Win32_PnPEntity.Caption via WMI at startup: needs Wine >= 9.10.
profile safemanager Comelit-SafeManager "Comelit Safe Manager" "$PRO/antintrusione/software-4/safe-manager" \
        'safemanager*.zip' 'Setup.msi' 1 'safe.?manager' "$LATEST_RUNNER"
profile simpleprog  Comelit-SimpleProg  "Comelit Simple Prog"  "$PRO/domotica/software-3/simpleprog" \
        'sw-simpleprog*.zip' 'Setup_SimpleProg*.exe' 1 'simple.?prog'
ALL_TARGETS=(vipmanager safemanager simpleprog)
# portal search, when the category page lists no zip (the download moved to another category)
declare -A SEARCH=( [vipmanager]="vip manager" [safemanager]="safe manager" [simpleprog]="simpleprog" )
# Program data under drive_c: the installers ship the project database as a file of the
# package, so an update removes it and puts an empty one back (Safe Manager: the projects).
# Safe Manager keeps the open projects in an XPO store in the temporary folder when it
# cannot use its database: that file is saved too. Paths may contain *.
declare -A DATA=( [vipmanager]='ProgramData/Comelit/VIPManager ProgramData/Comelit/ViPManager2'
                  [safemanager]='ProgramData/Comelit/SafeManager users/*/AppData/Local/Temp/defaultDb*.xml'
                  [simpleprog]='ProgramData/Comelit/SimpleProg' )
# Unattended install switches (Advanced Installer exe, Visual Studio MSI). The wizards'
# custom skins are not drawn correctly by Wine and add failure points.
declare -A SILENT_ARGS=( [vipmanager]="/exenoui /qn" [safemanager]="/qn ALLUSERS=1" [simpleprog]="/exenoui /qn" )
# Update guard: update window titles, updater process name and path; UPD_GATED titles only when UPD_FEED is newer.
declare -A UPD_TITLE=(
  [vipmanager]='^(Download complete|Download completato|Download abgeschlossen|Descarga completada|Téléchargement complété|Downloaden voltooid|Pobieranie zakończone|Transferência concluída|Загрузка завершена|İndirme tamamlandı)$'
  [safemanager]='^(Aggiornamento Safemanager|Safemanager update|Safemanager-update|Actualización de Safemanager|Mise à jour de Safemanager)$'
  [simpleprog]='^SimpleProg$' )
declare -A UPD_NAME=( [vipmanager]=setup [safemanager]=Setup [simpleprog]=update )
declare -A UPD_PATH=( [vipmanager]='\\VIPManagerInstaller\\setup\.exe$' [safemanager]='\\Temp\\.*\\Setup\\Setup\.exe$'
                      [simpleprog]='\\Temp\\(.*\\)?update\.exe$' )
declare -A UPD_GATED=( [simpleprog]=1 )
declare -A UPD_FEED=( [simpleprog]="https://staticpro.comelitgroup.com/filescms/SimpleProg/SimpleProg.xml" )
if [[ -z "${SEPARATE_BOTTLES:-}" ]]; then
  for t in "${ALL_TARGETS[@]}"; do BOTTLE[$t]="$SHARED_BOTTLE"; RUNNER[$t]="$LATEST_RUNNER"; done
fi

declare -A RUNNER_URL=(
  [$LATEST_RUNNER]="https://github.com/Kron4ek/Wine-Builds/releases/download/11.0/wine-11.0-staging-amd64.tar.xz"
)

# Step weights for the overall percentage (roughly proportional to duration)
declare -A WEIGHT=( [preflight]=4 [runner]=4 [create]=2 [serial]=1 [install]=6 [update]=6 [downgrade]=8 [reinstall]=8 [replace]=8
                    [backup]=6 [corefonts]=2 [tahoma]=1 [vcrun2022]=3 [gdiplus]=8 [dotnet48]=20 )

# -----------------------------------------------------------------------------
# Output and progress
# -----------------------------------------------------------------------------
c_ok()   { printf '\e[32m✔ %s\e[0m\n' "$*"; }
c_info() { printf '\e[36m➜ %s\e[0m\n' "$*"; }
c_warn() { printf '\e[33m⚠ %s\e[0m\n' "$*"; }
c_err()  { printf '\e[31m✖ %s\e[0m\n' "$*" >&2; }
die()    { c_err "$*"; exit 1; }
trap 'c_err "Error at line $LINENO (command: $BASH_COMMAND). See logs in $LOG_DIR"' ERR

is_tty()   { [[ -t 0 && -t 1 ]]; }
ask_yes()  { is_tty || return 1; local a; read -r -p "$1 [y/N] " a; [[ "$a" =~ ^[YySs]$ ]]; }
pause()    { is_tty || die "$1"; read -r -p "$1 Press Enter to continue... " _; }
mb()       { awk -v b="${1:-0}" 'BEGIN{printf "%.0f MB", b/1048576}'; }
fmt_time() { printf '%02d:%02d' $(( $1 / 60 )) $(( $1 % 60 )); }
matches() {  # case-insensitive glob match on the file name
  local f r=1; f="$(basename "$1")"
  shopt -s nocasematch; if [[ "$f" == $2 ]]; then r=0; fi; shopt -u nocasematch
  return $r
}
fix_perms() {  # <dir>: archives can store read-only folders or files writable by everyone
  chmod -R u+rwX,go-w "$1" 2>/dev/null || true
}

TOTAL_W=0; DONE_W=0; STEP=0; TOTAL_STEPS=0
w_of() { echo "${WEIGHT[$1]:-3}"; }
plan() { TOTAL_STEPS=$((TOTAL_STEPS + 1)); TOTAL_W=$((TOTAL_W + $(w_of "$1"))); }
pct()  { local p=$(( TOTAL_W > 0 ? DONE_W * 100 / TOTAL_W : 100 )); echo $(( p > 100 ? 100 : p )); }
step_begin() { STEP=$((STEP + 1)); printf '\e[1;34m[%3d%%] (%d/%d)\e[0m \e[36m%s\e[0m\n' "$(pct)" "$STEP" "$TOTAL_STEPS" "$2"; }
step_end()   { DONE_W=$((DONE_W + $(w_of "$1"))); }
progress_bar() {
  local p n j bar=""; p=$(pct); n=$(( p / 4 ))
  for ((j = 0; j < 25; j++)); do if (( j < n )); then bar+="#"; else bar+="."; fi; done
  printf '\e[1;34m[%s] %3d%%\e[0m\n' "$bar" "$p"
}

# Runs a command in background (output to <log>) with a live status line.
# WATCH_FILE/EXPECT_SIZE: show download size, %, speed and ETA of that file;
# otherwise show the file being written in the winetricks cache.
run_live() {
  local log="$1"; shift
  local wfile="${WATCH_FILE:-}" expect="${EXPECT_SIZE:-0}"
  : >"$log"
  ( trap - ERR; "$@" ) >>"$log" 2>&1 &
  local pid=$! start=$SECONDS spin='|/-\' k=0 cols last dl sz psz=0 pt=$SECONDS spd=0
  cols=$(( $(tput cols 2>/dev/null || echo 100) - 2 ))
  while kill -0 "$pid" 2>/dev/null; do
    last="$(grep -aE '^(Executing (w_do_call|load_|.*wine.* (/q|/quiet|/passive|/install))|Downloading |Saving )' "$log" \
            | tail -1 | sed -E 's#^Downloading (https?://[^ ]*/)?([^ /]+).*#download \2#; s#^Executing ##; s#/home/[^ ]*/##g' \
            | cut -c1-50)" || true
    if [[ -n "$wfile" ]]; then
      sz=$(stat -c %s "$wfile" 2>/dev/null || echo 0)
      if (( SECONDS > pt )); then spd=$(( (sz - psz) / (SECONDS - pt) )); psz=$sz; pt=$SECONDS; fi
      if (( expect > 0 )); then
        dl="$(awk -v s="$sz" -v e="$expect" -v v="$spd" 'BEGIN{ eta = v > 0 ? (e - s) / v : 0
              printf "%.0f/%.0f MB  %d%%  %.1f MB/s  ETA %02d:%02d", s/1048576, e/1048576, s*100/e, v/1048576, eta/60, eta%60 }')"
      else dl="$(mb "$sz")"; fi
    else
      dl="$(find "$WT_CACHE" -type f -newermt '5 seconds ago' -printf '%s %f\n' 2>/dev/null \
            | sort -rn | head -1 | awk '{printf "%s %.0f MB", $2, $1/1048576}')" || true
    fi
    k=$(( (k + 1) % 4 ))
    printf '\r\e[K    %s %s  %s%s' "${spin:k:1}" "$(fmt_time $((SECONDS - start)))" \
      "${last:-working...}" "${dl:+  [↓ $dl]}" | cut -c1-"$cols" | tr -d '\n'
    sleep 1
  done
  printf '\r\e[K'
  local rc=0 l
  wait "$pid" || rc=$?
  while IFS= read -r l; do c_warn "${l#comelit-bottles: }"; done < <(grep -a '^comelit-bottles: ' "$log" 2>/dev/null || true)
  return "$rc"
}

# Runs a command in foreground keeping its own progress output, with a copy in <log>
run_visible() {
  local log="$1"; shift
  if is_tty && command -v script >/dev/null; then script -qfec "$(printf '%q ' "$@")" "$log"
  else "$@" 2>&1 | tee "$log"; fi
}

http_head() {  # <url>: "status content-type size" of the final response
  { pro_curl -sSIL -m 30 -A "$UA" "$1" 2>/dev/null || true; } | tr -d '\r' | awk '
    /^HTTP\// { c = $2; t = "-"; s = 0 }
    tolower($1) == "content-type:" { t = $2 }
    tolower($1) == "content-length:" { s = $2 }
    END { print (c == "" ? "000" : c), (t == "" ? "-" : t), s + 0 }'
}
http_size() {  # Content-Length of a URL (0 if unknown)
  local h; h="$(http_head "$1")"
  if [[ "$h" == 2* ]]; then echo "${h##* }"; else echo 0; fi
}

# -----------------------------------------------------------------------------
# Bottles / Wine
# -----------------------------------------------------------------------------
bcli()            { flatpak run --command=bottles-cli "$APP_ID" "$@"; }
bottles_running() {  # the Bottles window is open (the script's own sandboxes do not count)
  local roots
  roots="$(flatpak ps --columns=application,pid 2>/dev/null | awk -v a="$APP_ID" '$1 == a { print $2 }')" || true
  [[ -n "$roots" ]] || return 1
  ps -eo pid=,ppid=,args= | awk -v roots="$roots" '
    BEGIN { n = split(roots, r, "\n"); for (i = 1; i <= n; i++) keep[r[i]] = 1 }
    { pid[NR] = $1; ppid[NR] = $2; $1 = $2 = ""; args[NR] = $0 }
    END { do { c = 0; for (i = 1; i <= NR; i++) if (!keep[pid[i]] && keep[ppid[i]]) { keep[pid[i]] = 1; c = 1 } } while (c)
          for (i = 1; i <= NR; i++) if (keep[pid[i]] && args[i] ~ /(^|\/)bottles( |$)/) f = 1
          exit !f }'
}
bottle_exists()   { [[ -f "$BOTTLES_DIR/$1/bottle.yml" ]]; }
runner_of()       { sed -n 's/^Runner:[[:space:]]*//p' "$BOTTLES_DIR/$1/bottle.yml" | tr -d "'\""; }

WINE_TIMEOUT="${WINE_TIMEOUT:-1800}"
[[ "$WINE_TIMEOUT" =~ ^[1-9][0-9]*$ ]] || WINE_TIMEOUT=1800
WINE_FNS='wine_ps() { local p; for p in /proc/[0-9]*/cmdline; do tr "\0" " " <"$p" 2>/dev/null; echo; done | sed "s/ *\$//" \
  | grep -aiE "^[a-z]:[\\/]" | grep -aivE "[\\/](services|plugplay|winedevice|svchost|rpcss|explorer|conhost|start)\.exe( |\$)" | sort -u; }
wine_stop() { echo "comelit-bottles: timeout: $1 did not end in $WINE_TIMEOUT s: stopped. Windows processes left:"; wine_ps | sed "s/^/comelit-bottles:   /"; wineserver -k; }
wine_run() { timeout "$WINE_TIMEOUT" "$@"; local r=$?; [ "$r" != 124 ] || wine_stop "${1##*/} ${2##*[\\/]}"; return "$r"; }
wine_wait() { timeout "$WINE_TIMEOUT" wineserver -w || wine_stop "the Wine session"; }
'

bsh() {  # bsh <bottle> <command>: bash inside the Bottles sandbox (BSH_RUNNER overrides the runner)
  local b="$1" own r pre=""; shift
  own="$(runner_of "$b")"; r="$RUNNERS_DIR/${BSH_RUNNER:-$own}/bin"
  # two Wine versions cannot share a prefix at the same time: wait for the bottle's own wineserver
  [[ -z "${BSH_RUNNER:-}" || "$BSH_RUNNER" == "$own" ]] || pre="timeout $WINE_TIMEOUT '$RUNNERS_DIR/$own/bin/wineserver' -w 2>/dev/null; "
  flatpak run --command=bash --env=WINEPREFIX="$BOTTLES_DIR/$b" --env=WINE="$r/wine" \
    --env=WINESERVER="$r/wineserver" --env=WINEDEBUG="${WINEDEBUG:--all}" --env=WINE_TIMEOUT="$WINE_TIMEOUT" \
    --env=PATH="$r:/app/bin:/usr/bin:/bin" "$APP_ID" -c "$WINE_FNS$pre$*"
}

prefix_busy() { pgrep -f "$BOTTLES_DIR/$1/drive_c" >/dev/null 2>&1; }  # a program of the bottle is running

# wineserver writes user.reg when it exits: without waiting, the next change reads it stale
# (with a program running there is nothing to wait for: it reads the live registry).
wine_reg_run() {  # <bottle> <reg command>
  local w="; timeout 10 wineserver -w"
  if prefix_busy "$1"; then w=""; fi
  bsh "$1" "$2$w" >>"$LOG_DIR/$1-reg.log" 2>&1 || true
}
wine_reg() {  # wine_reg <bottle> <key> <value> <type> <data>
  wine_reg_run "$1" "wine reg add '$2' /v '$3' /t $4 /d '$5' /f"
}
set_winver() { wine_reg "$1" 'HKCU\Software\Wine' Version REG_SZ "$WIN_VERSION"; }

wait_bottles_closed() {
  bottles_running || return 0
  pause "Close the Bottles window so the bottle configuration can be changed."
  bottles_running && c_warn "Bottles still looks open: continuing anyway" || true
}

reg_uninstall_value() {  # <target> <DisplayVersion|key>: from the bottle's uninstall registry
  local reg="$BOTTLES_DIR/${BOTTLE[$1]}/system.reg"
  [[ -f "$reg" ]] || return 0
  awk -v re="${NAME_RE[$1]}" -v want="$2" '
    function hit() { r = (want == "key") ? k : v; if (tolower(n) ~ re && r != "") { print r; found = 1; exit } }
    /^\[/ { hit(); n = v = k = ""
            if ($0 ~ /\\\\Uninstall\\\\[{]/) { k = $0; sub(/.*\\\\Uninstall\\\\/, "", k); sub(/\].*/, "", k) } }
    /^"DisplayName"=/    { n = $0 }
    /^"DisplayVersion"=/ { v = $0; sub(/^"DisplayVersion"="/, "", v); sub(/"$/, "", v) }
    END { if (!found) hit() }' "$reg"
}
version_of()       { reg_uninstall_value "$1" DisplayVersion; }
msi_product_code() { reg_uninstall_value "$1" key; }

ver_cmp() {  # <a> <b>: -1, 0 or 1; missing parts count as 0, 3.0.0.88 (Comelit Pro) == 3.0.88 (MSI)
  awk -v a="$1" -v b="$2" 'BEGIN {
    na = split(a, x, "."); nb = split(b, y, ".")
    if (na == 4 && nb == 3 && x[3] + 0 == 0) { x[3] = x[4]; na = 3 }
    if (nb == 4 && na == 3 && y[3] + 0 == 0) { y[3] = y[4]; nb = 3 }
    n = (na > nb) ? na : nb; r = 0
    for (i = 1; i <= n && r == 0; i++) {
      p = (i <= na) ? x[i] + 0 : 0; q = (i <= nb) ? y[i] + 0 : 0
      if (p != q) r = (p < q) ? -1 : 1
    }
    print r }'
}
same_version() { [[ -n "$1" && -n "$2" && "$(ver_cmp "$1" "$2")" == 0 ]]; }

dotnet_ok() {  # real .NET Framework >= 4.7.2 (wine-mono leaves fake registry keys)
  local fw="$BOTTLES_DIR/$1/drive_c/windows/Microsoft.NET/Framework/v4.0.30319"
  [[ -f "$fw/clr.dll" && -f "$fw/ngen.exe" ]] || return 1
  awk '/^\[/ { f = ($0 ~ /^\[Software\\\\Microsoft\\\\NET Framework Setup\\\\NDP\\\\v4\\\\Full\]/) }
       f && /^"Release"=dword:/ { sub(/.*dword:/, ""); print; exit }' "$BOTTLES_DIR/$1/system.reg" 2>/dev/null \
    | { read -r h && (( 16#${h:-0} >= 461808 )); }
}

# On recent Wine, winetricks' .NET installers fail ("ngen.exe not found") and so do Advanced
# Installer custom actions (AI_AppSearchEx): dependencies and installers run with the newest
# soda/caffe runner, then the bottle moves to LATEST_RUNNER.
deps_runner() {
  local r
  r="$(ls -1d "$RUNNERS_DIR"/soda-* "$RUNNERS_DIR"/caffe-* 2>/dev/null | sort -V | tail -1)" || true
  basename "${r:-$LATEST_RUNNER}"
}

# Installer helpers hosted by rundll32 request .NET 2.0, which is not installed: use .NET 4.
dotnet_host_config() {
  local d f
  for d in system32 syswow64; do
    f="$BOTTLES_DIR/$1/drive_c/windows/$d/rundll32.exe.config"
    [[ -d "$(dirname "$f")" && ! -f "$f" ]] || continue
    printf '%s\r\n' '<?xml version="1.0" encoding="utf-8"?>' '<configuration>' \
      '  <startup useLegacyV2RuntimeActivationPolicy="true">' '    <supportedRuntime version="v4.0"/>' \
      '  </startup>' '</configuration>' >"$f"
  done
}

# The .NET optimization service keeps every Wine session (and wineserver -w) busy.
dotnet_no_ngen_service() {  # <bottle>
  local b="$1" s v
  for s in clr_optimization_v4.0.30319_32 clr_optimization_v4.0.30319_64; do
    v="$(K="[System\\\\ControlSet001\\\\Services\\\\$s]" awk 'index($0, ENVIRON["K"]) == 1 { f = 1; next }
           /^\[/ { f = 0 } f && /^"Start"=dword:/ { sub(/.*dword:/, ""); print; exit }' "$BOTTLES_DIR/$b/system.reg")" || true
    [[ -n "$v" && "$v" != 00000004 ]] || continue
    wine_reg "$b" "HKLM\\System\\CurrentControlSet\\Services\\$s" Start REG_DWORD 4
    c_ok "$b: .NET optimization service $s off"
  done
}

installed_exe() {
  local root="$BOTTLES_DIR/${BOTTLE[$1]}/drive_c"
  find "$root/Program Files" "$root/Program Files (x86)" -type f -iregex ".*${NAME_RE[$1]}[^/]*\.exe" \
       ! -iname '*unins*' ! -iname '*setup*' ! -iname '*update*' ! -iname '*crash*' ! -iname '*.vshost.exe' \
       2>/dev/null | head -1 || true
}
# One Wine desktop window keeps the programs' layered windows (DevExpress shadows) in the right
# stacking order with the host windows.
# The desktop window shows its own background around the programs, stays open until they all
# exit and is sized by Wine: off unless Wine windows show through other windows.
set_virtual_desktop() {  # VIRTUAL_DESKTOP, else the last value given, else 0
  local b="$1" f="$STATE_DIR/virtual-desktop" v res
  v="${VIRTUAL_DESKTOP:-$(cat "$f" 2>/dev/null || echo 0)}"
  [[ "$v" =~ ^(0|1|[0-9]+x[0-9]+)$ ]] || { [[ -z "$v" ]] || c_warn "VIRTUAL_DESKTOP=$v not valid: using 0"; v=0; }
  [[ -z "${VIRTUAL_DESKTOP:-}" ]] || echo "$v" >"$f"
  if [[ "$v" == 0 ]]; then
    wine_reg_run "$b" "wine reg delete 'HKCU\\Software\\Wine\\Explorer' /v Desktop /f"
    c_ok "$b: virtual desktop off"; return
  fi
  res="$v"
  [[ "$res" =~ ^[0-9]+x[0-9]+$ ]] || res="$(xrandr --current 2>/dev/null | awk '/\*/ { print $1; exit }')" || true
  [[ "$res" =~ ^[0-9]+x[0-9]+$ ]] || res="1920x1080"
  wine_reg "$b" 'HKCU\Software\Wine\Explorer' Desktop REG_SZ "$b"
  wine_reg "$b" 'HKCU\Software\Wine\Explorer\Desktops' "$b" REG_SZ "$res"
  c_ok "$b: virtual desktop $res"
}

# Wine answers WM_TAKE_FOCUS by minimizing a window the window manager leaves unfocused,
# as happens when the loading window that had the focus is destroyed.
set_window_focus() {  # <bottle>: TAKE_FOCUS=1 gives the protocol back to Wine
  local v=N; [[ -z "${TAKE_FOCUS:-}" ]] || v=Y
  wine_reg "$1" 'HKCU\Software\Wine\X11 Driver' UseTakeFocus REG_SZ "$v"
  if [[ "$v" == N ]]; then c_ok "$1: focus of the windows left to the window manager"
  else c_ok "$1: focus of the windows taken by Wine"; fi
}

# The Wine theme draws its own title bar: decorated by the window manager too, every
# window has two frames. The Bottles setting writes the same value: kept in sync.
set_window_frame() {  # <bottle>: DECORATED=1 puts the window manager frame back
  local v=N p=false
  [[ "${DECORATED:-0}" != 1 ]] || { v=Y; p=true; }
  bcli edit -b "$1" --params "decorated:$p" >>"$LOG_DIR/$1-edit.log" 2>&1 || true
  wine_reg "$1" 'HKCU\Software\Wine\X11 Driver' Decorated REG_SZ "$v"
  if [[ "$v" == N ]]; then c_ok "$1: one window frame, drawn by Wine"
  else c_ok "$1: windows framed by the window manager"; fi
}

bottle_has_programs() {
  local t; for t in "${ALL_TARGETS[@]}"; do [[ "${BOTTLE[$t]}" == "$1" && -n "$(installed_exe "$t")" ]] && return 0; done; return 1
}

# -----------------------------------------------------------------------------
# Comelit Pro
# -----------------------------------------------------------------------------
# Account: email and password are asked on the terminal when needed and used for
# this run only; the session lives in a temporary folder removed at exit.
PRO_LOGIN_URL="https://apipro.comelitgroup.com/v2/auth/login"
PRO_API_KEY="comelit-pro"
PRO_CURL=(); PRO_DL_TOKEN=""; PRO_TRIED=""; PRO_EMAIL=""; PRO_TMP=""; PRO_URL=""; PRO_SIZE=0

pro_curl() {  # curl, with the session only towards comelitgroup.com
  local a u=""
  for a in "$@"; do [[ "$a" != http* ]] || u="$a"; done
  if (( ${#PRO_CURL[@]} )) && [[ "$u" =~ ^https://([^/?#]+\.)?comelitgroup\.com([/?#:]|$) ]]; then
    curl "${PRO_CURL[@]}" "$@"
  else curl "$@"; fi
}

json_str() { local s="${1//\\/\\\\}"; s="${s//\"/\\\"}"; printf '"%s"' "$s"; }
json_get() {  # <key> <json>: first string or number value of the key
  { grep -oE "\"$1\"[[:space:]]*:[[:space:]]*(\"[^\"]*\"|[0-9]+)" <<<"$2" || true; } | head -1 \
    | sed -E 's/^[^:]*:[[:space:]]*"?//; s/"$//'
}

pro_session() {  # <access token> <download token>: curl options kept off the command line
  if [[ -z "$PRO_TMP" ]]; then PRO_TMP="$(mktemp -d)"; trap 'rm -rf "$PRO_TMP"' EXIT; fi
  ( umask 077
    printf '.comelitgroup.com\tTRUE\t/\tTRUE\t0\tjwt_token_prod\t%s\n' "$1" >"$PRO_TMP/cookies"
    printf 'header = %s\ncookie = %s\n' "$(json_str "Authorization: Bearer $1")" "$(json_str "$PRO_TMP/cookies")" >"$PRO_TMP/curlrc" )
  PRO_CURL=(-K "$PRO_TMP/curlrc"); PRO_DL_TOKEN="$2"
}

pro_login() {  # once per run (again if the session expires)
  local pass e hint resp tok msg n
  [[ -z "$PRO_TRIED" ]] || return 1
  PRO_TRIED=1
  is_tty || { c_warn "Comelit Pro sign-in needed: run the script from a terminal"; return 1; }
  c_info "Comelit Pro sign-in"
  for n in 1 2 3; do
    if [[ -n "$PRO_EMAIL" ]]; then hint="[$PRO_EMAIL]"; else hint="(Enter to skip)"; fi
    read -r -p "  Email $hint: " e || { echo; return 1; }
    PRO_EMAIL="${e:-$PRO_EMAIL}"
    [[ -n "$PRO_EMAIL" ]] || { c_warn "Comelit Pro sign-in skipped"; return 1; }
    read -r -s -p "  Password: " pass || { echo; return 1; }
    echo
    [[ -n "$pass" ]] || continue
    resp="$(printf '{"email":%s,"password":%s}' "$(json_str "$PRO_EMAIL")" "$(json_str "$pass")" \
      | curl -sS -m 30 -A "$UA" -H "Api-Key: $PRO_API_KEY" -H 'Content-Type: application/json' \
             -H 'Accept: application/json' --data-binary @- "$PRO_LOGIN_URL" 2>&1)" || true
    pass=""
    tok="$(json_get access_token "$resp")"
    if [[ -n "$tok" ]]; then
      pro_session "$tok" "$(json_get ccstoken "$resp")"
      c_ok "Signed in to Comelit Pro as $PRO_EMAIL"
      return 0
    fi
    [[ "$resp" == *"{"* ]] || { c_warn "Comelit Pro sign-in: server not reachable"; return 1; }
    msg="$(json_get message "$resp")"
    c_warn "Comelit Pro sign-in failed${msg:+: $msg}"
  done
  return 1
}

fetch_page() {  # <url> <file>: prints the HTTP status (000 = not reachable)
  pro_curl -sSL -m 60 -A "$UA" -o "$2" -w '%{http_code}' "$1" 2>/dev/null || true
}
needs_auth() {  # <http_head output> of a file: refused, or a login page instead of the file
  [[ "$1" =~ ^40[13]\  || "$1" =~ ^2[0-9][0-9]\ text/html ]]
}
pro_file_url() {  # <url>: sets PRO_URL (URL to download the file with) and PRO_SIZE
  local u="$1" h
  h="$(http_head "$u")"
  if needs_auth "$h" && pro_login; then h="$(http_head "$u")"; fi
  if needs_auth "$h" && [[ -n "$PRO_DL_TOKEN" ]]; then
    if [[ "$u" == *\?* ]]; then u+="&token=$PRO_DL_TOKEN"; else u+="?token=$PRO_DL_TOKEN"; fi
    h="$(http_head "$u")"
  fi
  PRO_URL="$u"; PRO_SIZE=0
  if [[ "$h" == 2* ]] && ! needs_auth "$h"; then PRO_SIZE="${h##* }"; fi
}
pro_download() {  # <target> <file>: resumable download, signing in again if the session expired
  local t="$1" log="$LOG_DIR/download-$1.log" n
  for n in 1 2; do
    WATCH_FILE="$2" EXPECT_SIZE="${R_SIZE[$t]}" \
      run_live "$log" pro_curl -fL --retry 3 -A "$UA" -C - -o "$2" "${R_URL[$t]}" && return 0
    (( n == 1 )) && grep -qE 'returned error: 40[13]' "$log" || return 1
    (( ${#PRO_CURL[@]} )) || [[ -z "$PRO_TRIED" ]] || return 1   # signed in before: session expired
    PRO_TRIED=""; pro_login || return 1
    pro_file_url "${R_HREF[$t]}"; R_URL[$t]="$PRO_URL"; R_SIZE[$t]="$PRO_SIZE"
  done
  return 1
}

# R_STATUS: offline | unreachable | not-found | current | newer | downloaded | new | pinned
declare -A R_URL R_HREF R_FILE R_VER R_DATE R_SIZE R_LOCAL R_STATUS
remote_check() {
  local t="$1" html="$CACHE_DIR/page-$1.html" raw="" href h meta z inst code try url
  R_STATUS[$t]=offline; R_LOCAL[$t]=""; R_SIZE[$t]=0
  if [[ -n "${PIN_FILE[$t]:-}" ]]; then R_STATUS[$t]=pinned; return 0; fi
  [[ -z "${OFFLINE:-}" ]] && command -v curl >/dev/null || return 0
  for try in 1 2; do
    for url in "${PAGE[$t]}" "$PRO?s=${SEARCH[$t]// /+}"; do
      code="$(fetch_page "$url" "$html")"
      [[ "$code" != 000 ]] || { R_STATUS[$t]=unreachable; return 0; }
      while IFS= read -r h; do
        if matches "${h%%\?*}" "${ZIP[$t]}"; then raw="$h"; break; fi
      done < <([[ "$code" != 200 ]] || { grep -oE "https://[^\"'<> ]+\.zip(\?[^\"'<> ]*)?" "$html" || true; } | awk '!s[$0]++')
      [[ -z "$raw" ]] || break 2
    done
    [[ $try == 1 && "$code" =~ ^(200|401|403)$ ]] && pro_login || break
  done
  if [[ -z "$raw" ]]; then
    if [[ "$code" == 200 ]]; then R_STATUS[$t]=not-found; else R_STATUS[$t]=unreachable; fi
    return 0
  fi

  href="${raw//&amp;/&}"; R_HREF[$t]="$href"; R_FILE[$t]="$(basename "${href%%\?*}")"
  pro_file_url "$href"; R_URL[$t]="$PRO_URL"
  meta="$(awk -v h="$raw" 'BEGIN { RS = "\001" } { i = index($0, h); if (i) print substr($0, i, 4000) }' "$html" \
          | tr '\n' ' ' | grep -oE 'rel\. *[0-9][0-9.]*[0-9] *dat\. *[0-9]{8}' | head -1)" || true
  R_VER[$t]="$(sed -nE 's/^rel\. *([0-9.]+) .*/\1/p' <<<"$meta")"
  R_DATE[$t]="$(grep -oE '[0-9]{8}$' <<<"$meta")" || R_DATE[$t]=""
  R_SIZE[$t]="$PRO_SIZE"

  inst="$(version_of "$t")"
  for z in "$WORK_DIR"/*.zip "$DL_DIR"/*.zip; do   # already downloaded: version in the name or same size
    [[ -f "$z" ]] && matches "$z" "${ZIP[$t]}" || continue
    if [[ -n "${R_VER[$t]}" && "$z" == *"-${R_VER[$t]}.zip" ]]; then R_LOCAL[$t]="$z"; break; fi
    (( R_SIZE[$t] > 0 )) && [[ "$(stat -Lc %s "$z")" == "${R_SIZE[$t]}" ]] || continue
    # same size as the installed zip but a different version: not the same file
    if [[ -n "$inst" && "$(cat "$STATE_DIR/$t.state" 2>/dev/null)" == "$(fingerprint "$z")" ]] \
       && ! same_version "$inst" "${R_VER[$t]:-x}"; then continue; fi
    R_LOCAL[$t]="$z"; break
  done
  if [[ -z "${REINSTALL:-}" ]] && same_version "$inst" "${R_VER[$t]:-x}"; then R_STATUS[$t]=current
  elif [[ -n "$inst" && -n "${R_VER[$t]}" && "$(ver_cmp "$inst" "${R_VER[$t]}")" == 1 ]]; then R_STATUS[$t]=newer
  elif [[ -n "${R_LOCAL[$t]}" ]]; then R_STATUS[$t]=downloaded
  elif (( R_SIZE[$t] == 0 )) && find_zip "$t" >/dev/null; then R_STATUS[$t]=downloaded
  else R_STATUS[$t]=new; fi
}

download_zip() {
  local t="$1" key="download_$1" dest part got
  dest="$WORK_DIR/${R_FILE[$t]%.zip}-${R_VER[$t]:-${R_DATE[$t]:-$(date +%Y%m%d)}}.zip"
  [[ -e "$dest" ]] && dest="${dest%.zip}-$(date +%H%M%S).zip"
  part="$dest.part"
  step_begin "$key" "Download ${R_FILE[$t]} ${R_VER[$t]:+rel. ${R_VER[$t]} }from Comelit Pro ($(mb "${R_SIZE[$t]}"))"
  if ! pro_download "$t" "$part"; then
    c_warn "Download failed (log: $LOG_DIR/download-$t.log): run again to resume. Using local zips if any."
  else
    got="$(stat -c %s "$part")"
    if { (( R_SIZE[$t] > 0 )) && [[ "$got" != "${R_SIZE[$t]}" ]]; } || ! unzip -l "$part" >/dev/null 2>&1; then
      rm -f "$part"; c_warn "Downloaded file is corrupted: removed, run again to retry"
    else
      mv -f "$part" "$dest"; R_LOCAL[$t]="$dest"; c_ok "Downloaded $(basename "$dest") ($(mb "$got"))"
    fi
  fi
  step_end "$key"
}

cleanup_zips() {  # keep the newest KEEP_ZIPS zips of a program in the script folder
  local t="$1" z n=0
  while IFS= read -r z; do
    matches "$z" "${ZIP[$t]}" || continue
    if (( ++n > KEEP_ZIPS )); then rm -f "$z"; c_info "Removed old installer $(basename "$z")"; fi
  done < <(ls -1t "$WORK_DIR"/*.zip 2>/dev/null)
}

# -----------------------------------------------------------------------------
# Script updates (GitHub)
# -----------------------------------------------------------------------------
# The latest release is checked at every run: with confirmation a clone is fast forwarded
# to its tag, otherwise the files of the release replace the current ones (saved in backups/).
GH_REPO="${HOMEPAGE#*://github.com/}"
GH_API="https://api.github.com/repos/$GH_REPO"
SELF="$WORK_DIR/$(basename "${BASH_SOURCE[0]}")"
SELF_TAG=""; SELF_VER=""; SELF_TARBALL=""

self_release() {  # latest release: sets SELF_TAG, SELF_VER and SELF_TARBALL
  local json
  json="$(curl -fsSL -m 30 -A "$UA" -H 'Accept: application/vnd.github+json' \
          "$GH_API/releases/latest" 2>/dev/null)" || return 1
  SELF_TAG="$(json_get tag_name "$json")"
  SELF_TARBALL="$(json_get tarball_url "$json")"
  SELF_VER="$(name_version "$SELF_TAG")"
  [[ -n "$SELF_TAG" && -n "$SELF_VER" ]]
}

self_git_update() {  # clone: fast forward to the release tag
  local log="$LOG_DIR/self-update.log" g=(git -C "$WORK_DIR")
  if [[ -n "$("${g[@]}" status --porcelain --untracked-files=no 2>/dev/null)" ]]; then
    c_warn "Changed files in $WORK_DIR: update the clone yourself (git pull). Nothing changed."; return 1
  fi
  "${g[@]}" fetch --quiet --tags origin >"$log" 2>&1 \
    && "${g[@]}" merge --quiet --ff-only "$SELF_TAG" >>"$log" 2>&1 && return 0
  c_warn "git could not update the clone (log: $log): update it yourself (git pull). Nothing changed."
  return 1
}

self_files_update() {  # not a clone: files of the release, the previous ones saved in backups/
  local tmp top f b r=0 saved="" new=() old=() bak="$BACKUP_DIR/script-$VERSION-$(date +%Y%m%d-%H%M%S).tar.gz"
  [[ -n "$SELF_TARBALL" ]] || { c_warn "Release $SELF_TAG without source archive: download it from $HOMEPAGE"; return 1; }
  tmp="$(mktemp -d)"; top=""
  if curl -fsSL -m 600 -A "$UA" -o "$tmp/src.tar.gz" "$SELF_TARBALL" && tar -xzf "$tmp/src.tar.gz" -C "$tmp"; then
    top="$(find "$tmp" -mindepth 1 -maxdepth 1 -type d | head -1)"
  fi
  if [[ -z "$top" || ! -f "$top/$(basename "$SELF")" ]]; then
    rm -rf "$tmp"; c_warn "Download of $SELF_TAG failed: nothing changed"; return 1
  fi
  while IFS= read -r f; do
    new+=("$f"); b="$(basename "$f")"; [[ ! -f "$WORK_DIR/$b" ]] || old+=("$b")
  done < <(find "$top" -maxdepth 1 -type f | sort)
  (( ${#old[@]} == 0 )) || tar -czf "$bak" -C "$WORK_DIR" "${old[@]}" 2>/dev/null || true
  [[ ! -f "$bak" ]] || saved=" (previous files: ${bak#"$WORK_DIR"/})"
  for f in "${new[@]}"; do   # replaced by rename: bash keeps reading the file of the running script
    b="$(basename "$f")"
    cp -p "$f" "$WORK_DIR/.$b.new" && mv -f "$WORK_DIR/.$b.new" "$WORK_DIR/$b" || { rm -f "$WORK_DIR/.$b.new"; r=1; }
  done
  rm -rf "$tmp"
  (( r == 0 )) || { c_warn "Some files could not be replaced in $WORK_DIR$saved"; return 1; }
  chmod u+x "$SELF"
  [[ -z "$saved" ]] || c_info "Files of $VERSION saved in ${bak#"$WORK_DIR"/}"
}

self_update() {  # <arguments to restart with>: check, ask, replace the files, restart
  local force="${FORCE_SELF_UPDATE:-}"
  [[ -z "${SELF_UPDATED:-}" ]] || return 0                       # already updated in this run
  [[ -n "$force" || ( -z "${NO_SELF_UPDATE:-}" && -z "${OFFLINE:-}" ) ]] || return 0
  command -v curl >/dev/null 2>&1 || return 0
  if ! self_release; then
    [[ -z "$force" ]] || c_warn "No release found for $GH_REPO on GitHub, or GitHub is not reachable"
    return 0
  fi
  if [[ "$(ver_cmp "$SELF_VER" "$VERSION")" != 1 ]]; then
    c_ok "The script is up to date (version $VERSION, latest release: $SELF_VER)"
    return 0
  fi
  c_warn "New version of the script: $SELF_VER (installed: $VERSION)"
  c_info "  $HOMEPAGE/releases/tag/$SELF_TAG"
  if [[ -z "${SELF_UPDATE:-}" ]] && ! ask_yes "Download and install it now?"; then
    c_info "Update skipped (SELF_UPDATE=1 installs it without asking, NO_SELF_UPDATE=1 stops the check)"
    return 0
  fi
  c_info "Updating the script to $SELF_VER"
  if git -C "$WORK_DIR" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    self_git_update || return 0
  else
    self_files_update || return 0
  fi
  c_ok "Script updated to $SELF_VER"
  [[ -z "${SELF_NO_RESTART:-}" ]] || { c_info "Run the script again to use the new version"; return 0; }
  c_info "Restarting$([[ $# -eq 0 ]] || echo ": $(basename "$SELF") $*")"
  echo
  export SELF_UPDATED=1
  exec "$SELF" "$@"
}

# -----------------------------------------------------------------------------
# Host prerequisites
# -----------------------------------------------------------------------------
pkg_install() {
  local pkgs=("$@") mgr
  for mgr in apt-get dnf pacman zypper ""; do command -v "$mgr" >/dev/null 2>&1 && break; done
  [[ -n "$mgr" ]] || die "No supported package manager found. Install manually: ${pkgs[*]}"
  [[ "$mgr" == apt-get ]] && pkgs=("${pkgs[@]/#xz/xz-utils}")
  c_info "Installing host packages with $mgr (sudo password may be asked): ${pkgs[*]}"
  case "$mgr" in
    apt-get) sudo apt-get update -qq && sudo apt-get install -y "${pkgs[@]}" ;;
    dnf)     sudo dnf install -y "${pkgs[@]}" ;;
    pacman)  sudo pacman -S --needed --noconfirm "${pkgs[@]}" ;;
    zypper)  sudo zypper --non-interactive install "${pkgs[@]}" ;;
  esac
}

ensure_host_tools() {
  local missing=() c
  for c in flatpak curl unzip tar xz; do command -v "$c" >/dev/null || missing+=("$c"); done
  command -v icotool >/dev/null && command -v wrestool >/dev/null || missing+=(icoutils)   # menu icons
  (( ${#missing[@]} == 0 )) || pkg_install "${missing[@]}"
  c_ok "Host tools: flatpak curl unzip tar xz icoutils"
}

ensure_bottles() {
  # Bottles is installed in the user scope: a flathub remote of the system scope is not
  # enough, the install would fail with "No remote refs found for 'flathub'".
  flatpak remotes --user --columns=name 2>/dev/null | grep -qx flathub \
    || flatpak remote-add --user --if-not-exists flathub "$FLATHUB_URL"
  if ! flatpak info "$APP_ID" >/dev/null 2>&1; then
    c_info "Installing Bottles and its runtimes from Flathub"
    run_visible "$LOG_DIR/bottles-install.log" flatpak install -y --user flathub "$APP_ID"
  elif [[ -z "${SKIP_UPDATE:-}" ]]; then
    c_info "Updating Bottles and its runtimes"
    run_visible "$LOG_DIR/bottles-update.log" flatpak update -y "$APP_ID" \
      || c_warn "Bottles update failed (log: $LOG_DIR/bottles-update.log), continuing"
  fi
  c_ok "Bottles $(flatpak info "$APP_ID" | sed -n 's/.*Version: //p')"

  flatpak override --user --filesystem="$DL_DIR" --filesystem="$WORK_DIR" --device=all "$APP_ID"
  c_ok "Flatpak permissions: $DL_DIR, USB/serial devices"

  if [[ -z "$(ls -A "$RUNNERS_DIR" 2>/dev/null)" || -z "$(ls -A "$BOTTLES_DATA/dxvk" 2>/dev/null)" ]]; then
    c_warn "Bottles first-run setup not done: complete the welcome wizard, then close Bottles."
    flatpak run "$APP_ID" >/dev/null 2>&1 &
    pause "Bottles first-run setup required."
    [[ -n "$(ls -A "$RUNNERS_DIR" 2>/dev/null)" ]] || die "No Wine runner in Bottles: complete its first-run setup."
  fi
}

ensure_dialout() {
  id -nG | tr ' ' '\n' | grep -qxE 'dialout|uucp' && return 0
  if getent group dialout | cut -d: -f4 | tr ',' '\n' | grep -qxF "$USER"; then
    c_warn "Added to 'dialout': log out and back in to use serial devices."
  elif ask_yes "Add $USER to the 'dialout' group (needed for USB/serial devices)?"; then
    sudo gpasswd -a "$USER" dialout || sudo usermod -aG dialout "$USER"
    c_ok "Added to 'dialout': log out and back in to use serial devices."
  else
    c_warn "Not in 'dialout': serial devices unavailable. Fix: sudo gpasswd -a \"$USER\" dialout"
  fi
}

NET_RULE=/etc/polkit-1/rules.d/49-comelit-bottles.rules
ensure_net_control() {
  local perms
  [[ -z "${NO_NET_BRIDGE:-}" ]] || return 0
  command -v nmcli >/dev/null || { c_warn "NetworkManager (nmcli) not found: network address changes of the programs not applied"; return 0; }
  perms="$(nmcli -t -f PERMISSION,VALUE general permissions 2>/dev/null)" || return 0
  if grep -qx 'org.freedesktop.NetworkManager.network-control:yes' <<<"$perms" \
     && grep -qx 'org.freedesktop.NetworkManager.settings.modify.own:yes' <<<"$perms"; then
    c_ok "NetworkManager: address changes of the programs without password"; return 0
  fi
  if [[ "$(cat "$STATE_DIR/net-rule" 2>/dev/null)" == "$USER" ]]; then
    c_ok "NetworkManager: address changes of the programs allowed ($NET_RULE)"; return 0
  fi
  [[ -d "$(dirname "$NET_RULE")" ]] || { c_warn "polkit rules not supported: NetworkManager will ask for the password at every address change"; return 0; }
  c_info "Allowing $USER to change the network address through NetworkManager without password (sudo password may be asked)"
  if printf '%s\n' '// Generated by setup-comelit-bottles.sh: the Comelit programs change the address of the network' \
       '// interface through NetworkManager without asking for a password.' \
       'polkit.addRule(function (action, subject) {' \
       '  if ((action.id == "org.freedesktop.NetworkManager.network-control" ||' \
       '       action.id == "org.freedesktop.NetworkManager.settings.modify.own") &&' \
       "      subject.user == $(json_str "$USER") && subject.local && subject.active) {" \
       '    return polkit.Result.YES;' '  }' '});' | sudo tee "$NET_RULE" >/dev/null; then
    echo "$USER" >"$STATE_DIR/net-rule"; c_ok "NetworkManager: address changes of the programs allowed ($NET_RULE)"
  else
    c_warn "polkit rule not written: NetworkManager may ask for the password at every address change"
  fi
}

# GNOME (Mutter) and Cinnamon (Muffin) report "not responding" after 5 s; Wine windows stay
# silent while the program is busy loading. KDE Plasma, XFCE and MATE check only on close.
tune_not_responding() {
  local want=$(( ${NOT_RESPONDING_TIMEOUT:-60} * 1000 )) de schema name cur
  de="${XDG_CURRENT_DESKTOP:-${XDG_SESSION_DESKTOP:-${DESKTOP_SESSION:-}}}"; de="${de,,}"
  case "$de" in
    *cinnamon*)      schema=org.cinnamon.muffin; name=Cinnamon ;;
    *gnome*|ubuntu*) schema=org.gnome.mutter;    name=GNOME ;;
    *) return 0 ;;
  esac
  command -v gsettings >/dev/null && gsettings writable "$schema" check-alive-timeout >/dev/null 2>&1 || return 0
  cur="$(gsettings get "$schema" check-alive-timeout | awk '{ print $NF }')"
  [[ "$cur" != "$want" ]] && { (( want == 0 )) || (( cur != 0 && cur < want )); } || return 0
  [[ ! -f "$STATE_DIR/not-responding.declined" || -n "${NOT_RESPONDING_TIMEOUT:-}" ]] || return 0
  if ask_yes "Set $name's 'not responding' timeout to $(( want / 1000 )) s (now $(( cur / 1000 )) s; 0 = never)?"; then
    gsettings set "$schema" check-alive-timeout "$want"; c_ok "$name 'not responding' timeout: $(( want / 1000 )) s"
  elif is_tty; then
    touch "$STATE_DIR/not-responding.declined"
  fi
}

update_winetricks() {
  [[ -z "${SKIP_DEPS:-}" ]] || return 0
  if curl -fsSL -o "$WINETRICKS.new" "$WINETRICKS_URL"; then
    mv -f "$WINETRICKS.new" "$WINETRICKS"; chmod +x "$WINETRICKS"; c_ok "winetricks updated"
  elif [[ -x "$WINETRICKS" ]]; then c_warn "winetricks download failed, using the existing copy"
  else die "winetricks download failed"; fi
}

preflight() {
  step_begin preflight "Host prerequisites and Bottles"
  ensure_host_tools
  ensure_bottles
  ensure_dialout
  ensure_net_control
  tune_not_responding
  update_winetricks
  step_end preflight
}

# -----------------------------------------------------------------------------
# Bottle setup
# -----------------------------------------------------------------------------
ensure_runner() {
  local name="$1" url="${RUNNER_URL[$1]:-}" tarball tmp top size
  [[ -x "$RUNNERS_DIR/$name/bin/wine" ]] && return 0
  [[ -n "$url" ]] || die "Runner $name missing: install it from Bottles → Preferences → Runners."
  tarball="$CACHE_DIR/$(basename "$url")"
  if [[ ! -s "$tarball" ]]; then
    size="$(http_size "$url")"
    c_info "Downloading runner $name ($(mb "$size"))"
    WATCH_FILE="$tarball.part" EXPECT_SIZE="$size" \
      run_live "$LOG_DIR/runner-$name.log" curl -fL --retry 3 -C - -o "$tarball.part" "$url"
    mv -f "$tarball.part" "$tarball"
  fi
  mkdir -p "$RUNNERS_DIR"; tmp="$(mktemp -d "$RUNNERS_DIR/.extract.XXXXXX")"
  run_live "$LOG_DIR/runner-$name.log" tar -xJf "$tarball" -C "$tmp"
  fix_perms "$tmp"
  top="$(find "$tmp" -mindepth 1 -maxdepth 1 -type d -print -quit)"
  [[ -n "$top" ]] || { rm -rf "$tmp"; die "Runner $name: unexpected archive layout"; }
  [[ ! -e "$RUNNERS_DIR/$name" ]] || fix_perms "$RUNNERS_DIR/$name"
  rm -rf "${RUNNERS_DIR:?}/$name"; mv "$top" "$RUNNERS_DIR/$name"; rm -rf "$tmp"
  [[ -x "$RUNNERS_DIR/$name/bin/wine" ]] || die "Runner $name: bin/wine not found"
  c_ok "Runner $name installed"
}

apply_runner() {  # switch runner, keeping the prefix and its data
  local t="$1" b="${BOTTLE[$1]}" want="${RUNNER[$1]}" cur
  step_begin runner "$b: Wine runner $want"
  ensure_runner "$want"
  cur="$(runner_of "$b")"
  if [[ "$cur" == "$want" ]]; then
    c_ok "$b already uses $want"
  else
    wait_bottles_closed
    bcli edit -b "$b" --runner "$want" >>"$LOG_DIR/$b-edit.log" 2>&1 || true
    [[ "$(runner_of "$b")" == "$want" ]] || sed -i "s|^Runner:.*|Runner: $want|" "$BOTTLES_DIR/$b/bottle.yml"
    c_ok "$b: runner $cur → $want"
    run_live "$LOG_DIR/$b-wineboot.log" bsh "$b" 'wine_run wineboot -u; wine_wait' || c_warn "wineboot reported errors"
    set_winver "$b"
  fi
  step_end runner
}

create_bottle() {
  local b="$1"
  step_begin create "$b: bottle"
  if bottle_exists "$b"; then
    c_ok "Bottle $b exists: reusing it"
  else
    if [[ -e "$BOTTLES_DIR/$b" ]]; then   # folder without bottle.yml: Bottles would create "$b__NNN"
      mv "$BOTTLES_DIR/$b" "$BOTTLES_DIR/$b.leftover-$(date +%Y%m%d-%H%M%S)"
      c_warn "$BOTTLES_DIR/$b was not a valid bottle: moved to $b.leftover-*"
    fi
    run_live "$LOG_DIR/$b-new.log" bcli new --bottle-name "$b" --environment application --arch win64
    bottle_exists "$b" || die "Bottles did not create $b (log: $LOG_DIR/$b-new.log)"
    wine_reg "$b" 'HKCU\Software\Wine\WineDbg' ShowCrashDialog REG_DWORD 0
    c_ok "Bottle $b created (Application, win64)"
  fi
  bcli edit -b "$b" --win "$WIN_VERSION" >>"$LOG_DIR/$b-edit.log" 2>&1 || true
  grep -q "^Windows: $WIN_VERSION" "$BOTTLES_DIR/$b/bottle.yml" || bottles_running \
    || sed -i "s/^Windows:.*/Windows: $WIN_VERSION/" "$BOTTLES_DIR/$b/bottle.yml"
  set_winver "$b"
  step_end create
}

pending_deps() {  # winetricks verbs still to install
  local b="${BOTTLE[$1]}" v out=()
  [[ -z "${SKIP_DEPS:-}" ]] || return 0
  [[ -z "${DEPS_ONLY:-}" ]] || { echo "$DEPS_ONLY"; return 0; }
  for v in $DEPS_DEFAULT; do
    if [[ -n "${FORCE_DEPS:-}" ]] || ! grep -qxF "$v" "$BOTTLES_DIR/$b/winetricks.log" 2>/dev/null \
       || { [[ "$v" == dotnet48 ]] && ! dotnet_ok "$b"; }; then out+=("$v"); fi
  done
  echo "${out[*]:-}"
}

install_deps() {  # one winetricks run per verb
  local b="$1" v failed=() force="" runner
  [[ -z "${FORCE_DEPS:-}${DEPS_ONLY:-}" ]] || force="--force"
  runner="$(deps_runner)"
  for v in $2; do
    step_begin "$v" "$b: dependency $v ($runner)"
    if BSH_RUNNER="$runner" run_live "$LOG_DIR/$b-winetricks-$v.log" \
         bsh "$b" "WINE_TIMEOUT=$((WINE_TIMEOUT * 2)) wine_run \"$WINETRICKS\" --unattended $force $v" \
       && { [[ "$v" != dotnet48 ]] || dotnet_ok "$b"; }; then
      c_ok "$v installed"
    else
      c_warn "$v failed (log: $LOG_DIR/$b-winetricks-$v.log)"; failed+=("$v")
    fi
    step_end "$v"
  done
  set_winver "$b"   # winetricks may switch the Windows version
  (( ${#failed[@]} == 0 )) || c_warn "$b: failed: ${failed[*]}. Retry: DEPS_ONLY=\"${failed[*]}\" $0 <target>"
}

# COM ports: connected devices are mapped to COM1.. in HKLM\Software\Wine\Ports.
# /dev/serial/by-id names do not change with the USB port. The menu launcher
# repeats the mapping at every start, so the functions below must be self-contained.
com_devices() {  # connected serial devices, stable by-id names first
  local d r seen=" "
  if [[ -n "${COM_DEV:-}" ]]; then tr ',' '\n' <<<"$COM_DEV"; return; fi
  for d in /dev/serial/by-id/* /dev/ttyACM* /dev/ttyUSB*; do
    [[ -e "$d" ]] || continue
    r="$(readlink -f "$d")"; [[ "$seen" == *" $r "* ]] && continue
    seen+="$r "; echo "$d"
  done
}

com_sync() {  # <app> <prefix> <runners-dir> <state-file> <force>: prints the mapping if applied
  local devs=() runner reg="$2/comelit-ports.reg" i
  mapfile -t devs < <(com_devices)
  (( ${#devs[@]} )) || return 0
  [[ "$5" == 1 || "$(cat "$4" 2>/dev/null)" != "${devs[*]}" ]] || return 0
  {
    printf 'REGEDIT4\n\n[HKEY_LOCAL_MACHINE\\Software\\Wine\\Ports]\n'
    for i in 1 2 3 4 5 6 7 8; do
      if (( i <= ${#devs[@]} )); then printf '"COM%d"="%s"\n' "$i" "${devs[i-1]}"; else printf '"COM%d"=-\n' "$i"; fi
    done
  } >"$reg"
  runner="$(sed -n 's/^Runner:[[:space:]]*//p' "$2/bottle.yml" | tr -d "'\"")"
  # Wine reads the ports when it starts: wait for the session to end
  flatpak run --command=sh --env=WINEPREFIX="$2" --env=WINEDEBUG=-all "$1" \
    -c '"$1/wine" regedit /S "Z:$2"; "$1/wineserver" -w' sh "$3/$runner/bin" "$reg" >/dev/null 2>&1 || return 0
  echo "${devs[*]}" >"$4"
  for i in "${!devs[@]}"; do echo "COM$((i + 1)) → ${devs[i]}"; done
}

com_setup() {  # <bottle>: map the connected devices now
  local b="$1" l d out
  mkdir -p "$SHARE_DIR"
  out="$(com_sync "$APP_ID" "$BOTTLES_DIR/$b" "$RUNNERS_DIR" "$SHARE_DIR/$b.com" 1)"
  if [[ -n "$out" ]]; then
    while IFS= read -r l; do c_ok "$b: $l"; done <<<"$out"
    while IFS= read -r d; do
      [[ -r "$d" && -w "$d" ]] || c_warn "$b: no access to $d (dialout group, log out/in)"
    done < <(com_devices)
  else
    c_info "$b: no serial device connected: mapped automatically when started from the menu"
  fi
}
setup_serial() { step_begin serial "$1: COM ports"; com_setup "$1"; step_end serial; }

# -----------------------------------------------------------------------------
# Install / update
# -----------------------------------------------------------------------------
find_zip() {  # newest local zip: script folder, then ~/Downloads
  local d z
  for d in "$WORK_DIR" "$DL_DIR"; do
    z="$(find "$d" -maxdepth 1 \( -type f -o -type l \) -iname "${ZIP[$1]}" -printf '%T@ %p\n' 2>/dev/null \
         | sort -rn | head -1 | cut -d' ' -f2-)" || true
    [[ -n "$z" ]] && { echo "$z"; return 0; }
  done
  return 1
}
fingerprint() { stat -Lc '%n|%s|%Y' "$1" | sed 's#.*/##'; }

prepare_installer() {  # extract to installers/<program name>/, print the setup path
  local t="$1" zip="$2" dest="$WORK_DIR/installers/${TITLE[$1]}"
  if ! matches "$zip" '*.zip'; then echo "$zip"; return; fi   # an installer in versions/
  if [[ "$(cat "$dest/.from" 2>/dev/null)" != "$(fingerprint "$zip")" ]]; then
    [[ ! -e "$dest" ]] || fix_perms "$dest"
    rm -rf "$dest"; mkdir -p "$dest"
    c_info "Extracting $(basename "$zip")" >&2
    unzip -q -o "$zip" -d "$dest"
    fix_perms "$dest"
    fingerprint "$zip" >"$dest/.from"
  fi
  find "$dest" -type f -iname "${SETUP[$t]}" | head -1
}

# Specific versions: the zip or installer of a program in versions/ is the version to have
declare -A PIN_FILE PIN_VER PIN_OK PIN_ID
name_version() { grep -oE '[0-9]+(\.[0-9]+)+' <<<"$1" | head -1 || true; }
pe_version() {  # ProductVersion in the version resource of a Windows executable
  local h ms ls
  h="$(wrestool -x -t 16 "$1" 2>/dev/null | od -An -tx1 -v | tr -d ' \n')" || true
  [[ "$h" == *bd04effe* ]] || return 0
  h="${h#*bd04effe}"; (( ${#h} >= 40 )) || return 0
  ms=$(( 16#${h:30:2}${h:28:2}${h:26:2}${h:24:2} )); ls=$(( 16#${h:38:2}${h:36:2}${h:34:2}${h:32:2} ))
  echo "$(( ms >> 16 )).$(( ms & 65535 )).$(( ls >> 16 )).$(( ls & 65535 ))"
}
msi_version() {  # ProductVersion of an MSI (needs msiinfo, package msitools)
  command -v msiinfo >/dev/null || return 0
  { msiinfo export "$1" Property 2>/dev/null || true; } | tr -d '\r' | awk -F'\t' '$1 == "ProductVersion" { print $2; exit }'
}
zip_list() { unzip -Z1 "$1" 2>/dev/null | grep -v '/$' || true; }
pin_version() {  # <target> <zip or installer>: version from the names, the MSI or the exe (empty if unknown)
  local t="$1" f="$2" v="" e setup=""
  if matches "$f" '*.zip'; then
    while IFS= read -r e; do matches "$e" "${SETUP[$t]}" && { setup="$e"; break; }; done < <(zip_list "$f")
    v="$(name_version "$(basename "$setup")")"
    [[ -n "$v" ]] || v="$(name_version "$(basename "$f")")"
    [[ -n "$v" ]] || v="$(name_version "$(zip_list "$f" | sed 's#.*/##')")"   # e.g. the release notes
  else
    v="$(name_version "$(basename "$f")")"
    if [[ -z "$v" ]]; then if matches "$f" '*.msi'; then v="$(msi_version "$f")"; else v="$(pe_version "$f")"; fi; fi
    [[ -n "$v" ]] || v="$(name_version "${f#"$PIN_DIR"/}")"   # folder names
  fi
  echo "$v"
}
pin_scan() {  # <targets>: find each program's zip or installer in versions/ (one version only)
  local t f e i hit list vers
  for t in "$@"; do
    PIN_FILE[$t]=""; PIN_VER[$t]=""; PIN_ID[$t]=""; list=(); vers=()
    while IFS= read -r -d '' f; do
      hit=""
      if matches "$f" "${SETUP[$t]}"; then hit=1
      elif matches "$f" '*.zip'; then
        if matches "$f" "${ZIP[$t]}"; then hit=1
        else while IFS= read -r e; do matches "$e" "${SETUP[$t]}" && { hit=1; break; }; done < <(zip_list "$f"); fi
      fi
      [[ -z "$hit" ]] || { list+=("$f"); vers+=("$(pin_version "$t" "$f")"); }
    done < <(find "$PIN_DIR" -maxdepth 3 -type f \( -iname '*.zip' -o -iname '*.exe' -o -iname '*.msi' \) -print0 2>/dev/null | sort -z)
    (( ${#list[@]} )) || continue
    for i in "${!list[@]}"; do
      (( ${#list[@]} == 1 )) || { [[ -n "${vers[$i]}" ]] && same_version "${vers[$i]}" "${vers[0]}"; } \
        || die "${TITLE[$t]}: more than one version in $PIN_DIR, keep only one:$(printf '\n  %s' "${list[@]#"$PIN_DIR"/}")"
    done
    PIN_FILE[$t]="${list[0]}"; PIN_VER[$t]="${vers[0]}"
    for i in "${!list[@]}"; do   # the same version as zip and installer: use the installer
      matches "${list[$i]}" '*.zip' || { PIN_FILE[$t]="${list[$i]}"; PIN_VER[$t]="${vers[$i]}"; break; }
    done
  done
}
pin_hash() {  # <target>: sets PIN_ID, the checksum of the file in versions/
  [[ -n "${PIN_ID[$1]:-}" ]] || PIN_ID[$1]="$(sha256sum "${PIN_FILE[$1]}" | cut -d' ' -f1)"
}
pin_same_file() {  # <target>: the file in versions/ is the one installed last
  local t="$1" s f
  if [[ -f "$STATE_DIR/$t.pin" ]]; then pin_hash "$t"; [[ "$(cat "$STATE_DIR/$t.pin")" == "${PIN_ID[$t]}" ]]; return; fi
  s="$(cat "$STATE_DIR/$t.state" 2>/dev/null)"; f="$(fingerprint "${PIN_FILE[$t]}")"
  [[ -n "$s" && "${s%|*}" == "${f%|*}" ]]   # same zip as installed from Comelit Pro: name and size
}
pin_action() {  # <target>: install | update | downgrade | reinstall | replace | none | declined
  local t="$1" inst
  ZIPFILE[$t]="${PIN_FILE[$t]}"
  inst="$(version_of "$t")"
  if ! bottle_exists "${BOTTLE[$t]}" || [[ -z "$(installed_exe "$t")" ]]; then ACTION[$t]=install
  elif [[ -n "${PIN_VER[$t]}" && -n "$inst" ]]; then
    case "$(ver_cmp "${PIN_VER[$t]}" "$inst")" in
      0) if pin_same_file "$t"; then ACTION[$t]=none; else ACTION[$t]=reinstall; fi ;;   # e.g. a rebuilt setup
      1) ACTION[$t]=update ;;
      *) ACTION[$t]=downgrade ;;
    esac
  elif pin_same_file "$t"; then ACTION[$t]=none
  else ACTION[$t]=replace; fi   # version unknown
  [[ "${ACTION[$t]}" != none || -z "${REINSTALL:-}" ]] || ACTION[$t]=reinstall
  [[ ! "${ACTION[$t]}" =~ ^(downgrade|replace)$ || "${PIN_OK[$t]:-}" != no ]] || ACTION[$t]=declined
}
pin_msg() {  # <target>: what happens with the version in versions/
  local t="$1" inst; inst="$(version_of "$t")"
  pin_action "$t"
  printf 'versions/%s (%s): ' "${PIN_FILE[$t]#"$PIN_DIR"/}" "${PIN_VER[$t]:-version not detected}"
  case "${ACTION[$t]}" in
    install)   echo "to install" ;;
    none)      echo "installed" ;;
    update)    echo "UPDATE from $inst" ;;
    downgrade) echo "DOWNGRADE from $inst (asks first)" ;;
    reinstall) if [[ -n "${REINSTALL:-}" ]]; then echo "REINSTALL of $inst"
               else echo "REINSTALL of $inst (different installer, same version)"; fi ;;
    replace)   echo "replaces $inst (asks first)" ;;
    declined)  echo "$inst kept" ;;
  esac
}
pin_confirm() {  # <target>: a downgrade, or an installer of unknown version, asks first
  local t="$1" inst rel
  [[ -n "${PIN_FILE[$t]:-}" ]] || return 0
  pin_action "$t"
  [[ "${ACTION[$t]}" == downgrade || "${ACTION[$t]}" == replace ]] || return 0
  inst="$(version_of "$t")"; rel="versions/${PIN_FILE[$t]#"$PIN_DIR"/}"
  echo
  if [[ "${ACTION[$t]}" == downgrade ]]; then
    c_warn "${TITLE[$t]}: DOWNGRADE from $inst to ${PIN_VER[$t]} ($rel)"
  else
    c_warn "${TITLE[$t]}: version of $rel not detected: it replaces $inst"
    if matches "$rel" '*.msi' && ! command -v msiinfo >/dev/null; then c_warn "  (install msitools to read MSI versions)"; fi
  fi
  c_warn "  $inst is removed first; an older version may not read data saved by a newer one."
  if [[ -n "${NO_BACKUP:-}" ]]; then c_warn "  NO_BACKUP is set: no backup of the bottle."
  else c_warn "  The bottle is backed up first: --restore goes back."; fi
  if [[ -n "${ALLOW_DOWNGRADE:-}" ]] || ask_yes "  Continue?"; then PIN_OK[$t]=yes
  else
    PIN_OK[$t]=no
    if is_tty; then c_info "${TITLE[$t]}: $inst kept"; else c_info "${TITLE[$t]}: $inst kept (ALLOW_DOWNGRADE=1 to allow it)"; fi
  fi
}
declare -A OFFICIAL
newer_confirm() {  # <target>: installed version newer than the official release
  local t="$1" inst keep="$STATE_DIR/$1.keep"
  [[ "${R_STATUS[$t]}" == newer ]] || return 0
  inst="$(version_of "$t")"
  if [[ -z "${ALLOW_DOWNGRADE:-}" ]]; then
    is_tty && [[ "$(cat "$keep" 2>/dev/null)" != "$inst" ]] || return 0   # asked once per installed version
  fi
  echo
  c_warn "${TITLE[$t]}: installed $inst is newer than the official release ${R_VER[$t]} on Comelit Pro"
  c_warn "  Downgrading removes $inst first; an older version may not read data saved by a newer one."
  if [[ -n "${NO_BACKUP:-}" ]]; then c_warn "  NO_BACKUP is set: no backup of the bottle."
  else c_warn "  The bottle is backed up first: --restore goes back."; fi
  if [[ -n "${ALLOW_DOWNGRADE:-}" ]] || ask_yes "  Downgrade to the official ${R_VER[$t]}?"; then
    OFFICIAL[$t]=1; rm -f "$keep"
    if [[ -n "${R_LOCAL[$t]}" ]]; then R_STATUS[$t]=downloaded; else R_STATUS[$t]=new; fi
  else
    echo "$inst" >"$keep"
    c_info "${TITLE[$t]}: $inst kept (asked again when the installed version changes; ALLOW_DOWNGRADE=1 to downgrade)"
  fi
}
uninstall_program() {  # <target>: remove the installed version (msiexec /x <ProductCode>)
  local t="$1" code; code="$(msi_product_code "$t")"
  if [[ -z "$code" ]]; then c_warn "${TITLE[$t]}: product code not found, installing over the current version"; return 0; fi
  c_info "${TITLE[$t]}: removing $(version_of "$t") ($code)"
  BSH_RUNNER="$(deps_runner)" run_live "$LOG_DIR/$t-uninstall.log" bsh "${BOTTLE[$t]}" "wine_run wine msiexec /x \"$code\" /qn; wine_wait" \
    || c_warn "${TITLE[$t]}: uninstaller error (log: $LOG_DIR/$t-uninstall.log)"
}

declare -A ACTION ZIPFILE
decide_action() {  # install | update | downgrade | reinstall | replace | none | declined | missing
  local t="$1" state="$STATE_DIR/$1.state" zip zv=""
  if [[ -n "${PIN_FILE[$t]:-}" ]]; then pin_action "$t"; return; fi
  if [[ -n "${OFFICIAL[$t]:-}" ]]; then   # confirmed downgrade to the official release
    ZIPFILE[$t]="${R_LOCAL[$t]}"
    if [[ -n "${ZIPFILE[$t]}" ]]; then ACTION[$t]=downgrade; else ACTION[$t]=declined; fi
    return
  fi
  zip="$(find_zip "$t")" || zip=""
  ZIPFILE[$t]="$zip"
  if ! bottle_exists "${BOTTLE[$t]}" || [[ -z "$(installed_exe "$t")" ]]; then
    ACTION[$t]=$([[ -n "$zip" ]] && echo install || echo missing); return
  fi
  [[ -z "$zip" ]] || zv="$(pin_version "$t" "$zip")"
  if [[ -z "$zip" ]]; then ACTION[$t]=none
  elif [[ -n "${REINSTALL:-}" ]]; then ACTION[$t]=update
  elif [[ -n "$zv" ]] && [[ "$(ver_cmp "$zv" "$(version_of "$t")")" != 1 ]]; then   # not newer (e.g. after versions/)
    [[ -f "$state" ]] || fingerprint "$zip" >"$state"; ACTION[$t]=none
  elif [[ ! -f "$state" ]]; then   # untracked install (older script, restore): compare versions
    if [[ -n "${R_VER[$t]:-}" ]] && ! same_version "$(version_of "$t")" "${R_VER[$t]}"; then ACTION[$t]=update
    else fingerprint "$zip" >"$state"; ACTION[$t]=none; fi
  elif [[ "$(cat "$state")" != "$(fingerprint "$zip")" ]]; then ACTION[$t]=update
  else ACTION[$t]=none; fi
}

# Full bottle backup: programs share registry, users and ProgramData, so only
# a snapshot of the whole bottle can be restored consistently.
backup_bottle() {
  local b="$1" file comp="gzip" ext="gz"
  if command -v zstd >/dev/null; then comp="zstd -T0 -3"; ext="zst"; fi
  file="$BACKUP_DIR/$b-$(date +%Y%m%d-%H%M%S).tar.$ext"
  wait_bottles_closed
  WATCH_FILE="$file" run_live "$LOG_DIR/$b-backup.log" tar --use-compress-program="$comp" -cf "$file" \
    -C "$BOTTLES_DIR" --exclude="$b/drive_c/users/*/AppData/Local/Temp" --exclude="$b/drive_c/windows/temp" \
    --exclude="$b/drive_c/ProgramData/Package Cache" "$b"
  c_ok "$b: backup → $(basename "$file") ($(du -h "$file" | cut -f1))"
  ls -1t "$BACKUP_DIR/$b-"[0-9]*.tar.* 2>/dev/null | tail -n +$((KEEP_BACKUPS + 1)) | xargs -r rm -f || true
}

backup_before_update() {  # once per bottle and run
  local b="$1"
  [[ -z "${BACKED_UP[$b]:-}" ]] || return 0
  BACKED_UP[$b]=1
  step_begin backup "$b: backup before update"
  if [[ -n "${NO_BACKUP:-}" ]]; then c_warn "NO_BACKUP: skipped"; else backup_bottle "$b"; fi
  step_end backup
}

restore_bottle() {  # <backup-file>: the current bottle is renamed, not deleted
  local file="$1" b old t
  [[ -f "$file" ]] || die "Backup not found: $file"
  b="$(tar -tf "$file" 2>/dev/null | head -1 | cut -d/ -f1)" || true
  [[ -n "$b" ]] || die "Not a bottle backup: $file"
  ask_yes "Restore bottle $b from $(basename "$file")?" || die "Restore cancelled"
  wait_bottles_closed
  if bottle_exists "$b"; then
    old="$BOTTLES_DIR/$b.before-restore-$(date +%Y%m%d-%H%M%S)"
    mv "$BOTTLES_DIR/$b" "$old"; c_info "Current bottle kept in $old"
  fi
  run_live "$LOG_DIR/$b-restore.log" tar -xaf "$file" -C "$BOTTLES_DIR"
  for t in "${ALL_TARGETS[@]}"; do [[ "${BOTTLE[$t]}" != "$b" ]] || rm -f "$STATE_DIR/$t.state" "$STATE_DIR/$t.pin"; done
  c_ok "$b restored from $(basename "$file")"
}

setup_args() { [[ -n "${SETUP_WIZARD:-}" ]] || echo "${SILENT_ARGS[$1]:-}"; }

msi_install() {  # <target> <msi> <mode>
  local t="$1" b="${BOTTLE[$1]}" msi="$2" code
  local cmd="wine_run wine msiexec /i \"$msi\" $(setup_args "$t") /l*v \"Z:$LOG_DIR/$t-msi.log\"; wine_wait"
  BSH_RUNNER="$(deps_runner)" run_live "$LOG_DIR/$t-install.log" bsh "$b" "$cmd" || true
  # Same ProductCode already installed (1638): remove it, then install again
  [[ "$3" == update ]] && tr -d '\0' <"$LOG_DIR/$t-msi.log" 2>/dev/null | grep -qE 'Error 1638|returning 1638' || return 0
  code="$(msi_product_code "$t")"; [[ -n "$code" ]] || return 0
  c_info "${TITLE[$t]}: removing previous version $code"
  BSH_RUNNER="$(deps_runner)" run_live "$LOG_DIR/$t-uninstall.log" bsh "$b" "wine_run wine msiexec /x \"$code\" /qb; wine_wait" || true
  BSH_RUNNER="$(deps_runner)" run_live "$LOG_DIR/$t-install.log" bsh "$b" "$cmd" || true
}

data_root() { echo "$BOTTLES_DIR/${BOTTLE[$1]}/drive_c"; }

save_data() {  # <target>: copy the program data aside before the installer
  local t="$1" p src rel root n=0 keep="$CACHE_DIR/data-$1"
  [[ -z "${NO_DATA_GUARD:-}" ]] || return 0
  root="$(data_root "$t")"; rm -rf "$keep"
  for p in ${DATA[$t]}; do
    for src in "$root"/$p; do
      [[ -e "$src" ]] || continue
      rel="${src#"$root"/}"
      if [[ -d "$src" ]]; then mkdir -p "$keep/$rel"; cp -a "$src/." "$keep/$rel/" 2>/dev/null
      else mkdir -p "$(dirname "$keep/$rel")"; cp -a "$src" "$keep/$rel" 2>/dev/null; fi
      if [[ -e "$keep/$rel" ]]; then n=$((n + 1)); else c_warn "${TITLE[$t]}: $rel not saved"; fi
    done
  done
  (( n == 0 )) || c_info "${TITLE[$t]}: data saved before the installer ($(du -sh "$keep" | cut -f1))"
}

restore_data() {  # <target>: put back the data files the installer replaced or removed
  local t="$1" root f rel n=0 keep="$CACHE_DIR/data-$1" fresh="$CACHE_DIR/data-$1.installer"
  [[ -d "$keep" ]] || return 0
  root="$(data_root "$t")"; rm -rf "$fresh"
  while IFS= read -r f; do
    rel="${f#"$keep"/}"
    ! cmp -s "$f" "$root/$rel" || continue                     # untouched by the installer
    if [[ -e "$root/$rel" ]]; then mkdir -p "$(dirname "$fresh/$rel")"; cp -a "$root/$rel" "$fresh/$rel"; fi
    mkdir -p "$(dirname "$root/$rel")"; cp -a "$f" "$root/$rel" && n=$((n + 1))
  done < <(find "$keep" -type f)
  (( n == 0 )) || c_warn "${TITLE[$t]}: $n data file(s) of projects and settings replaced by the installer: restored" \
                         "(the ones of the installer: cache/$(basename "$fresh"))"
}

run_installer() {  # <target> <install|update|downgrade|reinstall|replace>
  local t="$1" mode="$2" b="${BOTTLE[$1]}" setup old
  step_begin "$mode" "${TITLE[$t]}: $mode program"
  setup="$(prepare_installer "$t" "${ZIPFILE[$t]}")"
  if [[ -z "$setup" ]]; then
    c_warn "${TITLE[$t]}: ${SETUP[$t]} not found in $(basename "${ZIPFILE[$t]}")"; step_end "$mode"; return
  fi
  old="$(version_of "$t")"
  [[ "$mode" == install ]] || save_data "$t"
  if [[ "$mode" =~ ^(downgrade|reinstall|replace)$ ]]; then uninstall_program "$t"; fi
  if [[ -n "${SETUP_WIZARD:-}" ]]; then c_info "${TITLE[$t]}: running $(basename "$setup")${old:+ (installed: $old)}: complete the wizard"
  else c_info "${TITLE[$t]}: installing $(basename "$setup") unattended${old:+ (installed: $old)}"; fi
  if matches "$setup" '*.msi'; then msi_install "$t" "$setup" "$mode"
  else BSH_RUNNER="$(deps_runner)" run_live "$LOG_DIR/$t-install.log" \
         bsh "$b" "cd \"$(dirname "$setup")\" && wine_run wine \"$(basename "$setup")\" $(setup_args "$t"); wine_wait" \
         || c_warn "${TITLE[$t]}: installer error (log: $LOG_DIR/$t-install.log)"; fi
  c_info "${TITLE[$t]}: waiting for Wine to exit (close the program if it opened)"
  BSH_RUNNER="$(deps_runner)" run_live "$LOG_DIR/$t-wait.log" bsh "$b" 'wine_wait' || true
  [[ "$mode" == install ]] || { restore_data "$t"; carry_settings "$t"; }
  if [[ -n "$(installed_exe "$t")" ]]; then
    fingerprint "${ZIPFILE[$t]}" >"$STATE_DIR/$t.state"
    if [[ -n "${PIN_FILE[$t]:-}" ]]; then pin_hash "$t"; echo "${PIN_ID[$t]}" >"$STATE_DIR/$t.pin"
    else rm -f "$STATE_DIR/$t.pin"; fi
    rm -f "$STATE_DIR/$t.keep"
    c_ok "${TITLE[$t]}: $(version_of "$t") installed"
    cleanup_zips "$t"
  else
    c_warn "${TITLE[$t]}: program not found after the installer (log: $LOG_DIR/$t-install.log)"
  fi
  register_program "$t"
  step_end "$mode"
}

lnk_points_to() {  # a Start Menu .lnk targets <exe name> (ASCII or UTF-16)
  local root="$1" base="$2" u16 l
  u16="$(printf '%s' "$base" | sed 's/[.]/\\./g; s/\(\\\?.\)/\1\\x00/g')"
  while IFS= read -r -d '' l; do
    if grep -aqiF "$base" "$l" || LC_ALL=C grep -aqiP "$u16" "$l"; then return 0; fi
  done < <(find "$root/ProgramData/Microsoft/Windows/Start Menu" \
                "$root"/users/*/AppData/Roaming/Microsoft/Windows/Start\ Menu -iname '*.lnk' -print0 2>/dev/null || true)
  return 1
}

register_program() {  # only if Bottles does not list it already
  local t="$1" b="${BOTTLE[$1]}" bdir="$BOTTLES_DIR/${BOTTLE[$1]}" exe name
  exe="$(installed_exe "$t")"
  [[ -n "$exe" ]] || { c_warn "${TITLE[$t]}: executable not found: add it from Bottles → Programs"; return; }
  name="$(basename "$exe" .exe)"
  if grep -qiF "executable: $name.exe" "$bdir/bottle.yml" || lnk_points_to "$bdir/drive_c" "$name.exe"; then
    c_ok "${TITLE[$t]}: $name listed in Bottles"
  elif bcli add -b "$b" -n "$name" -p "$exe" >>"$LOG_DIR/$t-add.log" 2>&1; then
    c_ok "${TITLE[$t]}: $name added to Bottles"
  fi
  program_helpers "$t" "$exe"
  [[ -n "${NO_MENU:-}" ]] || menu_entry "$t" "$exe"
}

menu_icon() {  # <target> <exe>: PNG from the exe icon (or an .ico next to it), else Bottles icon
  local t="$1" exe="$2" out="$SHARE_DIR/icons/$1.png" tmp ico png
  command -v icotool >/dev/null || { echo "$APP_ID"; return; }
  mkdir -p "$SHARE_DIR/icons"; tmp="$(mktemp -d)"
  command -v wrestool >/dev/null && wrestool -x -t 14 -o "$tmp" "$exe" 2>/dev/null || true
  ico="$(ls -S "$tmp"/*.ico 2>/dev/null | head -1)" || true
  [[ -n "$ico" ]] || ico="$(find "$(dirname "$exe")" -maxdepth 1 -iname '*.ico' | head -1)" || true
  if [[ -n "$ico" ]] && icotool -x -o "$tmp" "$ico" 2>/dev/null; then
    # largest image up to 256 px (some menus do not show bigger icons)
    png="$(ls "$tmp"/*.png 2>/dev/null | awk -F_ '{ split($NF, a, "x"); w = a[1] + 0
             print (w <= 256 ? 100000000 : 0) + w * 1000 + a[3], $0 }' | sort -n | tail -1 | cut -d' ' -f2-)" || true
  fi
  if [[ -n "${png:-}" ]]; then cp -f "$png" "$out"; echo "$out"; else echo "$APP_ID"; fi
  rm -rf "$tmp"
}

menu_entry() {  # <target> <exe>: launcher + .desktop in the host applications menu
  local t="$1" exe="$2" b="${BOTTLE[$1]}" launcher desktop hd base
  launcher="$SHARE_DIR/comelit-$t.sh"; desktop="$APPS_DIR/comelit-$t.desktop"
  hd="$(helpers_dir "$b")"; base="$(basename "$exe")"
  mkdir -p "$SHARE_DIR" "$APPS_DIR"
  {
    echo '#!/bin/bash'
    echo '# Generated by setup-comelit-bottles.sh'
    printf 'app=%q\nbottle=%q\ntitle=%q\ndir=%q\nexe=%q\n' "$APP_ID" "$b" "${TITLE[$t]}" "$(dirname "$exe")" "$exe"
    if (( SERIAL[$t] )); then
      declare -f com_devices com_sync
      printf 'msg="$(com_sync "$app" %q %q %q 0)"\n' "$BOTTLES_DIR/$b" "$RUNNERS_DIR" "$SHARE_DIR/$b.com"
      echo '[[ -z "$msg" ]] || ! command -v notify-send >/dev/null || notify-send "$title" "$msg"'
    fi
    if [[ -z "${NO_NET_BRIDGE:-}" && -f "$(dirname "$exe")/netsh.exe" ]]; then
      declare -f net_apply net_bridge
      printf 'net_bridge %q "$title" %q &\n' "$hd/netsh" "[\\/]${base//./\\.}( |\$)"
    fi
    guard=""
    if [[ -z "${NO_UPDATE_GUARD:-}" && -f "$hd/comelit-guard.exe" && -f "$hd/guard-$t.conf" ]]; then
      guard="$hd/comelit-guard.exe"
      if [[ -n "${UPD_FEED[$t]:-}" ]]; then   # the program's own version check, for the gated title
        printf 'flag=%q\nrm -f "$flag"\n' "$hd/guard-$t.newer"
        echo '('
        declare -f ver_cmp | sed 's/^/  /'
        printf '  v="$(curl -fsS -m 10 %q 2>/dev/null | sed -n '\''s:.*<softwareVersion>\\([^<]*\\)</softwareVersion>.*:\\1:p'\'' | head -1)"\n' "${UPD_FEED[$t]}"
        printf '  [[ -z "$v" || "$(ver_cmp "$v" %q)" != 1 ]] || : >"$flag"\n' "$(version_of "$t")"
        echo ') >/dev/null 2>&1 &'
      fi
    fi
    printf 'guard=%q\ntarget=%q\n' "$guard" "$t"
    echo 'flatpak run --command=sh "$app" -c '\''cd "$1" || exit 1'
    echo '  if [ -n "$4" ]; then (sleep 3; exec bottles-cli run -b "$2" -e "$4" "$5") >/dev/null 2>&1 & fi'
    echo '  bottles-cli run -b "$2" -e "$3"; r=$?; wait; exit $r'\'' sh "$dir" "$bottle" "$exe" "$guard" "$target"'
    echo 'wait'
  } >"$launcher"
  chmod +x "$launcher"
  cat >"$desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=${TITLE[$t]}
Comment=${TITLE[$t]} (Bottles: $b)
Exec="$launcher"
Icon=$(menu_icon "$t" "$exe")
Terminal=false
Categories=Utility;
StartupWMClass=$(basename "$exe" | tr '[:upper:]' '[:lower:]')
DESKTOP
  command -v update-desktop-database >/dev/null && update-desktop-database "$APPS_DIR" 2>/dev/null || true
  c_ok "${TITLE[$t]}: menu entry \"${TITLE[$t]}\""
}

# -----------------------------------------------------------------------------
# Program helpers: settings across versions, netsh bridge, update guard
# -----------------------------------------------------------------------------
version4() { awk -F. -v OFS=. '{ for (i = NF + 1; i <= 4; i++) $i = 0; print }' <<<"$1"; }
carry_settings() {  # <target>
  local t="$1" exe name new d v best bk
  exe="$(installed_exe "$t")"; [[ -n "$exe" ]] || return 0
  name="$(basename "$exe")"; new="$(version_of "$t")"; [[ -n "$new" ]] || return 0
  new="$(version4 "$new")"
  for d in "$(data_root "$t")"/users/*/AppData/Local/*/"$name"_Url_*/; do
    [[ -d "$d" && ! -f "$d$new/user.config" ]] || continue
    best=""
    for v in "$d"*/; do
      v="$(basename "$v")"
      [[ -f "$d$v/user.config" && "$(ver_cmp "$v" "$new")" == -1 ]] || continue
      [[ -n "$best" && "$(ver_cmp "$v" "$best")" != 1 ]] || best="$v"
    done
    [[ -n "$best" ]] || continue
    mkdir -p "$d$new"; cp -p "$d$best/user.config" "$d$new/user.config"
    c_ok "${TITLE[$t]}: settings of $best carried over to $new"
  done
}
vip_connections() {  # <user.config>: the connection lists as a VIP Manager .vipconnections file
  awk 'match($0, /<setting name="(Local|Remote)ConnectionList"/) { k = substr($0, RSTART + 15, RLENGTH - 16); on = 1; v = ""; next }
    on && /<value \/>/ { out[k] = ""; on = 0; next }
    on { v = v (v == "" ? "" : "\n") $0
         if (index($0, "</value>")) { sub(/^[ \t]*<value>/, "", v); sub(/<\/value>.*$/, "", v); out[k] = v; on = 0 } }
    END { printf "<Connections>\n  <LocalConnectionList>%s</LocalConnectionList>\n  <RemoteConnectionList>%s</RemoteConnectionList>\n</Connections>", out["LocalConnectionList"], out["RemoteConnectionList"] }' "$1"
}
vip_backup() {  # <target>
  local t="$1" u d v best src bk
  for u in "$(data_root "$t")"/users/*/AppData/Local/Comelit_Group_SpA; do
    ! cat "$u"/VipManager2/Settings/*.config 2>/dev/null | grep -q '<\(Local\|Remote\)Connection>' || continue
    best=""
    for d in "$u"/VipManager.exe_Url_*/*/; do
      v="$(basename "$d")"
      [[ -f "${d}user.config" ]] && grep -q '&lt;\(Local\|Remote\)Connection&gt;' "${d}user.config" || continue
      [[ -n "$best" && "$(ver_cmp "$v" "$best")" != 1 ]] || { best="$v"; src="${d}user.config"; }
    done
    [[ -n "$best" ]] || continue
    bk="${u%%/AppData/Local/*}/Documents/VipManager/AutomaticBackUp"
    mkdir -p "$bk"; cp "$src" "$bk/$best.vipsettings"; vip_connections "$src" >"$bk/$best.vipconnections"
    c_ok "${TITLE[$t]}: automatic backup refreshed with the connections of $best"
  done
}

# netsh.exe and comelit-guard.exe, compiled in the bottle with its csc.
helper_netsh_cs() {
  cat <<'CS_END'
// netsh: IPv4 address commands go to the launcher (NetworkManager), the rest to Wine's netsh.
using System;
using System.Diagnostics;
using System.IO;
using System.Text;
using System.Threading;

static class Netsh
{
    static bool Is(string[] a, int i, params string[] words)
    {
        if (a.Length <= i) return false;
        foreach (string w in words) if (string.Equals(a[i], w, StringComparison.OrdinalIgnoreCase)) return true;
        return false;
    }

    static int Main(string[] a)
    {
        bool address = Is(a, 0, "interface", "int") && Is(a, 1, "ip", "ipv4") && Is(a, 2, "set") && Is(a, 3, "address", "addr");
        bool iface = Is(a, 0, "interface", "int") && Is(a, 1, "set") && Is(a, 2, "interface");
        if (iface) { Console.WriteLine("Ok."); return 0; }
        if (!address) return Forward(a);

        string dir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.CommonApplicationData), @"comelit-bottles\netsh");
        Directory.CreateDirectory(dir);
        string id = DateTime.UtcNow.Ticks + "-" + Process.GetCurrentProcess().Id;
        string tmp = Path.Combine(dir, id + ".tmp"), req = Path.Combine(dir, id + ".req"), res = Path.Combine(dir, id + ".res");
        File.WriteAllText(tmp, string.Join("\n", a) + "\n", new UTF8Encoding(false));
        File.Move(tmp, req);
        for (int i = 0; i < 45; i++)   // the programs wait 5 s for netsh
        {
            Thread.Sleep(100);
            if (!File.Exists(res)) continue;
            string[] r;
            try { r = File.ReadAllLines(res, Encoding.UTF8); File.Delete(res); }
            catch (IOException) { continue; }
            for (int j = 1; j < r.Length; j++) Console.WriteLine(r[j]);
            int code;
            return r.Length > 0 && int.TryParse(r[0], out code) ? code : 1;
        }
        try { File.Delete(req); } catch (IOException) { }
        Console.WriteLine("The network address was not changed: start the program from the applications menu of Linux.");
        return 1;
    }

    static int Forward(string[] a)
    {
        StringBuilder args = new StringBuilder();
        foreach (string s in a)
        {
            if (args.Length > 0) args.Append(' ');
            if (s.Length > 0 && s.IndexOfAny(new char[] { ' ', '\t', '"' }) < 0) args.Append(s);
            else args.Append('"').Append(s.Replace("\"", "\\\"")).Append('"');
        }
        ProcessStartInfo psi = new ProcessStartInfo(Path.Combine(Environment.SystemDirectory, "netsh.exe"), args.ToString());
        psi.UseShellExecute = false;
        using (Process p = Process.Start(psi))
        {
            p.WaitForExit();
            return p.ExitCode;
        }
    }
}
CS_END
}

helper_guard_cs() {
  cat <<'CS_END'
// Closes the program's update window, stops its updater, says to update with the script.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;

static class Guard
{
    delegate bool EnumProc(IntPtr hwnd, IntPtr param);
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc proc, IntPtr param);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr hwnd);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr hwnd, StringBuilder text, int max);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint pid);
    [DllImport("user32.dll")] static extern bool PostMessage(IntPtr hwnd, uint msg, IntPtr w, IntPtr l);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int MessageBox(IntPtr hwnd, string text, string caption, uint type);
    const uint WM_CLOSE = 0x0010;
    const uint MB_ICONWARNING = 0x30, MB_SETFOREGROUND = 0x10000, MB_TOPMOST = 0x40000;

    static string logFile;
    static Thread notice;

    static void Log(string s)
    {
        try { File.AppendAllText(logFile, DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss ") + s + "\r\n"); } catch (IOException) { }
    }

    static void Notify(Dictionary<string, string> conf)
    {
        if (notice != null) return;   // once per run
        string text = Get(conf, "message").Replace("\\n", "\n"), caption = Get(conf, "name");
        notice = new Thread(delegate () { MessageBox(IntPtr.Zero, text, caption, MB_ICONWARNING | MB_SETFOREGROUND | MB_TOPMOST); });
        notice.Start();
    }

    static string Get(Dictionary<string, string> conf, string key)
    {
        string v;
        return conf.TryGetValue(key, out v) ? v : "";
    }

    static int Main(string[] args)
    {
        if (args.Length < 1) return 2;
        string dir = AppDomain.CurrentDomain.BaseDirectory;
        logFile = Path.Combine(dir, "guard-" + args[0] + ".log");
        Dictionary<string, string> conf = new Dictionary<string, string>();
        foreach (string line in File.ReadAllLines(Path.Combine(dir, "guard-" + args[0] + ".conf"), Encoding.UTF8))
        {
            int i = line.IndexOf('=');
            if (i > 0 && !line.StartsWith("#")) conf[line.Substring(0, i).Trim()] = line.Substring(i + 1);
        }
        string program = Path.GetFileNameWithoutExtension(Get(conf, "exe"));
        Regex title = Get(conf, "title") == "" ? null : new Regex(Get(conf, "title"));
        Regex updater = Get(conf, "updater") == "" ? null : new Regex(Get(conf, "updater"), RegexOptions.IgnoreCase);
        string updaterName = Get(conf, "updater_name");
        // gated: only while a newer version is known, once
        bool gated = Get(conf, "gated") == "1";
        string newerFlag = Path.Combine(dir, "guard-" + args[0] + ".newer");
        DateTime start = DateTime.Now, seen = DateTime.MinValue, alive = DateTime.MinValue;
        HashSet<IntPtr> closed = new HashSet<IntPtr>();

        while (true)
        {
            Process[] running = Process.GetProcessesByName(program);
            if (running.Length > 0)
            {
                alive = DateTime.Now;
                if (seen == DateTime.MinValue) seen = alive;
            }
            else if (seen == DateTime.MinValue)
            {
                if ((DateTime.Now - start).TotalSeconds > 300) break;   // the program did not start
                Thread.Sleep(1000);
                continue;
            }
            else if ((DateTime.Now - alive).TotalSeconds > 15) break;   // the updater starts as the program exits
            HashSet<uint> pids = new HashSet<uint>();
            foreach (Process p in running) pids.Add((uint)p.Id);

            if (title != null && running.Length > 0
                && (!gated || (closed.Count == 0 && (DateTime.Now - seen).TotalSeconds < 300 && File.Exists(newerFlag))))
            {
                EnumWindows(delegate (IntPtr hwnd, IntPtr param)
                {
                    uint pid;
                    if (!IsWindowVisible(hwnd) || closed.Contains(hwnd)) return true;
                    GetWindowThreadProcessId(hwnd, out pid);
                    if (!pids.Contains(pid)) return true;
                    StringBuilder sb = new StringBuilder(512);
                    GetWindowText(hwnd, sb, sb.Capacity);
                    if (!title.IsMatch(sb.ToString())) return true;
                    closed.Add(hwnd);
                    PostMessage(hwnd, WM_CLOSE, IntPtr.Zero, IntPtr.Zero);
                    Log("closed the update window \"" + sb + "\"");
                    Notify(conf);
                    return true;
                }, IntPtr.Zero);
            }

            if (updater != null && updaterName != "")
            {
                foreach (Process p in Process.GetProcessesByName(updaterName))
                {
                    string path;
                    try { path = p.MainModule.FileName; } catch (Exception) { continue; }
                    if (!updater.IsMatch(path)) continue;
                    try { p.Kill(); Log("stopped the updater " + path); } catch (Exception e) { Log("could not stop " + path + ": " + e.Message); }
                    Notify(conf);
                }
            }
            Thread.Sleep(500);
        }
        if (notice != null) notice.Join();
        return 0;
    }
}
CS_END
}

helpers_dir() { echo "$BOTTLES_DIR/$1/drive_c/ProgramData/comelit-bottles"; }
declare -A HELPERS
build_helpers() {  # <bottle>: once per run, again only when the sources change
  local b="$1" d sum csc='C:\windows\Microsoft.NET\Framework\v4.0.30319\csc.exe'
  [[ -z "${HELPERS[$b]:-}" ]] || { [[ "${HELPERS[$b]}" == ok ]]; return; }
  HELPERS[$b]=failed; d="$(helpers_dir "$b")"
  dotnet_ok "$b" || return 1
  mkdir -p "$d/src"
  helper_netsh_cs >"$d/src/netsh.cs"; helper_guard_cs >"$d/src/comelit-guard.cs"
  sum="$(cat "$d/src/netsh.cs" "$d/src/comelit-guard.cs" | sha256sum | cut -c1-16)"
  if [[ "$(cat "$d/.built" 2>/dev/null)" != "$sum" || ! -f "$d/netsh.exe" || ! -f "$d/comelit-guard.exe" ]]; then
    rm -f "$d/.built" "$d/netsh.exe" "$d/comelit-guard.exe"
    c_info "$b: compiling the helpers (netsh bridge, update guard)"
    bsh "$b" "cd '$d' && wine_run wine '$csc' /nologo /optimize /target:exe /out:netsh.exe 'src\\netsh.cs' \
              && wine_run wine '$csc' /nologo /optimize /target:winexe /out:comelit-guard.exe 'src\\comelit-guard.cs'" \
      >"$LOG_DIR/$b-helpers.log" 2>&1 || true
    [[ -f "$d/netsh.exe" && -f "$d/comelit-guard.exe" ]] \
      || { c_warn "$b: helpers not compiled (log: $LOG_DIR/$b-helpers.log)"; return 1; }
    echo "$sum" >"$d/.built"
    c_ok "$b: helpers compiled (netsh bridge, update guard)"
  fi
  HELPERS[$b]=ok
}

program_helpers() {  # <target> <exe>: netsh in the program folder, settings of the update guard
  [[ "$1" != vipmanager ]] || vip_backup "$1"
  local t="$1" exe="$2" b="${BOTTLE[$1]}" d own
  d="$(helpers_dir "$b")"; own="$(dirname "$exe")/netsh.exe"
  [[ -z "${NO_NET_BRIDGE:-}" || -z "${NO_UPDATE_GUARD:-}" ]] || { rm -f "$own"; return 0; }
  build_helpers "$b" || return 0
  if [[ -n "${NO_NET_BRIDGE:-}" ]]; then rm -f "$own"
  elif ! cmp -s "$d/netsh.exe" "$own"; then cp -f "$d/netsh.exe" "$own"; fi
  {
    echo "# Generated by setup-comelit-bottles.sh"
    echo "name=${TITLE[$t]}"
    echo "exe=$(basename "$exe")"
    echo "title=${UPD_TITLE[$t]:-}"
    echo "gated=${UPD_GATED[$t]:-0}"
    echo "updater_name=${UPD_NAME[$t]:-}"
    echo "updater=${UPD_PATH[$t]:-}"
    echo "message=${TITLE[$t]} is updated with the script, not from the program.\n\nThe update offered by the program has been stopped: it would replace the program without the backup of the bottle, without saving projects and settings and without the Wine setup the program needs.\n\nTo update, close ${TITLE[$t]} and run in a terminal:\n$SELF $t\n\nIf the script finds no update, the new version is not yet published on Comelit Pro."
  } >"$d/guard-$t.conf"
}

net_apply() {  # <title> < netsh arguments, one per line
  local title="$1" a=() i k name="" mode="" ip="" mask="" gw="" p=0 o err="" rc=0 type con act
  mapfile -t a
  for ((i = 4; i < ${#a[@]}; i++)); do   # interface ip|ipv4 set address ...
    k="${a[i],,}"
    case "$k" in
      name=*) name="${a[i]#*=}" ;;
      source=*) mode="${k#*=}" ;;
      address=*|addr=*) ip="${k#*=}" ;;
      mask=*) mask="${k#*=}" ;;
      gateway=*) gw="${k#*=}" ;;
      *=*) ;;   # store=, gwmetric=, type=
      *) if [[ -z "$name" ]]; then name="${a[i]}"; elif [[ -z "$mode" ]]; then mode="$k"
         elif [[ -z "$ip" ]]; then ip="$k"; elif [[ -z "$mask" ]]; then mask="$k"; elif [[ -z "$gw" ]]; then gw="$k"; fi ;;
    esac
  done
  [[ "$gw" =~ ^(none|0\.0\.0\.0)$ ]] && gw=""
  if ! command -v nmcli >/dev/null; then
    printf '1\n%s\n' "NetworkManager (nmcli) not found: set the address of $name in the network settings of Linux"; return
  fi
  if ! type="$(nmcli -g GENERAL.TYPE device show "$name" 2>/dev/null)"; then
    printf '1\n%s\n' "Network interface $name not found"; return
  fi
  con="Comelit $name"
  case "$mode" in
    static)
      if [[ "$mask" =~ ^[0-9]{1,2}$ ]]; then p="$mask"
      elif [[ "$mask" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}$ ]]; then
        for o in ${mask//./ }; do while (( o & 128 )); do p=$((p + 1)); o=$(( (o << 1) & 255 )); done; done
      fi
      [[ "$ip" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}$ ]] && (( p > 0 && p <= 32 )) \
        || { printf '1\n%s\n' "Address not valid: $ip $mask"; return; }
      if [[ "$type" == ethernet ]]; then
        if nmcli -g connection.id connection show "$con" >/dev/null 2>&1; then
          err="$(nmcli connection modify "$con" ipv4.method manual ipv4.addresses "$ip/$p" ipv4.gateway "$gw" 2>&1)" || rc=1
        else
          err="$(nmcli connection add type ethernet ifname "$name" con-name "$con" connection.permissions "user:$USER" \
                   connection.autoconnect no ipv4.method manual ipv4.addresses "$ip/$p" ipv4.gateway "$gw" ipv6.method ignore 2>&1)" || rc=1
        fi
        (( rc )) || err="$(nmcli --wait 4 connection up "$con" ifname "$name" 2>&1)" || rc=1
      else
        err="$(nmcli device modify "$name" ipv4.method manual ipv4.addresses "$ip/$p" ipv4.gateway "$gw" 2>&1)" || rc=1
      fi ;;
    dhcp)
      act="$(nmcli -g GENERAL.CONNECTION device show "$name" 2>/dev/null)" || act=""
      if [[ "$act" == "$con" ]]; then   # back to the connection NetworkManager picks (none without DHCP)
        err="$(nmcli connection down "$con" 2>&1)" || rc=1
        (( rc )) || nmcli --wait 4 device connect "$name" >/dev/null 2>&1 || true
      else
        err="$(nmcli device modify "$name" ipv4.method auto ipv4.addresses "" ipv4.gateway "" 2>&1)" \
          || err="$(nmcli --wait 4 device connect "$name" 2>&1)" || rc=1
      fi ;;
    *) printf '1\n%s\n' "netsh: not supported: ${a[*]}"; return ;;
  esac
  if (( rc == 0 )); then
    if [[ "$mode" == dhcp ]]; then o="$name: address from DHCP"; else o="$name: $ip/$p${gw:+, gateway $gw}"; fi
    printf '0\nOk.\n'
  else
    o="$name: address not changed: ${err//$'\n'/ }"
    printf '1\n%s\n' "$o"
  fi
  if command -v notify-send >/dev/null; then notify-send "$title" "$o" >/dev/null 2>&1 || true; fi
}

net_bridge() {  # <spool> <title> <program process regex>: answers netsh while the program runs
  local spool="$1" title="$2" pat="$3" f w n=0 seen=""
  mkdir -p "$spool"
  while :; do
    if pgrep -u "$(id -u)" -f -- "$pat" >/dev/null; then seen=1; n=0
    elif [[ -n "$seen" ]] || (( ++n > 1200 )); then break; fi   # not started in 5 minutes
    for f in "$spool"/*.req; do
      [[ -e "$f" ]] || continue
      w="${f%.req}.work"; mv "$f" "$w" 2>/dev/null || continue   # another launcher took it
      net_apply "$title" <"$w" >"${f%.req}.part" 2>/dev/null
      mv -f "${f%.req}.part" "${f%.req}.res"; rm -f "$w"
    done
    find "$spool" -maxdepth 1 -name '*.res' -mmin +2 -delete 2>/dev/null || true   # not collected
    sleep 0.25
  done
}

# -----------------------------------------------------------------------------
# Commands
# -----------------------------------------------------------------------------
diagnose() {
  local t="$1" b="${BOTTLE[$1]}" exe log
  exe="$(installed_exe "$t")"; [[ -n "$exe" ]] || die "${TITLE[$t]}: program not installed"
  log="$LOG_DIR/$t-diagnose-$(date +%Y%m%d-%H%M%S).log"
  c_info "${TITLE[$t]}: starting $(basename "$exe") with debug log (close it to finish)"
  WINEDEBUG="+seh,err+all" run_live "$log" \
    bsh "$b" "cd \"$(dirname "$exe")\" && wine \"$(basename "$exe")\"; wineserver -w" || true
  c_ok "Log: $log"
  if grep -q '^Unhandled Exception' "$log"; then
    c_warn "Unhandled .NET exception:"; grep -A14 '^Unhandled Exception' "$log" | head -16 || true
  else c_ok "No unhandled .NET exception"; fi
}

net_report() {  # <target>
  local b="${BOTTLE[$1]}" v
  echo "== Host IPv4 interfaces"; { ip -4 -br addr 2>/dev/null || true; } | grep -v '^lo ' || true
  echo "== Default route"; ip route show default 2>/dev/null || true
  echo "== Firewall services"
  for v in ufw firewalld nftables iptables; do
    systemctl is-active --quiet "$v" 2>/dev/null && echo "$v: active"
  done
  echo "== Lowest port usable without root (TFTP/SNMP servers need <= 69; Linux default 1024)"
  sysctl -n net.ipv4.ip_unprivileged_port_start 2>/dev/null || cat /proc/sys/net/ipv4/ip_unprivileged_port_start 2>/dev/null || true
  bottle_exists "$b" || return 0
  echo "== Adapters seen by Wine ($b)"
  bsh "$b" 'wine ipconfig /all' 2>/dev/null | tr -d '\r' | grep -E 'adapter|IPv4|IP address|Subnet|Gateway|Description' || true
}

status() {
  local t b
  pin_scan "${ALL_TARGETS[@]}"
  printf '%-12s %-20s %-33s %-10s %s\n' TARGET BOTTLE RUNNER INSTALLED "LOCAL ZIP"
  for t in "${ALL_TARGETS[@]}"; do
    b="${BOTTLE[$t]}"
    printf '%-12s %-20s %-33s %-10s %s\n' "$t" "$b" "$(bottle_exists "$b" && runner_of "$b" || echo -)" \
      "$(version_of "$t")" "${PIN_FILE[$t]:+versions/${PIN_FILE[$t]#"$PIN_DIR"/}}$([[ -n "${PIN_FILE[$t]}" ]] || basename "$(find_zip "$t" || echo -)")"
  done
}

remote_msg() {  # one-line status of remote_check for <target>
  local t="$1" inst up; inst="$(version_of "$t")"
  up="${inst:-?} → ${R_VER[$t]:-${R_DATE[$t]:-?}}"
  case "${R_STATUS[$t]}" in
    pinned)      pin_msg "$t" ;;
    offline)     echo "online check disabled" ;;
    unreachable) echo "Comelit Pro not reachable" ;;
    not-found)   echo "zip not found on ${PAGE[$t]} nor in the portal search" ;;
    current)     echo "up to date" ;;
    newer)       if [[ "$(cat "$STATE_DIR/$t.keep" 2>/dev/null)" == "$inst" ]]; then echo "newer than the official release: kept"
                 else echo "NEWER than the official release (asks to downgrade: $up)"; fi ;;
    downloaded)  [[ -n "$inst" ]] && echo "update downloaded, ready to install: $up" || echo "downloaded, not installed" ;;
    new)         [[ -n "$inst" ]] && echo "UPDATE AVAILABLE: $up" || echo "available, not installed" ;;
  esac
}

check_updates() {
  local t
  pin_scan "${ALL_TARGETS[@]}"
  printf '%-12s %-10s %-22s %-8s %s\n' TARGET INSTALLED "COMELIT PRO" SIZE STATUS
  for t in "${ALL_TARGETS[@]}"; do
    remote_check "$t"
    printf '%-12s %-10s %-22s %-8s %s\n' "$t" "$(version_of "$t" | grep . || echo -)" \
      "${R_VER[$t]:+${R_VER[$t]} (${R_DATE[$t]})}" "$( (( R_SIZE[$t] > 0 )) && mb "${R_SIZE[$t]}")" "$(remote_msg "$t")"
  done
}

usage() {  # version() prints the title and the metadata, the comment the rest
  version; echo; sed -n '5,/^# ====/p' "$0" | sed '$d' | sed -E 's/^#( {1,2}|$)//'; }

version() {  # header of the script: also the banner of every run
  printf '\e[1m%s %s (%s)\e[0m\n' "$TITLE" "$VERSION" "$RELEASE_DATE"
  printf 'Script: %s\n' "$(basename "${BASH_SOURCE[0]}")"
  printf 'Authors: %s\n' "$AUTHORS"
  printf 'License: MIT (see LICENSE)\n'
  printf 'Homepage: %s\n' "$HOMEPAGE"
}

# -----------------------------------------------------------------------------
# Main
# -----------------------------------------------------------------------------
# Bottle-level steps (create, dependencies, COM ports, runner) run once per bottle
declare -A TDEPS PLANNED READY BACKUP_PLANNED BACKED_UP BROKEN SWITCHED
bottle_serial() {  # any program of the bottle uses serial ports
  local t; for t in "${ALL_TARGETS[@]}"; do [[ "${BOTTLE[$t]}" == "$1" ]] && (( SERIAL[$t] )) && return 0; done; return 1
}

plan_target() {
  local t="$1" b="${BOTTLE[$1]}" v
  decide_action "$t"
  if [[ "${R_STATUS[$t]}" == new ]]; then
    WEIGHT[download_$t]=$(( R_SIZE[$t] / 52428800 + 1 )); plan "download_$t"
    if [[ -n "${OFFICIAL[$t]:-}" ]]; then ACTION[$t]=downgrade
    else ACTION[$t]=$([[ -n "$(installed_exe "$t")" ]] && echo update || echo install); fi
  fi
  if [[ -z "${PLANNED[$b]:-}" ]]; then
    PLANNED[$b]=1; TDEPS[$b]="$(pending_deps "$t")"
    plan create
    [[ -z "${RUNNER[$t]}" ]] || plan runner
    for v in ${TDEPS[$b]}; do plan "$v"; done
    ! bottle_serial "$b" || plan serial
  fi
  if [[ "${ACTION[$t]}" =~ ^(update|downgrade|reinstall|replace)$ && -z "${BACKUP_PLANNED[$b]:-}" ]]; then
    BACKUP_PLANNED[$b]=1; plan backup
  fi
  case "${ACTION[$t]}" in install|update|downgrade|reinstall|replace) plan "${ACTION[$t]}" ;; esac
}

prepare_bottle() {  # create, dependencies (deps runner), COM ports; the Wine runner is set at the end
  local t="$1" b="${BOTTLE[$1]}" old v
  [[ -z "${READY[$b]:-}" ]] || return 0
  READY[$b]=1
  if bottle_exists "$b" && [[ " $DEPS_DEFAULT " == *" dotnet48 "* ]] && ! dotnet_ok "$b" && ! bottle_has_programs "$b" \
     && [[ -f "$BOTTLES_DIR/$b/winetricks.log" ]] && ask_yes "Bottle $b has a failed .NET installation and no programs: recreate it?"; then
    old="$BOTTLES_DIR/$b.broken-$(date +%Y%m%d-%H%M%S)"; wait_bottles_closed; mv "$BOTTLES_DIR/$b" "$old"
    c_info "$b moved to $old (delete it when no longer needed)"
    for v in $(pending_deps "$t"); do [[ " ${TDEPS[$b]} " == *" $v "* ]] || plan "$v"; done
    TDEPS[$b]="$(pending_deps "$t")"
  fi
  create_bottle "$b"
  if [[ -n "${TDEPS[$b]}" ]]; then install_deps "$b" "${TDEPS[$b]}"; else c_ok "$b: dependencies installed"; fi
  if dotnet_ok "$b"; then dotnet_host_config "$b"; dotnet_no_ngen_service "$b"; fi
  set_virtual_desktop "$b"
  set_window_focus "$b"; set_window_frame "$b"
  ! bottle_serial "$b" || setup_serial "$b"
  if [[ " $DEPS_DEFAULT " == *" dotnet48 "* ]] && ! dotnet_ok "$b"; then
    BROKEN[$b]=1
    c_err "$b: .NET Framework 4.8 is not installed (log: $LOG_DIR/$b-winetricks-dotnet48.log): programs skipped."
    c_err "Delete the bottle $b in Bottles and run the script again."
  fi
}

run_target() {
  local t="$1" b="${BOTTLE[$1]}"
  echo; c_info "===== ${TITLE[$t]} ====="; progress_bar
  [[ "${R_STATUS[$t]}" != new ]] || download_zip "$t"
  decide_action "$t"
  if [[ "${ACTION[$t]}" == missing ]]; then
    c_warn "${TITLE[$t]}: no installer (Comelit Pro unavailable, no ${ZIP[$t]} in $WORK_DIR or $DL_DIR): skipped"; return
  fi
  prepare_bottle "$t"
  [[ -z "${BROKEN[$b]:-}" ]] || return 0
  case "${ACTION[$t]}" in
    install) run_installer "$t" install ;;
    update|downgrade|reinstall|replace) backup_before_update "$b"; run_installer "$t" "${ACTION[$t]}" ;;
    declined) c_warn "${TITLE[$t]}: $(version_of "$t") kept"; register_program "$t" ;;
    none)
      if [[ -n "${PIN_FILE[$t]:-}" ]]; then
        c_ok "${TITLE[$t]}: $(version_of "$t") installed, as in versions/"
        [[ -f "$STATE_DIR/$t.pin" ]] || { pin_hash "$t"; echo "${PIN_ID[$t]}" >"$STATE_DIR/$t.pin"; }
      elif [[ "${R_STATUS[$t]}" == newer ]]; then c_ok "${TITLE[$t]}: $(version_of "$t") kept (official release: ${R_VER[$t]})"
      else c_ok "${TITLE[$t]}: $(version_of "$t") is up to date"; fi
      register_program "$t" ;;
  esac
}

main() {
  local cmd=install targets=() t t0 m
  if [[ ! "${1:-}" =~ ^(-h|--help|-V|--version)$ ]]; then   # --help and --version print their own
    version; echo
    case "${1:-}" in
      --self-update) FORCE_SELF_UPDATE=1 SELF_NO_RESTART=1 self_update; exit 0 ;;
      *) self_update "$@" ;;
    esac
  fi
  while (( $# )); do
    case "$1" in
      -h|--help) usage; exit 0 ;;
      -V|--version) version; exit 0 ;;
      --status)  status; exit 0 ;;
      --check)   check_updates; exit 0 ;;
      --diagnose) cmd=diagnose ;;
      --com)     cmd=com ;;
      --desktop) cmd=desktop
                 if [[ "${2:-}" =~ ^(0|1|[0-9]+x[0-9]+)$ ]]; then VIRTUAL_DESKTOP="$2"; shift
                 elif [[ -n "${2:-}" && -z "${BOTTLE[${2:-}]:-}" ]]; then
                   die "Usage: --desktop <0|1|WxH> [targets] (0 = off, 1 = screen size)"; fi ;;
      --backup)  cmd=backup ;;
      --net)     cmd=net ;;
      --restore) shift; (( $# )) || die "Usage: --restore <backup-file>"; restore_bottle "$1"; exit 0 ;;
      --self-update) FORCE_SELF_UPDATE=1 SELF_NO_RESTART=1 self_update; exit 0 ;;
      *) targets+=("$1") ;;
    esac
    shift
  done
  (( ${#targets[@]} )) || targets=("${ALL_TARGETS[@]}")
  for t in "${targets[@]}"; do
    [[ -n "${BOTTLE[$t]:-}" ]] || die "Unknown target: $t (vipmanager, safemanager, simpleprog)"
  done
  if [[ "$cmd" == diagnose ]]; then for t in "${targets[@]}"; do diagnose "$t"; done; exit 0; fi
  if [[ "$cmd" == com ]]; then
    for t in "${targets[@]}"; do
      (( SERIAL[$t] )) && bottle_exists "${BOTTLE[$t]}" && [[ -z "${READY[${BOTTLE[$t]}]:-}" ]] || continue
      READY[${BOTTLE[$t]}]=1; com_setup "${BOTTLE[$t]}"
    done
    exit 0
  fi
  if [[ "$cmd" == desktop ]]; then
    for t in "${targets[@]}"; do
      bottle_exists "${BOTTLE[$t]}" && [[ -z "${READY[${BOTTLE[$t]}]:-}" ]] || continue
      READY[${BOTTLE[$t]}]=1; set_virtual_desktop "${BOTTLE[$t]}"
      set_window_focus "${BOTTLE[$t]}"; set_window_frame "${BOTTLE[$t]}"
    done
    (( ${#READY[@]} )) || c_warn "No bottle to change: install the programs first"
    c_info "Close the open programs and start them again to apply it"
    exit 0
  fi
  if [[ "$cmd" == net ]]; then net_report "${targets[0]}"; exit 0; fi
  if [[ "$cmd" == backup ]]; then
    for t in "${targets[@]}"; do
      bottle_exists "${BOTTLE[$t]}" && [[ -z "${BACKED_UP[${BOTTLE[$t]}]:-}" ]] || continue
      BACKED_UP[${BOTTLE[$t]}]=1; backup_bottle "${BOTTLE[$t]}"
    done
    exit 0
  fi

  pin_scan "${targets[@]}"
  for t in "${targets[@]}"; do
    [[ -n "${PIN_FILE[$t]}" || -n "${OFFLINE:-}" ]] || { c_info "Checking Comelit Pro"; break; }
  done
  for t in "${targets[@]}"; do
    remote_check "$t"
    if [[ "${R_STATUS[$t]}" != offline ]]; then
      m="$(remote_msg "$t")"
      [[ "$m" == *→* ]] && c_info "  $t: $m (${R_DATE[$t]:-?})" || c_info "  $t: ${R_VER[$t]:+rel. ${R_VER[$t]} (${R_DATE[$t]}) }$m"
    fi
  done
  for t in "${targets[@]}"; do pin_confirm "$t"; newer_confirm "$t"; done

  plan preflight
  for t in "${targets[@]}"; do plan_target "$t"; done
  t0=$SECONDS
  preflight
  for t in "${targets[@]}"; do run_target "$t"; done
  for t in "${targets[@]}"; do   # switch to the runtime runner once the programs are installed
    if [[ -n "${READY[${BOTTLE[$t]}]:-}" && -z "${BROKEN[${BOTTLE[$t]}]:-}" && -n "${RUNNER[$t]}" \
          && -z "${SWITCHED[${BOTTLE[$t]}]:-}" ]]; then
      SWITCHED[${BOTTLE[$t]}]=1; echo; apply_runner "$t"
    fi
  done
  DONE_W=$TOTAL_W; echo; progress_bar
  c_ok "Done in $(fmt_time $((SECONDS - t0))). Logs in $LOG_DIR"
  echo; status
}
main "$@"
