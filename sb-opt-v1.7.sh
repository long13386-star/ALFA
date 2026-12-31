#!/bin/bash
export LANG=en_US.UTF-8
red='\033[0;31m'
green='\033[0;32m'
yellow='\033[0;33m'
blue='\033[0;36m'
bblue='\033[0;34m'
plain='\033[0m'
red(){ echo -e "\033[31m\033[01m$1\033[0m";}
green(){ echo -e "\033[32m\033[01m$1\033[0m";}
yellow(){ echo -e "\033[33m\033[01m$1\033[0m";}
blue(){ echo -e "\033[36m\033[01m$1\033[0m";}
white(){ echo -e "\033[37m\033[01m$1\033[0m";}
readp(){ read -p "$(yellow "$1")" $2;}
[[ $EUID -ne 0 ]] && yellow "请以root模式运行脚本" && exit
stty erase $'\b' 2>/dev/null || stty erase '^H' 2>/dev/null
#[[ -e /etc/hosts ]] && grep -qE '^ *172.65.251.78 gitlab.com' /etc/hosts || echo -e '\n172.65.251.78 gitlab.com' >> /etc/hosts
if [[ -f /etc/redhat-release ]]; then
release="Centos"
elif cat /etc/issue | grep -q -E -i "alpine"; then
release="alpine"
elif cat /etc/issue | grep -q -E -i "debian"; then
release="Debian"
elif cat /etc/issue | grep -q -E -i "ubuntu"; then
release="Ubuntu"
elif cat /etc/issue | grep -q -E -i "centos|red hat|redhat"; then
release="Centos"
elif cat /proc/version | grep -q -E -i "debian"; then
release="Debian"
elif cat /proc/version | grep -q -E -i "ubuntu"; then
release="Ubuntu"
elif cat /proc/version | grep -q -E -i "centos|red hat|redhat"; then
release="Centos"
else 
red "脚本不支持当前的系统，请选择使用Ubuntu,Debian,Centos系统。" && exit
fi
export sbfiles="/etc/s-box/sb10.json /etc/s-box/sb11.json /etc/s-box/sb.json"
export SB_OPT_VERSION="1.7-20270101"
# sb-opt patch (Muse 2026-11-23): upstream yonggekkk/sing-box-yg sb.sh + speed optimisations.
# sha256 upstream: 30064ac7b9666753dc0dff3f9f310b622b127975ccd142be1f696530f28d9b14
# HY_UP_MBPS / HY_DOWN_MBPS: Hysteria2 up / down Mbps, set separately.
# Env wins, else preserved from existing /etc/s-box/sb.json, else install
# prompt, else 100 each. Legacy HY_MBPS sets both when the new vars are unset.
# NOT for Osaka 96 box (argosbx under /root/agsbx, no /etc/s-box).
# v1.2: showprotocol() prints the HTTPS subscription (nginx 10443,
# cert /root/ygkkkca/cert.crt, same token) instead of the HTTP local-IP
# one for clmi.yaml when that HTTPS setup exists; ipsub() syncs the
# nginx vhost token on token change so the printed HTTPS link works.
# HTTPS only serves clmi.yaml (nginx allows nothing else), so
# sbox.json / jhsub.txt stay on the HTTP local-IP addresses.
# Without nginx/cert, output falls back to the HTTP addresses.
# v1.3: nginx HTTPS subscription is part of the install: opt_https_sub_setup()
# installs nginx and writes the 10443 vhost (same token, existing cert)
# when the subscription is created (ipsub) and, if cert+token already
# exist, at the end of a fresh install. Missing cert/token only skips
# it with a note, never fails the install.
# v1.4: fail2ban (sshd jail) is part of the install: opt_fail2ban_setup()
# asks install-or-skip and ban strength (standard 3/600/86400, strict
# 1/600/604800, lenient 5/600/3600, or custom), writes only
# /etc/fail2ban/jail.d/sshd.local (backup first, SSH port auto-detected),
# and never fails the sing-box install. SB_OPT_FAIL2BAN=skip|standard|
# strict|lenient runs it non-interactively for fleet batches. Main menu
# 17 manages it (status / unban / change params / uninstall).
# v1.5: Hy2 up/down and DoH DNS are baked into generation so a refresh
# keeps them. SB_OPT_HY2_RATE=<Mbps> sets client up/down (both) in
# clmi.yaml non-interactively (0 = omit the lines); unset preserves the
# old clmi.yaml / sb.json values. sb.json templates gain a dns section
# (DoH 1.1.1.1 + 8.8.8.8 by IP, final=doh) so name resolution works
# even where outbound UDP/TCP 53 is blocked.
# v1.6: sing-box core is pinned to v1.14.10 by default instead of
# chasing releases/latest. SB_OPT_CORE_VERSION overrides it (set it to
# "latest" for the old latest-stable behaviour, or to a version number
# to pin another release). The 1.14.10 tarball is verified against the
# known SHA256 (amd64/arm64, GitHub release digest checked 2026-12-18)
# before anything is replaced; a mismatch aborts and leaves the running
# binary untouched. Versions without a known hash (latest / manual /
# 1.10.7) print an explicit "not verified" warning. Upgrades back up
# the old binary to /root/sing-box-<old>.bak-<date>, run the new binary
# `check` against the current /etc/s-box/sb.json before replacing, and
# roll back automatically if the service is not active after restart.
# v1.6 optional features (both default OFF, manual choice at install,
# Enter = off): BT/private-IP blocking (SB_OPT_BLOCK_BT=on|off) adds
# bittorrent + ip_is_private reject rules after sniff; Reality
# "steal-self" (SB_OPT_REALITY_SELF=on|off) points the Reality SNI /
# handshake at the own domain + local nginx 127.0.0.1:8443 real static
# page instead of apple.com (needs own domain cert, else stays off).
# On regeneration both choices are preserved by detecting them in the
# existing sb.json; a refresh never prompts or silently enables them.
# v1.7: core pinned to v1.14.13 (glibc/musl asset, amd64-glibc SHA256
# verified) and the config templates are aligned with it: sb11 gains
# route.default_domain_resolver (without it 1.14 refuses to start),
# sb10 drops store_dns (unknown on the 1.10 core). Fresh install and
# core upgrade now run the new core's `check` on the NEW config
# before starting/restarting the service; a failed check aborts and
# rolls back instead of leaving a dead service (the v1.6 fresh-install
# bug found on a real box 2027-01-01). Fleet hand-done items folded
# in: NaiveProxy inbound + ensure-naive guard + FlClash-only
# subscription 6in1-flclash.yaml (manual choice, default OFF, naive
# never enters main clmi.yaml; port 2096 else 2053; password only in
# /root/naive-cred.txt 600), IPv6 reject first route rule + DNS
# ipv4_only (default ON, SB_OPT_IPV6_REJECT=off opts out), Hy2 rate
# guard fix-hy2-rate.path, EC-384/Let's Encrypt cert verification,
# SSH key-only (asked, default no, verified before disabling
# passwords), unattended security upgrades + 04:00 local auto-reboot
# + journald 200M, BBR/fq persistence (skyline_cc boxes skipped).
# Subscription: no load-balance/auto-select groups by default
# (SB_OPT_SUB_GROUPS=auto|full restores them); fake-ip-filter gains
# the own node domain.

# --- sb-opt v1.6 core pin / verify / rollback helpers (begin) ---
SB_OPT_PINNED_CORE="1.14.13"
opt_core_asset_suffix(){
# glibc build on Debian/Ubuntu/CentOS, musl on Alpine. The fleet runs
# the glibc asset; the plain linux-amd64 asset is a different tarball
# with a different hash, so the suffix is part of the pin.
if command -v apk >/dev/null 2>&1; then echo "musl"; else echo "glibc"; fi
}
opt_core_known_sha256(){
# $1=version $2=cpu $3=suffix; echoes known tarball sha256 or nothing.
# Only the fleet-verified asset is pinned; anything else downloads
# with an explicit "not verified" warning.
if [[ "$1" = "1.14.13" && "$2" = "amd64" && "$3" = "glibc" ]]; then
echo "e2504039a443c5922d0f0abfd3f69f66ffc1dfca917e2affe1bd6d5cc86b2c66"
fi
}
opt_core_latest(){
curl -Ls https://github.com/SagerNet/sing-box/releases/latest | grep -oP 'tag/v\K[0-9.]+' | head -n 1
}
opt_core_resolve_default(){
# Default core version: SB_OPT_CORE_VERSION override, else pinned.
if [[ -n "${SB_OPT_CORE_VERSION:-}" ]]; then
if [[ "$SB_OPT_CORE_VERSION" = "latest" ]]; then
opt_core_latest
else
echo "$SB_OPT_CORE_VERSION"
fi
else
echo "$SB_OPT_PINNED_CORE"
fi
}
opt_core_default_label(){
if [[ "${SB_OPT_CORE_VERSION:-}" = "latest" ]]; then
echo "目前最新正式版內核"
elif [[ -n "${SB_OPT_CORE_VERSION:-}" ]]; then
echo "指定正式版內核 v$SB_OPT_CORE_VERSION"
else
echo "固定正式版內核 v$SB_OPT_PINNED_CORE (SHA256校驗)"
fi
}
opt_core_service_active(){
if command -v apk >/dev/null 2>&1; then
rc-service sing-box status >/dev/null 2>&1
else
systemctl is-active --quiet sing-box
fi
}
opt_core_restart(){
if command -v apk >/dev/null 2>&1; then
rc-service sing-box restart
else
systemctl restart sing-box
fi
}
opt_core_rollback(){
# $1=backup binary path; restores it and restarts, says what happened
if [[ -n "${1:-}" && -f "$1" ]]; then
red "Sing-box服務未正常運行，正在回滾舊內核：$1"
cp -a "$1" "${SB_OPT_SBOX_DIR:-/etc/s-box}/sing-box" && chmod +x "${SB_OPT_SBOX_DIR:-/etc/s-box}/sing-box"
opt_core_restart
sleep 2
if opt_core_service_active; then
yellow "已回滾舊內核並重啟成功，版本：$("${SB_OPT_SBOX_DIR:-/etc/s-box}/sing-box" version 2>/dev/null | awk '/version/{print $NF}')"
else
red "回滾後服務仍未正常運行，請查看日誌 (journalctl -u sing-box) 手動處理，備份在：$1"
fi
else
red "Sing-box服務未正常運行且無舊內核備份可回滾，請查看日誌 (journalctl -u sing-box) 手動處理"
fi
}
opt_core_replace(){
# $1=version $2=restart-after-replace(1/0)
# Download + verify + check current config + backup old + replace.
# On any failure before replacement the running binary is untouched.
# Sets OPT_CORE_BACKUP to the old-binary backup path (may be empty).
local version="$1" dorestart="${2:-0}"
local dir="${SB_OPT_SBOX_DIR:-/etc/s-box}"
local backupdir="${SB_OPT_BACKUP_DIR:-/root}"
local sbname="sing-box-$version-linux-$cpu-$(opt_core_asset_suffix)"
local tar="$dir/sing-box.tar.gz"
local staging newbin known oldver
OPT_CORE_BACKUP=""
mkdir -p "$dir" || return 1
curl -L -o "$tar" -# --retry 2 "https://github.com/SagerNet/sing-box/releases/download/v$version/$sbname.tar.gz"
if [[ ! -s "$tar" ]]; then
red "下載 Sing-box 內核失敗，請檢測VPS的網絡是否可以訪問Github"
rm -f "$tar"
return 1
fi
known=$(opt_core_known_sha256 "$version" "$cpu" "$(opt_core_asset_suffix)")
if [[ -n "$known" ]]; then
if ! echo "$known $tar" | sha256sum -c - >/dev/null 2>&1; then
red "Sing-box v$version 內核包 SHA256 校驗失敗，已中止，現有內核未被更換"
rm -f "$tar"
return 1
fi
green "Sing-box v$version 內核包 SHA256 校驗通過"
else
yellow "注意：Sing-box v$version ($cpu) 無已知 SHA256，本次下載未校驗"
fi
staging=$(mktemp -d "$dir/.core-stage.XXXXXX") || { rm -f "$tar"; return 1;}
if ! tar xzf "$tar" -C "$staging" || [[ ! -f "$staging/$sbname/sing-box" ]]; then
red "下載 Sing-box 內核不完整，已中止，現有內核未被更換"
rm -rf "$staging" "$tar"
return 1
fi
newbin="$staging/$sbname/sing-box"
chmod +x "$newbin"
if [[ -f "$dir/sb.json" ]]; then
if ! "$newbin" check -c "$dir/sb.json" >/dev/null 2>&1; then
red "新內核 v$version 對現有配置 check 失敗，已中止，現有內核未被更換"
rm -rf "$staging" "$tar"
return 1
fi
green "新內核 v$version 對現有配置 check 通過"
else
yellow "無現有配置 (全新安裝)，跳過新內核 check（新配置生成後、啟動服務前會強制 check）"
fi
if [[ -f "$dir/sing-box" ]]; then
oldver=$("$dir/sing-box" version 2>/dev/null | awk '/version/{print $NF}')
[[ -z "$oldver" ]] && oldver="unknown"
OPT_CORE_BACKUP="$backupdir/sing-box-$oldver.bak-$(date +%Y%m%d)"
if ! cp -a "$dir/sing-box" "$OPT_CORE_BACKUP"; then
red "備份舊內核失敗，已中止，現有內核未被更換"
OPT_CORE_BACKUP=""
rm -rf "$staging" "$tar"
return 1
fi
green "舊內核已備份：$OPT_CORE_BACKUP"
fi
cp -a "$newbin" "$dir/sing-box.new" && chmod +x "$dir/sing-box.new" && mv "$dir/sing-box.new" "$dir/sing-box"
chown root:root "$dir/sing-box" 2>/dev/null
rm -rf "$staging" "$tar"
if [[ "$dorestart" = "1" ]]; then
opt_core_restart
sleep 2
if ! opt_core_service_active; then
opt_core_rollback "$OPT_CORE_BACKUP"
return 1
fi
fi
return 0
}
# --- sb-opt v1.6 core pin / verify / rollback helpers (end) ---
export sbnh=$(/etc/s-box/sing-box version 2>/dev/null | awk '/version/{print $NF}' 2>/dev/null | cut -d '.' -f 1,2)
vsid=$(grep -i version_id /etc/os-release | cut -d \" -f2 | cut -d . -f1)
op=$(cat /etc/redhat-release 2>/dev/null || cat /etc/os-release 2>/dev/null | grep -i pretty_name | cut -d \" -f2)
#if [[ $(echo "$op" | grep -i -E "arch|alpine") ]]; then
if [[ $(echo "$op" | grep -i -E "arch") ]]; then
red "脚本不支持当前的 $op 系统，请选择使用Ubuntu,Debian,Centos系统。" && exit
fi
version=$(uname -r | cut -d "-" -f1)
[[ -z $(systemd-detect-virt 2>/dev/null) ]] && vi=$(virt-what 2>/dev/null) || vi=$(systemd-detect-virt 2>/dev/null)
case $(uname -m) in
armv7l) cpu=armv7;;
aarch64) cpu=arm64;;
x86_64) cpu=amd64;;
*) red "目前脚本不支持$(uname -m)架构" && exit;;
esac
if [[ -n $(sysctl net.ipv4.tcp_congestion_control 2>/dev/null | awk -F ' ' '{print $3}') ]]; then
bbr=`sysctl net.ipv4.tcp_congestion_control | awk -F ' ' '{print $3}'`
elif [[ -n $(ping 10.0.0.2 -c 2 | grep ttl) ]]; then
bbr="Openvz版bbr-plus"
else
bbr="Openvz/Lxc"
fi
hostname=$(hostname)

if [ ! -f sbyg_update ]; then
green "首次安装Sing-box-yg脚本必要的依赖……"
if command -v apk >/dev/null 2>&1; then
apk update
apk add bash libc6-compat jq openssl procps busybox-extras iproute2 iputils coreutils expect git socat iptables grep tar tzdata util-linux
apk add virt-what
else
if [[ $release = Centos && ${vsid} =~ 8 ]]; then
cd /etc/yum.repos.d/ && mkdir backup && mv *repo backup/ 
curl -o /etc/yum.repos.d/CentOS-Base.repo http://mirrors.aliyun.com/repo/Centos-8.repo
sed -i -e "s|mirrors.cloud.aliyuncs.com|mirrors.aliyun.com|g " /etc/yum.repos.d/CentOS-*
sed -i -e "s|releasever|releasever-stream|g" /etc/yum.repos.d/CentOS-*
yum clean all && yum makecache
cd
fi
if [ -x "$(command -v apt-get)" ]; then
apt update -y
apt install jq cron socat busybox iptables-persistent coreutils util-linux -y
elif [ -x "$(command -v yum)" ]; then
yum update -y && yum install epel-release -y
yum install jq socat busybox coreutils util-linux -y
elif [ -x "$(command -v dnf)" ]; then
dnf update -y
dnf install jq socat busybox coreutils util-linux -y
fi
if [ -x "$(command -v yum)" ] || [ -x "$(command -v dnf)" ]; then
if [ -x "$(command -v yum)" ]; then
yum install -y cronie iptables-services
elif [ -x "$(command -v dnf)" ]; then
dnf install -y cronie iptables-services
fi
systemctl enable iptables >/dev/null 2>&1
systemctl start iptables >/dev/null 2>&1
fi
if [[ -z $vi ]]; then
apt install iputils-ping iproute2 systemctl -y
fi

packages=("curl" "openssl" "iptables" "tar" "expect" "wget" "xxd" "python3" "qrencode" "git")
inspackages=("curl" "openssl" "iptables" "tar" "expect" "wget" "xxd" "python3" "qrencode" "git")
for i in "${!packages[@]}"; do
package="${packages[$i]}"
inspackage="${inspackages[$i]}"
if ! command -v "$package" &> /dev/null; then
if [ -x "$(command -v apt-get)" ]; then
apt-get install -y "$inspackage"
elif [ -x "$(command -v yum)" ]; then
yum install -y "$inspackage"
elif [ -x "$(command -v dnf)" ]; then
dnf install -y "$inspackage"
fi
fi
done
fi
touch sbyg_update
fi

if [[ $vi = openvz ]]; then
TUN=$(cat /dev/net/tun 2>&1)
if [[ ! $TUN =~ 'in bad state' ]] && [[ ! $TUN =~ '处于错误状态' ]] && [[ ! $TUN =~ 'Die Dateizugriffsnummer ist in schlechter Verfassung' ]]; then 
red "检测到未开启TUN，现尝试添加TUN支持" && sleep 4
cd /dev && mkdir net && mknod net/tun c 10 200 && chmod 0666 net/tun
TUN=$(cat /dev/net/tun 2>&1)
if [[ ! $TUN =~ 'in bad state' ]] && [[ ! $TUN =~ '处于错误状态' ]] && [[ ! $TUN =~ 'Die Dateizugriffsnummer ist in schlechter Verfassung' ]]; then 
green "添加TUN支持失败，建议与VPS厂商沟通或后台设置开启" && exit
else
echo '#!/bin/bash' > /root/tun.sh && echo 'cd /dev && mkdir net && mknod net/tun c 10 200 && chmod 0666 net/tun' >> /root/tun.sh && chmod +x /root/tun.sh
grep -qE "^ *@reboot root bash /root/tun.sh >/dev/null 2>&1" /etc/crontab || echo "@reboot root bash /root/tun.sh >/dev/null 2>&1" >> /etc/crontab
green "TUN守护功能已启动"
fi
fi
fi
v4v6(){
v4=$(curl -s4m5 icanhazip.com -k)
v6=$(curl -s6m5 icanhazip.com -k)
#v4dq=$(curl -s4m5 -k https://myip.ipip.net | awk -F'来自于：' '{print $2}' 2>/dev/null)
v4dq=$(curl -s4m5 -k https://ip.fm | sed -n 's/.*Location: //p' 2>/dev/null)
v6dq=$(curl -s6m5 -k https://ip.fm | sed -n 's/.*Location: //p' 2>/dev/null)
}
warpcheck(){
wgcfv6=$(curl -s6m5 https://www.cloudflare.com/cdn-cgi/trace -k | grep warp | cut -d= -f2)
wgcfv4=$(curl -s4m5 https://www.cloudflare.com/cdn-cgi/trace -k | grep warp | cut -d= -f2)
}

v6(){
v4orv6(){
if [ -z "$(curl -s4m5 icanhazip.com -k)" ]; then
echo
red "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
yellow "检测到 纯IPV6 VPS，添加NAT64"
echo -e "nameserver 2a00:1098:2b::1\nnameserver 2a00:1098:2c::1" > /etc/resolv.conf
ipv=prefer_ipv6
else
ipv=prefer_ipv4
fi
if [ -n "$(curl -s6m5 icanhazip.com -k)" ]; then
endip="2606:4700:d0::a29f:c001"
else
endip="162.159.192.1"
fi
}
warpcheck
if [[ ! $wgcfv4 =~ on|plus && ! $wgcfv6 =~ on|plus ]]; then
v4orv6
else
systemctl stop wg-quick@wgcf >/dev/null 2>&1
kill -15 $(pgrep warp-go) >/dev/null 2>&1 && sleep 2
v4orv6
systemctl start wg-quick@wgcf >/dev/null 2>&1
systemctl restart warp-go >/dev/null 2>&1
systemctl enable warp-go >/dev/null 2>&1
systemctl start warp-go >/dev/null 2>&1
fi
}



# --- sb-opt v1.6 optional features: BT/private block + Reality self (begin) ---
# Both default OFF, chosen manually at install (Enter = off) or via
# SB_OPT_BLOCK_BT=on|off / SB_OPT_REALITY_SELF=on|off. On config
# regeneration the choice is preserved by detecting it in the existing
# sb.json (see opt_block_bt_detect / opt_reality_self_detect); a refresh
# never prompts and never silently turns either on.
# Test-only path overrides (defaults are the fleet paths):
# SB_OPT_SBOX_DIR, SB_OPT_CERT_DIR, SB_OPT_NGINX_CONF_DIR, SB_OPT_WWW_DIR.
opt_sbox_dir(){ echo "${SB_OPT_SBOX_DIR:-/etc/s-box}"; }
opt_cert_dir(){ echo "${SB_OPT_CERT_DIR:-/root/ygkkkca}"; }
opt_onoff_env(){
  # $1=env name $2=value; sets OPT_ONOFF=on|off, invalid -> warn + off.
  case "$2" in
    on) OPT_ONOFF=on;;
    off) OPT_ONOFF=off;;
    *) yellow "$1=$2 无效 (只接受 on|off)，按 off 处理"; OPT_ONOFF=off;;
  esac
}
opt_block_bt_detect(){
  # $1=sb.json path (default current). True when BOTH reject rules are
  # already in route.rules: protocol bittorrent (string or array form)
  # and ip_is_private=true. This is how a refresh keeps the choice.
  local _f="${1:-$(opt_sbox_dir)/sb.json}"
  [[ -f "$_f" ]] || return 1
  sed 's://.*::g' "$_f" 2>/dev/null | jq -e '
    ([.route.rules[]? | select(
      (.protocol=="bittorrent") or
      ((.protocol|type=="array") and (.protocol|index("bittorrent"))))] | length>0)
    and
    ([.route.rules[]? | select(.ip_is_private==true)] | length>0)
  ' >/dev/null 2>&1
}
opt_reality_self_detect(){
  # $1=sb.json path. True when the Reality handshake dest already points
  # at the local camouflage site 127.0.0.1:8443.
  local _f="${1:-$(opt_sbox_dir)/sb.json}"
  [[ -f "$_f" ]] || return 1
  sed 's://.*::g' "$_f" 2>/dev/null | jq -e '
    [.inbounds[]? | select(.tls.reality.handshake.server=="127.0.0.1"
      and .tls.reality.handshake.server_port==8443)] | length>0
  ' >/dev/null 2>&1
}
opt_reality_self_domain(){
  # Echoes own domain when cert+key exist and ca.log holds a valid
  # domain; echoes nothing otherwise (caller falls back to off).
  local _d="" _c="$(opt_cert_dir)"
  [[ -f "$_c/cert.crt" && -f "$_c/private.key" && -s "$_c/cert.crt" && -s "$_c/private.key" ]] || return 0
  _d=$(cat "$_c/ca.log" 2>/dev/null | tr -d '[:space:]')
  if [[ -z "$_d" ]]; then
    _d=$(openssl x509 -in "$_c/cert.crt" -noout -subject 2>/dev/null | sed -n 's/.*CN *= *//p' | cut -d, -f1 | tr -d ' ' | head -n1)
  fi
  [[ "$_d" =~ ^[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?(\.[A-Za-z0-9]([A-Za-z0-9-]*[A-Za-z0-9])?)+$ ]] && echo "$_d"
}
opt_reality_self_nginx(){
  # $1=domain. Local-only nginx site on 127.0.0.1:8443 with the same
  # cert, serving a plain real static page (no login form, ever).
  # Independent server block; coexists with the 10443 subscription site.
  # nginx -t failure restores/removes the conf and returns 1.
  local _domain="$1" _label="${1%%.*}" _c="$(opt_cert_dir)" _lp=8443
  case " ${port_vl_re:-} ${port_vm_ws:-} ${port_an:-} " in *" 8443 "*) _lp=18443;; esac
  OPT_REALITY_LOCAL_PORT=$_lp
  local _confdir="${SB_OPT_NGINX_CONF_DIR:-/etc/nginx/conf.d}"
  local _www="${SB_OPT_WWW_DIR:-/var/www/sb-opt-reality}"
  local _conf="$_confdir/${_label}-reality.conf"
  if ! command -v nginx >/dev/null 2>&1; then
    green "正在安装 nginx（Reality 偷自己本地站用）……"
    if command -v apk >/dev/null 2>&1; then
      apk add --no-cache nginx >/dev/null 2>&1 || { yellow "nginx 安装失败，Reality 偷自己无法开启"; return 1; }
    else
      apt-get update -qq >/dev/null 2>&1
      DEBIAN_FRONTEND=noninteractive apt-get install -y -qq nginx >/dev/null 2>&1 || { yellow "nginx 安装失败，Reality 偷自己无法开启"; return 1; }
    fi
  fi
  mkdir -p "$_confdir" "$_www"
  cat > "$_www/index.html" <<EOF_PAGE
<!DOCTYPE html>
<html lang="zh-CN">
<head><meta charset="utf-8"><title>$_domain</title></head>
<body>
<h1>$_domain</h1>
<p>本站为个人站点，内容建设中。</p>
</body>
</html>
EOF_PAGE
  [[ -f "$_conf" ]] && cp -a "$_conf" "$_conf.bak-sbopt" 2>/dev/null
  cat > "$_conf" <<EOF_NGINX
server {
    listen 127.0.0.1:$_lp ssl;
    server_name $_domain;
    ssl_certificate $_c/cert.crt;
    ssl_certificate_key $_c/private.key;
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_prefer_server_ciphers on;
    root $_www;
    index index.html;
    location / {
        try_files \$uri \$uri/ =404;
    }
}
EOF_NGINX
  if ! nginx -t >/dev/null 2>&1; then
    yellow "nginx 配置检查失败，Reality 偷自己未开启，已恢复原配置"
    if [[ -f "$_conf.bak-sbopt" ]]; then cp -a "$_conf.bak-sbopt" "$_conf"; else rm -f "$_conf"; fi
    return 1
  fi
  if command -v systemctl >/dev/null 2>&1; then
    systemctl enable nginx >/dev/null 2>&1
    systemctl restart nginx || { yellow "nginx 重启失败，Reality 偷自己未开启"; return 1; }
  else
    nginx -s reload 2>/dev/null || nginx || { yellow "nginx 启动失败，Reality 偷自己未开启"; return 1; }
  fi
  green "Reality 偷自己本地站已启动：127.0.0.1:$_lp ($_domain)"
}
opt_optional_prompts(){
  # Install-time manual choice, both default off (Enter = off).
  # Env SB_OPT_BLOCK_BT / SB_OPT_REALITY_SELF set -> no prompt.
  local _in=""
  if [[ -n "${SB_OPT_BLOCK_BT:-}" ]]; then
    opt_onoff_env SB_OPT_BLOCK_BT "$SB_OPT_BLOCK_BT"; OPT_BLOCK_BT="$OPT_ONOFF"
    blue "BT/内网拦截：$OPT_BLOCK_BT (SB_OPT_BLOCK_BT)"
  else
    echo
    yellow "BT/内网拦截 (默认关闭)：开启后服务端拒绝经节点的 BT 流量 (防商家因 BT 封机) 和访问内网/私有地址的流量 (防借节点摸本机服务)"
    readp "开启 BT/内网拦截？回车=关闭，输入 on=开启：" _in
    if [[ "$_in" = "on" ]]; then OPT_BLOCK_BT=on; else OPT_BLOCK_BT=off; fi
    blue "BT/内网拦截：$OPT_BLOCK_BT"
  fi
  _in=""
  if [[ -n "${SB_OPT_REALITY_SELF:-}" ]]; then
    opt_onoff_env SB_OPT_REALITY_SELF "$SB_OPT_REALITY_SELF"; OPT_REALITY_SELF="$OPT_ONOFF"
    blue "Reality 偷自己：$OPT_REALITY_SELF (SB_OPT_REALITY_SELF)"
  else
    echo
    yellow "Reality 偷自己 (默认关闭)：开启后 Reality 的 SNI 改为自家域名、握手指向本机 8443 真实静态页；SNI 会暴露自家域名，域名被墙则节点受影响。需要已有自家域名证书"
    readp "开启 Reality 偷自己？回车=关闭 (保持 apple.com)，输入 on=开启：" _in
    if [[ "$_in" = "on" ]]; then OPT_REALITY_SELF=on; else OPT_REALITY_SELF=off; fi
    blue "Reality 偷自己：$OPT_REALITY_SELF"
  fi
  _in=""
  if [[ -n "${SB_OPT_NAIVE:-}" ]]; then
    opt_onoff_env SB_OPT_NAIVE "$SB_OPT_NAIVE"; OPT_NAIVE="$OPT_ONOFF"
    blue "NaiveProxy：$OPT_NAIVE (SB_OPT_NAIVE)"
  else
    echo
    yellow "NaiveProxy (默认关闭)：Chromium 网络栈伪装，抗主动探测；只有 FlClash (Concord 内核) 和官方 sing-box 客户端能用，CMFA/Clash Verge 用不了。开启后单独生成 FlClash 专用订阅 6in1-flclash.yaml，主订阅不放 naive。需要自家域名证书，端口 2096 优先、被占改 2053"
    readp "开启 NaiveProxy？回车=关闭，输入 on=开启：" _in
    if [[ "$_in" = "on" ]]; then OPT_NAIVE=on; else OPT_NAIVE=off; fi
    blue "NaiveProxy：$OPT_NAIVE"
  fi
}
opt_optional_apply(){
  # Resolve both options for config generation and set template vars:
  # opt_block_bt_rules11 / opt_block_bt_rules10 (empty when off),
  # ym_vl_re (SNI), opt_reality_hs_server / opt_reality_hs_port.
  # Priority: env > install prompt choice > detect existing sb.json > off.
  if [[ -n "${SB_OPT_BLOCK_BT:-}" ]]; then
    opt_onoff_env SB_OPT_BLOCK_BT "$SB_OPT_BLOCK_BT"; OPT_BLOCK_BT="$OPT_ONOFF"
  elif [[ -z "${OPT_BLOCK_BT:-}" ]]; then
    if opt_block_bt_detect; then OPT_BLOCK_BT=on; blue "检测到现有配置已开启 BT/内网拦截，刷新保留"; else OPT_BLOCK_BT=off; fi
  fi
  if [[ "$OPT_BLOCK_BT" = "on" ]]; then
    opt_block_bt_rules11='{
"protocol": "bittorrent",
"action": "reject"
},
{
"ip_is_private": true,
"action": "reject"
},
'
    opt_block_bt_rules10='{
"protocol": "bittorrent",
"outbound": "block"
},
{
"ip_is_private": true,
"outbound": "block"
},
'
  else
    opt_block_bt_rules11=""
    opt_block_bt_rules10=""
  fi
  if [[ -n "${SB_OPT_REALITY_SELF:-}" ]]; then
    opt_onoff_env SB_OPT_REALITY_SELF "$SB_OPT_REALITY_SELF"; OPT_REALITY_SELF="$OPT_ONOFF"
  elif [[ -z "${OPT_REALITY_SELF:-}" ]]; then
    if opt_reality_self_detect; then OPT_REALITY_SELF=on; blue "检测到现有配置已开启 Reality 偷自己，刷新保留"; else OPT_REALITY_SELF=off; fi
  fi
  ym_vl_re="${ym_vl_re:-apple.com}"
  opt_reality_hs_server="$ym_vl_re"
  opt_reality_hs_port=443
  if [[ "$OPT_REALITY_SELF" = "on" ]]; then
    local _domain=""
    _domain=$(opt_reality_self_domain)
    if [[ -z "$_domain" ]]; then
      yellow "未找到自家域名证书 ($(opt_cert_dir)/cert.crt)，Reality 偷自己无法开启，保持 apple.com"
      OPT_REALITY_SELF=off
    elif opt_reality_self_nginx "$_domain"; then
      ym_vl_re="$_domain"
      opt_reality_hs_server="127.0.0.1"
      opt_reality_hs_port=${OPT_REALITY_LOCAL_PORT:-8443}
      blue "Reality 偷自己已开启：SNI=$_domain，握手指向 127.0.0.1:$opt_reality_hs_port，订阅 sni 同步为 $_domain"
    else
      yellow "Reality 偷自己开启失败，保持 apple.com"
      OPT_REALITY_SELF=off
    fi
  fi
}
# --- sb-opt v1.6 optional features: BT/private block + Reality self (end) ---

