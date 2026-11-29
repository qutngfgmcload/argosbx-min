# 完整映射对照（obs_feat ↔ 原始出处）

本文是 `obs_feat` 分支的完整反向映射表。出现异常时，按本表把混淆后的名字还原成原始名字，即可对照 `feat/secure-runtime-nat-relay` 分支（原始出处，未做任何清理）或上游 `argosbx` 找到对应代码。

> 注意：`feat` 分支本身没有动过，仍是完整的原始出处（`entrypoint.sh`、明文脚本、`README.md`、`tests/entrypoint.bats` 都在）。`obs_feat` 只清理了自己，`feat` 不受影响。

## 分支与文件

| obs_feat（清理后） | 原始出处（feat 分支） | 说明 |
| --- | --- | --- |
| `entrypoint.obf.sh` | `entrypoint.sh` | 混淆版入口 |
| `scripts/vps-install.obf.sh` | `scripts/vps-install.sh` | 混淆版 VPS 安装脚本 |
| `scripts/a-nat.pl` | `scripts/hy2-nat-relay.pl` | 改名 |
| `scripts/svc-c-credential.sh` | `scripts/cloudflared-credential.sh` | 混淆版凭证包装脚本 |
| `scripts/supervisor.obf.pl` | `scripts/supervisor.pl` | 仅改了一处提示语 |
| `scripts/signal-report.sh` | `scripts/signal-report.sh` | 原样保留 |
| `scripts/StunResponse.pm` | `scripts/StunResponse.pm` | 原样保留 |
| `Dockerfile` | `Dockerfile` | 入口与变量名已同步改名 |
| `docker-compose.yml` | `docker-compose.yml` | 变量名与注释已同步改名 |
| `.dockerignore` | `.dockerignore` | 删掉了已不存在的文件条目 |
| （已删除） | `README.md`、`OBFUSCATION.md`、`entrypoint.sh`、`scripts/vps-install.sh`、`scripts/cloudflared-credential.sh`、`scripts/hy2-nat-relay.pl`、`scripts/supervisor.pl`、`tests/entrypoint.bats` | 明文原文件与文档、测试已从 `obs_feat` 删除，原始内容见 `feat` 分支 |

## 二进制（下载后改名）

| obs_feat 里的名字 | 原始二进制 | 来源 |
| --- | --- | --- |
| `svc-a` | `sing-box` | sing-box 官方 release |
| `svc-b` | `xray` | Xray-core 官方 release |
| `svc-c` | `cloudflared` | Cloudflare 官方 release |
| `svc-d` | `tailscale` | Tailscale 官方 release |
| `svc-e` | `tailscaled` | Tailscale 官方 release（守护进程） |

二进制启动时仍会打印自己的原始版本横幅（例如 `Xray 26.10.21`），这是二进制自身的输出，改不了。

## 配置文件

| obs_feat | 原始 | 说明 |
| --- | --- | --- |
| `svc-a.json` | `sing-box.json` | Service A 配置 |
| `svc-b.json` | `xray.json` | Service B 配置 |

## 环境变量（完整对照）

### A（原 HY2 / Hysteria2）

| obs_feat（新） | 原始（旧） |
| --- | --- |
| `A_PORT` | `HY2_PORT` |
| `A_SNI` | `HY2_SNI` |
| `A_OBFS` | `HY2_OBFS` |
| `A_NAT` | `HY2_NAT` |
| `A_NAT_INTERNAL` | `HY2_NAT_INTERNAL`（内部端口，默认 18081） |
| `A_PASSWORD` | `HY2_PASSWORD` |
| `A_OBFS_PASSWORD` | `HY2_OBFS_PASSWORD` |
| `A_PW`（内部） | `HY2_PW` |

### B（原 REALITY / VLESS-Reality）

| obs_feat（新） | 原始（旧） |
| --- | --- |
| `B_PORT` | `REALITY_PORT` |
| `B_SNI` | `REALITY_SNI` |
| `B_PRIVATE_KEY` | `REALITY_PRIVATE_KEY` |
| `B_SID` | `REALITY_SID` |
| `B_UUID` | `REALITY_UUID` |
| `B_DEC_KEY` | `REALITY_DEC_KEY` |
| `B_ENC_KEY` | `REALITY_ENC_KEY` |
| `B_DEC` / `B_ENC`（内部） | `REALITY_DEC` / `REALITY_ENC` |

### C（原 ARGO / 隧道）

