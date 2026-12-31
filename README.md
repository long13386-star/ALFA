# sb-opt.sh — sing-box 一键安装优化脚本

基于 yonggekkk/sing-box-yg 的优化版。当前版本 **v1.7（2027-01-01）**，
在圣何塞真机完整重装验证通过。

## 快速开始

```bash
curl -fsSL -o sb-opt-v1.7.sh https://raw.githubusercontent.com/long13386-star/ALFA/main/sb-opt-v1.7.sh
sha256sum sb-opt-v1.7.sh
bash sb-opt-v1.7.sh
```

菜单选 **1** 安装。安装完成后自动显示四条订阅地址：

- Clash/Mihomo HTTPS 订阅（`clmi.yaml`）
- FlClash 订阅（含 NaiveProxy，`6in1-flclash.yaml`，仅开启 Naive 时）
- Sing-box 本地 IP 订阅（`sbox.json`）
- 聚合协议本地 IP 订阅（`jhsub.txt`）

> 订阅地址含 token，等于全套节点配置，不要外发、不要贴到公开场合。

## 安装流程

1. 开放端口/关闭防火墙（云厂商安全组需另行放行，脚本管不到）
2. 选择内核：**1 = 钉版 1.14.13 正式版**（推荐），2 = 最新测试版
3. 证书：已有域名证书直接复用，或用 acme 申请（EC-384 + Let's Encrypt）
4. 可选功能（在设置端口之前问）：BT/内网拦截、Reality 偷自己、
   NaiveProxy，均为手动选择、默认关闭，输入 `on` 开启
5. 设置各协议端口：自动随机或自定义
6. Hysteria2 上下行带宽（站在客户端角度：上行=你→服务器，
   下行=服务器→你；按实测天花板约 70% 填，填 0 表示订阅不写速率）
7. 自动生成配置、订阅、守卫；fail2ban、SSH 密钥-only 按提示选择
8. 结尾显示四条订阅地址

## 协议与端口建议

| 协议 | 传输 | 建议端口 | 说明 |
|---|---|---|---|
| Vless-Reality | TCP | 443 | SNI 默认 apple.com |
| Vmess-ws-tls | TCP | 2083 | |
| Hysteria2 | UDP | 443 | 可与 Reality 共用 443（TCP/UDP 不冲突） |
| Tuic-v5 | UDP | 8443 | 不能与 Hy2 同端口（同为 UDP） |
| Anytls | TCP | 2096 或 8443 | 8443 可与 Hy2 共用（TCP/UDP） |
| NaiveProxy | TCP | 2096 优先，被占改 2053 | 仅 FlClash(Concord)/官方 sing-box 客户端可用 |
| HTTPS 订阅 | TCP | 10443 | 固定，不要与本地订阅端口混用 |
| 本地 IP 订阅 | TCP | 自选，如 40264 | 需安全组放行 |

## v1.7 改进详细清单

### 内核与配置安全

- 内核钉 **1.14.13 正式版**，下载官方 glibc 包并做 SHA256 校验
  （Alpine 用 musl 包）；无已知哈希的架构明示「未校验」，不假装验过
- 修复模板与内核不对齐：sb11 模板补 `route.default_domain_resolver`，
  sb10 模板去掉 1.10 内核不认识的 `store_dns`
- **check 拦截**：生成配置后、启动服务前用新内核 `sing-box check`；
  失败中止安装并恢复旧配置，不启动坏配置；启动后再验 active，
  不活就打印日志并中止，不报假成功
- 内核升级先 check 模板再换，失败回滚内核**和**配置

### NaiveProxy（手动选择，默认关）

- 端口 2096 优先、被占改 2053；选端口时已避开你选的其他协议端口
  （如 AnyTLS 占 2096 时自动落 2053）
- 密码随机生成，只存 `/root/naive-cred.txt`（600），从不回显
- 需要自家域名证书；1.10 内核自动关闭
- **ensure-naive 守卫**：开机 + 监听 sb.json，配置被刷新刷掉
  Naive/IPv6 拒绝/ipv4_only 时自动恢复（恢复前先 check）
- **FlClash 专用订阅** `6in1-flclash.yaml` 自动生成并挂到 HTTPS
  订阅同一 token 路径；主订阅绝不放 naive（mihomo 客户端会整份
  加载失败），生成器发现主订阅已有 naive 会拒绝生成

### Reality 偷自己（手动选择，默认关）

- SNI 改为自家域名，握手指向本机 nginx 真实静态页（无登录表单）
- 本地站默认 127.0.0.1:8443；TCP 协议占用 8443 时自动改 18443，
  握手指向同步修改

### BT/内网拦截（手动选择，默认关）

- 服务端拒绝经节点的 BT 流量和访问内网/私有地址的流量

### 网络与 DNS