# --- sb-opt v1.7 fleet hardening + NaiveProxy helpers (begin) -------------
# v1.7 folds the hand-done fleet items into the script so a re-run does
# not wipe them: NaiveProxy inbound + ensure-naive guard + FlClash-only
# subscription (manual choice, default OFF; naive never enters the main
# clmi.yaml), IPv6 reject + DNS ipv4_only (default ON), Hy2 rate guard,
# EC-384/Let's Encrypt verification, SSH key-only (ask first, verify a
# key exists before disabling passwords), unattended security upgrades
# with 04:00 local auto-reboot + journald 200M cap, BBR/fq persistence
# (skyline_cc boxes are skipped, never forced).
# Test-only path overrides (defaults are the fleet paths):
# SB_OPT_BIN_DIR, SB_OPT_SYSTEMD_DIR, SB_OPT_NAIVE_CRED,
# SB_OPT_SSHD_CONF_DIR, SB_OPT_APT_CONF_DIR, SB_OPT_JOURNALD_DIR,
# SB_OPT_SKYLINE_TOML, SB_OPT_CURRENT_CC.
opt_bin_dir(){ echo "${SB_OPT_BIN_DIR:-/usr/local/bin}"; }
opt_systemd_dir(){ echo "${SB_OPT_SYSTEMD_DIR:-/etc/systemd/system}"; }
opt_naive_cred_file(){ echo "${SB_OPT_NAIVE_CRED:-/root/naive-cred.txt}"; }
opt_ipv6_reject_enabled(){
  # Default ON; SB_OPT_IPV6_REJECT=off is the only opt-out.
  [[ "${SB_OPT_IPV6_REJECT:-on}" != "off" ]]
}
opt_v17_template_vars(){
  # Sets opt_ipv6_rules11 / opt_ipv6_rules10 / opt_dns_strategy for the
  # sb11/sb10 templates. IPv6 reject is the FIRST route rule: boxes
  # without IPv6 egress otherwise stall 12-17s on IPv6 destinations
  # and clients report the node as timed out (fleet lesson 2026-12-26).
  if opt_ipv6_reject_enabled; then
    opt_ipv6_rules11='{
"ip_version": 6,
"action": "reject"
},
'
    opt_ipv6_rules10='{