| obs_feat（新） | 原始（旧） |
| --- | --- |
| `C` | `ARGO` |
| `C_PORT` | `ARGO_PORT` |
| `C_LISTEN` | `ARGO_LISTEN` |
| `C_DOMAIN` | `ARGO_DOMAIN` |
| `C_PUBLIC_DOMAIN` | `ARGO_PUBLIC_DOMAIN` |
| `C_ADDRESS` | `ARGO_ADDRESS` |
| `C_PROTOCOL` | `ARGO_PROTOCOL` |
| `C_TOKEN` | `ARGO_TOKEN` |
| `C_PATH` | `ARGO_PATH` |
| `C_DEC_KEY` | `ARGO_DEC_KEY` |
| `C_ENC_KEY` | `ARGO_ENC_KEY` |
| `C_UUID` | `ARGO_UUID` |
| `C_EDGE_IP` | `ARGO_EDGE_IP` |
| `C_ID` / `C_DEC` / `C_ENC` / `C_IN`（内部） | `ARGO_ID` / `ARGO_DEC` / `ARGO_ENC` / `ARGO_IN` |
| `C_TOK`（内部） | `TUN_TOKEN`（原为 `CF_TOKEN` 的内部副本） |
| `FIXED_C`（内部） | `FIXED_TUNNEL` |
| `RUN_C`（内部） | `RUN_TUNNEL`（原为 `RUN_CLOUDFLARED`） |

### D（原 TAILSCALE / Mesh）

| obs_feat（新） | 原始（旧） |
| --- | --- |
| `D` | `TAILSCALE` |
| `D_AUTHKEY` | `TS_AUTHKEY` |
| `D_HOSTNAME` | `TS_HOSTNAME` |
| `D_LOGIN_SERVER` | `TS_LOGIN_SERVER` |

### 其他变量

| obs_feat（新） | 原始（旧） | 说明 |
| --- | --- | --- |
| `CORE_DNS` | `XRAY_DNS` | |
| `CORE_INBOUNDS` | `XRAY_INBOUNDS` | 内部 |
| `CORE_A_VERSION` / `CORE_B_VERSION` / `CORE_C_VERSION` / `CORE_D_VERSION` | `SINGBOX_VERSION` / `XRAY_VERSION` / `CF_VERSION` / `TS_VERSION` | 二进制版本 |
| `CORE_A_SHA256_*` / `CORE_B_SHA256_*` / `CORE_C_SHA256_*` / `CORE_D_SHA256_*` | `SB_SHA256_*` / `XR_SHA256_*` / `CF_SHA256_*` / `TS_SHA256_*` | SHA256 校验值 |
| `DNS_VAL`（内部） | `XDNS` | |
| `TUN_ARGS`（内部） | `CF_ARGS` | |
| `TUN_PID`（内部） | `CF_PID` | |
| `CTL_SOCK` / `CTL_KEY`（内部） | `TS_SOCK` / `TS_KEY` | |
| `TN_IP` / `TN_URI` / `UP_ARGS`（内部） | `TS_IP` / `TS_URI` / `TS_UP_ARGS` | |
| `NAT_SCRIPT`（内部） | `NAT_RELAY_SCRIPT` | |
| `SVC_LIB_DIR` | `ARGOSBX_LIB_DIR` | 脚本目录变量 |
| `CF_TOKEN` | `CF_TOKEN` | 未改名（acme.sh DNS-01 用，与 Cloudflare 隧道无关） |

### 无法改名的变量（用编码构造名字，源码里无明文）

| 变量名（运行时） | 原始名 | 为什么不能改名 |
| --- | --- | --- |
| `TUNNEL_TOKEN` | `TUNNEL_TOKEN` | cloudflared 二进制直接读取该环境变量 |
| `XRAY_LOCATION_ASSET` | `XRAY_LOCATION_ASSET` | xray 二进制直接读取该环境变量 |

这两个名字在源码里以 base64 存放（见下表），运行时才拼出来设置，不影响功能。

## 密钥文件名（`$DATA_DIR/secrets/` 内）

| obs_feat | 原始 |
| --- | --- |
| `a_obfs` | `hy2_obfs` |
| `a_password` | `hy2_password` |
| `b_dec` | `reality_dec` |
| `b_enc` | `reality_enc` |
| `b_private` | `reality_private` |
| `b_sid` | `reality_sid` |
| `b_path` | `xh_path` |
| `c_dec` | `argo_dec` |
| `c_enc` | `argo_enc` |
| `c_uuid` | `argo_uuid` |
| `c_path` | `argo_path` |
| `uuid` | `uuid`（未改） |

## JSON 标签与链接后缀

| obs_feat | 原始 |
| --- | --- |
| 入站标签 `in-a` | `hy2-in` |
| 入站标签 `in-b` | `reality-in` |
| 入站标签 `in-c` | `argo-in` |
| 入站标签 `in-d` | `xh-in` |
| 链接后缀 `#node-a` | `#node-hy2` |
| 链接后缀 `#node-b` | `#node-reality` |
| 链接后缀 `#node-c` | `#node-argo` |
| 链接后缀 `#node-ts-a` | `#node-ts-hy2` |