- **IPv6 拒绝 + DNS ipv4_only**（默认开）：无 IPv6 出口的服务器
  不再因 IPv6 目标超时十几秒；`SB_OPT_IPV6_REJECT=off` 可退出
- sb.json 内置 DoH DNS（1.1.1.1 / 8.8.8.8），绕开厂商封 53 端口
- **BBR + fq 持久化**（默认开）：sysctl.d 写入，重启不丢；
  检测到厂商加速（skyline_cc）时不强制 BBR，避免与厂商守卫打架

### Hy2 速率守卫（默认开）

- `fix-hy2-rate` 监听 clmi.yaml，刷新刷掉 up/down 时按 sb.json
  自动写回，速率写死、刷新不变

### 证书

- acme 锁定 Let's Encrypt（防默认 ZeroSSL），签发后验证确为
  **EC P-384 + Let's Encrypt**，不是就警告提示重签

### 安全加固

- **SSH 密钥-only**（询问，默认不关）：开启前验证 authorized_keys
  有可用公钥、sshd 配置有效；任一不过就撤销，不会把人锁在外面；
  写入 `00-keyonly.conf` 盖过 cloud-init 的 drop-in
- **fail2ban**：安装时可选标准/严格/宽松参数
- **安全更新**：unattended-upgrades 每日自动装安全更新，
  本地 04:00 自动重启；journald 日志上限 200M

### 订阅

- 默认只生成手动选择组，**不生成负载均衡、不生成自动选择**
  （负载均衡会轮询到慢节点）；`SB_OPT_SUB_GROUPS=auto|full` 加回
- fake-ip-filter 自动加入自家节点域名
- 本地订阅端口拒绝填 10443（HTTPS 订阅专用，填了会撞 nginx）
- 安装结尾直接显示四条订阅地址；菜单 9 同步显示

### 真机验证修复（2027-01-01 圣何塞重装实测）

1. EC-384 验证误报：OpenSSL 输出 `NIST CURVE: P-384`，
   原 grep 找 `NIST P-384` 永远匹配不上 → 已修
2. 内核菜单 `[ "$menu" = "1"]` 缺空格，选 1 却下载旧内核 → 已修
3. Naive 端口没避开已选的 AnyTLS 2096，撞端口起不来 → 已修
4. Reality 偷自己本地站固定 8443，与 AnyTLS 8443 撞 → 已修（自动 18443）
5. FlClash 订阅 location 在 token 生成前挂载被跳过 → 改为本地订阅
   设置后补挂；nginx 用 restart 而非 reload 确保生效
6. 节点信息显示 jq 对 null 报错 → 全部加 null 容错
7. 本地订阅设置结尾调用不存在的 `sb` 快捷方式 → 已移除
8. 可选功能提问移到设置端口之前，选端口时心里有数

## 环境变量（非交互安装）

| 变量 | 作用 |
|---|---|
| `SB_OPT_NAIVE=on/off` | NaiveProxy |
| `SB_OPT_BLOCK_BT=on/off` | BT/内网拦截 |
| `SB_OPT_REALITY_SELF=on/off` | Reality 偷自己 |
| `SB_OPT_IPV6_REJECT=off` | 关闭 IPv6 拒绝 |
| `SB_OPT_HY2_RATE=数字` | Hy2 上下行 Mbps（0=不写） |
| `SB_OPT_SSH_KEYONLY=on/off` | SSH 密钥-only |
| `SB_OPT_FAIL2BAN=standard/strict/lenient/skip` | fail2ban |
| `SB_OPT_HARDENING=off` | 跳过安全更新/journald |
| `SB_OPT_SUB_GROUPS=auto/full` | 订阅组布局 |

## 注意事项

- 重跑脚本会重新生成配置和订阅（token/端口可能变化），
  Naive 与 Hy2 速率有守卫恢复，其余手改内容会被刷掉
- 云厂商安全组要放行所选端口（TCP/UDP 分开），脚本管不到安全组
- Naive 节点不要导入 CMFA/Clash Verge（mihomo 不支持 naive，
  整份配置会加载失败），只用 FlClash 专用订阅
- 旧版本（v1.3/v1.4/v1.6）已从仓库删除；主脚本 `sb-opt.sh`
  为 v1.5，`sb-opt-v1.7.sh` 为当前推荐版

## 版本历史

- v1.1 Hy2 上下行分离
- v1.2 HTTPS 订阅链接显示
- v1.3 HTTPS 订阅进安装流程
- v1.4 fail2ban 进安装流程
- v1.5 Hy2 速率保留链 + sb.json DoH
- v1.6 内核钉版 + SHA256 校验 + 备份/check/回滚，
  BT 拦截与 Reality 偷自己为手动选项
- v1.7 折入舰队手做项（Naive/守卫/IPv6 拒绝/EC-384/密钥-only/
  安全更新/BBR），真机重装验证并修复 8 处问题