"ip_version": 6,
"outbound": "block"
},
'
    opt_dns_strategy="ipv4_only"
  else
    opt_ipv6_rules11=""
    opt_ipv6_rules10=""
    opt_dns_strategy="prefer_ipv4"
  fi
}
opt_config_check_gate(){
  # $1=config file $2=backup dir (may be empty). Runs the installed
  # core's `check` on the NEW config before any service (re)start.
  # On failure restores sb.json/sb10.json/sb11.json from the backup
  # dir when present, else removes the broken sb.json, and returns 1.
  # This is the gate v1.6 lacked: a template/core mismatch (store_dns
  # on a core that does not know it) must abort here, never leave a
  # service that cannot start.
  local _cfg="$1" _bk="${2:-}" _bin="$(opt_sbox_dir)/sing-box" _f
  if [[ ! -x "$_bin" ]]; then
    red "找不到 Sing-box 內核 $_bin，無法 check 新配置，已中止"
    return 1
  fi
  if "$_bin" check -c "$_cfg" >/dev/null 2>&1; then
    green "新配置 check 通過：$_cfg"
    return 0
  fi
  red "新配置 check 失敗（模板與內核版本不對齊？），已中止，不啟動服務："
  "$_bin" check -c "$_cfg" 2>&1 | tail -n 3
  if [[ -n "$_bk" && -f "$_bk/sb.json" ]]; then
    for _f in sb.json sb10.json sb11.json; do
      [[ -f "$_bk/$_f" ]] && cp -a "$_bk/$_f" "$(opt_sbox_dir)/$_f"
    done
    yellow "已從備份恢復舊配置：$_bk"
  else
    rm -f "$(opt_sbox_dir)/sb.json"
    yellow "無舊配置可恢復，已移除 check 不過的新 sb.json（備份目錄：${_bk:-無}）"
  fi
  return 1
}
opt_verify_service(){
  # After (re)starting sing-box in the install flow: fail loudly with
  # the log tail instead of printing success over a dead service.
  sleep 2
  if opt_core_service_active; then
    green "Sing-box 服務運行中"
    return 0
  fi
  red "Sing-box 服務未正常運行，最近日志："
  if command -v journalctl >/dev/null 2>&1; then
    journalctl -u sing-box --no-pager -n 15 2>/dev/null | tail -n 15
  fi
  return 1
}
opt_naive_detect(){
  local _f="${1:-$(opt_sbox_dir)/sb.json}"
  [[ -f "$_f" ]] || return 1
  sed 's://.*::g' "$_f" 2>/dev/null | jq -e \
    '[.inbounds[]? | select(.type=="naive")] | length>0' >/dev/null 2>&1
}
opt_naive_read_cred(){
  # Sets OPT_NAIVE_USER/PASS/PORT/DOMAIN from the cred file (600).
  # The password is never printed anywhere by this script.
  local _f; _f=$(opt_naive_cred_file)
  OPT_NAIVE_USER=""; OPT_NAIVE_PASS=""; OPT_NAIVE_PORT=""; OPT_NAIVE_DOMAIN=""
  [[ -f "$_f" ]] || return 1
  OPT_NAIVE_USER=$(sed -n 's/^username=//p' "$_f" | head -n1)
  OPT_NAIVE_PASS=$(sed -n 's/^password=//p' "$_f" | head -n1)
  OPT_NAIVE_PORT=$(sed -n 's/^port=//p' "$_f" | head -n1)
  OPT_NAIVE_DOMAIN=$(sed -n 's/^domain=//p' "$_f" | head -n1)
  [[ -n "$OPT_NAIVE_USER" && -n "$OPT_NAIVE_PASS" ]]
}
opt_naive_pick_port(){
  # $1=space-separated used ports. Rule: 2096 first, else 2053.
  local _used=" $1 "
  if [[ "$_used" != *" 2096 "* ]]; then echo 2096; return 0; fi
  if [[ "$_used" != *" 2053 "* ]]; then echo 2053; return 0; fi
  return 1
}
opt_naive_resolve(){
  # Priority: env > install prompt choice > existing naive inbound or
  # cred file (refresh keeps it) > off. Sets OPT_NAIVE=on|off.
  if [[ -n "${SB_OPT_NAIVE:-}" ]]; then
    opt_onoff_env SB_OPT_NAIVE "$SB_OPT_NAIVE"; OPT_NAIVE="$OPT_ONOFF"
  elif [[ -z "${OPT_NAIVE:-}" ]]; then
    if opt_naive_detect || [[ -f "$(opt_naive_cred_file)" ]]; then
      OPT_NAIVE=on; blue "檢測到現有 NaiveProxy 配置/憑據，刷新保留"
    else
      OPT_NAIVE=off
    fi
  fi
}
opt_naive_apply_config(){
  # Insert the naive inbound into sb.json + sb11.json (never sb10:
  # the 1.10 core has no naive inbound). Credentials are generated
  # once and kept only in the cred file (600). Needs a real domain
  # cert; without one naive stays off with a note. The caller runs
  # opt_config_check_gate on sb.json right after this.
  opt_naive_resolve
  [[ "$OPT_NAIVE" = "on" ]] || return 0
  if [[ "${sbnh:-}" = "1.10" ]]; then
    yellow "1.10 內核不支持 NaiveProxy 入站，Naive 保持關閉"
    OPT_NAIVE=off; return 0
  fi
  local _domain="" _used="" _port="" _cred; _cred=$(opt_naive_cred_file)
  _domain=$(opt_reality_self_domain)
  if [[ -z "$_domain" ]]; then
    yellow "未找到自家域名證書，NaiveProxy 需要真實域名證書，保持關閉"
    OPT_NAIVE=off; return 0
  fi
  if ! opt_naive_read_cred; then
    OPT_NAIVE_USER="naive"
    OPT_NAIVE_PASS=$(openssl rand -base64 24 2>/dev/null | tr -dc 'A-Za-z0-9' | head -c 24)
    if [[ ${#OPT_NAIVE_PASS} -lt 16 ]]; then
      yellow "NaiveProxy 密碼生成失敗，保持關閉"; OPT_NAIVE=off; return 0
    fi
    OPT_NAIVE_PORT=""; OPT_NAIVE_DOMAIN="$_domain"
  fi
  _used=$(sed 's://.*::g' "$(opt_sbox_dir)/sb.json" 2>/dev/null | jq -r '[.inbounds[]?.listen_port] | join(" ")' 2>/dev/null)
  _used="$_used ${port_vl_re:-} ${port_vm_ws:-} ${port_hy2:-} ${port_tu:-} ${port_an:-}"
  if [[ -n "$OPT_NAIVE_PORT" ]] && ! opt_naive_detect; then
    # Reuse the recorded port only when nothing else took it.
    if [[ " $_used " = *" $OPT_NAIVE_PORT "* ]]; then OPT_NAIVE_PORT=""; fi
  fi
  if [[ -z "$OPT_NAIVE_PORT" ]]; then
    _port=$(opt_naive_pick_port "$_used") || {
      yellow "2096 與 2053 都被占用，NaiveProxy 無法開啟（先釋放一個端口）"
      OPT_NAIVE=off; return 0
    }
    OPT_NAIVE_PORT="$_port"
  fi
  OPT_NAIVE_DOMAIN="$_domain"
  umask 077
  printf 'username=%s\npassword=%s\nport=%s\ndomain=%s\n' \
    "$OPT_NAIVE_USER" "$OPT_NAIVE_PASS" "$OPT_NAIVE_PORT" "$OPT_NAIVE_DOMAIN" > "$_cred"
  chmod 600 "$_cred"
  umask 022
  local _f
  for _f in "$(opt_sbox_dir)/sb.json" "$(opt_sbox_dir)/sb11.json"; do
    [[ -f "$_f" ]] || continue
    SB_OPT_NAIVE_CRED="$_cred" SB_OPT_CERT_DIR="$(opt_cert_dir)" \
    python3 - "$_f" <<'PYEOF'
import json, os, sys
path = sys.argv[1]
cred = {}
for line in open(os.environ["SB_OPT_NAIVE_CRED"]):
    if "=" in line:
        k, v = line.rstrip("\n").split("=", 1)
        cred[k] = v
cfg = json.load(open(path))
cfg["inbounds"] = [i for i in cfg.get("inbounds", []) if i.get("type") != "naive"]
cert = os.environ["SB_OPT_CERT_DIR"]
cfg["inbounds"].append({
    "type": "naive", "tag": "naive-sb", "listen": "::",
    "listen_port": int(cred["port"]),
    "users": [{"username": cred["username"], "password": cred["password"]}],
    "tls": {"enabled": True, "server_name": cred["domain"],
            "certificate_path": cert + "/cert.crt",
            "key_path": cert + "/private.key"},
})
tmp = path + ".tmp-sbopt"
with open(tmp, "w") as fh:
    json.dump(cfg, fh, indent=2)
    fh.write("\n")
os.replace(tmp, path)
PYEOF
    if [[ $? -ne 0 ]]; then
      yellow "NaiveProxy 入站寫入 $_f 失敗"
      OPT_NAIVE=off; return 0
    fi
  done
  green "NaiveProxy 入站已寫入配置：端口 $OPT_NAIVE_PORT，域名 $OPT_NAIVE_DOMAIN（密碼只存 $_cred）"
}
opt_naive_write_guards(){
  # ensure-naive guard + FlClash subscription generator, with systemd
  # path units. Only called when naive is on. Alpine (no systemd):
  # scripts are written, units skipped with a note.
  local _bin _units; _bin=$(opt_bin_dir); _units=$(opt_systemd_dir)
  mkdir -p "$_bin" "$_units"
  cat > "$_bin/ensure-naive.py" <<'PYEOF'
#!/usr/bin/env python3
# sb-opt: restore the naive inbound (+ IPv6 reject + DNS ipv4_only)
# if a config regeneration wiped it. Reads credentials from the cred
# file only; never prints the password. Checks before replacing.
import json, os, subprocess, sys
SBOX = os.environ.get("SB_OPT_SBOX_DIR", "/etc/s-box")
CRED = os.environ.get("SB_OPT_NAIVE_CRED", "/root/naive-cred.txt")
CERT = os.environ.get("SB_OPT_CERT_DIR", "/root/ygkkkca")
cfg_path = os.path.join(SBOX, "sb.json")
try:
    cred = dict(l.rstrip("\n").split("=", 1) for l in open(CRED) if "=" in l)
    cfg = json.load(open(cfg_path))
except Exception:
    sys.exit(0)
changed = False
if not any(i.get("type") == "naive" for i in cfg.get("inbounds", [])):
    cfg.setdefault("inbounds", []).append({
        "type": "naive", "tag": "naive-sb", "listen": "::",
        "listen_port": int(cred["port"]),
        "users": [{"username": cred["username"], "password": cred["password"]}],
        "tls": {"enabled": True, "server_name": cred["domain"],
                "certificate_path": CERT + "/cert.crt",
                "key_path": CERT + "/private.key"}})
    changed = True
rules = cfg.setdefault("route", {}).setdefault("rules", [])
if not any(r.get("ip_version") == 6 for r in rules):
    rules.insert(0, {"ip_version": 6, "action": "reject"})
    changed = True
if cfg.get("dns", {}).get("strategy") != "ipv4_only":
    cfg.setdefault("dns", {})["strategy"] = "ipv4_only"
    changed = True
if not changed:
    sys.exit(0)
tmp = cfg_path + ".tmp-ensure-naive"
with open(tmp, "w") as fh:
    json.dump(cfg, fh, indent=2)
    fh.write("\n")
bin_path = os.path.join(SBOX, "sing-box")
if subprocess.run([bin_path, "check", "-c", tmp]).returncode != 0:
    os.unlink(tmp)
    sys.exit(1)
os.replace(tmp, cfg_path)
if os.environ.get("SB_OPT_NO_RESTART") != "1":
    subprocess.run(["systemctl", "restart", "sing-box"])
PYEOF
  cat > "$_bin/gen-flclash-sub.py" <<'PYEOF'
#!/usr/bin/env python3
# sb-opt: build the FlClash-only subscription (6in1-flclash.yaml) =
# main clmi.yaml + naive node in the manual select group. The main
# subscription must never contain a naive node: mihomo clients
# (CMFA / Clash Verge) fail the whole profile on the unknown type.
import os, socket, sys
SBOX = os.environ.get("SB_OPT_SBOX_DIR", "/etc/s-box")
CRED = os.environ.get("SB_OPT_NAIVE_CRED", "/root/naive-cred.txt")
src = os.path.join(SBOX, "clmi.yaml")
dst = os.path.join(SBOX, "6in1-flclash.yaml")
try:
    cred = dict(l.rstrip("\n").split("=", 1) for l in open(CRED) if "=" in l)
    text = open(src).read()
except Exception:
    sys.exit(0)
if "type: naive" in text:
    sys.stderr.write("clmi.yaml already contains a naive node; refusing\n")
    sys.exit(1)
host = socket.gethostname()
name = "naive-" + host
node = ("- name: %s\n  type: naive\n  server: %s\n  port: %s\n"
        "  username: %s\n  password: %s\n  sni: %s\n  tls: true\n"
        "  udp: false\n" % (name, cred["domain"], cred["port"],
                            cred["username"], cred["password"], cred["domain"]))
if "\nproxy-groups:" not in text:
    sys.exit(1)
text = text.replace("\nproxy-groups:", "\n" + node + "\nproxy-groups:", 1)
lines = text.split("\n")
out, in_select, inserted = [], False, False
for line in lines:
    out.append(line)
    if line.startswith("- name:") and "选择代理节点" in line:
        in_select = True
    elif in_select and not inserted and line.strip() == "- DIRECT":
        out.append("    - " + name)
        inserted = True
    elif in_select and line.startswith("rules:"):
        in_select = False
if not inserted:
    sys.exit(1)
tmp = dst + ".tmp-gen"
with open(tmp, "w") as fh:
    fh.write("\n".join(out))
os.replace(tmp, dst)
PYEOF
  chmod +x "$_bin/ensure-naive.py" "$_bin/gen-flclash-sub.py"
  if command -v apk >/dev/null 2>&1 || ! command -v systemctl >/dev/null 2>&1; then
    yellow "無 systemd，ensure-naive/FlClash 訂閱守護腳本已寫入 $_bin，path 單元跳過（Alpine 需自行掛 inotify/cron）"
    return 0
  fi
  cat > "$_units/ensure-naive.service" <<EOF_UNIT
[Unit]
Description=sb-opt ensure NaiveProxy inbound survives regeneration
After=network.target
[Service]
Type=oneshot
ExecStart=/usr/bin/python3 $_bin/ensure-naive.py
[Install]
WantedBy=multi-user.target
EOF_UNIT
  cat > "$_units/ensure-naive.path" <<EOF_UNIT
[Unit]
Description=sb-opt watch sb.json for naive wipe
[Path]
PathChanged=$(opt_sbox_dir)/sb.json
Unit=ensure-naive.service
[Install]
WantedBy=multi-user.target
EOF_UNIT
  cat > "$_units/gen-flclash-sub.service" <<EOF_UNIT
[Unit]
Description=sb-opt regenerate FlClash-only subscription
[Service]
Type=oneshot
ExecStart=/usr/bin/python3 $_bin/gen-flclash-sub.py
[Install]
WantedBy=multi-user.target
EOF_UNIT
  cat > "$_units/gen-flclash-sub.path" <<EOF_UNIT
[Unit]
Description=sb-opt watch clmi.yaml for FlClash subscription regen
[Path]
PathChanged=$(opt_sbox_dir)/clmi.yaml
Unit=gen-flclash-sub.service
[Install]
WantedBy=multi-user.target
EOF_UNIT
  systemctl daemon-reload >/dev/null 2>&1
  systemctl enable --now ensure-naive.path gen-flclash-sub.path >/dev/null 2>&1
  systemctl enable ensure-naive.service >/dev/null 2>&1
  python3 "$_bin/gen-flclash-sub.py" && \
    green "FlClash 專用訂閱已生成：$(opt_sbox_dir)/6in1-flclash.yaml（主訂閱不含 naive）"
  green "ensure-naive 守護已啟用（開機＋監聽 sb.json 自動恢復）"
}
opt_naive_nginx(){
  # Add the 6in1-flclash.yaml location to the existing HTTPS
  # subscription vhost (same token path). No vhost -> note only.
  local _conf="" _token=""
  _conf=$(ls "${SB_OPT_NGINX_CONF_DIR:-/etc/nginx/conf.d}"/*-sub.conf 2>/dev/null | head -n1)
  _token=$(cat "$(opt_sbox_dir)/subtoken.log" 2>/dev/null)
  if [[ -z "$_conf" || -z "$_token" ]]; then
    yellow "未找到 HTTPS 訂閱 vhost/token，FlClash 訂閱未掛 nginx（先完成 HTTPS 訂閱後重跑）"
    return 0
  fi
  if grep -q "6in1-flclash.yaml" "$_conf"; then return 0; fi
  cp -a "$_conf" "$_conf.bak-sbopt"
  python3 - "$_conf" "$_token" "$(opt_sbox_dir)" <<'PYEOF'
import sys
conf, token, sbox = sys.argv[1], sys.argv[2], sys.argv[3]
text = open(conf).read()
loc = ("    location /%s/6in1-flclash.yaml {\n"
       "        alias %s/6in1-flclash.yaml;\n"
       "        add_header Cache-Control \"no-store\";\n"
       "    }\n" % (token, sbox))
assert "    location / {" in text
open(conf, "w").write(text.replace("    location / {", loc + "    location / {", 1))
PYEOF
  if nginx -t >/dev/null 2>&1; then
    systemctl restart nginx 2>/dev/null || nginx -s reload 2>/dev/null || true
    green "FlClash 訂閱已掛到 HTTPS vhost（同 token 路徑，文件名 6in1-flclash.yaml）"
  else
    yellow "nginx 配置檢查失敗，已恢復備份，FlClash 訂閱未掛載"
    cp -a "$_conf.bak-sbopt" "$_conf"
  fi
}
opt_naive_post_setup(){
  [[ "${OPT_NAIVE:-off}" = "on" ]] || return 0
  opt_naive_write_guards
  opt_naive_nginx
}
opt_hy2_guard_setup(){
  # fix-hy2-rate guard: watch clmi.yaml, write the sb.json Hy2
  # up/down back into the subscription after a refresh wipes them.
  if [[ "${SB_OPT_HY2_GUARD:-on}" = "off" || "${HY2_RATE_OMIT:-0}" = "1" ]]; then
    blue "Hy2 速率守護：跳過"
    return 0
  fi
  local _bin _units; _bin=$(opt_bin_dir); _units=$(opt_systemd_dir)
  mkdir -p "$_bin" "$_units"
  cat > "$_bin/fix-hy2-rate.py" <<'PYEOF'
#!/usr/bin/env python3
# sb-opt: keep clmi.yaml Hy2 up/down equal to sb.json up_mbps/down_mbps.
import json, os, re, sys
SBOX = os.environ.get("SB_OPT_SBOX_DIR", "/etc/s-box")
try:
    cfg = json.load(open(os.path.join(SBOX, "sb.json")))
    hy = [i for i in cfg.get("inbounds", []) if i.get("type") == "hysteria2"][0]
    up, down = hy["up_mbps"], hy["down_mbps"]
    path = os.path.join(SBOX, "clmi.yaml")
    text = open(path).read()
except Exception:
    sys.exit(0)
new = re.sub(r'(?m)^(\s*up: )"\d+ Mbps"', r'\g<1>"%d Mbps"' % up, text, count=1)
new = re.sub(r'(?m)^(\s*down: )"\d+ Mbps"', r'\g<1>"%d Mbps"' % down, new, count=1)
if new == text:
    if 'up: "' in text:
        sys.exit(0)
    # Lines were wiped entirely: re-add after the hy2 fast-open line.
    new = re.sub(r'(?m)^(\s*fast-open: true)$',
                 r'\1\n  up: "%d Mbps"\n  down: "%d Mbps"' % (up, down),
                 text, count=1)
    if new == text:
        sys.exit(0)
tmp = path + ".tmp-hy2rate"
with open(tmp, "w") as fh:
    fh.write(new)
os.replace(tmp, path)
PYEOF
  chmod +x "$_bin/fix-hy2-rate.py"
  if command -v apk >/dev/null 2>&1 || ! command -v systemctl >/dev/null 2>&1; then
    yellow "無 systemd，Hy2 速率守護腳本已寫入 $_bin，path 單元跳過"
    return 0
  fi
  cat > "$_units/fix-hy2-rate.service" <<EOF_UNIT
[Unit]
Description=sb-opt restore Hy2 up/down in clmi.yaml
[Service]
Type=oneshot
ExecStart=/usr/bin/python3 $_bin/fix-hy2-rate.py
[Install]
WantedBy=multi-user.target
EOF_UNIT
  cat > "$_units/fix-hy2-rate.path" <<EOF_UNIT
[Unit]
Description=sb-opt watch clmi.yaml for Hy2 rate wipe
[Path]
PathChanged=$(opt_sbox_dir)/clmi.yaml
Unit=fix-hy2-rate.service
[Install]
WantedBy=multi-user.target
EOF_UNIT
  systemctl daemon-reload >/dev/null 2>&1
  systemctl enable --now fix-hy2-rate.path >/dev/null 2>&1
  green "Hy2 速率守護已啟用（監聽 clmi.yaml 自動寫回）"
}
opt_hardening_setup(){
  # unattended security upgrades (04:00 local auto-reboot) +
  # journald 200M cap. Default ON, SB_OPT_HARDENING=off skips.
  # Debian/Ubuntu only; other distros get a note, never a failure.
  if [[ "${SB_OPT_HARDENING:-on}" = "off" ]]; then
    blue "安全更新/journald 上限：跳過 (SB_OPT_HARDENING=off)"
    return 0
  fi
  if command -v apk >/dev/null 2>&1 || [[ "$release" = "Centos" ]]; then
    yellow "非 Debian/Ubuntu，安全自動更新與 journald 上限跳過（請用系統自帶機制）"
    return 0
  fi
  local _apt="${SB_OPT_APT_CONF_DIR:-/etc/apt/apt.conf.d}"
  local _jd="${SB_OPT_JOURNALD_DIR:-/etc/systemd/journald.conf.d}"
  if ! command -v unattended-upgrade >/dev/null 2>&1; then
    apt-get update -qq >/dev/null 2>&1
    DEBIAN_FRONTEND=noninteractive apt-get install -y -qq unattended-upgrades >/dev/null 2>&1 || \
      yellow "unattended-upgrades 安裝失敗，安全自動更新未開啟"
  fi
  mkdir -p "$_apt" "$_jd"
  cat > "$_apt/20auto-upgrades" <<'EOF_APT'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
EOF_APT
  cat > "$_apt/52sb-opt-unattended" <<'EOF_APT'
Unattended-Upgrade::Automatic-Reboot "true";
Unattended-Upgrade::Automatic-Reboot-Time "04:00";
Unattended-Upgrade::Remove-Unused-Kernel-Packages "true";
EOF_APT
  cat > "$_jd/99-sb-opt.conf" <<'EOF_JD'
[Journal]
SystemMaxUse=200M
EOF_JD
  systemctl restart systemd-journald >/dev/null 2>&1 || true
  green "安全自動更新已開啟（本地 04:00 自動重啟），journald 上限 200M"
}
opt_show_subscriptions(){
  # Sam 2027-01-01: install ends showing exactly three addresses:
  # Clash/Mihomo HTTPS, Sing-box local-IP, aggregate local-IP.
  local _token _domain _port="${SB_OPT_HTTPS_PORT:-10443}" _subport _ip
  _token=$(cat /etc/s-box/subtoken.log 2>/dev/null)
  _subport=$(cat /etc/s-box/subport.log 2>/dev/null)
  _ip=$(cat /etc/s-box/server_ip.log 2>/dev/null)
  _domain=$(openssl x509 -in /root/ygkkkca/cert.crt -noout -subject 2>/dev/null | sed -n 's/.*CN *= *//p' | cut -d, -f1 | tr -d ' ' | head -n1)
  red "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
  green "安裝完成，訂閱地址如下（帶 token，勿外發）："
  if [[ -n "$_token" && -n "$_domain" ]]; then
    echo "Clash/Mihomo HTTPS订阅地址：https://$_domain:$_port/$_token/clmi.yaml"
    [[ -f /etc/s-box/6in1-flclash.yaml ]] && echo "FlClash订阅地址（含NaiveProxy）：https://$_domain:$_port/$_token/6in1-flclash.yaml"
  else
    yellow "Clash/Mihomo HTTPS订阅地址：未就緒（缺 token 或域名證書，先用菜單 3→8 設置本地訂閱）"
  fi
  if [[ -n "$_token" && -n "$_subport" && -n "$_ip" ]]; then
    echo "Sing-box本地IP订阅地址：http://$_ip:$_subport/$_token/sbox.json"
    echo "聚合协议本地IP订阅地址：http://$_ip:$_subport/$_token/jhsub.txt"
  else
    yellow "本地IP訂閱未就緒（菜單 3→8 設置後顯示 Sing-box / 聚合協議地址）"
  fi
  red "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
}
opt_acme_verify(){
  # The cert itself is issued by the acme-yg script (already
  # -k ec-384 --server letsencrypt upstream). v1.7 locks acme.sh's
  # default CA to Let's Encrypt when present and verifies the
  # installed cert really is EC P-384 from Let's Encrypt, warning
  # loudly otherwise (acme.sh defaults to ZeroSSL: the fleet trap).
  if [[ -x "$HOME/.acme.sh/acme.sh" ]]; then
    "$HOME/.acme.sh/acme.sh" --set-default-ca --server letsencrypt >/dev/null 2>&1 || true
  fi
  local _crt="$(opt_cert_dir)/cert.crt"
  [[ -f "$_crt" ]] || return 0
  local _txt; _txt=$(openssl x509 -in "$_crt" -noout -text 2>/dev/null)
  if echo "$_txt" | grep -qE "NIST CURVE: P-384|ASN1 OID: secp384r1" && echo "$_txt" | grep -qi "issuer.*let.s encrypt"; then
    green "證書驗證通過：EC-384 + Let's Encrypt"
  else
    yellow "證書不是 EC-384/Let's Encrypt（可能是 ZeroSSL 或 RSA/P-256），建議用菜單 12 以 ec-384 + letsencrypt 重簽"
  fi
}
opt_ssh_keyonly_setup(){
  # Optional, ask first, default NO. Only disables password login
  # after verifying a usable authorized_keys exists and sshd accepts
  # the new config; any failure removes the drop-in and reloads.
  local _want=""
  if [[ -n "${SB_OPT_SSH_KEYONLY:-}" ]]; then
    opt_onoff_env SB_OPT_SSH_KEYONLY "$SB_OPT_SSH_KEYONLY"; _want="$OPT_ONOFF"
  else
    echo
    yellow "SSH 密鑰-only (默認不關)：關閉密碼登錄，只認密鑰。開啟前必須已用密鑰成功登錄過本機，否則會把自己鎖在外面"
    local _in=""
    readp "關閉 SSH 密碼登錄？回車=不關，輸入 on=關閉：" _in
    if [[ "$_in" = "on" ]]; then _want=on; else _want=off; fi
  fi
  if [[ "$_want" != "on" ]]; then blue "SSH 密碼登錄：保持現狀"; return 0; fi
  local _ak="${SB_OPT_AUTHORIZED_KEYS:-/root/.ssh/authorized_keys}"
  if [[ ! -s "$_ak" ]] || ! grep -qE '^(ssh-|ecdsa-|sk-)' "$_ak"; then
    red "未在 $_ak 找到可用公鑰，拒絕關閉密碼登錄（先裝好密鑰並實測登錄）"
    return 0
  fi
  if ! grep -qE '^[[:space:]]*Include[[:space:]]+/etc/ssh/sshd_config\.d/' "${SB_OPT_SSHD_CONFIG:-/etc/ssh/sshd_config}" 2>/dev/null; then
    yellow "sshd_config 未 Include sshd_config.d，跳過密鑰-only（避免寫了不生效）"
    return 0
  fi
  local _dir="${SB_OPT_SSHD_CONF_DIR:-/etc/ssh/sshd_config.d}"
  mkdir -p "$_dir"
  cat > "$_dir/00-keyonly.conf" <<'EOF_SSHD'
PubkeyAuthentication yes
PasswordAuthentication no
KbdInteractiveAuthentication no
EOF_SSHD
  if ! sshd -t 2>/dev/null; then
    red "sshd 配置檢查失敗，已撤銷密鑰-only"
    rm -f "$_dir/00-keyonly.conf"
    return 0
  fi
  local _eff; _eff=$(sshd -T 2>/dev/null | awk '$1=="passwordauthentication"{print $2}')
  if [[ "$_eff" != "no" ]]; then
    red "sshd 有效設定 passwordauthentication=$_eff（被其他 drop-in 蓋過），已撤銷密鑰-only"
    rm -f "$_dir/00-keyonly.conf"
    return 0
  fi
  systemctl reload ssh 2>/dev/null || systemctl reload sshd 2>/dev/null || \
    service ssh reload 2>/dev/null || true
  green "SSH 密鑰-only 已開啟（00-keyonly.conf）。保持當前會話別關，先開新窗口實測密鑰登錄成功再退出"
}
opt_bbr_cc_detect(){
  # Echoes skyline_cc when a vendor speeder guard owns congestion
  # control (forcing BBR would just fight it), else bbr.
  local _toml="${SB_OPT_SKYLINE_TOML:-/etc/skyline-speeder/speeder.toml}"
  local _cur="${SB_OPT_CURRENT_CC:-$(sysctl -n net.ipv4.tcp_congestion_control 2>/dev/null)}"
  if [[ -f "$_toml" ]] || pgrep -x skyline-speederd >/dev/null 2>&1 || [[ "$_cur" = "skyline_cc" ]]; then
    echo "skyline_cc"
  else
    echo "bbr"
  fi
}
opt_cl_groups(){
  # $*=extra node names (argo variants). SB_OPT_SUB_GROUPS:
  # select (default: manual select only), auto (+url-test),
  # full (+load-balance too, the old layout). Default generates
  # neither load-balance nor auto-select: load-balance round-robins
  # onto slow nodes and was hand-deleted on the fleet.
  local _mode="${SB_OPT_SUB_GROUPS:-select}" _n
  case "$_mode" in select|auto|full) ;; *)
    yellow "SB_OPT_SUB_GROUPS=$_mode 無效 (select|auto|full)，按 select" >&2
    _mode=select;;
  esac
  local _nodes="vless-reality-vision-$hostname vmess-ws-$hostname hysteria2-$hostname tuic5-$hostname"
  [[ "${sbnh:-}" != "1.10" ]] && _nodes="$_nodes anytls-$hostname"
  for _n in "$@"; do _nodes="$_nodes $_n"; done
  echo "proxy-groups:"
  if [[ "$_mode" = "full" ]]; then
    echo "- name: 负载均衡"
    echo "  type: load-balance"
    echo "  url: https://www.gstatic.com/generate_204"
    echo "  interval: 300"
    echo "  strategy: round-robin"
    echo "  proxies:"
    for _n in $_nodes; do echo "    - $_n"; done
    echo
  fi
  if [[ "$_mode" = "auto" || "$_mode" = "full" ]]; then
    echo "- name: 自动选择"
    echo "  type: url-test"
    echo "  url: https://www.gstatic.com/generate_204"
    echo "  interval: 300"
    echo "  tolerance: 50"
    echo "  proxies:"
    for _n in $_nodes; do echo "    - $_n"; done
    echo
  fi
  echo "- name: 🌍选择代理节点"
  echo "  type: select"
  echo "  proxies:"
  [[ "$_mode" = "full" ]] && echo "    - 负载均衡"
  [[ "$_mode" = "auto" || "$_mode" = "full" ]] && echo "    - 自动选择"
  echo "    - DIRECT"
  for _n in $_nodes; do echo "    - $_n"; done
}
opt_fakeip_filter_extra(){
  # Own node domain must bypass fake-ip, else clients resolve the
  # node itself to a fake address. Only when a real domain cert is
  # in use (tlsyn=true); the self-signed bing placeholder is skipped.
  local _d=""
  if [[ "${tlsyn:-}" = "true" ]]; then
    _d=$(opt_reality_self_domain)
  fi
  if [[ -n "$_d" ]]; then
    echo "    - \"+.$_d\""
  fi
}
# --- sb-opt v1.7 fleet hardening + NaiveProxy helpers (end) ---------------

# --- sb-opt helpers ---------------------------------------------------------
opt_hy_bw(){
  # Silent, up and down separately. Priority: SB_OPT_HY2_RATE (both, for
  # clmi.yaml; 0 omits the client lines), HY_UP_MBPS / HY_DOWN_MBPS env,
  # legacy HY_MBPS for both, preserve existing sb.json, preserve existing
  # clmi.yaml, else 100. Sets hy2_up_line / hy2_down_line for clall().
  HY2_RATE_OMIT=0
  if [[ "$SB_OPT_HY2_RATE" =~ ^[0-9]+$ ]]; then
    if [[ "$SB_OPT_HY2_RATE" = "0" ]]; then
      HY2_RATE_OMIT=1
    else
      HY_UP_MBPS="$SB_OPT_HY2_RATE"
      HY_DOWN_MBPS="$SB_OPT_HY2_RATE"
    fi
  fi
  if [[ -n "$HY_MBPS" && "$HY_MBPS" =~ ^[0-9]+$ ]]; then
    HY_UP_MBPS="${HY_UP_MBPS:-$HY_MBPS}"
    HY_DOWN_MBPS="${HY_DOWN_MBPS:-$HY_MBPS}"
  fi
  local _up="" _down=""
  if [[ -f /etc/s-box/sb.json ]]; then
    _up=$(sed 's://.*::g' /etc/s-box/sb.json 2>/dev/null | jq -r '.inbounds[] | select(.type=="hysteria2") | .up_mbps // empty' 2>/dev/null | head -n1)
    _down=$(sed 's://.*::g' /etc/s-box/sb.json 2>/dev/null | jq -r '.inbounds[] | select(.type=="hysteria2") | .down_mbps // empty' 2>/dev/null | head -n1)
  fi
  if [[ ! "$HY_UP_MBPS" =~ ^[0-9]+$ && ! "$_up" =~ ^[0-9]+$ && -f /etc/s-box/clmi.yaml ]]; then
    _up=$(grep -E '^[[:space:]]*up: "[0-9]+ Mbps"' /etc/s-box/clmi.yaml 2>/dev/null | head -n1 | grep -oE '[0-9]+' | head -n1)
  fi
  if [[ ! "$HY_DOWN_MBPS" =~ ^[0-9]+$ && ! "$_down" =~ ^[0-9]+$ && -f /etc/s-box/clmi.yaml ]]; then
    _down=$(grep -E '^[[:space:]]*down: "[0-9]+ Mbps"' /etc/s-box/clmi.yaml 2>/dev/null | head -n1 | grep -oE '[0-9]+' | head -n1)
  fi
  if [[ ! "$HY_UP_MBPS" =~ ^[0-9]+$ ]]; then
    if [[ "$_up" =~ ^[0-9]+$ ]]; then HY_UP_MBPS="$_up"; else HY_UP_MBPS=100; fi
  fi
  if [[ ! "$HY_DOWN_MBPS" =~ ^[0-9]+$ ]]; then
    if [[ "$_down" =~ ^[0-9]+$ ]]; then HY_DOWN_MBPS="$_down"; else HY_DOWN_MBPS=100; fi
  fi
  if [[ "$HY2_RATE_OMIT" = "1" ]]; then
    hy2_up_line=""
    hy2_down_line=""
  else
    hy2_up_line="  up: \"${HY_UP_MBPS} Mbps\"
"
    hy2_down_line="  down: \"${HY_DOWN_MBPS} Mbps\"
"
  fi
}
opt_hy_bw_prompt(){
  opt_hy_bw
  if [[ "$SB_OPT_HY2_RATE" =~ ^[0-9]+$ ]]; then
    if [[ "$HY2_RATE_OMIT" = "1" ]]; then
      green "SB_OPT_HY2_RATE=0：clmi.yaml 不写 Hy2 up/down"
    else
      green "Hysteria2 上下行 ${SB_OPT_HY2_RATE} Mbps (SB_OPT_HY2_RATE)"
    fi
    return
  fi
  local _in=""
  echo
  yellow "Hysteria2 速率按实测天花板的 70% 填 (写满会在丢包时自伤)；填 0 表示订阅不写 up/down"
  readp "Hysteria2 上行带宽 Mbps (回车默认 $HY_UP_MBPS)：" _in
  if [[ "$_in" = "0" ]]; then HY2_RATE_OMIT=1; elif [[ "$_in" =~ ^[0-9]+$ ]]; then HY_UP_MBPS="$_in"; fi
  _in=""
  readp "Hysteria2 下行带宽 Mbps (回车默认 $HY_DOWN_MBPS)：" _in
  if [[ "$_in" = "0" ]]; then HY2_RATE_OMIT=1; elif [[ "$_in" =~ ^[0-9]+$ ]]; then HY_DOWN_MBPS="$_in"; fi
  if [[ "$HY2_RATE_OMIT" = "1" ]]; then
    hy2_up_line=""
    hy2_down_line=""
    green "clmi.yaml 不写 Hy2 up/down (服务端 up_mbps/down_mbps 保持 ${HY_UP_MBPS}/${HY_DOWN_MBPS})"
  else
    hy2_up_line="  up: \"${HY_UP_MBPS} Mbps\"
"
    hy2_down_line="  down: \"${HY_DOWN_MBPS} Mbps\"
"
    green "Hysteria2 上行 ${HY_UP_MBPS} Mbps，下行 ${HY_DOWN_MBPS} Mbps"
  fi
}
opt_apply_sysctl(){
  # Kernel tuning from the per-box optimisation. Detects skyline-speederd
  # (Tokyo 82 box) and keeps skyline_cc instead of forcing BBR -- its guard
  # reverts bbr -> skyline_cc every ~5s, so forcing BBR only fights it.
  local _cc; _cc=$(opt_bbr_cc_detect)
  if [[ "$_cc" = "skyline_cc" ]]; then
    yellow "检测到厂商 skyline 加速守護，拥塞控制保持 skyline_cc，不强制 BBR"
  fi
  mkdir -p /etc/modules-load.d
  if [[ "$_cc" = "bbr" ]]; then
    echo "bbr" > /etc/modules-load.d/bbr.conf
    modprobe tcp_bbr 2>/dev/null || true
  fi
  cat > /etc/sysctl.d/99-singbox-speed.conf <<EOF_SYSCTL
# sb-opt: BBR/fq (or skyline_cc on speeder boxes), 16MB buffers, TFO=3
net.core.rmem_max = 16777216
net.core.wmem_max = 16777216
net.ipv4.tcp_rmem = 4096 87380 16777216
net.ipv4.tcp_wmem = 4096 87380 16777216
net.ipv4.tcp_mem = 32768 65536 131072
net.core.netdev_max_backlog = 8192
net.core.somaxconn = 8192
net.ipv4.tcp_fastopen = 3
net.ipv4.tcp_slow_start_after_idle = 0
net.ipv4.tcp_mtu_probing = 1
net.core.default_qdisc = fq
net.ipv4.tcp_congestion_control = $_cc
EOF_SYSCTL
  sysctl --system >/dev/null 2>&1 || sysctl -p /etc/sysctl.d/99-singbox-speed.conf >/dev/null 2>&1
  green "已写入 /etc/sysctl.d/99-singbox-speed.conf (拥塞控制: $_cc, tcp_fastopen=3, 缓冲 16MB)"
}
opt_backup_configs(){
  local _d="/root/sb-opt-backup-$(date +%Y%m%d-%H%M%S)"
  mkdir -p "$_d"
  cp -a /etc/s-box/sb.json /etc/s-box/sb10.json /etc/s-box/sb11.json /etc/s-box/clmi.yaml /etc/s-box/sbox.json "$_d/" 2>/dev/null || true
  echo "$_d"
}
opt_https_sub(){
  # Silent, non-interactive: detect the nginx HTTPS subscription (fleet
  # standard: nginx on 10443, cert /root/ygkkkca/cert.crt, same token path
  # as the HTTP busybox subscription). Sets HTTPS_SUB_OK=1 and
  # HTTPS_SUB_DOMAIN / HTTPS_SUB_PORT when found, else HTTPS_SUB_OK=0.
  # Domain order: SB_OPT_HTTPS_DOMAIN env -> nginx server_name ->
  # cert CN -> first domain server in clmi.yaml.
  # Port: SB_OPT_HTTPS_PORT env, default 10443.
  HTTPS_SUB_OK=0; HTTPS_SUB_DOMAIN=""; HTTPS_SUB_PORT="${SB_OPT_HTTPS_PORT:-10443}"
  local _d=""
  if [[ -n "$SB_OPT_HTTPS_DOMAIN" ]]; then _d="$SB_OPT_HTTPS_DOMAIN"; fi
  if [[ -z "$_d" ]]; then
    _d=$(grep -h "server_name" /etc/nginx/conf.d/*-sub.conf 2>/dev/null | awk '{print $2}' | tr -d ';' | grep -v '^_$' | head -n1)
  fi
  if [[ -z "$_d" && -f /root/ygkkkca/cert.crt ]]; then
    _d=$(openssl x509 -in /root/ygkkkca/cert.crt -noout -subject 2>/dev/null | sed -n 's/.*CN *= *//p' | cut -d, -f1 | tr -d ' ' | head -n1)
  fi
  if [[ -z "$_d" && -f /etc/s-box/clmi.yaml ]]; then
    _d=$(grep -E '^[[:space:]]*server: ' /etc/s-box/clmi.yaml 2>/dev/null | awk '{print $2}' | grep -E '\.' | grep -vE '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$' | head -n1)
  fi
  if [[ -n "$_d" && -f /root/ygkkkca/cert.crt ]]; then
    if ls /etc/nginx/conf.d/*-sub.conf >/dev/null 2>&1 || ss -tln 2>/dev/null | grep -q ":${HTTPS_SUB_PORT} "; then
      HTTPS_SUB_DOMAIN="$_d"; HTTPS_SUB_OK=1
    fi
  fi
}
opt_https_sub_sync(){
  # After ipsub() changes the subscription token, sync the nginx HTTPS
  # vhost to the new token so the printed HTTPS link does not 404.
  # Silent no-op when there is no nginx sub vhost, no token change,
  # or the vhost token cannot be found. Never breaks the ipsub flow.
  local _conf="" _old="" _new=""
  _conf=$(ls /etc/nginx/conf.d/*-sub.conf 2>/dev/null | head -n1)
  [[ -z "$_conf" ]] && return 0
  _new=$(cat /etc/s-box/subtoken.log 2>/dev/null)
  [[ -z "$_new" ]] && return 0
  _old=$(sed -n 's|^[[:space:]]*location[[:space:]]*/\([^/[:space:]]*\)/clmi\.yaml.*|\1|p' "$_conf" | head -n1)
  if [[ -z "$_old" ]]; then
    _old=$(grep -oE '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}' "$_conf" | head -n1)
  fi
  [[ -z "$_old" || "$_old" = "$_new" ]] && return 0
  cp -a "$_conf" "$_conf.bak-sbopt" 2>/dev/null
  if command -v python3 >/dev/null 2>&1; then
    python3 - "$_conf" "$_old" "$_new" <<'PYEOF'
import sys
conf, old, new = sys.argv[1], sys.argv[2], sys.argv[3]
t = open(conf).read()
assert old in t, "old token not in nginx conf"
open(conf, "w").write(t.replace(old, new))
PYEOF
  else
    sed -i "s|$_old|$_new|g" "$_conf"
  fi
  if nginx -t >/dev/null 2>&1; then
    systemctl reload nginx 2>/dev/null || nginx -s reload 2>/dev/null || true
    green "HTTPS订阅已同步到新路径，nginx 已重载"
  else
    yellow "nginx 配置检查失败，已恢复备份，请手动检查 $_conf"
    cp -a "$_conf.bak-sbopt" "$_conf" 2>/dev/null
  fi
}

opt_https_sub_setup(){
  # Install nginx + the HTTPS subscription vhost (fleet standard: 10443,
  # cert /root/ygkkkca/cert.crt, same token as the HTTP subscription).
  # Called from ipsub() (token guaranteed) and from the install flow
  # (no-op when cert/token are not there yet). Never fails the caller:
  # a missing cert/token or a failed nginx install only prints a note.
  # After writing the vhost, nginx is RESTARTED (not just enabled):
  # apt already starts nginx once with the default config, so a plain
  # enable would leave the new vhost unloaded and 10443 unlistened.
  local _token="" _domain="" _port="" _conf="" _label="" _old=""
  _token=$(cat /etc/s-box/subtoken.log 2>/dev/null)
  if [[ -z "$_token" ]]; then yellow "未设置订阅 token，跳过 nginx HTTPS 订阅安装（先用 3→8 设置本地订阅）"; return 0; fi
  if [[ ! -f /root/ygkkkca/cert.crt || ! -f /root/ygkkkca/private.key ]]; then yellow "未找到 /root/ygkkkca 域名证书，跳过 nginx HTTPS 订阅安装（先用 12 申请证书）"; return 0; fi
  opt_https_sub
  if [[ "$HTTPS_SUB_OK" = "1" ]]; then
    _domain="$HTTPS_SUB_DOMAIN"; _port="$HTTPS_SUB_PORT"
  else
    _domain=$(openssl x509 -in /root/ygkkkca/cert.crt -noout -subject 2>/dev/null | sed -n 's/.*CN *= *//p' | cut -d, -f1 | tr -d ' ' | head -n1)
    _port="${SB_OPT_HTTPS_PORT:-10443}"
    if [[ -z "$_domain" ]]; then
      _domain=$(grep -E '^[[:space:]]*server: ' /etc/s-box/clmi.yaml 2>/dev/null | awk '{print $2}' | grep -E '\.' | grep -vE '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$' | head -n1)
    fi
  fi
  if [[ -z "$_domain" ]]; then yellow "拿不到订阅域名，跳过 nginx HTTPS 订阅安装"; return 0; fi
  _label="${_domain%%.*}"
  _conf="/etc/nginx/conf.d/${_label}-sub.conf"
  if ! command -v nginx >/dev/null 2>&1; then
    green "正在安装 nginx（HTTPS 订阅用）……"
    if command -v apk >/dev/null 2>&1; then
      apk add --no-cache nginx >/dev/null 2>&1 || { yellow "nginx 安装失败，HTTPS 订阅未安装"; return 0; }
    else
      apt-get update -qq >/dev/null 2>&1
      DEBIAN_FRONTEND=noninteractive apt-get install -y -qq nginx >/dev/null 2>&1 || { yellow "nginx 安装失败，HTTPS 订阅未安装"; return 0; }
    fi
  fi
  mkdir -p /etc/nginx/conf.d
  for _old in /etc/nginx/conf.d/*-sub.conf; do
    [[ -f "$_old" && "$_old" != "$_conf" ]] && grep -q "clmi.yaml" "$_old" 2>/dev/null && rm -f "$_old"
  done
  [[ -f "$_conf" ]] && cp -a "$_conf" "$_conf.bak-sbopt" 2>/dev/null
  cat > "$_conf" <<EOF_NGINX
server {
    listen $_port ssl;
    server_name $_domain;
    ssl_certificate /root/ygkkkca/cert.crt;
    ssl_certificate_key /root/ygkkkca/private.key;
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_prefer_server_ciphers on;
    location /$_token/clmi.yaml {
        alias /etc/s-box/clmi.yaml;
        add_header Cache-Control "no-store";
    }
    location / {
        return 404;
    }
}
EOF_NGINX
  rm -f /etc/nginx/sites-enabled/default /etc/nginx/sites-available/default /etc/nginx/conf.d/default.conf
  if ! nginx -t >/dev/null 2>&1; then
    yellow "nginx 配置检查失败，已恢复备份"
    [[ -f "$_conf.bak-sbopt" ]] && cp -a "$_conf.bak-sbopt" "$_conf"
    return 0
  fi
  if command -v systemctl >/dev/null 2>&1; then
    systemctl enable nginx >/dev/null 2>&1
    systemctl restart nginx
  else
    nginx -s reload 2>/dev/null || nginx
  fi
  sleep 1
  if curl -sk -o /dev/null -w "%{http_code}" "https://$_domain:$_port/$_token/clmi.yaml" --resolve "$_domain:$_port:127.0.0.1" 2>/dev/null | grep -q "^200$"; then
    green "HTTPS订阅已安装：https://$_domain:$_port/$_token/clmi.yaml"
  else
    yellow "nginx 已启动，但本地验证 HTTPS 订阅未返回 200，请检查证书和端口 $_port（安全组也要放开 $_port）"
  fi
}
opt_fail2ban_jail_file(){
  # SB_OPT_FAIL2BAN_JAIL only overrides the path for local tests.
  echo "${SB_OPT_FAIL2BAN_JAIL:-/etc/fail2ban/jail.d/sshd.local}"
}
opt_fail2ban_valid_int(){
  # $1=value $2=min $3=max
  [[ "$1" =~ ^[0-9]+$ ]] || return 1
  (( 10#$1 >= $2 && 10#$1 <= $3 ))
}
opt_fail2ban_valid_ip(){
  local _ip="$1" _o=""
  if [[ "$_ip" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]]; then
    local IFS=.
    for _o in $_ip; do (( 10#$_o <= 255 )) || return 1; done
    return 0
  fi
  # IPv6: hex groups and colons only, must contain a colon.
  [[ "$_ip" =~ ^[0-9a-fA-F:]+$ && "$_ip" == *:* ]]
}
opt_fail2ban_ssh_port(){
  local _p=""
  _p=$(sshd -T 2>/dev/null | awk '$1=="port"{print $2; exit}')
  if opt_fail2ban_valid_int "$_p" 1 65535; then echo "$_p"; else echo 22; fi
}
opt_fail2ban_preset(){
  # Sets F2B_MAXRETRY/F2B_FINDTIME/F2B_BANTIME for a named preset.
  case "$1" in
    standard) F2B_MAXRETRY=3; F2B_FINDTIME=600; F2B_BANTIME=86400;;
    strict)   F2B_MAXRETRY=1; F2B_FINDTIME=600; F2B_BANTIME=604800;;
    lenient)  F2B_MAXRETRY=5; F2B_FINDTIME=600; F2B_BANTIME=3600;;
    *) return 1;;
  esac
}
opt_fail2ban_ask_int(){
  # $1=label $2=min $3=max $4=default; sets F2B_ASK_VALUE.
  # Empty input takes the default; 3 invalid tries fall back to it.
  local _v="" _try=0
  while (( _try < 3 )); do
    readp "$1【$2-$3】(回车默认 $4)：" _v
    [[ -z "$_v" ]] && _v="$4"
    if opt_fail2ban_valid_int "$_v" "$2" "$3"; then F2B_ASK_VALUE=$((10#$_v)); return 0; fi
    yellow "输入无效：$_v，请输入 $2-$3 之间的整数"
    _try=$((_try+1))
  done
  yellow "多次输入无效，改用默认值 $4"
  F2B_ASK_VALUE="$4"
}
opt_fail2ban_choose_params(){
  # Interactive strength choice; sets F2B_MAXRETRY/F2B_FINDTIME/F2B_BANTIME.
  local _c=""
  echo
  green "请选择 fail2ban 封锁强度（sshd）："
  green "1、标准：错 3 次封 1 天 (回车默认)"
  green "2、严格：错 1 次封 7 天（自己输错也会被封，解封要靠其他机器）"
  green "3、宽松：错 5 次封 1 小时"
  green "4、自定义参数"
  readp "请选择【1-4】：" _c
  case "${_c:-1}" in
    1) opt_fail2ban_preset standard;;
    2) opt_fail2ban_preset strict; yellow "已选严格：错 1 次封 7 天，自己输错也会被封";;
    3) opt_fail2ban_preset lenient;;
    4)
      opt_fail2ban_ask_int "maxretry 失败次数" 1 20 3;      F2B_MAXRETRY="$F2B_ASK_VALUE"
      opt_fail2ban_ask_int "findtime 统计窗口(秒)" 60 86400 600;   F2B_FINDTIME="$F2B_ASK_VALUE"
      opt_fail2ban_ask_int "bantime 封锁时长(秒)" 60 2592000 86400; F2B_BANTIME="$F2B_ASK_VALUE"
      ;;
    *) yellow "输入错误，改用标准参数（错 3 次封 1 天）"; opt_fail2ban_preset standard;;
  esac
}
opt_fail2ban_current(){
  # Print existing sshd jail params from the jail file, if any.
  local _f="" _k="" _v=""
  _f=$(opt_fail2ban_jail_file)
  if [[ -f "$_f" ]]; then
    for _k in maxretry findtime bantime port ignoreip; do
      _v=$(grep -E "^[[:space:]]*$_k[[:space:]]*=" "$_f" 2>/dev/null | head -n1 | cut -d= -f2- | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
      [[ -n "$_v" ]] && echo "  $_k = $_v"
    done
  elif command -v fail2ban-client >/dev/null 2>&1; then
    fail2ban-client get sshd maxretry 2>/dev/null | sed 's/^/  maxretry = /'
    fail2ban-client get sshd bantime 2>/dev/null | sed 's/^/  bantime = /'
  fi
}
opt_fail2ban_installed(){
  command -v fail2ban-client >/dev/null 2>&1 || [[ -f "$(opt_fail2ban_jail_file)" ]]
}
opt_fail2ban_install_pkg(){
  if command -v fail2ban-client >/dev/null 2>&1; then return 0; fi
  green "正在安装 fail2ban……"
  if command -v apk >/dev/null 2>&1; then
    apk add --no-cache fail2ban >/dev/null 2>&1
  elif [[ "$release" = "Centos" ]]; then
    if command -v dnf >/dev/null 2>&1; then dnf install -y fail2ban >/dev/null 2>&1; else yum install -y fail2ban >/dev/null 2>&1; fi
  else
    apt-get update -qq >/dev/null 2>&1
    DEBIAN_FRONTEND=noninteractive apt-get install -y -qq fail2ban >/dev/null 2>&1
  fi
  if ! command -v fail2ban-client >/dev/null 2>&1; then
    yellow "fail2ban 安装失败，已跳过（不影响 Sing-box 安装），请手动检查软件源后重试菜单 17"
    return 1
  fi
}
opt_fail2ban_write_jail(){
  # $1=maxretry $2=findtime $3=bantime $4=extra ignoreip (may be empty)
  local _f="" _dir="" _backend="systemd" _ignore="127.0.0.1/8 ::1"
  _f=$(opt_fail2ban_jail_file); _dir=$(dirname "$_f")
  mkdir -p "$_dir" || return 1
  if [[ -f "$_f" ]]; then
    cp -a "$_f" "$_f.bak-$(date +%Y%m%d-%H%M%S)" 2>/dev/null
    green "已有 sshd.local 已备份为 $_f.bak-$(date +%Y%m%d-%H%M%S)"
  fi
  if command -v apk >/dev/null 2>&1 || ! command -v systemctl >/dev/null 2>&1; then
    _backend="auto"
    yellow "无 systemd（Alpine 等），backend 改用 auto"
  fi
  [[ -n "$4" ]] && _ignore="$_ignore $4"
  cat > "$_f" <<EOF_F2B
# Managed by sb-opt.sh v1.5 (menu 17 to change). Only this file is touched.
[sshd]
enabled = true
backend = $_backend
port = $(opt_fail2ban_ssh_port)
maxretry = $1
findtime = $2
bantime = $3
ignoreip = $_ignore
EOF_F2B
}
opt_fail2ban_enable_verify(){
  if command -v systemctl >/dev/null 2>&1; then
    systemctl enable fail2ban >/dev/null 2>&1
    systemctl restart fail2ban >/dev/null 2>&1
  elif command -v rc-service >/dev/null 2>&1; then
    rc-update add fail2ban default >/dev/null 2>&1
    rc-service fail2ban restart >/dev/null 2>&1 || rc-service fail2ban start >/dev/null 2>&1
  fi
  local _try=0
  while (( _try < 3 )); do
    if fail2ban-client status sshd >/dev/null 2>&1; then
      green "fail2ban 已启用：sshd 错 $F2B_MAXRETRY 次（${F2B_FINDTIME} 秒内）封 ${F2B_BANTIME} 秒"
      return 0
    fi
    sleep 1; _try=$((_try+1))
  done
  yellow "fail2ban 配置已写入，但验证 sshd jail 失败，请排查：systemctl status fail2ban / fail2ban-client status / journalctl -u fail2ban"
  return 1
}
opt_fail2ban_apply(){
  # Install pkg, write jail with current F2B_* params, enable + verify.
  # $1 = extra ignoreip (may be empty). Returns non-zero on failure;
  # callers must not abort the sing-box install because of it.
  opt_fail2ban_install_pkg || return 1
  opt_fail2ban_write_jail "$F2B_MAXRETRY" "$F2B_FINDTIME" "$F2B_BANTIME" "$1" || { yellow "写入 sshd.local 失败，已跳过 fail2ban"; return 1; }
  opt_fail2ban_enable_verify
}
opt_fail2ban_ask_whitelist(){
  # Sets F2B_IGNORE_EXTRA to the current SSH source IP if user agrees.
  F2B_IGNORE_EXTRA=""
  local _ip="" _c=""
  _ip=$(echo "$SSH_CLIENT" | awk '{print $1}')
  [[ -z "$_ip" ]] && return 0
  if ! opt_fail2ban_valid_ip "$_ip"; then return 0; fi
  readp "是否把当前 SSH 来源 IP $_ip 加入白名单（防自己被封）？\n1、是\n2、否 (回车默认)\n请选择【1-2】：" _c
  if [[ "$_c" = "1" ]]; then F2B_IGNORE_EXTRA="$_ip"; green "已加入白名单：$_ip"; fi
}
opt_fail2ban_setup(){
  # Install-flow entry. Never fails the caller.
  # SB_OPT_FAIL2BAN=skip|standard|strict|lenient runs non-interactively.
  local _c=""
  if [[ -n "$SB_OPT_FAIL2BAN" ]]; then
    case "$SB_OPT_FAIL2BAN" in
      skip) yellow "SB_OPT_FAIL2BAN=skip，跳过 fail2ban"; return 0;;
      standard|strict|lenient)
        opt_fail2ban_preset "$SB_OPT_FAIL2BAN"
        green "SB_OPT_FAIL2BAN=$SB_OPT_FAIL2BAN，非交互安装 fail2ban（错 $F2B_MAXRETRY 次封 ${F2B_BANTIME} 秒）"
        opt_fail2ban_apply "" || true
        return 0;;
      *) yellow "SB_OPT_FAIL2BAN 值无效：$SB_OPT_FAIL2BAN（只认 skip/standard/strict/lenient），跳过 fail2ban"; return 0;;
    esac
  fi
  echo
  readp "是否安装 fail2ban（SSH 防爆破）？\n1、安装 (回车默认)\n2、跳过\n请选择【1-2】：" _c
  if [[ "$_c" = "2" ]]; then yellow "已跳过 fail2ban（之后可用菜单 17 安装）"; return 0; fi
  if [[ -n "$_c" && "$_c" != "1" ]]; then yellow "输入错误，跳过 fail2ban（之后可用菜单 17 安装）"; return 0; fi
  if opt_fail2ban_installed; then
    yellow "检测到已安装 fail2ban，现有 sshd 参数："
    opt_fail2ban_current
    readp "1、保留现有配置，跳过 (回车默认)\n2、按新参数覆盖（旧 sshd.local 会先备份）\n请选择【1-2】：" _c
    if [[ "$_c" != "2" ]]; then green "保留现有 fail2ban 配置，未做改动"; return 0; fi
  fi
  opt_fail2ban_choose_params
  opt_fail2ban_ask_whitelist
  opt_fail2ban_apply "$F2B_IGNORE_EXTRA" || true
  return 0
}
opt_fail2ban_uninstall(){
  local _f=""; _f=$(opt_fail2ban_jail_file)
  if command -v systemctl >/dev/null 2>&1; then
    systemctl disable --now fail2ban >/dev/null 2>&1
  elif command -v rc-service >/dev/null 2>&1; then
    rc-service fail2ban stop >/dev/null 2>&1; rc-update del fail2ban default >/dev/null 2>&1
  fi
  [[ -f "$_f" ]] && rm -f "$_f" && green "已删除 $_f"
  if command -v apk >/dev/null 2>&1; then
    apk del fail2ban >/dev/null 2>&1
  elif [[ "$release" = "Centos" ]]; then
    if command -v dnf >/dev/null 2>&1; then dnf remove -y fail2ban >/dev/null 2>&1; else yum remove -y fail2ban >/dev/null 2>&1; fi
  else
    DEBIAN_FRONTEND=noninteractive apt-get remove -y -qq fail2ban >/dev/null 2>&1
  fi
  green "fail2ban 已卸载（remove 不 purge：/etc/fail2ban 其余配置和 sshd.local 的 .bak 备份保留，需要时手动删）"
}
opt_fail2ban_menu(){
  local _c="" _ip=""
  while true; do
    echo
    green "fail2ban 管理【sb-opt】："
    green "1、查看状态"
    green "2、解封 IP"
    green "3、改封锁参数（未装则安装）"
    green "4、卸载 fail2ban"
    green "0、返回上层"
    readp "请选择【0-4】：" _c
    case "$_c" in
      1)
        if command -v fail2ban-client >/dev/null 2>&1; then
          fail2ban-client status sshd || yellow "sshd jail 未运行，请排查：systemctl status fail2ban"
          echo "当前参数："; opt_fail2ban_current
        else yellow "未安装 fail2ban，选 3 可安装"; fi
        ;;
      2)
        if ! command -v fail2ban-client >/dev/null 2>&1; then yellow "未安装 fail2ban"; continue; fi
        readp "输入要解封的 IP：" _ip
        if ! opt_fail2ban_valid_ip "$_ip"; then yellow "IP 格式无效：$_ip，未执行解封"; continue; fi
        if fail2ban-client set sshd unbanip "$_ip" >/dev/null 2>&1; then green "已解封 $_ip"; else yellow "解封失败（该 IP 可能不在封锁名单）：$_ip"; fi
        ;;
      3)
        if opt_fail2ban_installed; then echo "当前参数："; opt_fail2ban_current; fi
        opt_fail2ban_choose_params
        opt_fail2ban_ask_whitelist
        opt_fail2ban_apply "$F2B_IGNORE_EXTRA" || true
        ;;
      4)
        readp "确认卸载 fail2ban？\n1、是\n2、否 (回车默认)\n请选择【1-2】：" _c
        if [[ "$_c" = "1" ]]; then opt_fail2ban_uninstall; else yellow "已取消卸载"; fi
        ;;
      0|"")
        if command -v sb >/dev/null 2>&1; then sb; fi
        return 0;;
      *) yellow "输入错误,请重新选择";;
    esac
  done
}
# --- end sb-opt helpers -----------------------------------------------------

close(){
systemctl stop firewalld.service >/dev/null 2>&1
systemctl disable firewalld.service >/dev/null 2>&1
setenforce 0 >/dev/null 2>&1
ufw disable >/dev/null 2>&1
iptables -P INPUT ACCEPT >/dev/null 2>&1
iptables -P FORWARD ACCEPT >/dev/null 2>&1
iptables -P OUTPUT ACCEPT >/dev/null 2>&1
iptables-save -t nat > /etc/s-box/iptables-nat.bak 2>/dev/null || true
iptables -t mangle -F >/dev/null 2>&1
iptables -F >/dev/null 2>&1
iptables -X >/dev/null 2>&1
netfilter-persistent save >/dev/null 2>&1
if [[ -n $(apachectl -v 2>/dev/null) ]]; then
systemctl stop httpd.service >/dev/null 2>&1
systemctl disable httpd.service >/dev/null 2>&1
service apache2 stop >/dev/null 2>&1
systemctl disable apache2 >/dev/null 2>&1
fi
sleep 1
green "执行开放端口，关闭防火墙完毕"
}

openyn(){
red "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
readp "是否开放端口，关闭防火墙？\n1、是，执行 (回车默认)\n2、否，跳过！自行处理\n请选择【1-2】：" action
if [[ -z $action ]] || [[ "$action" = "1" ]]; then
close
elif [[ "$action" = "2" ]]; then
echo
else
red "输入错误,请重新选择" && openyn
fi
}

inssb(){
red "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
green "使用哪个内核版本？"
yellow "1：使用$(opt_core_default_label) (回车默认)"
yellow "2：使用之前1.10.7正式版内核 (支持geosite分流、IP优选级切换，无Anytls协议)"
readp "请选择：" menu
if [ -z "$menu" ] || [ "$menu" = "1" ]; then
sbcore=$(opt_core_resolve_default)
else
sbcore='1.10.7'
fi
if [[ -z "$sbcore" ]]; then
red "内核版本檢測出錯，安裝失敗，請再運行安裝一次" && exit
fi
if opt_core_replace "$sbcore" 0; then
blue "成功安装 Sing-box 内核版本：$(/etc/s-box/sing-box version | awk '/version/{print $NF}')"
sbnh=$(/etc/s-box/sing-box version 2>/dev/null | awk '/version/{print $NF}' 2>/dev/null | cut -d '.' -f 1,2)
else
red "Sing-box 内核安裝失敗，請再運行安裝一次" && exit
fi
}

inscertificate(){
ymzs(){
ym_vl_re=apple.com
echo
blue "Vless-reality的SNI域名默认为 apple.com"
tlsyn=true
ym_vm_ws=$(cat /root/ygkkkca/ca.log 2>/dev/null)
certificatec_vmess_ws='/root/ygkkkca/cert.crt'
certificatep_vmess_ws='/root/ygkkkca/private.key'
certificatec_hy2='/root/ygkkkca/cert.crt'
certificatep_hy2='/root/ygkkkca/private.key'
certificatec_tuic='/root/ygkkkca/cert.crt'
certificatep_tuic='/root/ygkkkca/private.key'
certificatec_an='/root/ygkkkca/cert.crt'
certificatep_an='/root/ygkkkca/private.key'
}

zqzs(){
ym_vl_re=apple.com
echo
blue "Vless-reality的SNI域名默认为 apple.com"
tlsyn=false
ym_vm_ws=www.bing.com
certificatec_vmess_ws='/etc/s-box/cert.pem'
certificatep_vmess_ws='/etc/s-box/private.key'
certificatec_hy2='/etc/s-box/cert.pem'
certificatep_hy2='/etc/s-box/private.key'
certificatec_tuic='/etc/s-box/cert.pem'
certificatep_tuic='/etc/s-box/private.key'
certificatec_an='/etc/s-box/cert.pem'
certificatep_an='/etc/s-box/private.key'
}

red "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
green "二、生成并设置相关证书"
echo
blue "自动生成bing自签证书中……" && sleep 2
openssl ecparam -genkey -name prime256v1 -out /etc/s-box/private.key
openssl req -new -x509 -days 36500 -key /etc/s-box/private.key -out /etc/s-box/cert.pem -subj "/CN=www.bing.com"
echo
if [[ -f /etc/s-box/cert.pem ]]; then
blue "生成bing自签证书成功"
else
red "生成bing自签证书失败" && exit
fi
echo
if [[ -f /root/ygkkkca/cert.crt && -f /root/ygkkkca/private.key && -s /root/ygkkkca/cert.crt && -s /root/ygkkkca/private.key ]]; then
yellow "经检测，之前已使用Acme-yg脚本申请过Acme域名IP证书：$(cat /root/ygkkkca/ca.log) "
green "是否使用 $(cat /root/ygkkkca/ca.log) 域名IP证书？"
yellow "1：否！使用自签的证书 (回车默认)"
yellow "2：是！使用 $(cat /root/ygkkkca/ca.log) 域名IP证书"
readp "请选择【1-2】：" menu
if [ -z "$menu" ] || [ "$menu" = "1" ] ; then
zqzs
else
ymzs
fi
else
green "是否申请一个Acme域名IP证书？"
yellow "1：否！继续使用自签的证书 (回车默认)"
yellow "2：是！使用Acme-yg脚本申请Acme证书 (支持80端口域名IP证书模式与Dns API域名模式)"
readp "请选择【1-2】：" menu
if [ -z "$menu" ] || [ "$menu" = "1" ] ; then
zqzs
else
bash <(curl -Ls https://raw.githubusercontent.com/yonggekkk/acme-yg/main/acme.sh)
if [[ ! -f /root/ygkkkca/cert.crt && ! -f /root/ygkkkca/private.key && ! -s /root/ygkkkca/cert.crt && ! -s /root/ygkkkca/private.key ]]; then
red "Acme证书申请失败，继续使用自签证书" 
zqzs
else
ymzs
fi
fi
fi
}

chooseport(){
if [[ -z $port ]]; then
port=$(shuf -i 10000-65535 -n 1)
until [[ -z $(ss -tunlp | grep -w udp | awk '{print $5}' | sed 's/.*://g' | grep -w "$port") && -z $(ss -tunlp | grep -w tcp | awk '{print $5}' | sed 's/.*://g' | grep -w "$port") ]] 
do
[[ -n $(ss -tunlp | grep -w udp | awk '{print $5}' | sed 's/.*://g' | grep -w "$port") || -n $(ss -tunlp | grep -w tcp | awk '{print $5}' | sed 's/.*://g' | grep -w "$port") ]] && yellow "\n端口被占用，请重新输入端口" && readp "自定义端口:" port
done
else
until [[ -z $(ss -tunlp | grep -w udp | awk '{print $5}' | sed 's/.*://g' | grep -w "$port") && -z $(ss -tunlp | grep -w tcp | awk '{print $5}' | sed 's/.*://g' | grep -w "$port") ]]
do
[[ -n $(ss -tunlp | grep -w udp | awk '{print $5}' | sed 's/.*://g' | grep -w "$port") || -n $(ss -tunlp | grep -w tcp | awk '{print $5}' | sed 's/.*://g' | grep -w "$port") ]] && yellow "\n端口被占用，请重新输入端口" && readp "自定义端口:" port
done
fi
blue "确认的端口：$port" && sleep 2
}

vlport(){
readp "\n设置Vless-reality端口 (回车跳过为10000-65535之间的随机端口)：" port
chooseport
port_vl_re=$port
}
vmport(){
readp "\n设置Vmess-ws端口 (回车跳过为10000-65535之间的随机端口)：" port
chooseport
port_vm_ws=$port
}
hy2port(){
readp "\n设置Hysteria2主端口 (回车跳过为10000-65535之间的随机端口)：" port
chooseport
port_hy2=$port
}
tu5port(){
readp "\n设置Tuic5主端口 (回车跳过为10000-65535之间的随机端口)：" port
chooseport
port_tu=$port
}
anport(){
readp "\n设置Anytls主端口，最新内核时可用 (回车跳过为10000-65535之间的随机端口)：" port
chooseport
port_an=$port
}

insport(){
red "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
green "三、设置各个协议端口"
yellow "1：自动生成每个协议的随机端口 (10000-65535范围内)，回车默认。请确保VPS后台已开放所有端口"
yellow "2：自定义每个协议端口。请确保VPS后台已开放指定的端口"
readp "请输入【1-2】：" port
if [ -z "$port" ] || [ "$port" = "1" ] ; then
ports=()
for i in {1..5}; do
while true; do
port=$(shuf -i 10000-65535 -n 1)
if ! [[ " ${ports[@]} " =~ " $port " ]] && \
[[ -z $(ss -tunlp | grep -w tcp | awk '{print $5}' | sed 's/.*://g' | grep -w "$port") ]] && \
[[ -z $(ss -tunlp | grep -w udp | awk '{print $5}' | sed 's/.*://g' | grep -w "$port") ]]; then
ports+=($port)
break
fi
done
done
port_vm_ws=${ports[0]}
port_vl_re=${ports[1]}
port_hy2=${ports[2]}
port_tu=${ports[3]}
port_an=${ports[4]}
if [[ $tlsyn == "true" ]]; then
numbers=("2053" "2083" "2087" "2096" "8443")
else
numbers=("8080" "8880" "2052" "2082" "2086" "2095")
fi
port_vm_ws=${numbers[$RANDOM % ${#numbers[@]}]}
until [[ -z $(ss -tunlp | grep -w tcp | awk '{print $5}' | sed 's/.*://g' | grep -w "$port_vm_ws") ]]
do
if [[ $tlsyn == "true" ]]; then
numbers=("2053" "2083" "2087" "2096" "8443")
else
numbers=("8080" "8880" "2052" "2082" "2086" "2095")
fi
port_vm_ws=${numbers[$RANDOM % ${#numbers[@]}]}
done
echo
blue "根据Vmess-ws协议是否启用TLS，随机指定支持CDN优选IP的标准端口：$port_vm_ws"
else
vlport && vmport && hy2port && tu5port
if [[ "$sbnh" != "1.10" ]]; then
anport
fi
fi
echo
blue "各协议端口确认如下"
blue "Vless-reality端口：$port_vl_re"
blue "Vmess-ws端口：$port_vm_ws"
blue "Hysteria-2端口：$port_hy2"
blue "Tuic-v5端口：$port_tu"
if [[ "$sbnh" != "1.10" ]]; then
blue "Anytls端口：$port_an"
fi
red "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
green "四、自动生成各个协议统一的uuid (密码)"
uuid=$(/etc/s-box/sing-box generate uuid)
blue "已确认uuid (密码)：${uuid}"
blue "已确认Vmess的path路径：${uuid}-vm"
}

inssbjsonser(){
  opt_optional_apply
  opt_v17_template_vars
  opt_hy_bw
  _bk=$(opt_backup_configs)
  yellow "已备份现有配置到 $_bk"
cat > /etc/s-box/sb10.json <<EOF
{
"log": {
    "disabled": false,
    "level": "warn",
    "timestamp": true
  },
  "dns": {
    "servers": [
      {
        "tag": "doh",
        "address": "https://1.1.1.1/dns-query",
        "detour": "direct"
      },
      {
        "tag": "doh-backup",
        "address": "https://8.8.8.8/dns-query",
        "detour": "direct"
      }
    ],
    "final": "doh",
    "strategy": "${opt_dns_strategy}"
  },
  "experimental": {
    "cache_file": {
      "enabled": true
    }
  },
  "inbounds": [
    {
      "type": "vless",
      "sniff": true,
      "sniff_override_destination": true,
      "tag": "vless-sb",
      "listen": "::",
      "listen_port": ${port_vl_re},
      "users": [
        {
          "uuid": "${uuid}",
          "flow": "xtls-rprx-vision"
        }
      ],
      "tls": {
        "enabled": true,
        "server_name": "${ym_vl_re}",
          "reality": {
          "enabled": true,
          "handshake": {
            "server": "${opt_reality_hs_server}",
            "server_port": ${opt_reality_hs_port}
          },
          "private_key": "$private_key",
          "short_id": ["$short_id"]
        }
      }
    },
{
        "type": "vmess",
        "sniff": true,
        "sniff_override_destination": true,
        "tag": "vmess-sb",
        "listen": "::",
        "listen_port": ${port_vm_ws},
        "users": [
            {
                "uuid": "${uuid}",
                "alterId": 0
            }
        ],
        "transport": {
            "type": "ws",
            "path": "${uuid}-vm",
            "max_early_data":2048,
            "early_data_header_name": "Sec-WebSocket-Protocol"    
        },
        "tls":{
                "enabled": ${tlsyn},
                "server_name": "${ym_vm_ws}",
                "certificate_path": "$certificatec_vmess_ws",
                "key_path": "$certificatep_vmess_ws"
            }
    }, 
    {
        "type": "hysteria2",
        "sniff": true,
        "sniff_override_destination": true,
        "tag": "hy2-sb",
        "listen": "::",
        "listen_port": ${port_hy2},
        "users": [
            {
                "password": "${uuid}"
            }
        ],
        "up_mbps": ${HY_UP_MBPS},
        "down_mbps": ${HY_DOWN_MBPS},
        "ignore_client_bandwidth": true,
        "tls": {
            "enabled": true,
            "alpn": [
                "h3"
            ],
            "certificate_path": "$certificatec_hy2",
            "key_path": "$certificatep_hy2"
        }
    },
        {
            "type":"tuic",
            "sniff": true,
            "sniff_override_destination": true,
            "tag": "tuic5-sb",
            "listen": "::",
            "listen_port": ${port_tu},
            "users": [
                {
                    "uuid": "${uuid}",
                    "password": "${uuid}"
                }
            ],
            "congestion_control": "bbr",
            "zero_rtt_handshake": true,
            "heartbeat": "10s",
            "tls":{
                "enabled": true,
                "alpn": [
                    "h3"
                ],
                "certificate_path": "$certificatec_tuic",
                "key_path": "$certificatep_tuic"
            }
        }
],
"outbounds": [
{
"type":"direct",
"tag":"direct",
"domain_strategy": "$ipv"
},
{
"type":"direct",
"tag": "vps-outbound-v4", 
"domain_strategy":"prefer_ipv4"
},
{
"type":"direct",
"tag": "vps-outbound-v6",
"domain_strategy":"prefer_ipv6"
},
{
"type": "socks",
"tag": "socks-out",
"server": "127.0.0.1",
"server_port": 40000,
"version": "5"
},
{
"type":"direct",
"tag":"socks-IPv4-out",
"detour":"socks-out",
"domain_strategy":"prefer_ipv4"
},
{
"type":"direct",
"tag":"socks-IPv6-out",
"detour":"socks-out",
"domain_strategy":"prefer_ipv6"
},
{
"type":"direct",
"tag":"warp-IPv4-out",
"detour":"wireguard-out",
"domain_strategy":"prefer_ipv4"
},
{
"type":"direct",
"tag":"warp-IPv6-out",
"detour":"wireguard-out",
"domain_strategy":"prefer_ipv6"
},
{
"type":"wireguard",
"tag":"wireguard-out",
"server":"$endip",
"server_port":2408,
"local_address":[
"172.16.0.2/32",
"${v6}/128"
],
"private_key":"$pvk",
"peer_public_key":"bmXOC+F1FxEMF9dyiK2H5/1SUtzH0JuVo51h2wPfgyo=",
"reserved":$res
},
{
"type": "block",
"tag": "block"
}
],
"route":{
"rules":[
${opt_ipv6_rules10}${opt_block_bt_rules10}{
"protocol": [
"quic",
"stun"
],
"outbound": "block"
},
{
"outbound":"warp-IPv4-out",
"domain_suffix": [
"yg_kkk"
]
,"geosite": [
"yg_kkk"
]
},
{
"outbound":"warp-IPv6-out",
"domain_suffix": [
"yg_kkk"
]
,"geosite": [
"yg_kkk"
]
},
{
"outbound":"socks-IPv4-out",
"domain_suffix": [
"yg_kkk"
]
,"geosite": [
"yg_kkk"
]
},
{
"outbound":"socks-IPv6-out",
"domain_suffix": [
"yg_kkk"
]
,"geosite": [
"yg_kkk"
]
},
{
"outbound":"vps-outbound-v4",
"domain_suffix": [
"yg_kkk"
]
,"geosite": [
"yg_kkk"
]
},
{
"outbound":"vps-outbound-v6",
"domain_suffix": [
"yg_kkk"
]
,"geosite": [
"yg_kkk"
]
},
{
"outbound": "direct",
"network": "udp,tcp"
}
]
}
}
EOF

cat > /etc/s-box/sb11.json <<EOF
{
"log": {
    "disabled": false,
    "level": "warn",
    "timestamp": true
  },
  "dns": {
    "servers": [
      {
        "type": "https",
        "tag": "doh",
        "server": "1.1.1.1"
      },
      {
        "type": "https",
        "tag": "doh-backup",
        "server": "8.8.8.8"
      }
    ],
    "final": "doh",
    "strategy": "${opt_dns_strategy}"
  },
  "experimental": {
    "cache_file": {
      "enabled": true,
      "store_dns": true
    }
  },
  "inbounds": [
    {
      "type": "vless",

      
      "tag": "vless-sb",
      "listen": "::",
      "listen_port": ${port_vl_re},
      "users": [
        {
          "uuid": "${uuid}",
          "flow": "xtls-rprx-vision"
        }
      ],
      "tls": {
        "enabled": true,
        "server_name": "${ym_vl_re}",
          "reality": {
          "enabled": true,
          "handshake": {
            "server": "${opt_reality_hs_server}",
            "server_port": ${opt_reality_hs_port}
          },
          "private_key": "$private_key",
          "short_id": ["$short_id"]
        }
      }
    },
{
        "type": "vmess",

 
        "tag": "vmess-sb",
        "listen": "::",
        "listen_port": ${port_vm_ws},
        "users": [
            {
                "uuid": "${uuid}",
                "alterId": 0
            }
        ],
        "transport": {
            "type": "ws",
            "path": "${uuid}-vm",
            "max_early_data":2048,
            "early_data_header_name": "Sec-WebSocket-Protocol"    
        },
        "tls":{
                "enabled": ${tlsyn},
                "server_name": "${ym_vm_ws}",
                "certificate_path": "$certificatec_vmess_ws",
                "key_path": "$certificatep_vmess_ws"
            }
    }, 
    {
        "type": "hysteria2",

 
        "tag": "hy2-sb",
        "listen": "::",
        "listen_port": ${port_hy2},
        "users": [
            {
                "password": "${uuid}"
            }
        ],
        "up_mbps": ${HY_UP_MBPS},
        "down_mbps": ${HY_DOWN_MBPS},
        "ignore_client_bandwidth": true,
        "tls": {
            "enabled": true,
            "alpn": [
                "h3"
            ],
            "certificate_path": "$certificatec_hy2",
            "key_path": "$certificatep_hy2"
        }
    },
        {
            "type":"tuic",

     
            "tag": "tuic5-sb",
            "listen": "::",
            "listen_port": ${port_tu},
            "users": [
                {
                    "uuid": "${uuid}",
                    "password": "${uuid}"
                }
            ],
            "congestion_control": "bbr",
            "zero_rtt_handshake": true,
            "heartbeat": "10s",
            "tls":{
                "enabled": true,
                "alpn": [
                    "h3"
                ],
                "certificate_path": "$certificatec_tuic",
                "key_path": "$certificatep_tuic"
            }
        },
        {
            "type":"anytls",
            "tag":"anytls-sb",
            "listen":"::",
            "listen_port":${port_an},
            "users":[
                {
                  "password":"${uuid}"
                }
            ],
            "padding_scheme":[],
            "tls":{
                "enabled": true,
                "certificate_path": "$certificatec_an",
                "key_path": "$certificatep_an"
            }
        }
],
"endpoints":[
{
"type":"wireguard",
"tag":"warp-out",
"address":[
"172.16.0.2/32",
"${v6}/128"
],
"private_key":"$pvk",
"peers": [
{
"address": "$endip",
"port":2408,
"public_key":"bmXOC+F1FxEMF9dyiK2H5/1SUtzH0JuVo51h2wPfgyo=",
"allowed_ips": [
"0.0.0.0/0",
"::/0"
],
"reserved":$res
}
]
}
],









"outbounds": [
{
"type":"direct",
"tag":"direct"
},
{
"type": "socks",
"tag": "socks-out",
"server": "127.0.0.1",
"server_port": 40000,
"version": "5"
}
],
"route":{
"default_domain_resolver": "doh",
"rules":[
${opt_ipv6_rules11}{
 "action": "sniff"
},
${opt_block_bt_rules11}{
"action": "resolve",
"domain_suffix":[
"yg_kkk"
],
"strategy": "prefer_ipv4"
},
{
"action": "resolve",
"domain_suffix":[
"yg_kkk"
],
"strategy": "prefer_ipv6"
},
{
"domain_suffix":[
"yg_kkk"
],
"outbound":"socks-out"
},
{
"domain_suffix":[
"yg_kkk"
],
"outbound":"warp-out"
},
{
"outbound": "direct",
"network": "udp,tcp"
}
]
}
}
EOF
[[ "$sbnh" == "1.10" ]] && num=10 || num=11
cp /etc/s-box/sb${num}.json /etc/s-box/sb.json
opt_naive_apply_config
opt_config_check_gate /etc/s-box/sb.json "$_bk"
}

sbservice(){
if command -v apk >/dev/null 2>&1; then
echo '#!/sbin/openrc-run
description="sing-box service"
command="/etc/s-box/sing-box"
command_args="run -c /etc/s-box/sb.json"
command_background=true
pidfile="/var/run/sing-box.pid"' > /etc/init.d/sing-box
chmod +x /etc/init.d/sing-box
rc-update add sing-box default
rc-service sing-box start
else
cat > /etc/systemd/system/sing-box.service <<EOF
[Unit]
After=network.target nss-lookup.target
[Service]
User=root
WorkingDirectory=/root
CapabilityBoundingSet=CAP_NET_ADMIN CAP_NET_BIND_SERVICE CAP_NET_RAW
AmbientCapabilities=CAP_NET_ADMIN CAP_NET_BIND_SERVICE CAP_NET_RAW
ExecStart=/etc/s-box/sing-box run -c /etc/s-box/sb.json
ExecReload=/bin/kill -HUP \$MAINPID
Restart=on-failure
RestartSec=10
LimitNOFILE=infinity
[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload
systemctl enable sing-box >/dev/null 2>&1
systemctl start sing-box
systemctl restart sing-box
fi
}

ipuuid(){
if command -v apk >/dev/null 2>&1; then
status_cmd="rc-service sing-box status"
status_pattern="started"
else
status_cmd="systemctl is-active sing-box"
status_pattern="active"
fi
if [[ -n $($status_cmd 2>/dev/null | grep -w "$status_pattern") && -f '/etc/s-box/sb.json' ]]; then
v4v6
if [[ -n $v4 && -n $v6 ]]; then
green "调整IPv4/IPV6配置输出"
yellow "1：刷新本地IP，使用IPV4配置输出 (回车默认) "
yellow "2：刷新本地IP，使用IPV6配置输出"
readp "请选择【1-2】：" menu
if [ -z "$menu" ] || [ "$menu" = "1" ]; then
server_ip="$v4"
echo "$server_ip" > /etc/s-box/server_ip.log
server_ipcl="$v4"
echo "$server_ipcl" > /etc/s-box/server_ipcl.log
else
server_ip="[$v6]"
echo "$server_ip" > /etc/s-box/server_ip.log
server_ipcl="$v6"
echo "$server_ipcl" > /etc/s-box/server_ipcl.log
fi
else
yellow "VPS并不是双栈VPS，不支持IP配置输出的切换"
serip=$(curl -s4m5 icanhazip.com -k || curl -s6m5 icanhazip.com -k)
if [[ "$serip" =~ : ]]; then
server_ip="[$serip]"
echo "$server_ip" > /etc/s-box/server_ip.log
server_ipcl="$serip"
echo "$server_ipcl" > /etc/s-box/server_ipcl.log
else
server_ip="$serip"
echo "$server_ip" > /etc/s-box/server_ip.log
server_ipcl="$serip"
echo "$server_ipcl" > /etc/s-box/server_ipcl.log
fi
fi
else
red "Sing-box服务未运行" && exit
fi
}

wgcfgo(){
warpcheck
if [[ ! $wgcfv4 =~ on|plus && ! $wgcfv6 =~ on|plus ]]; then
ipuuid
else
systemctl stop wg-quick@wgcf >/dev/null 2>&1
kill -15 $(pgrep warp-go) >/dev/null 2>&1 && sleep 2
ipuuid
systemctl start wg-quick@wgcf >/dev/null 2>&1
systemctl restart warp-go >/dev/null 2>&1
systemctl enable warp-go >/dev/null 2>&1
systemctl start warp-go >/dev/null 2>&1
fi
}

result_vl_vm_hy_tu(){
if [[ -f /root/ygkkkca/cert.crt && -f /root/ygkkkca/private.key && -s /root/ygkkkca/cert.crt && -s /root/ygkkkca/private.key ]]; then
ym=`bash ~/.acme.sh/acme.sh --list | tail -1 | awk '{print $1}'`
echo $ym > /root/ygkkkca/ca.log
fi
rm -rf /etc/s-box/vm_ws_argo.txt /etc/s-box/vm_ws.txt /etc/s-box/vm_ws_tls.txt
server_ip=$(cat /etc/s-box/server_ip.log)
server_ipcl=$(cat /etc/s-box/server_ipcl.log)
uuid=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[0].users[0].uuid')
vl_port=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[0].listen_port')
vl_name=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[0].tls.server_name')
public_key=$(cat /etc/s-box/public.key)
short_id=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[0].tls.reality.short_id[0]')
argo=$(cat /etc/s-box/argo.log 2>/dev/null | grep -a trycloudflare.com | awk 'NR==2{print}' | awk -F// '{print $2}' | awk '{print $1}')
ws_path=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[1].transport.path')
vm_port=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[1].listen_port')
tls=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[1].tls.enabled')
vm_name=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[1].tls.server_name')
if [[ "$tls" = "false" ]]; then
if [[ -f /etc/s-box/cfymjx.txt ]]; then
vm_name=$(cat /etc/s-box/cfymjx.txt 2>/dev/null)
else
vm_name=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[1].tls.server_name')
fi
vmadd_local=$server_ipcl
vmadd_are_local=$server_ip
else
vmadd_local=$vm_name
vmadd_are_local=$vm_name
fi
if [[ -f /etc/s-box/cfvmadd_local.txt ]]; then
vmadd_local=$(cat /etc/s-box/cfvmadd_local.txt 2>/dev/null)
vmadd_are_local=$(cat /etc/s-box/cfvmadd_local.txt 2>/dev/null)
else
if [[ "$tls" = "false" ]]; then
if [[ -f /etc/s-box/cfymjx.txt ]]; then
vm_name=$(cat /etc/s-box/cfymjx.txt 2>/dev/null)
else
vm_name=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[1].tls.server_name')
fi
vmadd_local=$server_ipcl
vmadd_are_local=$server_ip
else
vmadd_local=$vm_name
vmadd_are_local=$vm_name
fi
fi
if [[ -f /etc/s-box/cfvmadd_argo.txt ]]; then
vmadd_argo=$(cat /etc/s-box/cfvmadd_argo.txt 2>/dev/null)
else
vmadd_argo=cloudflare-ech.com
fi
hy2_port=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[2].listen_port')
hy2_ports=$(iptables -t nat -nL --line 2>/dev/null | grep -w "$hy2_port" | awk '{print $8}' | sed 's/dpts://; s/dpt://' | tr '\n' ',' | sed 's/,$//')
if [[ -n $hy2_ports ]]; then
cmhy2pt=$(echo $hy2_ports | tr ':' '-')
hyps="&mport=$cmhy2pt"
sbhy2pt=$(echo "$hy2_ports" | grep -o '[0-9]\+:[0-9]\+' | sed 's/.*/"&"/' | paste -sd,)
else
hyps=
fi
ym=$(cat /root/ygkkkca/ca.log 2>/dev/null)
hy2_sniname=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[2].tls.key_path')
if [[ "$hy2_sniname" = '/etc/s-box/private.key' ]]; then
SHA256=$(openssl x509 -in /etc/s-box/cert.pem -outform DER | sha256sum | awk '{print $1}')
echo "$SHA256" > /etc/s-box/SHA256.txt
SHA256=$(cat /etc/s-box/SHA256.txt)
hy2_name=www.bing.com
sb_hy2_ip=$server_ip
cl_hy2_ip=$server_ipcl
ins_hy2=1
hy2_ins=true
else
hy2_name=$ym
sb_hy2_ip=$ym
cl_hy2_ip=$ym
ins_hy2=0
hy2_ins=false
fi
tu5_port=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[3].listen_port')
ym=$(cat /root/ygkkkca/ca.log 2>/dev/null)
tu5_sniname=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[3].tls.key_path')
if [[ "$tu5_sniname" = '/etc/s-box/private.key' ]]; then
tu5_name=www.bing.com
sb_tu5_ip=$server_ip
cl_tu5_ip=$server_ipcl
ins=1
tu5_ins=true
else
tu5_name=$ym
sb_tu5_ip=$ym
cl_tu5_ip=$ym
ins=0
tu5_ins=false
fi
an_port=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[4].listen_port')
ym=$(cat /root/ygkkkca/ca.log 2>/dev/null)
an_sniname=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[4].tls.key_path')
if [[ "$an_sniname" = '/etc/s-box/private.key' ]]; then
an_name=www.bing.com
sb_an_ip=$server_ip
cl_an_ip=$server_ipcl
ins_an=1
an_ins=true
else
an_name=$ym
sb_an_ip=$ym
cl_an_ip=$ym
ins_an=0
an_ins=false
fi
}

resvless(){
echo
white "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
vl_link="vless://$uuid@$server_ip:$vl_port?encryption=none&flow=xtls-rprx-vision&security=reality&sni=$vl_name&fp=chrome&pbk=$public_key&sid=$short_id&type=tcp&headerType=none#vl-reality-$hostname"
echo "$vl_link" > /etc/s-box/vl_reality.txt
red "🚀【 vless-reality-vision 】节点信息如下：" && sleep 2
echo
echo "分享链接【v2ran(切换singbox内核)、Throne、小火箭shadowrocket】"
echo -e "${yellow}$vl_link${plain}"
echo
echo "二维码【v2ran(切换singbox内核)、Throne、小火箭shadowrocket】"
qrencode -o - -t ANSIUTF8 "$(cat /etc/s-box/vl_reality.txt)"
white "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
echo
}

resvmess(){
if [[ "$tls" = "false" ]]; then
if ps -ef 2>/dev/null | grep "[l]ocalhost:$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[1].listen_port')" >/dev/null 2>&1; then
echo
white "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
red "🚀【 vmess-ws(tls)+Argo 】临时节点信息如下(可选择3-8-3，自定义CDN优选地址)：" && sleep 2
echo
echo "分享链接【v2rayn、v2rayng、Throne、小火箭shadowrocket】"
echo -e "${yellow}vmess://$(echo '{"add":"'$vmadd_argo'","aid":"0","host":"'$argo'","id":"'$uuid'","net":"ws","path":"'$ws_path'","port":"443","ps":"'vm-argo-$hostname'","tls":"tls","sni":"'$argo'","fp":"chrome","type":"none","v":"2"}' | base64 -w 0)${plain}"
echo
echo "二维码【v2rayn、v2rayng、Throne、小火箭shadowrocket】"
echo 'vmess://'$(echo '{"add":"'$vmadd_argo'","aid":"0","host":"'$argo'","id":"'$uuid'","net":"ws","path":"'$ws_path'","port":"443","ps":"'vm-argo-$hostname'","tls":"tls","sni":"'$argo'","fp":"chrome","type":"none","v":"2"}' | base64 -w 0) > /etc/s-box/vm_ws_argols.txt
qrencode -o - -t ANSIUTF8 "$(cat /etc/s-box/vm_ws_argols.txt)"
fi
if ps -ef 2>/dev/null | grep -q '[c]loudflared.*run'; then
argogd=$(cat /etc/s-box/sbargoym.log 2>/dev/null)
echo
white "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
red "🚀【 vmess-ws(tls)+Argo 】固定节点信息如下 (可选择3-8-3，自定义CDN优选地址)：" && sleep 2
echo
echo "分享链接【v2rayn、v2rayng、Throne、小火箭shadowrocket】"
echo -e "${yellow}vmess://$(echo '{"add":"'$vmadd_argo'","aid":"0","host":"'$argogd'","id":"'$uuid'","net":"ws","path":"'$ws_path'","port":"443","ps":"'vm-argo-$hostname'","tls":"tls","sni":"'$argogd'","fp":"chrome","type":"none","v":"2"}' | base64 -w 0)${plain}"
echo
echo "二维码【v2rayn、v2rayng、Throne、小火箭shadowrocket】"
echo 'vmess://'$(echo '{"add":"'$vmadd_argo'","aid":"0","host":"'$argogd'","id":"'$uuid'","net":"ws","path":"'$ws_path'","port":"443","ps":"'vm-argo-$hostname'","tls":"tls","sni":"'$argogd'","fp":"chrome","type":"none","v":"2"}' | base64 -w 0) > /etc/s-box/vm_ws_argogd.txt
qrencode -o - -t ANSIUTF8 "$(cat /etc/s-box/vm_ws_argogd.txt)"
fi
echo
white "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
red "🚀【 vmess-ws 】节点信息如下 (建议选择3-8-1，设置为CDN优选节点)：" && sleep 2
echo
echo "分享链接【v2rayn、v2rayng、Throne、小火箭shadowrocket】"
echo -e "${yellow}vmess://$(echo '{"add":"'$vmadd_are_local'","aid":"0","host":"'$vm_name'","id":"'$uuid'","net":"ws","path":"'$ws_path'","port":"'$vm_port'","ps":"'vm-ws-$hostname'","tls":"","type":"none","v":"2"}' | base64 -w 0)${plain}"
echo
echo "二维码【v2rayn、v2rayng、Throne、小火箭shadowrocket】"
echo 'vmess://'$(echo '{"add":"'$vmadd_are_local'","aid":"0","host":"'$vm_name'","id":"'$uuid'","net":"ws","path":"'$ws_path'","port":"'$vm_port'","ps":"'vm-ws-$hostname'","tls":"","type":"none","v":"2"}' | base64 -w 0) > /etc/s-box/vm_ws.txt
qrencode -o - -t ANSIUTF8 "$(cat /etc/s-box/vm_ws.txt)"
else
echo
white "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
red "🚀【 vmess-ws-tls 】节点信息如下 (建议选择3-8-1，设置为CDN优选节点)：" && sleep 2
echo
echo "分享链接【v2rayn、v2rayng、Throne、小火箭shadowrocket】"
echo -e "${yellow}vmess://$(echo '{"add":"'$vmadd_are_local'","aid":"0","host":"'$vm_name'","id":"'$uuid'","net":"ws","path":"'$ws_path'","port":"'$vm_port'","ps":"'vm-ws-tls-$hostname'","tls":"tls","sni":"'$vm_name'","fp":"chrome","type":"none","v":"2"}' | base64 -w 0)${plain}"
echo
echo "二维码【v2rayn、v2rayng、Throne、小火箭shadowrocket】"
echo 'vmess://'$(echo '{"add":"'$vmadd_are_local'","aid":"0","host":"'$vm_name'","id":"'$uuid'","net":"ws","path":"'$ws_path'","port":"'$vm_port'","ps":"'vm-ws-tls-$hostname'","tls":"tls","sni":"'$vm_name'","fp":"chrome","type":"none","v":"2"}' | base64 -w 0) > /etc/s-box/vm_ws_tls.txt
qrencode -o - -t ANSIUTF8 "$(cat /etc/s-box/vm_ws_tls.txt)"
fi
white "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
echo
}

reshy2(){
echo
white "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
hy2_link="hysteria2://$uuid@$sb_hy2_ip:$hy2_port?security=tls&alpn=h3&insecure=0&allowInsecure=0$hyps&sni=$hy2_name&pinSHA256=$SHA256#hy2-$hostname"
#hy2_link="hysteria2://$uuid@$sb_hy2_ip:$hy2_port?security=tls&alpn=h3&insecure=$ins_hy2&allowInsecure=$ins_hy2$hyps&sni=$hy2_name#hy2-$hostname"
echo "$hy2_link" > /etc/s-box/hy2.txt
red "🚀【 Hysteria-2 】节点信息如下：" && sleep 2
echo
echo "分享链接【v2rayn、v2rayng、Throne、小火箭shadowrocket】"
echo -e "${yellow}$hy2_link${plain}"
echo
echo "二维码【v2rayn、v2rayng、Throne、小火箭shadowrocket】"
qrencode -o - -t ANSIUTF8 "$(cat /etc/s-box/hy2.txt)"
white "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
echo
}

restu5(){
echo
white "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
tuic5_link="tuic://$uuid:$uuid@$sb_tu5_ip:$tu5_port?congestion_control=bbr&udp_relay_mode=native&alpn=h3&sni=$tu5_name&insecure=$ins&allowInsecure=$ins&allow_insecure=$ins#tu5-$hostname"
echo "$tuic5_link" > /etc/s-box/tuic5.txt
red "🚀【 Tuic-v5 】节点信息如下：" && sleep 2
echo
echo "分享链接【v2rayn、Throne、小火箭shadowrocket】"
echo -e "${yellow}$tuic5_link${plain}"
echo
echo "二维码【v2rayn、Throne、小火箭shadowrocket】"
qrencode -o - -t ANSIUTF8 "$(cat /etc/s-box/tuic5.txt)"
white "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
echo
}

resan(){
echo
white "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
an_link="anytls://$uuid@$sb_an_ip:$an_port?&sni=$an_name&allowInsecure=$ins_an&insecure=$ins_an#anytls-$hostname"
echo "$an_link" > /etc/s-box/an.txt
red "🚀【 Anytls】节点信息如下：" && sleep 2
echo
echo "分享链接【v2rayn、小火箭shadowrocket】"
echo -e "${yellow}$an_link${plain}"
echo
echo "二维码【v2rayn、Throne、小火箭shadowrocket】"
qrencode -o - -t ANSIUTF8 "$(cat /etc/s-box/an.txt)"
white "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
echo
}

sb_client(){

sbhy2ports(){
if [[ -n $hy2_ports ]]; then
    cat <<EOF
  "server_ports": [ $sbhy2pt ],
EOF
fi
}

sbany1(){
  if [[ "$sbnh" != "1.10" ]]; then
    echo "\"anytls-$hostname\","
  fi
}
clany1(){
  if [[ "$sbnh" != "1.10" ]]; then
    echo "- anytls-$hostname"
  fi
}
sbany2(){
  if [[ "$sbnh" != "1.10" ]]; then
    cat <<EOF
         {
            "type": "anytls",
            "tag": "anytls-$hostname",
            "server": "$sb_an_ip",
            "server_port": $an_port,
            "password": "$uuid",
            "idle_session_check_interval": "30s",
            "idle_session_timeout": "30s",
            "min_idle_session": 5,
            "tls": {
                "enabled": true,
                "insecure": $an_ins,
                "server_name": "$an_name"
            }
         },
EOF
  fi
}
clany2(){
  if [[ "$sbnh" != "1.10" ]]; then
    cat <<EOF
- name: anytls-$hostname
  type: anytls
  server: $cl_an_ip
  port: $an_port
  password: $uuid
  client-fingerprint: chrome
  udp: true
  idle-session-check-interval: 30
  idle-session-timeout: 30
  sni: $an_name
  skip-cert-verify: $an_ins
EOF
  fi
}

sball(){
cat <<EOF
{
  "log": {
    "level": "warn",
    "timestamp": true
  },
  "http_clients": [
    {
      "tag": "rule-set-direct"
    }
  ],
  "dns": {
    "servers": [
      {
        "type": "fakeip",
        "tag": "fakeip",
        "inet4_range": "198.18.0.0/15",
        "inet6_range": "fc00::/18"
      },
      {
        "type": "udp",
        "tag": "dns-cn",
        "server": "223.5.5.5",
        "server_port": 53
      },
      {
        "type": "https",
        "tag": "dns-proxy",
        "server": "dns.google",
        "domain_resolver": "dns-cn",
        "detour": "proxy"
      }
    ],
    "rules": [
      {
        "rule_set": [
          "geosite-cn"
        ],
        "action": "route",
        "server": "dns-cn"
      },
      {
        "query_type": [
          "A",
          "AAAA"
        ],
        "action": "route",
        "server": "fakeip"
      }
    ],
    "final": "dns-proxy",
    "strategy": "prefer_ipv4",
    "cache_capacity": 8192,
    "optimistic": {
      "enabled": true,
      "timeout": "1h"
    },
    "timeout": "10s",
    "reverse_mapping": true
  },
  "inbounds": [
    {
      "type": "tun",
      "tag": "tun-in",
      "address": [
        "172.19.0.1/30",
        "fdfe:dcba:9876::1/126"
      ],
      "auto_route": true,
      "strict_route": true,
      "mtu": 1420
    }
  ],
  "route": {
    "default_http_client": "rule-set-direct",
    "default_domain_resolver": "dns-cn",
    "auto_detect_interface": true,
    "rule_set": [
      {
        "tag": "geosite-cn",
        "type": "remote",
        "format": "binary",
        "url": "https://cdn.jsdelivr.net/gh/MetaCubeX/meta-rules-dat@sing/geo/geosite/cn.srs"
      },
      {
        "tag": "geoip-cn",
        "type": "remote",
        "format": "binary",
        "url": "https://cdn.jsdelivr.net/gh/MetaCubeX/meta-rules-dat@sing/geo/geoip/cn.srs"
      }
    ],
    "rules": [
      {
        "inbound": [
          "tun-in"
        ],
        "protocol": [
          "dns"
        ],
        "action": "hijack-dns"
      },
      {
        "clash_mode": "Global",
        "action": "route",
        "outbound": "proxy"
      },
      {
        "ip_is_private": true,
        "action": "route",
        "outbound": "direct"
      },
      {
        "rule_set": [
          "geosite-cn"
        ],
        "action": "route",
        "outbound": "direct"
      },
      {
        "rule_set": [
          "geoip-cn"
        ],
        "action": "route",
        "outbound": "direct"
      },
      {
        "clash_mode": "Direct",
        "action": "route",
        "outbound": "direct"
      },
      {
        "network": [
          "tcp",
          "udp"
        ],
        "port": 853,
        "action": "reject"
      }
    ],
    "final": "proxy"
  },
  "experimental": {
    "cache_file": {
      "enabled": true,
      "store_dns": true
    },
    "clash_api": {
      "external_controller": "127.0.0.1:9090",
      "external_ui": "ui",
      "default_mode": "Rule"
    }
  },
  "outbounds": [
    {
      "type": "vless",
      "tag": "vless-$hostname",
      "server": "$server_ipcl",
      "server_port": $vl_port,
      "uuid": "$uuid",
      "flow": "xtls-rprx-vision",
      "tls": {
        "enabled": true,
        "server_name": "$vl_name",
        "utls": {
          "enabled": true,
          "fingerprint": "chrome"
        },
      "reality": {
          "enabled": true,
          "public_key": "$public_key",
          "short_id": "$short_id"
        }
      }
    },
{
            "server": "$vmadd_local",
            "server_port": $vm_port,
            "tag": "vmess-$hostname",
            "tls": {
                "enabled": $tls,
                "server_name": "$vm_name",
                "insecure": false,
                "utls": {
                    "enabled": true,
                    "fingerprint": "chrome"
                }
            },
            "transport": {
                "headers": {
                    "Host": [
                        "$vm_name"
                    ]
                },
                "path": "$ws_path",
                "type": "ws"
            },
            "type": "vmess",
            "security": "auto",
            "uuid": "$uuid"
        },

    {
        "type": "hysteria2",
        "tag": "hy2-$hostname",
        "server": "$cl_hy2_ip",
        "server_port": $hy2_port,
$(sbhy2ports)
        "password": "$uuid",
        "tls": {
            "enabled": true,
            "server_name": "$hy2_name",
            "insecure": $hy2_ins,
            "alpn": [
                "h3"
            ]
        }
    },
        {
            "type":"tuic",
            "tag": "tuic5-$hostname",
            "server": "$cl_tu5_ip",
            "server_port": $tu5_port,
            "uuid": "$uuid",
            "password": "$uuid",
            "congestion_control": "bbr",
            "udp_relay_mode": "native",
            "udp_over_stream": false,
            "zero_rtt_handshake": true,
            "heartbeat": "10s",
            "tls":{
                "enabled": true,
                "server_name": "$tu5_name",
                "insecure": $tu5_ins,
                "alpn": [
                    "h3"
                ]
            }
        },
EOF
}

clall(){
cat <<EOF
port: 7890
allow-lan: true
mode: rule
log-level: info
unified-delay: true
dns:
  enable: true 
  listen: "0.0.0.0:1053"
  ipv6: true
  prefer-h3: false
  respect-rules: true
  use-system-hosts: false
  cache-algorithm: "arc"
  enhanced-mode: "fake-ip"
  fake-ip-range: "198.18.0.1/16"
  fake-ip-filter:
    - "+.lan"
    - "+.local"
    - "+.msftconnecttest.com"
    - "+.msftncsi.com"
    - "localhost.ptlogin2.qq.com"
    - "localhost.sec.qq.com"
    - "+.in-addr.arpa"
    - "+.ip6.arpa"
    - "time.*.com"
    - "time.*.gov"
    - "pool.ntp.org"
    - "localhost.work.weixin.qq.com"
$(opt_fakeip_filter_extra)
  default-nameserver: ["223.5.5.5", "119.29.29.29"]
  nameserver:
    - "https://1.1.1.1/dns-query"
    - "https://8.8.8.8/dns-query"
  proxy-server-nameserver:
    - "https://223.5.5.5/dns-query"
    - "https://doh.pub/dns-query"

proxies:
- name: vless-reality-vision-$hostname               
  type: vless
  server: $server_ipcl                           
  port: $vl_port                                
  uuid: $uuid   
  network: tcp
  udp: true
  tls: true
  flow: xtls-rprx-vision
  servername: $vl_name                 
  reality-opts: 
    public-key: $public_key    
    short-id: $short_id                      
  client-fingerprint: chrome                  

- name: vmess-ws-$hostname                         
  type: vmess
  server: $vmadd_local                        
  port: $vm_port                                     
  uuid: $uuid       
  alterId: 0
  cipher: auto
  udp: true
  tls: $tls
  network: ws
  servername: $vm_name                    
  ws-opts:
    path: "$ws_path"                             
    headers:
      Host: $vm_name                     

- name: hysteria2-$hostname                            
  type: hysteria2                                      
  server: $cl_hy2_ip                               
  port: $hy2_port
  ports: $cmhy2pt
  password: $uuid                          
  alpn:
    - h3
  sni: $hy2_name                               
  skip-cert-verify: $hy2_ins
  fast-open: true
${hy2_up_line}${hy2_down_line}

- name: tuic5-$hostname                            
  server: $cl_tu5_ip                      
  port: $tu5_port                                    
  type: tuic
  uuid: $uuid       
  password: $uuid   
  alpn: [h3]
  disable-sni: $tu5_ins
  reduce-rtt: true
  udp-relay-mode: native
  congestion-controller: bbr
  sni: $tu5_name                                
  skip-cert-verify: $tu5_ins
EOF
}

opt_hy_bw
tls=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[1].tls.enabled')
if ps -ef 2>/dev/null | grep -q '[c]loudflared.*run' && ps -ef 2>/dev/null | grep "[l]ocalhost:$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[1].listen_port')" >/dev/null 2>&1 && [ "$tls" = "false" ]; then
cat > /etc/s-box/sbox.json <<EOF
$(sball)
$(sbany2)
{
            "server": "$vmadd_argo",
            "server_port": 443,
            "tag": "vmess-tls-argo固定-$hostname",
            "tls": {
                "enabled": true,
                "server_name": "$argogd",
                "insecure": false,
                "utls": {
                    "enabled": true,
                    "fingerprint": "chrome"
                }
            },
            "transport": {
                "headers": {
                    "Host": [
                        "$argogd"
                    ]
                },
                "path": "$ws_path",
                "type": "ws"
            },
            "type": "vmess",
            "security": "auto",
            "uuid": "$uuid"
        },
{
            "server": "$vmadd_argo",
            "server_port": 8880,
            "tag": "vmess-argo固定-$hostname",
            "tls": {
                "enabled": false,
                "server_name": "$argogd",
                "insecure": false,
                "utls": {
                    "enabled": true,
                    "fingerprint": "chrome"
                }
            },
            "transport": {
                "headers": {
                    "Host": [
                        "$argogd"
                    ]
                },
                "path": "$ws_path",
                "type": "ws"
            },
            "type": "vmess",
            "security": "auto",
            "uuid": "$uuid"
        },
{
            "server": "$vmadd_argo",
            "server_port": 443,
            "tag": "vmess-tls-argo临时-$hostname",
            "tls": {
                "enabled": true,
                "server_name": "$argo",
                "insecure": false,
                "utls": {
                    "enabled": true,
                    "fingerprint": "chrome"
                }
            },
            "transport": {
                "headers": {
                    "Host": [
                        "$argo"
                    ]
                },
                "path": "$ws_path",
                "type": "ws"
            },
            "type": "vmess",
            "security": "auto",
            "uuid": "$uuid"
        },
{
            "server": "$vmadd_argo",
            "server_port": 8880,
            "tag": "vmess-argo临时-$hostname",
            "tls": {
                "enabled": false,
                "server_name": "$argo",
                "insecure": false,
                "utls": {
                    "enabled": true,
                    "fingerprint": "chrome"
                }
            },
            "transport": {
                "headers": {
                    "Host": [
                        "$argo"
                    ]
                },
                "path": "$ws_path",
                "type": "ws"
            },
            "type": "vmess",
            "security": "auto",
            "uuid": "$uuid"
        },
        {
            "tag": "proxy",
            "type": "selector",
			"default": "auto",
            "outbounds": [
        "auto",
        "vless-$hostname",
        "vmess-$hostname",
        "hy2-$hostname",
        "tuic5-$hostname",
$(sbany1)
        "vmess-tls-argo固定-$hostname",
        "vmess-argo固定-$hostname",
        "vmess-tls-argo临时-$hostname",
        "vmess-argo临时-$hostname"
            ]
        },
        {
            "tag": "auto",
            "type": "urltest",
            "outbounds": [
        "vless-$hostname",
        "vmess-$hostname",
        "hy2-$hostname",
        "tuic5-$hostname",
$(sbany1)
        "vmess-tls-argo固定-$hostname",
        "vmess-argo固定-$hostname",
        "vmess-tls-argo临时-$hostname",
        "vmess-argo临时-$hostname"
            ],
            "url": "http://www.gstatic.com/generate_204",
            "interval": "10m",
            "tolerance": 30,
            "idle_timeout": "30m"
        },
        {
            "type": "direct",
            "tag": "direct"
        }
    ]
}
EOF

cat > /etc/s-box/clmi.yaml <<EOF
$(clall)

$(clany2)

- name: vmess-tls-argo固定-$hostname                         
  type: vmess
  server: $vmadd_argo                        
  port: 443                                     
  uuid: $uuid       
  alterId: 0
  cipher: auto
  udp: true
  tls: true
  network: ws
  servername: $argogd                    
  ws-opts:
    path: "$ws_path"                             
    headers:
      Host: $argogd


- name: vmess-argo固定-$hostname                         
  type: vmess
  server: $vmadd_argo                        
  port: 8880                                     
  uuid: $uuid       
  alterId: 0
  cipher: auto
  udp: true
  tls: false
  network: ws
  servername: $argogd                    
  ws-opts:
    path: "$ws_path"                             
    headers:
      Host: $argogd

- name: vmess-tls-argo临时-$hostname                         
  type: vmess
  server: $vmadd_argo                        
  port: 443                                     
  uuid: $uuid       
  alterId: 0
  cipher: auto
  udp: true
  tls: true
  network: ws
  servername: $argo                    
  ws-opts:
    path: "$ws_path"                             
    headers:
      Host: $argo

- name: vmess-argo临时-$hostname                         
  type: vmess
  server: $vmadd_argo                        
  port: 8880                                     
  uuid: $uuid       
  alterId: 0
  cipher: auto
  udp: true
  tls: false
  network: ws
  servername: $argo                    
  ws-opts:
    path: "$ws_path"                             
    headers:
      Host: $argo 

$(opt_cl_groups "vmess-tls-argo固定-$hostname" "vmess-argo固定-$hostname" "vmess-tls-argo临时-$hostname" "vmess-argo临时-$hostname")
rules:
  - GEOIP,LAN,DIRECT
  - GEOSITE,CN,DIRECT
  - GEOIP,CN,DIRECT
  - MATCH,🌍选择代理节点
EOF

elif ! ps -ef 2>/dev/null | grep -q '[c]loudflared.*run' && ps -ef 2>/dev/null | grep "[l]ocalhost:$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[1].listen_port')" >/dev/null 2>&1 && [ "$tls" = "false" ]; then
cat > /etc/s-box/sbox.json <<EOF
$(sball)
$(sbany2)
{
            "server": "$vmadd_argo",
            "server_port": 443,
            "tag": "vmess-tls-argo临时-$hostname",
            "tls": {
                "enabled": true,
                "server_name": "$argo",
                "insecure": false,
                "utls": {
                    "enabled": true,
                    "fingerprint": "chrome"
                }
            },
            "transport": {
                "headers": {
                    "Host": [
                        "$argo"
                    ]
                },
                "path": "$ws_path",
                "type": "ws"
            },
            "type": "vmess",
            "security": "auto",
            "uuid": "$uuid"
        },
{
            "server": "$vmadd_argo",
            "server_port": 8880,
            "tag": "vmess-argo临时-$hostname",
            "tls": {
                "enabled": false,
                "server_name": "$argo",
                "insecure": false,
                "utls": {
                    "enabled": true,
                    "fingerprint": "chrome"
                }
            },
            "transport": {
                "headers": {
                    "Host": [
                        "$argo"
                    ]
                },
                "path": "$ws_path",
                "type": "ws"
            },
            "type": "vmess",
            "security": "auto",
            "uuid": "$uuid"
        },
        {
            "tag": "proxy",
            "type": "selector",
			"default": "auto",
            "outbounds": [
        "auto",
        "vless-$hostname",
        "vmess-$hostname",
        "hy2-$hostname",
        "tuic5-$hostname",
$(sbany1)
        "vmess-tls-argo临时-$hostname",
        "vmess-argo临时-$hostname"
            ]
        },
        {
            "tag": "auto",
            "type": "urltest",
            "outbounds": [
        "vless-$hostname",
        "vmess-$hostname",
        "hy2-$hostname",
        "tuic5-$hostname",
$(sbany1)
        "vmess-tls-argo临时-$hostname",
        "vmess-argo临时-$hostname"
            ],
            "url": "http://www.gstatic.com/generate_204",
            "interval": "10m",
            "tolerance": 30,
            "idle_timeout": "30m"
        },
        {
            "type": "direct",
            "tag": "direct"
        }
    ]
}
EOF

cat > /etc/s-box/clmi.yaml <<EOF
$(clall)








$(clany2)

- name: vmess-tls-argo临时-$hostname                         
  type: vmess
  server: $vmadd_argo                        
  port: 443                                     
  uuid: $uuid       
  alterId: 0
  cipher: auto
  udp: true
  tls: true
  network: ws
  servername: $argo                    
  ws-opts:
    path: "$ws_path"                             
    headers:
      Host: $argo

- name: vmess-argo临时-$hostname                         
  type: vmess
  server: $vmadd_argo                        
  port: 8880                                     
  uuid: $uuid       
  alterId: 0
  cipher: auto
  udp: true
  tls: false
  network: ws
  servername: $argo                    
  ws-opts:
    path: "$ws_path"                             
    headers:
      Host: $argo 

$(opt_cl_groups "vmess-tls-argo临时-$hostname" "vmess-argo临时-$hostname")
rules:
  - GEOIP,LAN,DIRECT
  - GEOSITE,CN,DIRECT
  - GEOIP,CN,DIRECT
  - MATCH,🌍选择代理节点
EOF

elif ps -ef 2>/dev/null | grep -q '[c]loudflared.*run' && ! ps -ef 2>/dev/null | grep "[l]ocalhost:$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[1].listen_port')" >/dev/null 2>&1 && [ "$tls" = "false" ]; then
cat > /etc/s-box/sbox.json <<EOF
$(sball)
$(sbany2)
{
            "server": "$vmadd_argo",
            "server_port": 443,
            "tag": "vmess-tls-argo固定-$hostname",
            "tls": {
                "enabled": true,
                "server_name": "$argogd",
                "insecure": false,
                "utls": {
                    "enabled": true,
                    "fingerprint": "chrome"
                }
            },
            "transport": {
                "headers": {
                    "Host": [
                        "$argogd"
                    ]
                },
                "path": "$ws_path",
                "type": "ws"
            },
            "type": "vmess",
            "security": "auto",
            "uuid": "$uuid"
        },
{
            "server": "$vmadd_argo",
            "server_port": 8880,
            "tag": "vmess-argo固定-$hostname",
            "tls": {
                "enabled": false,
                "server_name": "$argogd",
                "insecure": false,
                "utls": {
                    "enabled": true,
                    "fingerprint": "chrome"
                }
            },
            "transport": {
                "headers": {
                    "Host": [
                        "$argogd"
                    ]
                },
                "path": "$ws_path",
                "type": "ws"
            },
            "type": "vmess",
            "security": "auto",
            "uuid": "$uuid"
        },
        {
            "tag": "proxy",
            "type": "selector",
			"default": "auto",
            "outbounds": [
        "auto",
        "vless-$hostname",
        "vmess-$hostname",
        "hy2-$hostname",
        "tuic5-$hostname",
$(sbany1)
        "vmess-tls-argo固定-$hostname",
        "vmess-argo固定-$hostname"
            ]
        },
        {
            "tag": "auto",
            "type": "urltest",
            "outbounds": [
        "vless-$hostname",
        "vmess-$hostname",
        "hy2-$hostname",
        "tuic5-$hostname",
$(sbany1)
        "vmess-tls-argo固定-$hostname",
        "vmess-argo固定-$hostname"
            ],
            "url": "http://www.gstatic.com/generate_204",
            "interval": "10m",
            "tolerance": 30,
            "idle_timeout": "30m"
        },
        {
            "type": "direct",
            "tag": "direct"
        }
    ]
}
EOF