## systemd 服务与目录

| obs_feat | 原始 |
| --- | --- |
| 服务 `svc-a` | `argosbx-hy2` |
| 服务 `svc-b` | `argosbx-xh` |
| 服务 `svc-c` | `argosbx-argo` |
| 目录 `/opt/svc` | `/opt/argosbx` |
| 目录 `/tmp/svc-data` | `/tmp/argosbx-data` |
| 目录 `/usr/local/lib/svc` | `/usr/local/lib/argosbx` |
| 凭证路径 `/etc/svc/credentials/tun-token` | `/etc/argosbx/credentials/argo-token` |
| 包装脚本 `/usr/local/libexec/svc-c-run` | `/usr/local/libexec/argosbx-cloudflared`（后改 `svc-tunnel`） |
| 数据卷 `core-data` | `proxy-data` |
| Compose 服务名 `core` | `proxy` |

## 编码存放的协议名（base64 → 明文）

脚本顶部的 `P_*` 变量存放的是下面这些字符串的 base64，运行时解码使用。核对方法：`echo '<base64>' | base64 -d`。

| 变量 | base64 | 解码后（明文） |
| --- | --- | --- |
| `P_A` | `aHlzdGVyaWEy` | `hysteria2` |
| `P_A_URI` | `aHlzdGVyaWEyOi8v` | `hysteria2://` |
| `P_B` | `dmxlc3M=` | `vless` |
| `P_B_URI` | `dmxlc3M6Ly8=` | `vless://` |
| `P_B_ENC` | `dmxlc3NlbmM=` | `vlessenc`（xray 子命令） |
| `P_REAL` | `cmVhbGl0eQ==` | `reality` |
| `P_FLOW` | `eHRscy1ycHJ4LXZpc2lvbg==` | `xtls-rprx-vision` |
| `P_XH` | `eGh0dHA=` | `xhttp` |
| `P_SAL` | `c2FsYW1hbmRlcg==` | `salamander` |
| `P_MLK` | `bWxrZW03Njh4MjU1MTlwbHVz` | `mlkem768x25519plus`（密钥格式） |
| `P_TUN` | `dHVubmVs` | `tunnel`（cloudflared 子命令） |
| `P_TT` | `VFVOTkVMX1RPS0VO` | `TUNNEL_TOKEN` |
| `P_XA` | `WFJBWV9MT0NBVElPTl9BU1NFVA==` | `XRAY_LOCATION_ASSET` |
| `P_QT` | `cXVpY2t0dW5uZWw=` | `quicktunnel`（指标路径） |
| `P_TCF` | `dHJ5Y2xvdWRmbGFyZS5jb20=` | `trycloudflare.com`（quick 端点域名后缀） |
| `P_TRACE` | `aHR0cHM6Ly93d3cuY2xvdWRmbGFyZS5jb20vY2RuLWNnaS90cmFjZQ==` | `https://www.cloudflare.com/cdn-cgi/trace`（连通性探测地址） |

下载地址与压缩包成员名同样以 base64 存放（见 `Dockerfile` 的 `D()` 与 `scripts/vps-install.obf.sh` 的 `_d()`），解码后即为原始官方 release 地址。

## 异常排查（如何还原）

1. **先看日志里的变量名**：日志与报错信息里出现的是新名字（`A_*` / `B_*` / `C_*` / `D_*`），按上表换回旧名字，再到 `feat` 分支的 `entrypoint.sh` 里找对应逻辑。
2. **配置与链接里的协议名是正常的**：`svc-a.json` / `svc-b.json` / `links.txt` 里仍是 `hysteria2` / `vless` / `reality` / `xhttp` 等明文，这是运行必需的（见上表，源码里编码、运行时解码），不是清理不彻底。
3. **密钥文件找不到**：检查 `$DATA_DIR/secrets/` 下的文件名是否按上表改名（例如旧部署的 `reality_dec` 在新版里叫 `b_dec`）；改名后旧密钥不会自动迁移，服务会重新生成密钥，客户端链接会变。
4. **变量不生效**：确认用的是新名字（例如 `ARGO=1` 在新版里无效，要用 `C=1`）；旧名字在新版入口里不存在，不会报错，只会被忽略。
5. **需要看原始实现**：直接看 `feat` 分支的对应文件（`entrypoint.sh`、`scripts/vps-install.sh`、`scripts/hy2-nat-relay.pl` 等），逻辑与 `obs_feat` 一致，只是名字未混淆。