cat > /etc/s-box/clmi.yaml <<EOF
$(clall)






$(clany2)

- name: vmess-tls-argo固定-$hostname                         
  type: vmess
  server: $vmadd_argo                        
  port: 443                                     
  uuid: $uuid       
  alterId: 0
  cipher: auto
  udp: true
  tls: true
  network: ws
  servername: $argogd                    
  ws-opts:
    path: "$ws_path"                             
    headers:
      Host: $argogd

- name: vmess-argo固定-$hostname                         
  type: vmess
  server: $vmadd_argo                        
  port: 8880                                     
  uuid: $uuid       
  alterId: 0
  cipher: auto
  udp: true
  tls: false
  network: ws
  servername: $argogd                    
  ws-opts:
    path: "$ws_path"                             
    headers:
      Host: $argogd

$(opt_cl_groups "vmess-tls-argo固定-$hostname" "vmess-argo固定-$hostname")
rules:
  - GEOIP,LAN,DIRECT
  - GEOSITE,CN,DIRECT
  - GEOIP,CN,DIRECT
  - MATCH,🌍选择代理节点
EOF

else
cat > /etc/s-box/sbox.json <<EOF
$(sball)
$(sbany2)
        {
            "tag": "proxy",
            "type": "selector",
			"default": "auto",
            "outbounds": [
        "auto",
        "vless-$hostname",
$(sbany1)
        "vmess-$hostname",
        "hy2-$hostname",
        "tuic5-$hostname"
            ]
        },
        {
            "tag": "auto",
            "type": "urltest",
            "outbounds": [
        "vless-$hostname",
$(sbany1)
        "vmess-$hostname",
        "hy2-$hostname",
        "tuic5-$hostname"
            ],
            "url": "http://www.gstatic.com/generate_204",
            "interval": "10m",
            "tolerance": 30,
            "idle_timeout": "30m"
        },
        {
            "type": "direct",
            "tag": "direct"
        }
    ]
}
EOF

cat > /etc/s-box/clmi.yaml <<EOF
$(clall)

$(clany2)

$(opt_cl_groups )
rules:
  - GEOIP,LAN,DIRECT
  - GEOSITE,CN,DIRECT
  - GEOIP,CN,DIRECT
  - MATCH,🌍选择代理节点
EOF
fi
}

cfargo_ym(){
tls=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[1].tls.enabled')
if [[ "$tls" = "false" ]]; then
echo
yellow "1：添加或者删除Argo临时隧道"
yellow "2：添加或者删除Argo固定隧道"
yellow "0：返回上层"
readp "请选择【0-2】：" menu
if [ "$menu" = "1" ]; then
cfargo
elif [ "$menu" = "2" ]; then
cfargoym
else
changeserv
fi
else
yellow "因vmess开启了tls，Argo隧道功能不可用" && sleep 2
fi
}

cloudflaredargo(){
if [ ! -e /etc/s-box/cloudflared ]; then
case $(uname -m) in
aarch64) cpu=arm64;;
x86_64) cpu=amd64;;
esac
curl -L -o /etc/s-box/cloudflared -# --retry 2 https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-$cpu
#curl -L -o /etc/s-box/cloudflared -# --retry 2 https://gitlab.com/rwkgyg/sing-box-yg/-/raw/main/$cpu
chmod +x /etc/s-box/cloudflared
fi
green "Argo版本：V$(/etc/s-box/cloudflared version 2>/dev/null | awk '{print $3}')"
}

cfargoym(){
echo
if [[ -f /etc/s-box/sbargotoken.log && -f /etc/s-box/sbargoym.log ]]; then
green "当前Argo固定隧道域名：$(cat /etc/s-box/sbargoym.log 2>/dev/null)"
green "当前Argo固定隧道Token：$(cat /etc/s-box/sbargotoken.log 2>/dev/null)"
fi
echo
green "请进入Cloudflare官网 --- Zero Trust --- 网络 --- 连接器，创建固定隧道"
yellow "1：重置/设置Argo固定隧道域名"
yellow "2：停止Argo固定隧道"
yellow "0：返回上层"
readp "请选择【0-2】：" menu
if [ "$menu" = "1" ]; then
cloudflaredargo
readp "输入Argo固定隧道Token: " argotoken
readp "输入Argo固定隧道域名: " argoym
vm_port=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[1].listen_port')
echo
yellow "注意！Zero Trust设置固定隧道URL端口填写Vmess端口：localhost:$vm_port"
echo
pid=$(ps -ef 2>/dev/null | awk '/[c]loudflared.*run/ {print $2}')
[ -n "$pid" ] && kill -9 "$pid" >/dev/null 2>&1
echo
if [[ -n "${argotoken}" && -n "${argoym}" ]]; then
if pidof systemd >/dev/null 2>&1; then
cat > /etc/systemd/system/argo.service <<EOF
[Unit]
Description=argo service
After=network.target
[Service]
Type=simple
NoNewPrivileges=yes
TimeoutStartSec=0
ExecStart=/etc/s-box/cloudflared tunnel --no-autoupdate --edge-ip-version auto --protocol http2 run --token "${argotoken}"
Restart=on-failure
RestartSec=5s
[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload >/dev/null 2>&1
systemctl enable argo >/dev/null 2>&1
systemctl start argo >/dev/null 2>&1
elif command -v rc-service >/dev/null 2>&1; then
cat > /etc/init.d/argo <<EOF
#!/sbin/openrc-run
description="argo service"
command="/etc/s-box/cloudflared tunnel"
command_args="--no-autoupdate --edge-ip-version auto --protocol http2 run --token ${argotoken}"
pidfile="/run/argo.pid"
command_background="yes"
depend() {
need net
}
EOF
chmod +x /etc/init.d/argo >/dev/null 2>&1
rc-update add argo default >/dev/null 2>&1
rc-service argo start >/dev/null 2>&1
fi
fi
echo ${argoym} > /etc/s-box/sbargoym.log
echo ${argotoken} > /etc/s-box/sbargotoken.log
argosh=$(cat /etc/s-box/sbargoym.log 2>/dev/null)
sbshare > /dev/null 2>&1
blue "Argo固定隧道设置完成，固定域名：$argosh"
elif [ "$menu" = "2" ]; then
if pidof systemd >/dev/null 2>&1; then
systemctl stop argo >/dev/null 2>&1
systemctl disable argo >/dev/null 2>&1
rm -rf /etc/systemd/system/argo.service
elif command -v rc-service >/dev/null 2>&1; then
rc-service argo stop >/dev/null 2>&1
rc-update del argo default >/dev/null 2>&1
rm -rf /etc/init.d/argo
fi
rm -rf /etc/s-box/vm_ws_argogd.txt /etc/s-box/cloudflared
sbshare > /dev/null 2>&1
green "Argo固定隧道已停止"
else
cfargo_ym
fi
}

cfargo(){
echo
yellow "1：重置Argo临时隧道域名"
yellow "2：停止Argo临时隧道"
yellow "0：返回上层"
readp "请选择【0-2】：" menu
if [ "$menu" = "1" ]; then
green "请稍等……"
cloudflaredargo
ps -ef | grep "[l]ocalhost:$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[1].listen_port')" | awk '{print $2}' | xargs kill 2>/dev/null
nohup /etc/s-box/cloudflared tunnel --url http://localhost:$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[1].listen_port') --edge-ip-version auto --no-autoupdate --protocol http2 > /etc/s-box/argo.log 2>&1 &
sleep 20
if [[ -n $(curl -sL https://$(cat /etc/s-box/argo.log 2>/dev/null | grep -a trycloudflare.com | awk 'NR==2{print}' | awk -F// '{print $2}' | awk '{print $1}')/ -I | awk 'NR==1 && /404|400|503/') ]]; then
argo=$(cat /etc/s-box/argo.log 2>/dev/null | grep -a trycloudflare.com | awk 'NR==2{print}' | awk -F// '{print $2}' | awk '{print $1}')
sbshare > /dev/null 2>&1
blue "Argo临时隧道申请成功，域名验证有效：$argo" && sleep 2
if command -v apk >/dev/null 2>&1; then
cat > /etc/local.d/alpineargo.start <<'EOF'
#!/bin/bash
sleep 10
nohup /etc/s-box/cloudflared tunnel --url http://localhost:$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[1].listen_port') --edge-ip-version auto --no-autoupdate --protocol http2 > /etc/s-box/argo.log 2>&1 &
sleep 10
printf "9\n1\n" | bash /usr/bin/sb > /dev/null 2>&1
EOF
chmod +x /etc/local.d/alpineargo.start
rc-update add local default >/dev/null 2>&1
else
crontab -l 2>/dev/null > /tmp/crontab.tmp
sed -i '/url http/d' /tmp/crontab.tmp
echo '@reboot sleep 10 && /bin/bash -c "nohup /etc/s-box/cloudflared tunnel --url http://localhost:$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[1].listen_port') --edge-ip-version auto --no-autoupdate --protocol http2 > /etc/s-box/argo.log 2>&1 & sleep 10 && printf \"9\n1\n\" | bash /usr/bin/sb > /dev/null 2>&1"' >> /tmp/crontab.tmp
crontab /tmp/crontab.tmp >/dev/null 2>&1
rm /tmp/crontab.tmp
fi
else
yellow "Argo临时域名验证暂不可用，请稍后再试"
fi
elif [ "$menu" = "2" ]; then
ps -ef | grep "[l]ocalhost:$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[1].listen_port')" | awk '{print $2}' | xargs kill 2>/dev/null
crontab -l 2>/dev/null > /tmp/crontab.tmp
sed -i '/url http/d' /tmp/crontab.tmp
crontab /tmp/crontab.tmp >/dev/null 2>&1
rm /tmp/crontab.tmp
rm -rf /etc/s-box/vm_ws_argols.txt /etc/s-box/cloudflared
rm -rf /etc/local.d/alpineargo.start
sbshare > /dev/null 2>&1
green "Argo临时隧道已停止"
else
cfargo_ym
fi
}

instsllsingbox(){
if [[ -f '/etc/systemd/system/sing-box.service' ]]; then
red "已安装Sing-box服务，无法再次安装" && exit
fi
mkdir -p /etc/s-box
v6
openyn
inssb
inscertificate
opt_optional_prompts
insport
sleep 2
echo
blue "Vless-reality相关key与id将自动生成……"
key_pair=$(/etc/s-box/sing-box generate reality-keypair)
private_key=$(echo "$key_pair" | awk '/PrivateKey/ {print $2}' | tr -d '"')
public_key=$(echo "$key_pair" | awk '/PublicKey/ {print $2}' | tr -d '"')
echo "$public_key" > /etc/s-box/public.key
short_id=$(/etc/s-box/sing-box generate rand --hex 4)
wget -q -O /root/geoip.db https://github.com/MetaCubeX/meta-rules-dat/releases/download/latest/geoip.db
wget -q -O /root/geosite.db https://github.com/MetaCubeX/meta-rules-dat/releases/download/latest/geosite.db
red "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
green "五、自动生成warp-wireguard出站账户" && sleep 2
warpwg
opt_hy_bw_prompt
if ! inssbjsonser; then
red "新配置 check 未通過，安裝中止（服務未啟動，舊配置已按備份恢復或移除）" && exit 1
fi
sbservice
if ! opt_verify_service; then
red "Sing-box 服務啟動失敗，安裝中止，請看上面日志" && exit 1
fi
opt_apply_sysctl
opt_https_sub_setup
opt_naive_post_setup
opt_hy2_guard_setup
opt_hardening_setup
opt_acme_verify
opt_fail2ban_setup
opt_ssh_keyonly_setup
sbactive
#curl -sL https://gitlab.com/rwkgyg/sing-box-yg/-/raw/main/version/version | awk -F "更新内容" '{print $1}' | head -n 1 > /etc/s-box/v
curl -sL https://raw.githubusercontent.com/yonggekkk/sing-box-yg/main/version | awk -F "更新内容" '{print $1}' | head -n 1 > /etc/s-box/v
red "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
lnsb && blue "Sing-box-yg脚本安装成功，脚本快捷方式：sb" && cronsb
echo
wgcfgo
sbshare
opt_show_subscriptions
red "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
blue "可选择9，刷新并显示所有协议配置及分享链接"
red "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
echo
}

changeym(){
[ -f /root/ygkkkca/ca.log ] && ymzs="$yellow切换为域名证书：$(cat /root/ygkkkca/ca.log 2>/dev/null)$plain" || ymzs="$yellow未申请域名证书，无法切换$plain"
vl_na="正在使用的域名：$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[0].tls.server_name')。$yellow更换符合reality要求的域名，不支持证书域名$plain"
tls=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[1].tls.enabled')
[[ "$tls" = "false" ]] && vm_na="当前已关闭TLS。$ymzs ${yellow}将开启TLS，Argo隧道将不支持开启${plain}" || vm_na="正在使用的域名证书：$(cat /root/ygkkkca/ca.log 2>/dev/null)。$yellow切换为关闭TLS，Argo隧道将可用$plain"
hy2_sniname=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[2].tls.key_path')
[[ "$hy2_sniname" = '/etc/s-box/private.key' ]] && hy2_na="正在使用自签bing证书。$ymzs" || hy2_na="正在使用的域名证书：$(cat /root/ygkkkca/ca.log 2>/dev/null)。$yellow切换为自签bing证书$plain"
tu5_sniname=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[3].tls.key_path')
[[ "$tu5_sniname" = '/etc/s-box/private.key' ]] && tu5_na="正在使用自签bing证书。$ymzs" || tu5_na="正在使用的域名证书：$(cat /root/ygkkkca/ca.log 2>/dev/null)。$yellow切换为自签bing证书$plain"
an_sniname=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[4].tls.key_path')
[[ "$an_sniname" = '/etc/s-box/private.key' ]] && an_na="正在使用自签bing证书。$ymzs" || an_na="正在使用的域名证书：$(cat /root/ygkkkca/ca.log 2>/dev/null)。$yellow切换为自签bing证书$plain"
echo
green "请选择要切换证书模式的协议"
green "1：vless-reality协议，$vl_na"
if [[ -f /root/ygkkkca/ca.log ]]; then
green "2：vmess-ws协议，$vm_na"
green "3：Hysteria2协议，$hy2_na"
green "4：Tuic5协议，$tu5_na"
if [[ "$sbnh" != "1.10" ]]; then
green "5：Anytls协议，$an_na"
fi
else
red "仅支持选项1 (vless-reality)。因未申请域名证书，vmess-ws、Hysteria-2、Tuic-v5、Anytls的证书切换选项暂不予显示"
fi
green "0：返回上层"
readp "请选择：" menu
if [ "$menu" = "1" ]; then
readp "请输入vless-reality域名 (回车使用apple.com)：" menu
ym_vl_re=${menu:-apple.com}
a=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[0].tls.server_name')
b=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[0].tls.reality.handshake.server')
c=$(cat /etc/s-box/vl_reality.txt | cut -d'=' -f5 | cut -d'&' -f1)
echo $sbfiles | xargs -n1 sed -i "23s/$a/$ym_vl_re/"
echo $sbfiles | xargs -n1 sed -i "27s/$b/$ym_vl_re/"
restartsb && sbshare > /dev/null 2>&1
blue "Vless-reality域名证书更换完毕"
elif [ "$menu" = "2" ]; then
if [ -f /root/ygkkkca/ca.log ]; then
a=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[1].tls.enabled')
[ "$a" = "true" ] && a_a=false || a_a=true
b=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[1].tls.server_name')
[ "$b" = "www.bing.com" ] && b_b=$(cat /root/ygkkkca/ca.log) || b_b=$(cat /root/ygkkkca/ca.log)
c=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[1].tls.certificate_path')
d=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[1].tls.key_path')
if [ "$d" = '/etc/s-box/private.key' ]; then
c_c='/root/ygkkkca/cert.crt'
d_d='/root/ygkkkca/private.key'
else
c_c='/etc/s-box/cert.pem'
d_d='/etc/s-box/private.key'
fi
echo $sbfiles | xargs -n1 sed -i "55s#$a#$a_a#"
echo $sbfiles | xargs -n1 sed -i "56s#$b#$b_b#"
echo $sbfiles | xargs -n1 sed -i "57s#$c#$c_c#"
echo $sbfiles | xargs -n1 sed -i "58s#$d#$d_d#"
restartsb && sbshare > /dev/null 2>&1
blue "vmess-ws协议域名证书更换完毕"
echo
tls=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[1].tls.enabled')
vm_port=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[1].listen_port')
blue "当前Vmess-ws(tls)的端口：$vm_port"
[[ "$tls" = "false" ]] && blue "切记：可进入主菜单选项4-2，将Vmess-ws端口更改为任意7个80系端口(80、8080、8880、2052、2082、2086、2095)，可实现CDN优选IP" || blue "切记：可进入主菜单选项4-2，将Vmess-ws-tls端口更改为任意6个443系的端口(443、8443、2053、2083、2087、2096)，可实现CDN优选IP"
echo
else
red "当前未申请域名证书，不可切换。主菜单选择12，执行Acme证书申请" && sleep 2 && sb
fi
elif [ "$menu" = "3" ]; then
if [ -f /root/ygkkkca/ca.log ]; then
c=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[2].tls.certificate_path')
d=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[2].tls.key_path')
if [ "$d" = '/etc/s-box/private.key' ]; then
c_c='/root/ygkkkca/cert.crt'
d_d='/root/ygkkkca/private.key'
else
c_c='/etc/s-box/cert.pem'
d_d='/etc/s-box/private.key'
fi
echo $sbfiles | xargs -n1 sed -i "79s#$c#$c_c#"
echo $sbfiles | xargs -n1 sed -i "80s#$d#$d_d#"
restartsb && sbshare > /dev/null 2>&1
blue "Hysteria2协议域名证书更换完毕"
else
red "当前未申请域名证书，不可切换。主菜单选择12，执行Acme证书申请" && sleep 2 && sb
fi
elif [ "$menu" = "4" ]; then
if [ -f /root/ygkkkca/ca.log ]; then
c=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[3].tls.certificate_path')
d=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[3].tls.key_path')
if [ "$d" = '/etc/s-box/private.key' ]; then
c_c='/root/ygkkkca/cert.crt'
d_d='/root/ygkkkca/private.key'
else
c_c='/etc/s-box/cert.pem'
d_d='/etc/s-box/private.key'
fi
echo $sbfiles | xargs -n1 sed -i "102s#$c#$c_c#"
echo $sbfiles | xargs -n1 sed -i "103s#$d#$d_d#"
restartsb && sbshare > /dev/null 2>&1
blue "Tuic5协议域名证书更换完毕"
else
red "当前未申请域名证书，不可切换。主菜单选择12，执行Acme证书申请" && sleep 2 && sb
fi
elif [ "$menu" = "5" ]; then
if [ -f /root/ygkkkca/ca.log ]; then
c=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[4].tls.certificate_path')
d=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[4].tls.key_path')
if [ "$d" = '/etc/s-box/private.key' ]; then
c_c='/root/ygkkkca/cert.crt'
d_d='/root/ygkkkca/private.key'
else
c_c='/etc/s-box/cert.pem'
d_d='/etc/s-box/private.key'
fi
echo $sbfiles | xargs -n1 sed -i "119s#$c#$c_c#"
echo $sbfiles | xargs -n1 sed -i "120s#$d#$d_d#"
restartsb && sbshare > /dev/null 2>&1
blue "Anytls协议域名证书更换完毕"
else
red "当前未申请域名证书，不可切换。主菜单选择12，执行Acme证书申请" && sleep 2 && sb
fi
else
sb
fi
}

allports(){
vl_port=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[0].listen_port')
vm_port=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[1].listen_port')
hy2_port=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[2].listen_port')
tu5_port=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[3].listen_port')
an_port=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[4].listen_port')
hy2_ports=$(iptables -t nat -nL --line 2>/dev/null | grep -w "$hy2_port" | awk '{print $8}' | sed 's/dpts://; s/dpt://' | tr '\n' ',' | sed 's/,$//')
tu5_ports=$(iptables -t nat -nL --line 2>/dev/null | grep -w "$tu5_port" | awk '{print $8}' | sed 's/dpts://; s/dpt://' | tr '\n' ',' | sed 's/,$//')
[[ -n $hy2_ports ]] && hy2zfport="$hy2_ports" || hy2zfport="未添加"
[[ -n $tu5_ports ]] && tu5zfport="$tu5_ports" || tu5zfport="未添加"
}

changeport(){
sbactive
allports
fports(){
readp "\n请输入转发的端口范围 (1000-65535范围内，格式为 小数字:大数字)：" rangeport
if [[ $rangeport =~ ^([1-9][0-9]{3,4}:[1-9][0-9]{3,4})$ ]]; then
b=${rangeport%%:*}
c=${rangeport##*:}
if [[ $b -ge 1000 && $b -le 65535 && $c -ge 1000 && $c -le 65535 && $b -lt $c ]]; then
iptables -t nat -A PREROUTING -p udp --dport $rangeport -j DNAT --to-destination :$port
ip6tables -t nat -A PREROUTING -p udp --dport $rangeport -j DNAT --to-destination :$port
netfilter-persistent save >/dev/null 2>&1
service iptables save >/dev/null 2>&1
blue "已确认转发的端口范围：$rangeport"
else
red "输入的端口范围不在有效范围内" && fports
fi
else
red "输入格式不正确。格式为 小数字:大数字" && fports
fi
echo
}
fport(){
readp "\n请输入一个转发的端口 (1000-65535范围内)：" onlyport
if [[ $onlyport -ge 1000 && $onlyport -le 65535 ]]; then
iptables -t nat -A PREROUTING -p udp --dport $onlyport -j DNAT --to-destination :$port
ip6tables -t nat -A PREROUTING -p udp --dport $onlyport -j DNAT --to-destination :$port
netfilter-persistent save >/dev/null 2>&1
service iptables save >/dev/null 2>&1
blue "已确认转发的端口：$onlyport"
else
blue "输入的端口不在有效范围内" && fport
fi
echo
}

hy2deports(){
allports
hy2_ports=$(echo "$hy2_ports" | sed 's/,/,/g')
IFS=',' read -ra ports <<< "$hy2_ports"
for port in "${ports[@]}"; do
iptables -t nat -D PREROUTING -p udp --dport $port -j DNAT --to-destination :$hy2_port
ip6tables -t nat -D PREROUTING -p udp --dport $port -j DNAT --to-destination :$hy2_port
done
netfilter-persistent save >/dev/null 2>&1
service iptables save >/dev/null 2>&1
}
tu5deports(){
allports
tu5_ports=$(echo "$tu5_ports" | sed 's/,/,/g')
IFS=',' read -ra ports <<< "$tu5_ports"
for port in "${ports[@]}"; do
iptables -t nat -D PREROUTING -p udp --dport $port -j DNAT --to-destination :$tu5_port
ip6tables -t nat -D PREROUTING -p udp --dport $port -j DNAT --to-destination :$tu5_port
done
netfilter-persistent save >/dev/null 2>&1
service iptables save >/dev/null 2>&1
}

allports
green "Vless-reality、Vmess-ws、Anytls仅能更改唯一的端口，vmess-ws注意Argo端口重置"
green "Hysteria2与Tuic5支持更改主端口，也支持增删多个转发端口"
green "Hysteria2支持端口跳跃，且与Tuic5都支持多端口复用"
echo
green "1：Vless-reality协议 ${yellow}端口:$vl_port${plain}"
green "2：Vmess-ws协议 ${yellow}端口:$vm_port${plain}"
green "3：Hysteria2协议 ${yellow}端口:$hy2_port  转发多端口: $hy2zfport${plain}"
green "4：Tuic5协议 ${yellow}端口:$tu5_port  转发多端口: $tu5zfport${plain}"
if [[ "$sbnh" != "1.10" ]]; then
green "5：Anytls协议 ${yellow}端口:$an_port${plain}"
fi
green "0：返回上层"
readp "请选择要变更端口的协议：" menu
if [ "$menu" = "1" ]; then
vlport
echo $sbfiles | xargs -n1 sed -i "14s/$vl_port/$port_vl_re/"
restartsb && sbshare > /dev/null 2>&1
blue "Vless-reality端口更改完成"
echo
elif [ "$menu" = "5" ]; then
anport
echo $sbfiles | xargs -n1 sed -i "110s/$an_port/$port_an/"
restartsb && sbshare > /dev/null 2>&1
blue "Anytls端口更改完成"
echo
elif [ "$menu" = "2" ]; then
vmport
echo $sbfiles | xargs -n1 sed -i "41s/$vm_port/$port_vm_ws/"
restartsb && sbshare > /dev/null 2>&1
blue "Vmess-ws端口更改完成"
tls=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[1].tls.enabled')
if [[ "$tls" = "false" ]]; then
blue "切记：如果Argo使用中，临时隧道必须重置，固定隧道的CF设置界面端口必须修改为$port_vm_ws"
else
blue "因TLS已开启，当前Argo隧道已不支持开启"
fi
echo
elif [ "$menu" = "3" ]; then
green "1：更换Hysteria2主端口 (原多端口自动重置删除)"
green "2：添加Hysteria2多端口"
green "3：重置删除Hysteria2多端口"
green "0：返回上层"
readp "请选择【0-3】：" menu
if [ "$menu" = "1" ]; then
if [ -n "$hy2_ports" ]; then
hy2deports
hy2port
echo $sbfiles | xargs -n1 sed -i "67s/$hy2_port/$port_hy2/"
restartsb && sbshare > /dev/null 2>&1
else
hy2port
echo $sbfiles | xargs -n1 sed -i "67s/$hy2_port/$port_hy2/"
restartsb && sbshare > /dev/null 2>&1
fi
blue "Hysteria2端口更改完成"
elif [ "$menu" = "2" ]; then
green "1：添加Hysteria2范围端口"
green "2：添加Hysteria2单端口"
green "0：返回上层"
readp "请选择【0-2】：" menu
port=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[2].listen_port')
if [ "$menu" = "1" ]; then
fports && sbshare > /dev/null 2>&1 && changeport
elif [ "$menu" = "2" ]; then
fport && sbshare > /dev/null 2>&1 && changeport
else
changeport
fi
elif [ "$menu" = "3" ]; then
if [ -n "$hy2_ports" ]; then
hy2deports && sbshare > /dev/null 2>&1 yellow "Hysteria2多端口已删除" && changeport
else
sbshare > /dev/null 2>&1 && yellow "Hysteria2未设置多端口" && changeport
fi
else
changeport
fi

elif [ "$menu" = "4" ]; then
green "1：更换Tuic5主端口 (原多端口自动重置删除)"
green "2：添加Tuic5多端口"
green "3：重置删除Tuic5多端口"
green "0：返回上层"
readp "请选择【0-3】：" menu
if [ "$menu" = "1" ]; then
if [ -n "$tu5_ports" ]; then
tu5deports
tu5port
echo $sbfiles | xargs -n1 sed -i "89s/$tu5_port/$port_tu/"
restartsb && sbshare > /dev/null 2>&1
else
tu5port
echo $sbfiles | xargs -n1 sed -i "89s/$tu5_port/$port_tu/"
restartsb && sbshare > /dev/null 2>&1
fi
blue "Tuic5端口更改完成"
elif [ "$menu" = "2" ]; then
green "1：添加Tuic5范围端口"
green "2：添加Tuic5单端口"
green "0：返回上层"
readp "请选择【0-2】：" menu
port=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[3].listen_port')
if [ "$menu" = "1" ]; then
fports && sbshare > /dev/null 2>&1 && changeport
elif [ "$menu" = "2" ]; then
fport && sbshare > /dev/null 2>&1 && changeport
else
changeport
fi
elif [ "$menu" = "3" ]; then
if [ -n "$tu5_ports" ]; then
tu5deports && sbshare > /dev/null 2>&1 yellow "Tuic5多端口已删除" && changeport
else
sbshare > /dev/null 2>&1 && yellow "Tuic5未设置多端口" && changeport
fi
else
changeport
fi
else
sb
fi
}

changeuuid(){
echo
olduuid=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[0].users[0].uuid')
oldvmpath=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[1].transport.path')
green "全协议的uuid (密码)：$olduuid"
green "Vmess的path路径：$oldvmpath"
echo
yellow "1：自定义全协议的uuid (密码)"
yellow "2：自定义Vmess的path路径"
yellow "0：返回上层"
readp "请选择【0-2】：" menu
if [ "$menu" = "1" ]; then
readp "输入uuid，必须是uuid格式，不懂就回车(重置并随机生成uuid)：" menu
if [ -z "$menu" ]; then
uuid=$(/etc/s-box/sing-box generate uuid)
else
uuid=$menu
fi
echo $sbfiles | xargs -n1 sed -i "s/$olduuid/$uuid/g"
restartsb && sbshare > /dev/null 2>&1
blue "已确认uuid (密码)：${uuid}" 
blue "已确认Vmess的path路径：$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[1].transport.path')"
elif [ "$menu" = "2" ]; then
readp "输入Vmess的path路径，回车表示不变：" menu
if [ -z "$menu" ]; then
echo
else
vmpath=$menu
echo $sbfiles | xargs -n1 sed -i "50s#$oldvmpath#$vmpath#g"
restartsb && sbshare > /dev/null 2>&1
fi
blue "已确认Vmess的path路径：$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[1].transport.path')"
else
changeserv
fi
}

changeip(){
if [[ "$sbnh" == "1.10" ]]; then
v4v6
chip(){
rpip=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.outbounds[0].domain_strategy')
sed -i "111s/$rpip/$rrpip/g" /etc/s-box/sb10.json
cp /etc/s-box/sb10.json /etc/s-box/sb.json
restartsb
}
readp "1. IPV4优先\n2. IPV6优先\n3. 仅IPV4\n4. 仅IPV6\n请选择：" choose
if [[ $choose == "1" && -n $v4 ]]; then
rrpip="prefer_ipv4" && chip && v4_6="IPV4优先($v4)"
elif [[ $choose == "2" && -n $v6 ]]; then
rrpip="prefer_ipv6" && chip && v4_6="IPV6优先($v6)"
elif [[ $choose == "3" && -n $v4 ]]; then
rrpip="ipv4_only" && chip && v4_6="仅IPV4($v4)"
elif [[ $choose == "4" && -n $v6 ]]; then
rrpip="ipv6_only" && chip && v4_6="仅IPV6($v6)"
else 
red "当前不存在你选择的IPV4/IPV6地址，或者输入错误" && changeip
fi
blue "当前已更换的IP优先级：${v4_6}" && sb
else
red "仅支持1.10.7内核可用" && exit
fi
}

tgsbshow(){
echo
yellow "1：重置/设置Telegram机器人的Token、用户ID"
yellow "0：返回上层"
readp "请选择【0-1】：" menu
if [ "$menu" = "1" ]; then
rm -rf /etc/s-box/sbtg.sh
readp "输入Telegram机器人Token: " token
telegram_token=$token
readp "输入Telegram机器人用户ID: " userid
telegram_id=$userid
echo '#!/bin/bash
export LANG=en_US.UTF-8
sbnh=$(/etc/s-box/sing-box version 2>/dev/null | awk '/version/{print $NF}' 2>/dev/null | cut -d '.' -f 1,2)
total_lines=$(wc -l < /etc/s-box/clmi.yaml)
half=$((total_lines / 2))
head -n $half /etc/s-box/clmi.yaml > /etc/s-box/clash_meta_client1.txt
tail -n +$((half + 1)) /etc/s-box/clmi.yaml > /etc/s-box/clash_meta_client2.txt

total_lines=$(wc -l < /etc/s-box/sbox.json)
quarter=$((total_lines / 4))
head -n $quarter /etc/s-box/sbox.json > /etc/s-box/sing_box_client1.txt
tail -n +$((quarter + 1)) /etc/s-box/sbox.json | head -n $quarter > /etc/s-box/sing_box_client2.txt
tail -n +$((2 * quarter + 1)) /etc/s-box/sbox.json | head -n $quarter > /etc/s-box/sing_box_client3.txt
tail -n +$((3 * quarter + 1)) /etc/s-box/sbox.json > /etc/s-box/sing_box_client4.txt

m1=$(cat /etc/s-box/vl_reality.txt 2>/dev/null)
m2=$(cat /etc/s-box/vm_ws.txt 2>/dev/null)
m3=$(cat /etc/s-box/vm_ws_argols.txt 2>/dev/null)
m3_5=$(cat /etc/s-box/vm_ws_argogd.txt 2>/dev/null)
m4=$(cat /etc/s-box/vm_ws_tls.txt 2>/dev/null)
m5=$(cat /etc/s-box/hy2.txt 2>/dev/null)
m6=$(cat /etc/s-box/tuic5.txt 2>/dev/null)
m7=$(cat /etc/s-box/sing_box_client1.txt 2>/dev/null)
m7_5=$(cat /etc/s-box/sing_box_client2.txt 2>/dev/null)
m7_5_5=$(cat /etc/s-box/sing_box_client3.txt 2>/dev/null)
m7_5_5_5=$(cat /etc/s-box/sing_box_client4.txt 2>/dev/null)
m8=$(cat /etc/s-box/clash_meta_client1.txt 2>/dev/null)
m8_5=$(cat /etc/s-box/clash_meta_client2.txt 2>/dev/null)
m9=$(cat /etc/s-box/sing_box_gitlab.txt 2>/dev/null)
m10=$(cat /etc/s-box/clash_meta_gitlab.txt 2>/dev/null)
m11=$(cat /etc/s-box/jhsub.txt 2>/dev/null)
m12=$(cat /etc/s-box/an.txt 2>/dev/null)
message_text_m1=$(echo "$m1")
message_text_m2=$(echo "$m2")
message_text_m3=$(echo "$m3")
message_text_m3_5=$(echo "$m3_5")
message_text_m4=$(echo "$m4")
message_text_m5=$(echo "$m5")
message_text_m6=$(echo "$m6")
message_text_m7=$(echo "$m7")
message_text_m7_5=$(echo "$m7_5")
message_text_m7_5_5=$(echo "$m7_5_5")
message_text_m7_5_5_5=$(echo "$m7_5_5_5")
message_text_m8=$(echo "$m8")
message_text_m8_5=$(echo "$m8_5")
message_text_m9=$(echo "$m9")
message_text_m10=$(echo "$m10")
message_text_m11=$(echo "$m11")
message_text_m12=$(echo "$m12")
MODE=HTML
URL="https://api.telegram.org/bottelegram_token/sendMessage"
res=$(timeout 20s curl -s -X POST $URL -d chat_id=telegram_id  -d parse_mode=${MODE} --data-urlencode "text=🚀【 Vless-reality-vision 分享链接 】：支持v2rayng、Throne "$'"'"'\n\n'"'"'"${message_text_m1}")
if [[ -f /etc/s-box/vm_ws.txt ]]; then
res=$(timeout 20s curl -s -X POST $URL -d chat_id=telegram_id  -d parse_mode=${MODE} --data-urlencode "text=🚀【 Vmess-ws 分享链接 】：支持v2rayng、Throne "$'"'"'\n\n'"'"'"${message_text_m2}")
fi
if [[ -f /etc/s-box/vm_ws_argols.txt ]]; then
res=$(timeout 20s curl -s -X POST $URL -d chat_id=telegram_id  -d parse_mode=${MODE} --data-urlencode "text=🚀【 Vmess-ws(tls)+Argo临时域名分享链接 】：支持v2rayng、Throne "$'"'"'\n\n'"'"'"${message_text_m3}")
fi
if [[ -f /etc/s-box/vm_ws_argogd.txt ]]; then
res=$(timeout 20s curl -s -X POST $URL -d chat_id=telegram_id  -d parse_mode=${MODE} --data-urlencode "text=🚀【 Vmess-ws(tls)+Argo固定域名分享链接 】：支持v2rayng、Throne "$'"'"'\n\n'"'"'"${message_text_m3_5}")
fi
if [[ -f /etc/s-box/vm_ws_tls.txt ]]; then
res=$(timeout 20s curl -s -X POST $URL -d chat_id=telegram_id  -d parse_mode=${MODE} --data-urlencode "text=🚀【 Vmess-ws-tls 分享链接 】：支持v2rayng、Throne "$'"'"'\n\n'"'"'"${message_text_m4}")
fi
res=$(timeout 20s curl -s -X POST $URL -d chat_id=telegram_id  -d parse_mode=${MODE} --data-urlencode "text=🚀【 Hysteria-2 分享链接 】：支持v2rayng、Throne "$'"'"'\n\n'"'"'"${message_text_m5}")
res=$(timeout 20s curl -s -X POST $URL -d chat_id=telegram_id  -d parse_mode=${MODE} --data-urlencode "text=🚀【 Tuic-v5 分享链接 】：支持Throne "$'"'"'\n\n'"'"'"${message_text_m6}")
if [[ "$sbnh" != "1.10" ]]; then
res=$(timeout 20s curl -s -X POST $URL -d chat_id=telegram_id  -d parse_mode=${MODE} --data-urlencode "text=🚀【 Anytls 分享链接 】：仅最新内核可用 "$'"'"'\n\n'"'"'"${message_text_m12}")
fi
if [[ -f /etc/s-box/sing_box_gitlab.txt ]]; then
res=$(timeout 20s curl -s -X POST $URL -d chat_id=telegram_id  -d parse_mode=${MODE} --data-urlencode "text=🚀【 Sing-box 订阅链接 】：支持SFA、SFW、SFI "$'"'"'\n\n'"'"'"${message_text_m9}")
else
res=$(timeout 20s curl -s -X POST $URL -d chat_id=telegram_id  -d parse_mode=${MODE} --data-urlencode "text=🚀【 Sing-box 配置文件(4段) 】：支持SFA、SFW、SFI "$'"'"'\n\n'"'"'"${message_text_m7}")
res=$(timeout 20s curl -s -X POST $URL -d chat_id=telegram_id  -d parse_mode=${MODE} --data-urlencode "text=${message_text_m7_5}")
res=$(timeout 20s curl -s -X POST $URL -d chat_id=telegram_id  -d parse_mode=${MODE} --data-urlencode "text=${message_text_m7_5_5}")
res=$(timeout 20s curl -s -X POST $URL -d chat_id=telegram_id  -d parse_mode=${MODE} --data-urlencode "text=${message_text_m7_5_5_5}")
fi

if [[ -f /etc/s-box/clash_meta_gitlab.txt ]]; then
res=$(timeout 20s curl -s -X POST $URL -d chat_id=telegram_id  -d parse_mode=${MODE} --data-urlencode "text=🚀【 Mihomo 订阅链接 】：支持Mihomo相关客户端 "$'"'"'\n\n'"'"'"${message_text_m10}")
else
res=$(timeout 20s curl -s -X POST $URL -d chat_id=telegram_id  -d parse_mode=${MODE} --data-urlencode "text=🚀【 Mihomo 配置文件(2段) 】：支持Mihomo相关客户端 "$'"'"'\n\n'"'"'"${message_text_m8}")
res=$(timeout 20s curl -s -X POST $URL -d chat_id=telegram_id  -d parse_mode=${MODE} --data-urlencode "text=${message_text_m8_5}")
fi
res=$(timeout 20s curl -s -X POST $URL -d chat_id=telegram_id  -d parse_mode=${MODE} --data-urlencode "text=🚀【 聚合节点 】：支持Throne "$'"'"'\n\n'"'"'"${message_text_m11}")

if [ $? == 124 ];then
echo TG_api请求超时,请检查网络是否重启完成并是否能够访问TG
fi
resSuccess=$(echo "$res" | jq -r ".ok")
if [[ $resSuccess = "true" ]]; then
echo "TG推送成功";
else
echo "TG推送失败，请检查TG机器人Token和ID";
fi
' > /etc/s-box/sbtg.sh
sed -i "s/telegram_token/$telegram_token/g" /etc/s-box/sbtg.sh
sed -i "s/telegram_id/$telegram_id/g" /etc/s-box/sbtg.sh
green "设置完成！请确保TG机器人已处于激活状态！"
tgnotice
else
changeserv
fi
}

tgnotice(){
if [[ -f /etc/s-box/sbtg.sh ]]; then
green "请稍等5秒，TG机器人准备推送……"
sbshare > /dev/null 2>&1
bash /etc/s-box/sbtg.sh
else
yellow "未设置TG通知功能"
fi
exit
}

changeserv(){
sbactive
echo
green "Sing-box配置变更选择如下:"
readp "1：更换Reality域名伪装地址、切换自签证书与Acme域名证书、开关TLS\n2：更换全协议UUID(密码)、Vmess-Path路径\n3：设置Argo临时隧道、固定隧道\n4：切换IPV4或IPV6的代理优先级 (仅 1.10.7 内核可用)\n5：设置Telegram推送节点通知\n6：更换Warp-wireguard出站账户\n7：设置Gitlab订阅分享链接\n8：设置本地IP订阅分享链接\n9：设置所有Vmess节点的CDN优选地址\n0：返回上层\n请选择【0-9】：" menu
if [ "$menu" = "1" ];then
changeym
elif [ "$menu" = "2" ];then
changeuuid
elif [ "$menu" = "3" ];then
cfargo_ym
elif [ "$menu" = "4" ];then
changeip
elif [ "$menu" = "5" ];then
tgsbshow
elif [ "$menu" = "6" ];then
changewg
elif [ "$menu" = "7" ];then
gitlabsub
elif [ "$menu" = "8" ];then
ipsub
elif [ "$menu" = "9" ];then
vmesscfadd
else 
sb
fi
}

ipsub(){
subtokenipsub(){
echo
readp "输入订阅链接路径密码（回车表示使用当前UUID）：" menu
if [ -z "$menu" ]; then
subtoken="$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[0].users[0].uuid')"
else
subtoken="$menu"
fi
rm -rf /root/websbox/"$(cat /etc/s-box/subtoken.log 2>/dev/null)"
echo $subtoken > /etc/s-box/subtoken.log
green "订阅链接路径密码：$(cat /etc/s-box/subtoken.log 2>/dev/null)"
}
subportipsub(){
echo
while true; do
readp "输入未被占用且可用的订阅链接端口（回车表示随机端口，10443为HTTPS订阅专用不可用）：" menu
if [ -z "$menu" ]; then
subport=$(shuf -i 10000-65535 -n 1)
else
subport="$menu"
fi
if [ "$subport" = "${SB_OPT_HTTPS_PORT:-10443}" ]; then
yellow "10443 是 HTTPS 訂閱專用端口，本地IP訂閱不能用，請換一個"
continue
fi
break
done
echo $subport > /etc/s-box/subport.log
green "订阅链接端口：$(cat /etc/s-box/subport.log 2>/dev/null)"
}
echo
yellow "1：重置安装本地IP订阅链接"
yellow "2：更换订阅链接路径密码"
yellow "3：更换订阅链接端口"
yellow "4：卸载本地IP订阅链接"
yellow "0：返回上层"
readp "请选择【0-4】：" menu
if [ "$menu" = "1" ]; then
subtokenipsub && subportipsub
elif [ "$menu" = "2" ];then
subtokenipsub
elif [ "$menu" = "3" ];then
subportipsub
elif [ "$menu" = "4" ];then
kill -15 $(pgrep -f 'websbox' 2>/dev/null) >/dev/null 2>&1
crontab -l 2>/dev/null > /tmp/crontab.tmp
sed -i '/websbox/d' /tmp/crontab.tmp
crontab /tmp/crontab.tmp >/dev/null 2>&1
rm /tmp/crontab.tmp
rm -rf /root/websbox
rm -rf /etc/local.d/alpinesub.start
green "本地IP订阅链接已卸载完成" && sleep 3 && exit
else
changeserv
fi
echo
green "请稍后…………"
kill -15 $(pgrep -f 'websbox' 2>/dev/null) >/dev/null 2>&1
mkdir -p /root/websbox/"$(cat /etc/s-box/subtoken.log 2>/dev/null)"
ln -sf /etc/s-box/clmi.yaml /root/websbox/"$(cat /etc/s-box/subtoken.log 2>/dev/null)"/clmi.yaml
ln -sf /etc/s-box/sbox.json /root/websbox/"$(cat /etc/s-box/subtoken.log 2>/dev/null)"/sbox.json
ln -sf /etc/s-box/jhsub.txt /root/websbox/"$(cat /etc/s-box/subtoken.log 2>/dev/null)"/jhsub.txt
if command -v apk >/dev/null 2>&1; then
busybox-extras httpd -f -p "$(cat /etc/s-box/subport.log 2>/dev/null)" -h /root/websbox > /dev/null 2>&1 &
else
busybox httpd -f -p "$(cat /etc/s-box/subport.log 2>/dev/null)" -h /root/websbox > /dev/null 2>&1 &
fi
sleep 5
if command -v apk >/dev/null 2>&1; then
cat > /etc/local.d/alpinesub.start <<'EOF'
#!/bin/bash
sleep 10
busybox-extras httpd -f -p $(cat /etc/s-box/subport.log 2>/dev/null) -h /root/websbox > /dev/null 2>&1 &
EOF
chmod +x /etc/local.d/alpinesub.start
rc-update add local default >/dev/null 2>&1
else
crontab -l 2>/dev/null > /tmp/crontab.tmp
sed -i '/websbox/d' /tmp/crontab.tmp
echo '@reboot sleep 10 && /bin/bash -c "busybox httpd -f -p $(cat /etc/s-box/subport.log 2>/dev/null) -h /root/websbox > /dev/null 2>&1 &"' >> /tmp/crontab.tmp
crontab /tmp/crontab.tmp >/dev/null 2>&1
rm /tmp/crontab.tmp
fi
opt_https_sub_sync
opt_https_sub_setup
[[ -f /etc/s-box/6in1-flclash.yaml ]] && opt_naive_nginx
sbshare > /dev/null 2>&1
sleep 1 && green "本地IP订阅链接已更新完成" && sleep 3 && sb
}

vmesscfadd(){
echo
green "推荐使用稳定的世界大厂或组织的官方CDN域名作为CDN优选地址："
blue "cloudflare-ech.com"
blue "www.visa.com.sg"
blue "www.wto.org"
blue "www.shopify.com"
blue "yg1.ygkkk.dpdns.org (yg1中的1，可换为1-13中任意数字)"
echo
yellow "恢复默认操作：选项1设置为VPS的IP或者解析的域名，选项2设置为www.bing.com或者解析的域名"
echo
yellow "1：自定义Vmess-ws(tls)主协议节点的CDN优选地址"
yellow "2：针对选项1，重置客户端host/sni域名(IP解析到CF上的域名)"
yellow "3：自定义Vmess-ws(tls)-Argo节点的CDN优选地址"
yellow "0：返回上层"
readp "请选择【0-3】：" menu
if [ "$menu" = "1" ]; then
echo
green "请确保VPS的IP已解析到Cloudflare的域名上"
if [[ ! -f /etc/s-box/cfymjx.txt ]] 2>/dev/null; then
readp "输入客户端host/sni域名(IP解析到CF上的域名)：" menu
echo "$menu" > /etc/s-box/cfymjx.txt
fi
echo
readp "输入自定义的优选IP/域名：" menu
echo "$menu" > /etc/s-box/cfvmadd_local.txt
sbshare > /dev/null 2>&1
green "设置成功，选择主菜单9进行节点配置更新" && sleep 2 && vmesscfadd
elif  [ "$menu" = "2" ]; then
rm -rf /etc/s-box/cfymjx.txt
sbshare > /dev/null 2>&1
green "重置成功，可选择1重新设置" && sleep 2 && vmesscfadd
elif  [ "$menu" = "3" ]; then
readp "输入自定义的优选IP/域名：" menu
echo "$menu" > /etc/s-box/cfvmadd_argo.txt
sbshare > /dev/null 2>&1
green "设置成功，选择主菜单9进行节点配置更新" && sleep 2 && vmesscfadd
else
changeserv
fi
}

gitlabsub(){
echo
green "请确保Gitlab官网上已建立项目，已开启推送功能，已获取访问令牌"
yellow "1：重置/设置Gitlab订阅链接"
yellow "0：返回上层"
readp "请选择【0-1】：" menu
if [ "$menu" = "1" ]; then
cd /etc/s-box
readp "输入登录邮箱: " email
readp "输入访问令牌: " token
readp "输入用户名: " userid
readp "输入项目名: " project
echo
green "多台VPS共用一个令牌及项目名，可创建多个分支订阅链接"
green "回车跳过表示不新建，仅使用主分支main订阅链接(首台VPS建议回车跳过)"
readp "新建分支名称: " gitlabml
echo
if [[ -z "$gitlabml" ]]; then
gitlab_ml=''
git_sk=main
rm -rf /etc/s-box/gitlab_ml_ml
else
gitlab_ml=":${gitlabml}"
git_sk="${gitlabml}"
echo "${gitlab_ml}" > /etc/s-box/gitlab_ml_ml
fi
echo "$token" > /etc/s-box/gitlabtoken.txt
rm -rf /etc/s-box/.git
git init >/dev/null 2>&1
git add sbox.json clmi.yaml jhsub.txt >/dev/null 2>&1
git config --global user.email "${email}" >/dev/null 2>&1
git config --global user.name "${userid}" >/dev/null 2>&1
git commit -m "commit_add_$(date +"%F %T")" >/dev/null 2>&1
branches=$(git branch)
if [[ $branches == *master* ]]; then
git branch -m master main >/dev/null 2>&1
fi
git remote add origin https://${token}@gitlab.com/${userid}/${project}.git >/dev/null 2>&1
if [[ $(ls -a | grep '^\.git$') ]]; then
cat > /etc/s-box/gitpush.sh <<EOF
#!/usr/bin/expect
spawn bash -c "git push -f origin main${gitlab_ml}"
expect "Password for 'https://$(cat /etc/s-box/gitlabtoken.txt 2>/dev/null)@gitlab.com':"
send "$(cat /etc/s-box/gitlabtoken.txt 2>/dev/null)\r"
interact
EOF
chmod +x gitpush.sh
./gitpush.sh "git push -f origin main${gitlab_ml}" cat /etc/s-box/gitlabtoken.txt >/dev/null 2>&1
echo "https://gitlab.com/api/v4/projects/${userid}%2F${project}/repository/files/sbox.json/raw?ref=${git_sk}&private_token=${token}" > /etc/s-box/sing_box_gitlab.txt
echo "https://gitlab.com/api/v4/projects/${userid}%2F${project}/repository/files/clmi.yaml/raw?ref=${git_sk}&private_token=${token}" > /etc/s-box/clash_meta_gitlab.txt
echo "https://gitlab.com/api/v4/projects/${userid}%2F${project}/repository/files/jhsub.txt/raw?ref=${git_sk}&private_token=${token}" > /etc/s-box/jh_sub_gitlab.txt
clsbshow
else
yellow "设置Gitlab订阅链接失败，请反馈"
fi
cd
else
changeserv
fi
}

gitlabsubgo(){
cd /etc/s-box
if [[ $(ls -a | grep '^\.git$') ]]; then
if [ -f /etc/s-box/gitlab_ml_ml ]; then
gitlab_ml=$(cat /etc/s-box/gitlab_ml_ml)
fi
git rm --cached sbox.json clmi.yaml jhsub.txt >/dev/null 2>&1
git commit -m "commit_rm_$(date +"%F %T")" >/dev/null 2>&1
git add sbox.json clmi.yaml jhsub.txt >/dev/null 2>&1
git commit -m "commit_add_$(date +"%F %T")" >/dev/null 2>&1
chmod +x gitpush.sh
./gitpush.sh "git push -f origin main${gitlab_ml}" cat /etc/s-box/gitlabtoken.txt >/dev/null 2>&1
clsbshow
else
yellow "未设置Gitlab订阅链接"
fi
cd
}

clsbshow(){
green "当前Sing-box节点已更新并推送"
green "Sing-box订阅链接如下："
blue "$(cat /etc/s-box/sing_box_gitlab.txt 2>/dev/null)"
echo
green "Sing-box订阅链接二维码如下："
qrencode -o - -t ANSIUTF8 "$(cat /etc/s-box/sing_box_gitlab.txt 2>/dev/null)"
echo
echo "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
echo
green "当前Mihomo节点配置已更新并推送"
green "Mihomo订阅链接如下："
blue "$(cat /etc/s-box/clash_meta_gitlab.txt 2>/dev/null)"
echo
green "Mihomo订阅链接二维码如下："
qrencode -o - -t ANSIUTF8 "$(cat /etc/s-box/clash_meta_gitlab.txt 2>/dev/null)"
echo
echo "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
echo
green "当前聚合节点配置已更新并推送"
green "订阅链接如下："
blue "$(cat /etc/s-box/jh_sub_gitlab.txt 2>/dev/null)"
echo
yellow "可以在网页上输入订阅链接查看配置内容，如果无配置内容，请自检Gitlab相关设置并重置"
echo
}

warpwg(){
warpcode(){
reg(){
keypair=$(openssl genpkey -algorithm X25519 | openssl pkey -text -noout)
private_key=$(echo "$keypair" | awk '/priv:/{flag=1; next} /pub:/{flag=0} flag' | tr -d '[:space:]' | xxd -r -p | base64)
public_key=$(echo "$keypair" | awk '/pub:/{flag=1} flag' | tr -d '[:space:]' | xxd -r -p | base64)
response=$(curl -sL --tlsv1.3 --connect-timeout 3 --max-time 5 \
-X POST 'https://api.cloudflareclient.com/v0a2158/reg' \
-H 'CF-Client-Version: a-7.21-0721' \
-H 'Content-Type: application/json' \
-d '{
"key": "'"$public_key"'",
"tos": "'"$(date -u +'%Y-%m-%dT%H:%M:%S.000Z')"'"
}')
if [ -z "$response" ]; then
return 1
fi
echo "$response" | python3 -m json.tool 2>/dev/null | sed "/\"account_type\"/i\         \"private_key\": \"$private_key\","
}
reserved(){
reserved_str=$(echo "$warp_info" | grep 'client_id' | cut -d\" -f4)
reserved_hex=$(echo "$reserved_str" | base64 -d | xxd -p)
reserved_dec=$(echo "$reserved_hex" | fold -w2 | while read HEX; do printf '%d ' "0x${HEX}"; done | awk '{print "["$1", "$2", "$3"]"}')
echo -e "{\n    \"reserved_dec\": $reserved_dec,"
echo -e "    \"reserved_hex\": \"0x$reserved_hex\","
echo -e "    \"reserved_str\": \"$reserved_str\"\n}"
}
result() {
echo "$warp_reserved" | grep -P "reserved" | sed "s/ //g" | sed 's/:"/: "/g' | sed 's/:\[/: \[/g' | sed 's/\([0-9]\+\),\([0-9]\+\),\([0-9]\+\)/\1, \2, \3/' | sed 's/^"/    "/g' | sed 's/"$/",/g'
echo "$warp_info" | grep -P "(private_key|public_key|\"v4\": \"172.16.0.2\"|\"v6\": \"2)" | sed "s/ //g" | sed 's/:"/: "/g' | sed 's/^"/    "/g'
echo "}"
}
warp_info=$(reg) 
warp_reserved=$(reserved) 
result
}
output=$(warpcode)
if ! echo "$output" 2>/dev/null | grep -w "private_key" > /dev/null; then
v6=2606:4700:110:860e:738f:b37:f15:d38d
pvk=g9I2sgUH6OCbIBTehkEfVEnuvInHYZvPOFhWchMLSc4=
res=[33,217,129]
else
pvk=$(echo "$output" | sed -n 4p | awk '{print $2}' | tr -d ' "' | sed 's/.$//')
v6=$(echo "$output" | sed -n 7p | awk '{print $2}' | tr -d ' "')
res=$(echo "$output" | sed -n 1p | awk -F":" '{print $NF}' | tr -d ' ' | sed 's/.$//')
fi
blue "Private_key私钥：$pvk"
blue "IPV6地址：$v6"
blue "reserved值：$res"
}

changewg(){
[[ "$sbnh" == "1.10" ]] && num=10 || num=11
if [[ "$sbnh" == "1.10" ]]; then
wgipv6=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.outbounds[] | select(.type == "wireguard") | .local_address[1] | split("/")[0]')
wgprkey=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.outbounds[] | select(.type == "wireguard") | .private_key')
wgres=$(sed -n '165s/.*\[\(.*\)\].*/\1/p' /etc/s-box/sb.json)
wgip=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.outbounds[] | select(.type == "wireguard") | .server')
wgpo=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.outbounds[] | select(.type == "wireguard") | .server_port')
else
wgipv6=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.endpoints[] | .address[1] | split("/")[0]')
wgprkey=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.endpoints[] | .private_key')
wgres=$(sed -n '142s/.*\[\(.*\)\].*/\1/p' /etc/s-box/sb.json)
wgip=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.endpoints[] | .peers[].address')
wgpo=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.endpoints[] | .peers[].port')
fi
echo
green "当前warp-wireguard可更换的参数如下："
green "Private_key私钥：$wgprkey"
green "IPV6地址：$wgipv6"
green "Reserved值：$wgres"
green "对端IP：$wgip:$wgpo"
echo
yellow "1：更换warp-wireguard账户"
yellow "0：返回上层"
readp "请选择【0-1】：" menu
if [ "$menu" = "1" ]; then
green "最新随机生成普通warp-wireguard账户如下"
warpwg
echo
readp "输入自定义Private_key：" menu
sed -i "163s#$wgprkey#$menu#g" /etc/s-box/sb10.json
sed -i "132s#$wgprkey#$menu#g" /etc/s-box/sb11.json
readp "输入自定义IPV6地址：" menu
sed -i "161s/$wgipv6/$menu/g" /etc/s-box/sb10.json
sed -i "130s/$wgipv6/$menu/g" /etc/s-box/sb11.json
readp "输入自定义Reserved值 (格式：数字,数字,数字)，如无值则回车跳过：" menu
if [ -z "$menu" ]; then
menu=0,0,0
fi
sed -i "165s/$wgres/$menu/g" /etc/s-box/sb10.json
sed -i "142s/$wgres/$menu/g" /etc/s-box/sb11.json
rm -rf /etc/s-box/sb.json
cp /etc/s-box/sb${num}.json /etc/s-box/sb.json
restartsb
green "设置结束"
else
changeserv
fi
}

sbymfl(){
sbport=$(cat /etc/s-box/sbwpph.log 2>/dev/null | awk '{print $3}' | awk -F":" '{print $NF}') 
sbport=${sbport:-'40000'}
resv1=$(curl -sm3 --socks5 localhost:$sbport icanhazip.com)
resv2=$(curl -sm3 -x socks5h://localhost:$sbport icanhazip.com)
if [[ -z $resv1 && -z $resv2 ]]; then
warp_s4_ip='Socks5-IPV4未启动，黑名单模式'
warp_s6_ip='Socks5-IPV6未启动，黑名单模式'
else
warp_s4_ip='Socks5-IPV4可用'
warp_s6_ip='Socks5-IPV6自测'
fi
v4v6
if [[ -z $v4 ]]; then
vps_ipv4='无本地IPV4，黑名单模式'      
vps_ipv6="当前IP：$v6"
elif [[ -n $v4 &&  -n $v6 ]]; then
vps_ipv4="当前IP：$v4"    
vps_ipv6="当前IP：$v6"
else
vps_ipv4="当前IP：$v4"    
vps_ipv6='无本地IPV6，黑名单模式'
fi
unset swg4 swd4 swd6 swg6 ssd4 ssg4 ssd6 ssg6 sad4 sag4 sad6 sag6
wd4=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '(.route.rules[1].domain_suffix // []) | join(" ")')
wg4=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '(.route.rules[1].geosite // []) | join(" ")' 2>/dev/null)
if [[ "$wd4" == "yg_kkk" && ("$wg4" == "yg_kkk" || -z "$wg4") ]]; then
wfl4="${yellow}【warp出站IPV4可用】未分流${plain}"
else
if [[ "$wd4" != "yg_kkk" ]]; then
swd4="$wd4 "
fi
if [[ "$wg4" != "yg_kkk" ]]; then
swg4=$wg4
fi
wfl4="${yellow}【warp出站IPV4可用】已分流：$swd4$swg4${plain} "
fi

wd6=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '(.route.rules[2].domain_suffix // []) | join(" ")')
wg6=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '(.route.rules[2].geosite // []) | join(" ")' 2>/dev/null)
if [[ "$wd6" == "yg_kkk" && ("$wg6" == "yg_kkk"|| -z "$wg6") ]]; then
wfl6="${yellow}【warp出站IPV6自测】未分流${plain}"
else
if [[ "$wd6" != "yg_kkk" ]]; then
swd6="$wd6 "
fi
if [[ "$wg6" != "yg_kkk" ]]; then
swg6=$wg6
fi
wfl6="${yellow}【warp出站IPV6自测】已分流：$swd6$swg6${plain} "
fi

sd4=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '(.route.rules[3].domain_suffix // []) | join(" ")')
sg4=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '(.route.rules[3].geosite // []) | join(" ")' 2>/dev/null)
if [[ "$sd4" == "yg_kkk" && ("$sg4" == "yg_kkk" || -z "$sg4") ]]; then
sfl4="${yellow}【$warp_s4_ip】未分流${plain}"
else
if [[ "$sd4" != "yg_kkk" ]]; then
ssd4="$sd4 "
fi
if [[ "$sg4" != "yg_kkk" ]]; then
ssg4=$sg4
fi
sfl4="${yellow}【$warp_s4_ip】已分流：$ssd4$ssg4${plain} "
fi

sd6=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '(.route.rules[4].domain_suffix // []) | join(" ")')
sg6=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '(.route.rules[4].geosite // []) | join(" ")' 2>/dev/null)
if [[ "$sd6" == "yg_kkk" && ("$sg6" == "yg_kkk" || -z "$sg6") ]]; then
sfl6="${yellow}【$warp_s6_ip】未分流${plain}"
else
if [[ "$sd6" != "yg_kkk" ]]; then
ssd6="$sd6 "
fi
if [[ "$sg6" != "yg_kkk" ]]; then
ssg6=$sg6
fi
sfl6="${yellow}【$warp_s6_ip】已分流：$ssd6$ssg6${plain} "
fi

ad4=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '(.route.rules[5].domain_suffix // []) | join(" ")' 2>/dev/null)
ag4=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '(.route.rules[5].geosite // []) | join(" ")' 2>/dev/null)
if [[ ("$ad4" == "yg_kkk" || -z "$ad4") && ("$ag4" == "yg_kkk" || -z "$ag4") ]]; then
adfl4="${yellow}【$vps_ipv4】未分流${plain}" 
else
if [[ "$ad4" != "yg_kkk" ]]; then
sad4="$ad4 "
fi
if [[ "$ag4" != "yg_kkk" ]]; then
sag4=$ag4
fi
adfl4="${yellow}【$vps_ipv4】已分流：$sad4$sag4${plain} "
fi

ad6=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '(.route.rules[6].domain_suffix // []) | join(" ")' 2>/dev/null)
ag6=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '(.route.rules[6].geosite // []) | join(" ")' 2>/dev/null)
if [[ ("$ad6" == "yg_kkk" || -z "$ad6") && ("$ag6" == "yg_kkk" || -z "$ag6") ]]; then
adfl6="${yellow}【$vps_ipv6】未分流${plain}" 
else
if [[ "$ad6" != "yg_kkk" ]]; then
sad6="$ad6 "
fi
if [[ "$ag6" != "yg_kkk" ]]; then
sag6=$ag6
fi
adfl6="${yellow}【$vps_ipv6】已分流：$sad6$sag6${plain} "
fi
}

changefl(){
sbactive
blue "对所有协议进行统一的域名分流"
blue "为确保分流可用，双栈IP（IPV4/IPV6）分流模式为优先模式"
blue "warp-wireguard默认开启 (选项1与2)"
blue "socks5需要在VPS安装warp官方客户端或者WARP-plus-Socks5-赛风VPN (选项3与4)"
blue "VPS本地出站分流(选项5与6)"
echo
[[ "$sbnh" == "1.10" ]] && blue "当前Sing-box内核支持geosite分流方式" || blue "当前Sing-box内核不支持geosite分流方式，仅支持分流2、3、5、6选项"
echo
yellow "注意："
yellow "一、后缀域名方式只能填域名 (例：谷歌网站填写：google.com googleapis.com)"
yellow "二、geosite方式须填写geosite规则名 (例：奈飞填写netflix ；迪士尼填写disney ；ChatGPT填写openai ；全局且绕过中国填写geolocation-!cn)"
yellow "三、同一个完整域名或者geosite切勿重复分流"
yellow "四、如分流通道中有个别通道无网络，所填分流为黑名单模式，即屏蔽该网站访问"
changef
}

changef(){
[[ "$sbnh" == "1.10" ]] && num=10 || num=11
sbymfl
echo
[[ "$sbnh" != "1.10" ]] && wfl4='暂不支持' sfl6='暂不支持' adfl4='暂不支持' adfl6='暂不支持'
green "1：重置warp-wireguard-ipv4优先分流域名 $wfl4"
green "2：重置warp-wireguard-ipv6优先分流域名 $wfl6"
green "3：重置warp-socks5-ipv4优先分流域名 $sfl4"
green "4：重置warp-socks5-ipv6优先分流域名 $sfl6"
green "5：重置VPS本地ipv4优先分流域名 $adfl4"
green "6：重置VPS本地ipv6优先分流域名 $adfl6"
green "0：返回上层"
echo
readp "请选择：" menu

if [ "$menu" = "1" ]; then
if [[ "$sbnh" == "1.10" ]]; then
readp "1：使用后缀域名方式\n2：使用geosite方式\n3：返回上层\n请选择：" menu
if [ "$menu" = "1" ]; then
readp "每个域名之间留空格，回车跳过表示重置清空warp-wireguard-ipv4的后缀域名方式的分流通道)：" w4flym
if [ -z "$w4flym" ]; then
w4flym='"yg_kkk"'
else
w4flym="$(echo "$w4flym" | sed 's/ /","/g')"
w4flym="\"$w4flym\""
fi
sed -i "184s/.*/$w4flym/" /etc/s-box/sb.json /etc/s-box/sb10.json
restartsb
changef
elif [ "$menu" = "2" ]; then
readp "每个域名之间留空格，回车跳过表示重置清空warp-wireguard-ipv4的geosite方式的分流通道)：" w4flym
if [ -z "$w4flym" ]; then
w4flym='"yg_kkk"'
else
w4flym="$(echo "$w4flym" | sed 's/ /","/g')"
w4flym="\"$w4flym\""
fi
sed -i "187s/.*/$w4flym/" /etc/s-box/sb.json /etc/s-box/sb10.json
restartsb
changef
else
changef
fi
else
yellow "遗憾！当前暂时只支持warp-wireguard-ipv6，如需要warp-wireguard-ipv4，请切换1.10系列内核" && exit
fi

elif [ "$menu" = "2" ]; then
readp "1：使用后缀域名方式\n2：使用geosite方式\n3：返回上层\n请选择：" menu
if [ "$menu" = "1" ]; then
readp "每个域名之间留空格，回车跳过表示重置清空warp-wireguard-ipv6的后缀域名方式的分流通道：" w6flym
if [ -z "$w6flym" ]; then
w6flym='"yg_kkk"'
else
w6flym="$(echo "$w6flym" | sed 's/ /","/g')"
w6flym="\"$w6flym\""
fi
sed -i "193s/.*/$w6flym/" /etc/s-box/sb10.json
sed -i "184s/.*/$w6flym/" /etc/s-box/sb11.json
sed -i "196s/.*/$w6flym/" /etc/s-box/sb11.json
cp /etc/s-box/sb${num}.json /etc/s-box/sb.json
restartsb
changef
elif [ "$menu" = "2" ]; then
if [[ "$sbnh" == "1.10" ]]; then
readp "每个域名之间留空格，回车跳过表示重置清空warp-wireguard-ipv6的geosite方式的分流通道：" w6flym
if [ -z "$w6flym" ]; then
w6flym='"yg_kkk"'
else
w6flym="$(echo "$w6flym" | sed 's/ /","/g')"
w6flym="\"$w6flym\""
fi
sed -i "196s/.*/$w6flym/" /etc/s-box/sb.json /etc/s-box/sb10.json
restartsb
changef
else
yellow "遗憾！当前Sing-box内核不支持geosite分流方式。如要支持，请切换1.10系列内核" && exit
fi
else
changef
fi

elif [ "$menu" = "3" ]; then
readp "1：使用后缀域名方式\n2：使用geosite方式\n3：返回上层\n请选择：" menu
if [ "$menu" = "1" ]; then
readp "每个域名之间留空格，回车跳过表示重置清空warp-socks5-ipv4的后缀域名方式的分流通道：" s4flym
if [ -z "$s4flym" ]; then
s4flym='"yg_kkk"'
else
s4flym="$(echo "$s4flym" | sed 's/ /","/g')"
s4flym="\"$s4flym\""
fi
sed -i "202s/.*/$s4flym/" /etc/s-box/sb10.json
sed -i "177s/.*/$s4flym/" /etc/s-box/sb11.json
sed -i "190s/.*/$s4flym/" /etc/s-box/sb11.json
cp /etc/s-box/sb${num}.json /etc/s-box/sb.json
restartsb
changef
elif [ "$menu" = "2" ]; then
if [[ "$sbnh" == "1.10" ]]; then
readp "每个域名之间留空格，回车跳过表示重置清空warp-socks5-ipv4的geosite方式的分流通道：" s4flym
if [ -z "$s4flym" ]; then
s4flym='"yg_kkk"'
else
s4flym="$(echo "$s4flym" | sed 's/ /","/g')"
s4flym="\"$s4flym\""
fi
sed -i "205s/.*/$s4flym/" /etc/s-box/sb.json /etc/s-box/sb10.json
restartsb
changef
else
yellow "遗憾！当前Sing-box内核不支持geosite分流方式。如要支持，请切换1.10系列内核" && exit
fi
else
changef
fi

elif [ "$menu" = "4" ]; then
if [[ "$sbnh" == "1.10" ]]; then
readp "1：使用后缀域名方式\n2：使用geosite方式\n3：返回上层\n请选择：" menu
if [ "$menu" = "1" ]; then
readp "每个域名之间留空格，回车跳过表示重置清空warp-socks5-ipv6的后缀域名方式的分流通道：" s6flym
if [ -z "$s6flym" ]; then
s6flym='"yg_kkk"'
else
s6flym="$(echo "$s6flym" | sed 's/ /","/g')"
s6flym="\"$s6flym\""
fi
sed -i "211s/.*/$s6flym/" /etc/s-box/sb.json /etc/s-box/sb10.json
restartsb
changef
elif [ "$menu" = "2" ]; then
readp "每个域名之间留空格，回车跳过表示重置清空warp-socks5-ipv6的geosite方式的分流通道：" s6flym
if [ -z "$s6flym" ]; then
s6flym='"yg_kkk"'
else
s6flym="$(echo "$s6flym" | sed 's/ /","/g')"
s6flym="\"$s6flym\""
fi
sed -i "214s/.*/$s6flym/" /etc/s-box/sb.json /etc/s-box/sb10.json
restartsb
changef
else
changef
fi
else
yellow "遗憾！当前暂时只支持warp-socks5-ipv4，如需要warp-socks5-ipv6，请切换1.10系列内核" && exit
fi

elif [ "$menu" = "5" ]; then
if [[ "$sbnh" == "1.10" ]]; then
readp "1：使用后缀域名方式\n2：使用geosite方式\n3：返回上层\n请选择：" menu
if [ "$menu" = "1" ]; then
readp "每个域名之间留空格，回车跳过表示重置清空VPS本地ipv4的后缀域名方式的分流通道：" ad4flym
if [ -z "$ad4flym" ]; then
ad4flym='"yg_kkk"'
else
ad4flym="$(echo "$ad4flym" | sed 's/ /","/g')"
ad4flym="\"$ad4flym\""
fi
sed -i "220s/.*/$ad4flym/" /etc/s-box/sb10.json /etc/s-box/sb.json
restartsb
changef
elif [ "$menu" = "2" ]; then
if [[ "$sbnh" == "1.10" ]]; then
readp "每个域名之间留空格，回车跳过表示重置清空VPS本地ipv4的geosite方式的分流通道：" ad4flym
if [ -z "$ad4flym" ]; then
ad4flym='"yg_kkk"'
else
ad4flym="$(echo "$ad4flym" | sed 's/ /","/g')"
ad4flym="\"$ad4flym\""
fi
sed -i "223s/.*/$ad4flym/" /etc/s-box/sb.json /etc/s-box/sb10.json
restartsb
changef
else
yellow "遗憾！当前Sing-box内核不支持geosite分流方式。如要支持，请切换1.10系列内核" && exit
fi
else
changef
fi
else
yellow "遗憾！如需要VPS本地ipv4分流，请切换1.10系列内核" && exit
fi

elif [ "$menu" = "6" ]; then
if [[ "$sbnh" == "1.10" ]]; then
readp "1：使用后缀域名方式\n2：使用geosite方式\n3：返回上层\n请选择：" menu
if [ "$menu" = "1" ]; then
readp "每个域名之间留空格，回车跳过表示重置清空VPS本地ipv6的后缀域名方式的分流通道：" ad6flym
if [ -z "$ad6flym" ]; then
ad6flym='"yg_kkk"'
else
ad6flym="$(echo "$ad6flym" | sed 's/ /","/g')"
ad6flym="\"$ad6flym\""
fi
sed -i "229s/.*/$ad6flym/" /etc/s-box/sb10.json /etc/s-box/sb.json
restartsb
changef
elif [ "$menu" = "2" ]; then
if [[ "$sbnh" == "1.10" ]]; then
readp "每个域名之间留空格，回车跳过表示重置清空VPS本地ipv6的geosite方式的分流通道：" ad6flym
if [ -z "$ad6flym" ]; then
ad6flym='"yg_kkk"'
else
ad6flym="$(echo "$ad6flym" | sed 's/ /","/g')"
ad6flym="\"$ad6flym\""
fi
sed -i "232s/.*/$ad6flym/" /etc/s-box/sb.json /etc/s-box/sb10.json
restartsb
changef
else
yellow "遗憾！当前Sing-box内核不支持geosite分流方式。如要支持，请切换1.10系列内核" && exit
fi
else
changef
fi
else
yellow "遗憾！如需要VPS本地ipv6分流，请切换1.10系列内核" && exit
fi
else
sb
fi
}

restartsb(){
if command -v apk >/dev/null 2>&1; then
rc-service sing-box restart
else
systemctl enable sing-box
systemctl start sing-box
systemctl restart sing-box
fi
}

stclre(){
if [[ ! -f '/etc/s-box/sb.json' ]]; then
red "未正常安装Sing-box" && exit
fi
readp "1：重启\n2：关闭\n请选择：" menu
if [ "$menu" = "1" ]; then
restartsb
sbactive
green "Sing-box服务已重启\n" && sleep 3 && sb
elif [ "$menu" = "2" ]; then
if command -v apk >/dev/null 2>&1; then
rc-service sing-box stop
else
systemctl stop sing-box
systemctl disable sing-box
fi
green "Sing-box服务已关闭\n" && sleep 3 && sb
else
stclre
fi
}

cronsb(){
uncronsb
#crontab -l 2>/dev/null > /tmp/crontab.tmp
#echo "0 1 * * * systemctl restart sing-box;rc-service sing-box restart" >> /tmp/crontab.tmp
#crontab /tmp/crontab.tmp >/dev/null 2>&1
#rm /tmp/crontab.tmp
}
uncronsb(){
crontab -l 2>/dev/null > /tmp/crontab.tmp
#sed -i '/sing-box/d' /tmp/crontab.tmp
sed -i '/sbwpph/d' /tmp/crontab.tmp
sed -i '/url http/d' /tmp/crontab.tmp
sed -i '/websbox/d' /tmp/crontab.tmp
crontab /tmp/crontab.tmp >/dev/null 2>&1
rm /tmp/crontab.tmp
}

lnsb(){
# sb-opt: never re-download upstream sb.sh here -- it would wipe the
# optimisations. Install THIS file as /usr/bin/sb instead.
if [[ -f "${BASH_SOURCE[0]:-$0}" && -s "${BASH_SOURCE[0]:-$0}" && "${BASH_SOURCE[0]:-$0}" != /dev/fd/* ]]; then
cp "${BASH_SOURCE[0]:-$0}" /usr/bin/sb
chmod +x /usr/bin/sb
green "已将带优化版脚本安装为 /usr/bin/sb (未从上游覆盖)"
else
yellow "当前以管道方式运行，无法把带优化版写入 /usr/bin/sb；请先下载 sb-opt.sh 到服务器再用 bash sb-opt.sh 运行"
fi
}

upsbyg(){
# sb-opt: menu 7 (update script from upstream) would replace this patched
# copy with the unoptimised upstream sb.sh. Refuse unless explicitly allowed.
red "带优化版：选项 7 从上游更新会洗走全部优化，请勿使用"
yellow "如确实要跟进上游，请先重新用 patch_sb.py 以新版上游生成一份新的 sb-opt.sh"
yellow "或设置 SB_OPT_ALLOW_UPSTREAM_UPDATE=1 再选 7 (不建议)"
if [[ "$SB_OPT_ALLOW_UPSTREAM_UPDATE" != "1" ]]; then sleep 3; return 0; fi
if [[ ! -f '/usr/bin/sb' ]]; then
red "未正常安装Sing-box-yg" && exit
fi
curl -L -o /usr/bin/sb -# --retry 2 --insecure https://raw.githubusercontent.com/yonggekkk/sing-box-yg/main/sb.sh
chmod +x /usr/bin/sb
curl -sL https://raw.githubusercontent.com/yonggekkk/sing-box-yg/main/version | awk -F "更新内容" '{print $1}' | head -n 1 > /etc/s-box/v
green "已按你的明确要求从上游更新 (优化已丢失，请重新打补丁)" && sleep 5 && sb
}

lapre(){
json=$(curl -Ls --max-time 3 https://data.jsdelivr.com/v1/package/gh/SagerNet/sing-box)
if echo "$json"|grep -q '"versions"'; then
latcore=$(echo "$json"|grep -Eo '"[0-9.]+",'|head -n1|tr -d '",')
precore=$(echo "$json"|grep -Eo '"[0-9.]*-[^"]*"'|head -n1|tr -d '",')
else
page=$(curl -Ls --max-time 3 https://github.com/SagerNet/sing-box/releases)
latcore=$(echo "$page"|grep -oE 'tag/v[0-9.]+'|head -n1|cut -d'v' -f2)
precore=$(echo "$page"|grep -oE '/tag/v[0-9.]+-[^"]+'|head -n1|cut -d'v' -f2)
fi
inscore=$(/etc/s-box/sing-box version 2>/dev/null | awk '/version/{print $NF}')
}

upsbcroe(){
sbactive
lapre
[[ $inscore =~ ^[0-9.]+$ ]] && lat="【已安装v$inscore】" || pre="【已安装v$inscore】"
green "1：升级/切换Sing-box$(opt_core_default_label)  ${bblue}${lat}${plain}"
green "2：升级/切换Sing-box最新测试版 v$precore  ${bblue}${pre}${plain}"
green "3：切换Sing-box某个正式版或测试版，需指定版本号 (建议1.10.0以上版本)"
green "0：返回上层"
readp "请选择【0-3】：" menu
if [ "$menu" = "1" ]; then
upcore=$(opt_core_resolve_default)
elif [ "$menu" = "2" ]; then
upcore=$(curl -Ls https://github.com/SagerNet/sing-box/releases | grep -oP '/tag/v\K[0-9.]+-[^"]+' | head -n 1)
elif [ "$menu" = "3" ]; then
echo
red "注意: 版本号在 https://github.com/SagerNet/sing-box/tags 可查，且有Downloads字样 (必须1.10系或者1.30系以上版本)"
green "正式版版本号格式：数字.数字.数字 (例：1.10.7   注意，1.10系列内核支持geosite分流，1.10以上内核不支持geosite分流"
green "测试版版本号格式：数字.数字.数字-alpha或rc或beta.数字 (例：1.13.0-alpha或rc或beta.1)"
readp "请输入Sing-box版本号：" upcore
else
sb
fi
if [[ -n $upcore ]]; then
green "开始下载并更新Sing-box内核……请稍等"
if opt_core_replace "$upcore" 1; then
sbnh=$(/etc/s-box/sing-box version 2>/dev/null | awk '/version/{print $NF}' 2>/dev/null | cut -d '.' -f 1,2)
[[ "$sbnh" == "1.10" ]] && num=10 || num=11
cp -a /etc/s-box/sb.json /root/sb.json.bak-$(date +%Y%m%d-%H%M%S) 2>/dev/null
_sb_bak=$(ls -t /root/sb.json.bak-* 2>/dev/null | head -n1)
if ! /etc/s-box/sing-box check -c /etc/s-box/sb${num}.json >/dev/null 2>&1; then
red "新內核對 sb${num}.json 模板 check 失敗，不更換配置，回滾內核"
/etc/s-box/sing-box check -c /etc/s-box/sb${num}.json 2>&1 | tail -n 3
opt_core_rollback "$OPT_CORE_BACKUP"
upsbcroe
fi
cp /etc/s-box/sb${num}.json /etc/s-box/sb.json
opt_naive_apply_config
if ! opt_config_check_gate /etc/s-box/sb.json ""; then
yellow "恢復升級前配置：$_sb_bak"
[[ -n "$_sb_bak" ]] && cp -a "$_sb_bak" /etc/s-box/sb.json
opt_core_rollback "$OPT_CORE_BACKUP"
upsbcroe
fi
restartsb && sbshare > /dev/null 2>&1
sleep 2
if opt_core_service_active; then
blue "成功升级/切换 Sing-box 内核版本：$(/etc/s-box/sing-box version | awk '/version/{print $NF}')" && sleep 3 && sb
else
red "更換配置模板後 Sing-box 服務未正常運行，回滾內核並恢復舊配置"
[[ -n "$_sb_bak" ]] && cp -a "$_sb_bak" /etc/s-box/sb.json
opt_core_rollback "$OPT_CORE_BACKUP"
upsbcroe
fi
else
red "Sing-box 内核升級失敗，現有內核保持不變 (或已回滾)，請重試" && upsbcroe
fi
else
red "版本号检测出错，请重试" && upsbcroe
fi
}

unins(){
if command -v apk >/dev/null 2>&1; then
for svc in sing-box argo; do
rc-service "$svc" stop >/dev/null 2>&1
rc-update del "$svc" default >/dev/null 2>&1
done
rm -rf /etc/init.d/{sing-box,argo}
else
for svc in sing-box argo; do
systemctl stop "$svc" >/dev/null 2>&1
systemctl disable "$svc" >/dev/null 2>&1
done
rm -rf /etc/systemd/system/{sing-box.service,argo.service}
fi
ps -ef | grep "[l]ocalhost:$(sed 's://.*::g' /etc/s-box/sb.json 2>/dev/null | jq -r '.inbounds[1].listen_port')" | awk '{print $2}' | xargs kill 2>/dev/null
ps -ef | grep '[s]bwpph' | awk '{print $2}' | xargs kill 2>/dev/null
kill -15 $(pgrep -f 'websbox' 2>/dev/null) >/dev/null 2>&1
rm -rf /etc/s-box sbyg_update /usr/bin/sb /root/geoip.db /root/geosite.db /root/warpapi /root/warpip /root/websbox
rm -f /etc/local.d/alpineargo.start /etc/local.d/alpinesub.start /etc/local.d/alpinews5.start
uncronsb
iptables -t nat -F PREROUTING >/dev/null 2>&1
netfilter-persistent save >/dev/null 2>&1
service iptables save >/dev/null 2>&1
green "Sing-box卸载完成！"
blue "欢迎继续使用Sing-box-yg脚本：bash <(curl -Ls https://raw.githubusercontent.com/yonggekkk/sing-box-yg/main/sb.sh)"
echo
}

sblog(){
red "退出日志 Ctrl+c"
if command -v apk >/dev/null 2>&1; then
yellow "暂不支持alpine查看日志"
else
#systemctl status sing-box
journalctl -u sing-box.service -o cat -f
fi
}

sbactive(){
if [[ ! -f /etc/s-box/sb.json ]]; then
red "未正常启动Sing-box，请卸载重装或者选择10查看运行日志反馈" && exit
fi
}

sbshare(){
  opt_hy_bw
rm -rf /etc/s-box/{jhdy,vl_reality,vm_ws_argols,vm_ws_argogd,vm_ws,vm_ws_tls,hy2,tuic5,an}.txt
result_vl_vm_hy_tu && resvless && resvmess && reshy2 && restu5
if [[ "$sbnh" != "1.10" ]]; then
resan
fi
cat /etc/s-box/vl_reality.txt 2>/dev/null >> /etc/s-box/jhdy.txt
cat /etc/s-box/vm_ws_argols.txt 2>/dev/null >> /etc/s-box/jhdy.txt
cat /etc/s-box/vm_ws_argogd.txt 2>/dev/null >> /etc/s-box/jhdy.txt
cat /etc/s-box/vm_ws.txt 2>/dev/null >> /etc/s-box/jhdy.txt
cat /etc/s-box/vm_ws_tls.txt 2>/dev/null >> /etc/s-box/jhdy.txt
cat /etc/s-box/hy2.txt 2>/dev/null >> /etc/s-box/jhdy.txt
cat /etc/s-box/tuic5.txt 2>/dev/null >> /etc/s-box/jhdy.txt
cat /etc/s-box/an.txt 2>/dev/null >> /etc/s-box/jhdy.txt
v2sub=$(cat /etc/s-box/jhdy.txt 2>/dev/null)
echo "$v2sub" > /etc/s-box/jhsub.txt
echo
white "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
red "🚀【 聚合节点 】节点信息如下：" && sleep 2
echo
echo "分享链接"
echo -e "${yellow}$v2sub${plain}"
white "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
echo
sb_client
}

clash_sb_share(){
sbactive
echo
yellow "1：刷新并查看各协议分享链接、二维码、聚合节点"
yellow "2：刷新并查看Mihomo、Sing-box客户端SFA/SFI/SFW三合一配置、Gitlab私有订阅链接"
yellow "3：推送最新节点配置信息(选项1+选项2)到Telegram通知"
yellow "0：返回上层"
readp "请选择【0-3】：" menu
if [ "$menu" = "1" ]; then
sbshare
elif  [ "$menu" = "2" ]; then
green "请稍等……"
sbshare > /dev/null 2>&1
white "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
red "Gitlab订阅链接如下："
gitlabsubgo
white "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
red "🚀Mihomo配置文件显示如下："
red "文件目录 /etc/s-box/clmi.yaml ，复制自建以yaml文件格式为准" && sleep 2
echo
cat /etc/s-box/clmi.yaml
echo
white "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
echo
white "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
red "🚀SFA/SFI/SFW配置文件显示如下："
red "安卓SFA、苹果SFI，win电脑官方文件包SFW请到甬哥Github项目自行下载，"
red "文件目录 /etc/s-box/sbox.json ，复制自建以json文件格式为准" && sleep 2
echo
cat /etc/s-box/sbox.json
echo
white "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
echo
elif [ "$menu" = "3" ]; then
tgnotice
else
sb
fi
}

acme(){
#bash <(curl -Ls https://gitlab.com/rwkgyg/acme-script/raw/main/acme.sh)
bash <(curl -Ls https://raw.githubusercontent.com/yonggekkk/acme-yg/main/acme.sh)
opt_acme_verify
}
cfwarp(){
#bash <(curl -Ls https://gitlab.com/rwkgyg/CFwarp/raw/main/CFwarp.sh)
bash <(curl -Ls https://raw.githubusercontent.com/yonggekkk/warp-yg/main/CFwarp.sh)
}
bbr(){
# sb-opt: menu 11 now applies the full optimisation sysctl (BBR/fq + 16MB
# buffers + tcp_fastopen=3). On skyline-speeder boxes it keeps skyline_cc.
if [[ $vi =~ lxc|openvz ]]; then
yellow "当前VPS的架构为 $vi，不支持开启原版BBR加速" && sleep 2 && exit
else
opt_apply_sysctl
fi
}

showprotocol(){
allports
sbymfl
tls=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[1].tls.enabled')
if [[ "$tls" = "false" ]]; then
if ps -ef 2>/dev/null | grep -q '[c]loudflared.*run' || ps -ef 2>/dev/null | grep "[l]ocalhost:$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[1].listen_port')" >/dev/null 2>&1; then
vm_zs="TLS关闭"
argoym="已开启"
else
vm_zs="TLS关闭"
argoym="未开启"
fi
else
vm_zs="TLS开启"
argoym="不支持开启"
fi
hy2_sniname=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[2].tls.key_path')
[[ "$hy2_sniname" = '/etc/s-box/private.key' ]] && hy2_zs="自签证书" || hy2_zs="域名证书"
tu5_sniname=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[3].tls.key_path')
[[ "$tu5_sniname" = '/etc/s-box/private.key' ]] && tu5_zs="自签证书" || tu5_zs="域名证书"
an_sniname=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[4].tls.key_path')
[[ "$an_sniname" = '/etc/s-box/private.key' ]] && an_zs="自签证书" || an_zs="域名证书"
echo -e "Sing-box节点关键信息、已分流域名情况如下："
echo -e "🚀【 Vless-reality 】${yellow}端口:$vl_port  Reality域名证书伪装地址：$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[0].tls.server_name')${plain}"
if [[ "$tls" = "false" ]]; then
echo -e "🚀【   Vmess-ws    】${yellow}端口:$vm_port   证书形式:$vm_zs   Argo状态:$argoym${plain}"
else
echo -e "🚀【 Vmess-ws-tls  】${yellow}端口:$vm_port   证书形式:$vm_zs   Argo状态:$argoym${plain}"
fi
echo -e "🚀【  Hysteria-2   】${yellow}端口:$hy2_port  证书形式:$hy2_zs  转发多端口: $hy2zfport${plain}"
echo -e "🚀【    Tuic-v5    】${yellow}端口:$tu5_port  证书形式:$tu5_zs  转发多端口: $tu5zfport${plain}"
if [[ "$sbnh" != "1.10" ]]; then
echo -e "🚀【    Anytls     】${yellow}端口:$an_port  证书形式:$an_zs${plain}"
fi
if [ -s /etc/s-box/subport.log ]; then
showsubport=$(cat /etc/s-box/subport.log)
if ps -ef 2>/dev/null | grep "$showsubport" | grep -v grep >/dev/null; then
showsubtoken=$(cat /etc/s-box/subtoken.log 2>/dev/null)
subip=$(cat /etc/s-box/server_ip.log 2>/dev/null)
suburl="$subip:$showsubport/$showsubtoken"
opt_https_sub
if [[ "$HTTPS_SUB_OK" = "1" ]]; then
echo "Clash/Mihomo HTTPS订阅地址：https://$HTTPS_SUB_DOMAIN:$HTTPS_SUB_PORT/$showsubtoken/clmi.yaml"
[ -f /etc/s-box/6in1-flclash.yaml ] && echo "FlClash订阅地址（含NaiveProxy）：https://$HTTPS_SUB_DOMAIN:$HTTPS_SUB_PORT/$showsubtoken/6in1-flclash.yaml"
echo "Sing-box本地IP订阅地址：http://$suburl/sbox.json"
echo "聚合协议本地IP订阅地址：http://$suburl/jhsub.txt"
yellow "HTTPS订阅只提供 clmi.yaml，sbox.json / jhsub.txt 仍走上面两条 HTTP 地址"
else
echo "Clash/Mihomo本地IP订阅地址：http://$suburl/clmi.yaml"
echo "Sing-box本地IP订阅地址：http://$suburl/sbox.json"
echo "聚合协议本地IP订阅地址：http://$suburl/jhsub.txt"
fi
fi
fi
if [ "$argoym" = "已开启" ]; then
#echo -e "Vmess-UUID：${yellow}$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[0].users[0].uuid')${plain}"
#echo -e "Vmess-Path：${yellow}$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[1].transport.path')${plain}"
if ps -ef 2>/dev/null | grep "[l]ocalhost:$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.inbounds[1].listen_port')" >/dev/null 2>&1; then
echo -e "Argo临时域名：${yellow}$(cat /etc/s-box/argo.log 2>/dev/null | grep -a trycloudflare.com | awk 'NR==2{print}' | awk -F// '{print $2}' | awk '{print $1}')${plain}"
fi
if ps -ef 2>/dev/null | grep -q '[c]loudflared.*run'; then
echo -e "Argo固定域名：${yellow}$(cat /etc/s-box/sbargoym.log 2>/dev/null)${plain}"
fi
fi
echo "------------------------------------------------------------------------------------"
if [[ -n $(ps -e | grep sbwpph) ]]; then
s5port=$(cat /etc/s-box/sbwpph.log 2>/dev/null | awk '{print $3}'| awk -F":" '{print $NF}')
s5gj=$(cat /etc/s-box/sbwpph.log 2>/dev/null | awk '{print $6}')
case "$s5gj" in
AT) showgj="奥地利" ;;
AU) showgj="澳大利亚" ;;
BE) showgj="比利时" ;;
BG) showgj="保加利亚" ;;
CA) showgj="加拿大" ;;
CH) showgj="瑞士" ;;
CZ) showgj="捷克" ;;
DE) showgj="德国" ;;
DK) showgj="丹麦" ;;
EE) showgj="爱沙尼亚" ;;
ES) showgj="西班牙" ;;
FI) showgj="芬兰" ;;
FR) showgj="法国" ;;
GB) showgj="英国" ;;
HR) showgj="克罗地亚" ;;
HU) showgj="匈牙利" ;;
IE) showgj="爱尔兰" ;;
IN) showgj="印度" ;;
IT) showgj="意大利" ;;
JP) showgj="日本" ;;
LT) showgj="立陶宛" ;;
LV) showgj="拉脱维亚" ;;
NL) showgj="荷兰" ;;
NO) showgj="挪威" ;;
PL) showgj="波兰" ;;
PT) showgj="葡萄牙" ;;
RO) showgj="罗马尼亚" ;;
RS) showgj="塞尔维亚" ;;
SE) showgj="瑞典" ;;
SG) showgj="新加坡" ;;
SK) showgj="斯洛伐克" ;;
US) showgj="美国" ;;
esac
grep -q "country" /etc/s-box/sbwpph.log 2>/dev/null && s5ms="多地区Psiphon代理模式 (端口:$s5port  国家:$showgj)" || s5ms="本地Warp代理模式 (端口:$s5port)"
echo -e "WARP-plus-Socks5状态：$yellow已启动 $s5ms$plain"
else
echo -e "WARP-plus-Socks5状态：$yellow未启动$plain"
fi
echo "------------------------------------------------------------------------------------"
ww4="warp-wireguard-ipv4优先分流域名：$wfl4"
ww6="warp-wireguard-ipv6优先分流域名：$wfl6"
ws4="warp-socks5-ipv4优先分流域名：$sfl4"
ws6="warp-socks5-ipv6优先分流域名：$sfl6"
l4="VPS本地ipv4优先分流域名：$adfl4"
l6="VPS本地ipv6优先分流域名：$adfl6"
[[ "$sbnh" == "1.10" ]] && ymflzu=("ww4" "ww6" "ws4" "ws6" "l4" "l6") || ymflzu=("ww6" "ws4" "l4" "l6")
for ymfl in "${ymflzu[@]}"; do
if [[ ${!ymfl} != *"未"* ]]; then
echo -e "${!ymfl}"
fi
done
if [[ $ww4 = *"未"* && $ww6 = *"未"* && $ws4 = *"未"* && $ws6 = *"未"* && $l4 = *"未"* && $l6 = *"未"* ]] ; then
echo -e "未设置域名分流"
fi
}

inssbwpph(){
sbactive
ins(){
if [ ! -e /etc/s-box/sbwpph ]; then
case $(uname -m) in
aarch64) cpu=arm64;;
x86_64) cpu=amd64;;
esac
curl -L -o /etc/s-box/sbwpph -# --retry 2 --insecure https://raw.githubusercontent.com/yonggekkk/sing-box-yg/main/sbwpph_$cpu
chmod +x /etc/s-box/sbwpph
fi
ps -ef | grep '[s]bwpph' | awk '{print $2}' | xargs kill 2>/dev/null
v4v6
if [[ -n $v4 ]]; then
sw46=4
else
red "IPV4不存在，确保安装过WARP-IPV4模式"
sw46=6
fi
echo
readp "设置WARP-plus-Socks5端口（回车跳过端口默认40000）：" port
if [[ -z $port ]]; then
port=40000
until [[ -z $(ss -tunlp | grep -w udp | awk '{print $5}' | sed 's/.*://g' | grep -w "$port") && -z $(ss -tunlp | grep -w tcp | awk '{print $5}' | sed 's/.*://g' | grep -w "$port") ]] 
do
[[ -n $(ss -tunlp | grep -w udp | awk '{print $5}' | sed 's/.*://g' | grep -w "$port") || -n $(ss -tunlp | grep -w tcp | awk '{print $5}' | sed 's/.*://g' | grep -w "$port") ]] && yellow "\n端口被占用，请重新输入端口" && readp "自定义端口:" port
done
else
until [[ -z $(ss -tunlp | grep -w udp | awk '{print $5}' | sed 's/.*://g' | grep -w "$port") && -z $(ss -tunlp | grep -w tcp | awk '{print $5}' | sed 's/.*://g' | grep -w "$port") ]]
do
[[ -n $(ss -tunlp | grep -w udp | awk '{print $5}' | sed 's/.*://g' | grep -w "$port") || -n $(ss -tunlp | grep -w tcp | awk '{print $5}' | sed 's/.*://g' | grep -w "$port") ]] && yellow "\n端口被占用，请重新输入端口" && readp "自定义端口:" port
done
fi
s5port=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.outbounds[] | select(.type == "socks") | .server_port')
[[ "$sbnh" == "1.10" ]] && num=10 || num=11
sed -i "127s/$s5port/$port/g" /etc/s-box/sb10.json
sed -i "165s/$s5port/$port/g" /etc/s-box/sb11.json
cp /etc/s-box/sb${num}.json /etc/s-box/sb.json
restartsb
}
unins(){
ps -ef | grep '[s]bwpph' | awk '{print $2}' | xargs kill 2>/dev/null
rm -rf /etc/s-box/sbwpph.log
crontab -l 2>/dev/null > /tmp/crontab.tmp
sed -i '/sbwpph/d' /tmp/crontab.tmp
crontab /tmp/crontab.tmp >/dev/null 2>&1
rm /tmp/crontab.tmp
rm -rf /etc/local.d/alpinews5.start
}
aplws5(){
if command -v apk >/dev/null 2>&1; then
cat > /etc/local.d/alpinews5.start <<'EOF'
#!/bin/bash
sleep 10
nohup $(cat /etc/s-box/sbwpph.log 2>/dev/null)
EOF
chmod +x /etc/local.d/alpinews5.start
rc-update add local default >/dev/null 2>&1
else
crontab -l 2>/dev/null > /tmp/crontab.tmp
sed -i '/sbwpph/d' /tmp/crontab.tmp
echo '@reboot sleep 10 && /bin/bash -c "nohup $(cat /etc/s-box/sbwpph.log 2>/dev/null) &"' >> /tmp/crontab.tmp
crontab /tmp/crontab.tmp >/dev/null 2>&1
rm /tmp/crontab.tmp
fi
}
echo
yellow "1：重置启用WARP-plus-Socks5本地Warp代理模式"
yellow "2：重置启用WARP-plus-Socks5多地区Psiphon代理模式"
yellow "3：停止WARP-plus-Socks5代理模式"
yellow "0：返回上层"
readp "请选择【0-3】：" menu
if [ "$menu" = "1" ]; then
ins
nohup /etc/s-box/sbwpph -b 127.0.0.1:$port -$sw46 --endpoint 162.159.192.1:2408 >/dev/null 2>&1 &
green "申请IP中……请稍等……" && sleep 20
resv1=$(curl -sm3 --socks5 localhost:$port icanhazip.com)
resv2=$(curl -sm3 -x socks5h://localhost:$port icanhazip.com)
if [[ -z $resv1 && -z $resv2 ]]; then
red "WARP-plus-Socks5的IP获取失败" && unins && exit
else
echo "/etc/s-box/sbwpph -b 127.0.0.1:$port -$sw46 --endpoint 162.159.192.1:2408 >/dev/null 2>&1" > /etc/s-box/sbwpph.log
aplws5
green "WARP-plus-Socks5的IP获取成功，可进行Socks5代理分流"
fi
elif [ "$menu" = "2" ]; then
ins
echo '
奥地利（AT）
澳大利亚（AU）
比利时（BE）
保加利亚（BG）
加拿大（CA）
瑞士（CH）
捷克 (CZ)
德国（DE）
丹麦（DK）
爱沙尼亚（EE）
西班牙（ES）
芬兰（FI）
法国（FR）
英国（GB）
克罗地亚（HR）
匈牙利 (HU)
爱尔兰（IE）
印度（IN）
意大利 (IT)
日本（JP）
立陶宛（LT）
拉脱维亚（LV）
荷兰（NL）
挪威 (NO)
波兰（PL）
葡萄牙（PT）
罗马尼亚 (RO)
塞尔维亚（RS）
瑞典（SE）
新加坡 (SG)
斯洛伐克（SK）
美国（US）
'
readp "可选择国家地区（输入末尾两个大写字母，如美国，则输入US）：" guojia
nohup /etc/s-box/sbwpph -b 127.0.0.1:$port --cfon --country $guojia -$sw46 --endpoint 162.159.192.1:2408 >/dev/null 2>&1 &
green "申请IP中……请稍等……" && sleep 20
resv1=$(curl -sm3 --socks5 localhost:$port icanhazip.com)
resv2=$(curl -sm3 -x socks5h://localhost:$port icanhazip.com)
if [[ -z $resv1 && -z $resv2 ]]; then
red "WARP-plus-Socks5的IP获取失败，尝试换个国家地区吧" && unins && exit
else
echo "/etc/s-box/sbwpph -b 127.0.0.1:$port --cfon --country $guojia -$sw46 --endpoint 162.159.192.1:2408 >/dev/null 2>&1" > /etc/s-box/sbwpph.log
aplws5
green "WARP-plus-Socks5的IP获取成功，可进行Socks5代理分流"
fi
elif [ "$menu" = "3" ]; then
unins && green "已停止WARP-plus-Socks5代理功能"
else
sb
fi
}

sbsm(){
echo
green "关注甬哥YouTube频道：https://youtube.com/@ygkkk?sub_confirmation=1 了解最新代理协议与翻墙动态"
echo
blue "sing-box-yg脚本视频教程：https://www.youtube.com/playlist?list=PLMgly2AulGG_Affv6skQXWnVqw7XWiPwJ"
echo
blue "sing-box-yg脚本博客说明：http://ygkkk.blogspot.com/2023/10/sing-box-yg.html"
echo
blue "sing-box-yg脚本项目地址：https://github.com/yonggekkk/sing-box-yg"
echo
blue "推荐甬哥新品：ArgoSBX一键无交互小钢炮脚本"
blue "ArgoSBX项目地址：https://github.com/yonggekkk/argosbx"
echo
}

clear
white "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~" 
echo -e "${bblue} ░██     ░██      ░██ ██ ██         ░█${plain}█   ░██     ░██   ░██     ░█${red}█   ░██${plain}  "
echo -e "${bblue}  ░██   ░██      ░██    ░░██${plain}        ░██  ░██      ░██  ░██${red}      ░██  ░██${plain}   "
echo -e "${bblue}   ░██ ░██      ░██ ${plain}                ░██ ██        ░██ █${red}█        ░██ ██  ${plain}   "
echo -e "${bblue}     ░██        ░${plain}██    ░██ ██       ░██ ██        ░█${red}█ ██        ░██ ██  ${plain}  "
echo -e "${bblue}     ░██ ${plain}        ░██    ░░██        ░██ ░██       ░${red}██ ░██       ░██ ░██ ${plain}  "
echo -e "${bblue}     ░█${plain}█          ░██ ██ ██         ░██  ░░${red}██     ░██  ░░██     ░██  ░░██ ${plain}  "
white "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~" 
white "甬哥Github项目  ：github.com/yonggekkk"
white "甬哥Blogger博客 ：ygkkk.blogspot.com"
white "甬哥YouTube频道 ：www.youtube.com/@ygkkk"
white "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~" 
white "Vless-reality-vision、Vmess-ws(tls)+Argo、Hy2、Tuic、Anytls 五协议共存脚本"
white "脚本快捷方式：sb"
red "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
green " 1. 一键安装 Sing-box" 
green " 2. 删除卸载 Sing-box"
white "----------------------------------------------------------------------------------"
green " 3. 变更配置 【双证书TLS/UUID路径/Argo/IP优先/TG通知/Warp/订阅/CDN优选】" 
green " 4. 更改主端口/添加多端口跳跃复用" 
green " 5. 三通道域名分流"
green " 6. 关闭/重启 Sing-box"   
green " 7. 更新 Sing-box-yg 脚本"
green " 8. 更新/切换/指定 Sing-box 内核版本"
white "----------------------------------------------------------------------------------"
green " 9. 刷新并查看节点 【Mihomo/SFA+SFI+SFW三合一配置/订阅链接/推送TG通知】"
green "10. 查看 Sing-box 运行日志"
green "11. 一键优化加速 (BBR/FQ+缓冲+FastOpen, 82号机自动用 skyline_cc) [sb-opt]"
green "12. 管理 Acme 申请域名IP证书"
green "13. 管理 Warp 查看Netflix/ChatGPT解锁情况"
green "14. 添加 WARP-plus-Socks5 代理模式 【本地Warp/多地区Psiphon-VPN】"
green "15. 更换IP刷新本地IP、调整IPV4/IPV6配置输出"
white "----------------------------------------------------------------------------------"
green "16. Sing-box-yg脚本使用说明书"
green "17. 管理 fail2ban【状态/解封/改参数/卸载】[sb-opt]"
white "----------------------------------------------------------------------------------"
green " 0. 退出脚本"
red "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
insV=$(cat /etc/s-box/v 2>/dev/null)
latestV=$(curl -sL https://raw.githubusercontent.com/yonggekkk/sing-box-yg/main/version | awk -F "更新内容" '{print $1}' | head -n 1)
if [ -f /etc/s-box/v ]; then
if [ "$insV" = "$latestV" ]; then
echo -e "当前 Sing-box-yg 脚本最新版：${bblue}${insV}${plain} (已安装)"
else
echo -e "当前 Sing-box-yg 脚本版本号：${bblue}${insV}${plain}"
echo -e "检测到最新 Sing-box-yg 脚本版本号：${yellow}${latestV}${plain} (可选择7进行更新)"
echo -e "${yellow}$(curl -sL https://raw.githubusercontent.com/yonggekkk/sing-box-yg/main/version)${plain}"
fi
else
echo -e "当前 Sing-box-yg 脚本版本号：${bblue}${latestV}${plain}"
yellow "未安装 Sing-box-yg 脚本！请先选择 1 安装"
fi

lapre
if [ -f '/etc/s-box/sb.json' ]; then
if [[ $inscore =~ ^[0-9.]+$ ]]; then
if [ "${inscore}" = "${latcore}" ]; then
echo
echo -e "当前 Sing-box 最新正式版内核：${bblue}${inscore}${plain} (已安装)"
echo
echo -e "当前 Sing-box 最新测试版内核：${bblue}${precore}${plain} (可切换)"
else
echo
echo -e "当前 Sing-box 已安装正式版内核：${bblue}${inscore}${plain}"
echo -e "检测到最新 Sing-box 正式版内核：${yellow}${latcore}${plain} (可选择8进行更新)"
echo
echo -e "当前 Sing-box 最新测试版内核：${bblue}${precore}${plain} (可切换)"
fi
else
if [ "${inscore}" = "${precore}" ]; then
echo
echo -e "当前 Sing-box 最新测试版内核：${bblue}${inscore}${plain} (已安装)"
echo
echo -e "当前 Sing-box 最新正式版内核：${bblue}${latcore}${plain} (可切换)"
else
echo
echo -e "当前 Sing-box 已安装测试版内核：${bblue}${inscore}${plain}"
echo -e "检测到最新 Sing-box 测试版内核：${yellow}${precore}${plain} (可选择8进行更新)"
echo
echo -e "当前 Sing-box 最新正式版内核：${bblue}${latcore}${plain} (可切换)"
fi
fi
else
echo
echo -e "当前 Sing-box 最新正式版内核：${bblue}${latcore}${plain}"
echo -e "当前 Sing-box 最新测试版内核：${bblue}${precore}${plain}"
fi
red "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
echo -e "VPS状态如下："
echo -e "系统:$blue$op$plain  \c";echo -e "内核:$blue$version$plain  \c";echo -e "处理器:$blue$cpu$plain  \c";echo -e "虚拟化:$blue$vi$plain  \c";echo -e "BBR算法:$blue$bbr$plain"
v4v6
if [[ "$v6" == "2a09"* ]]; then
w6="【WARP】"
fi
if [[ "$v4" == "104.28"* ]]; then
w4="【WARP】"
fi
[[ -z $v4 ]] && showv4='IPV4地址丢失，请切换至IPV6或者重装Sing-box' || showv4=$v4$w4
[[ -z $v6 ]] && showv6='IPV6地址丢失，请切换至IPV4或者重装Sing-box' || showv6=$v6$w6
if [[ -z $v4 ]]; then
vps_ipv4='无IPV4'      
vps_ipv6="$v6"
location="$v6dq"
elif [[ -n $v4 &&  -n $v6 ]]; then
vps_ipv4="$v4"    
vps_ipv6="$v6"
location="$v4dq"
else
vps_ipv4="$v4"    
vps_ipv6='无IPV6'
location="$v4dq"
fi
echo -e "本地IPV4地址：$blue$vps_ipv4$w4$plain   本地IPV6地址：$blue$vps_ipv6$w6$plain"
echo -e "服务器地区：$blue$location$plain"
if [[ "$sbnh" == "1.10" ]]; then
rpip=$(sed 's://.*::g' /etc/s-box/sb.json | jq -r '.outbounds[0].domain_strategy') 2>/dev/null
if [[ $rpip = 'prefer_ipv6' ]]; then
v4_6="IPV6优先出站($showv6)"
elif [[ $rpip = 'prefer_ipv4' ]]; then
v4_6="IPV4优先出站($showv4)"
elif [[ $rpip = 'ipv4_only' ]]; then
v4_6="仅IPV4出站($showv4)"
elif [[ $rpip = 'ipv6_only' ]]; then
v4_6="仅IPV6出站($showv6)"
fi
echo -e "代理IP优先级：$blue$v4_6$plain"
fi
if command -v apk >/dev/null 2>&1; then
status_cmd="rc-service sing-box status"
status_pattern="started"
else
status_cmd="systemctl is-active sing-box"
status_pattern="active"
fi
if [[ -n $($status_cmd 2>/dev/null | grep -w "$status_pattern") && -f '/etc/s-box/sb.json' ]]; then
echo -e "Sing-box状态：$blue运行中$plain"
elif [[ -z $($status_cmd 2>/dev/null | grep -w "$status_pattern") && -f '/etc/s-box/sb.json' ]]; then
echo -e "Sing-box状态：$yellow未启动，选择10查看日志并反馈，建议切换正式版内核或卸载重装脚本$plain"
else
echo -e "Sing-box状态：$red未安装$plain"
fi
red "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
if [ -f '/etc/s-box/sb.json' ]; then
showprotocol
fi
red "~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~"
echo
readp "请输入数字【0-17】:" Input
case "$Input" in  
 1 ) instsllsingbox;;
 2 ) unins;;
 3 ) changeserv;;
 4 ) changeport;;
 5 ) changefl;;
 6 ) stclre;;
 7 ) upsbyg;; 
 8 ) upsbcroe;;
 9 ) clash_sb_share;;
10 ) sblog;;
11 ) bbr;;
12 ) acme;;
13 ) cfwarp;;
14 ) inssbwpph;;
15 ) rm -rf /etc/s-box/cfvmadd_local.txt && wgcfgo && sbshare;;
16 ) sbsm;;
17 ) opt_fail2ban_menu;;
 * ) exit 
esac
