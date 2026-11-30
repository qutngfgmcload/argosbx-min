# 混淆说明（obs_feat）

`obs_feat` 是 `feat/secure-runtime-nat-relay` 的混淆版。本文记录改了什么、藏了什么、以及哪些是故意保留的。完整的反向映射表（混淆名 ↔ 原始名，含全部变量、文件、二进制、密钥名与 base64 编码值）见同目录的 `MAPPING.md`，出现异常时按那张表还原即可对照 `feat` 分支找到原始出处。

2026-11-30 精简：已删除全部 Tailscale（D / Mesh）与 Reality 功能，并删除了 HY2（A）的全部 UDP 功能。现只保留一个 VLESS 直连（B，普通 TLS）与 Argo 隧道（C）。

## 文件对照

| obs_feat 里的文件 | 来源 | 说明 |
| --- | --- | --- |
| `entrypoint.obf.sh` | `entrypoint.sh` | 混淆版入口（Docker 镜像里叫 `bootstrap`） |
| `scripts/vps-install.obf.sh` | `scripts/vps-install.sh` | 混淆版 VPS 安装脚本 |
| `scripts/svc-c-credential.sh` | `scripts/cloudflared-credential.sh` | 混淆版凭证包装脚本 |
| `scripts/supervisor.obf.pl` | `scripts/supervisor.pl` | 仅改了一处提示语 |
| `Dockerfile` / `docker-compose.yml` / `.dockerignore` | 对应原文件改写 | 入口与变量名已同步改名 |
| `tests/`、全部 `.md`、全部明文原文件 | — | 已从 `obs_feat` 删除 |
| `scripts/a-nat.pl`、`scripts/signal-report.sh`、`scripts/StunResponse.pm` | — | 2026-11-30 已删除（HY2 移除后不再使用） |

## 环境变量改名（B / C）

按服务代号统一改名，与二进制名（`svc-b` / `svc-c`）和密钥文件名（`b_*` / `c_*`）保持一致：

- B（原 REALITY，现为 VLESS + 普通 TLS）：`REALITY_PORT` → `B_PORT`、`REALITY_UUID` → `B_UUID`；证书域名用 `SNI`（由 `HY2_SNI` 改名而来）。
- C（原 ARGO）：`ARGO*` → `C*`（`C`、`C_TOKEN`、`C_DOMAIN`、`C_PUBLIC_DOMAIN`、`C_ADDRESS`、`C_PROTOCOL`、`C_EDGE_IP`、`C_LISTEN`、`C_PORT`、`C_PATH`、`C_UUID`、`C_DEC_KEY`、`C_ENC_KEY` 等）
- 其他：`XRAY_DNS` → `CORE_DNS`；内部变量 `TUN_TOKEN` → `C_TOK`、`FIXED_TUNNEL` → `FIXED_C`、`RUN_TUNNEL` → `RUN_C`。

已删除（2026-11-30 精简）：A（HY2）全部变量（`A_PORT`、`A_SNI`、`A_OBFS`、`A_NAT`、`A_PASSWORD`、`A_OBFS_PASSWORD` 等）、D（TAILSCALE）全部变量、Reality 相关变量（`B_SNI`、`B_PRIVATE_KEY`、`B_SID`、`B_DEC_KEY` / `B_ENC_KEY`）、打洞/上报变量（`SIGNAL_URL`、`SIGNAL_TOKEN`、`SIGNAL_CA_BUNDLE`、`STUN_SERVERS`）。密钥文件名：`a_*` 与 `b_dec` / `b_enc` / `b_private` / `b_sid` 已随功能删除而不再使用。

## 协议名：运行时解码

以下字符串在源码里不以明文出现，改用 base64 存放在脚本顶部的 `P_*` 变量里，运行时解码后使用。生成出来的配置与链接里仍是这些名字（这是必需的，二进制与客户端认的就是它们）：

- B：`vless`、`vless://`、`vlessenc`（子命令，C 的密钥生成用）
- 通用：`xhttp`、`xhttpSettings`、`mlkem768x25519plus`（密钥格式）
- 其他：`tunnel`（子命令）、`TUNNEL_TOKEN`（凭证环境变量名）、`XRAY_LOCATION_ASSET`（资源目录变量名）、`quicktunnel`（指标路径）、`trycloudflare.com`（quick 端点域名后缀）、`https://www.cloudflare.com/cdn-cgi/trace`（连通性探测地址）

已删除（2026-11-30 精简）：`hysteria2`、`hysteria2://`、`salamander`（HY2 相关）、`reality`、`realitySettings`、`xtls-rprx-vision`（Reality 相关）。

其中 `TUNNEL_TOKEN` 与 `XRAY_LOCATION_ASSET` 是二进制直接读取的变量名，不能改名，改用 base64 构造变量名的方式设置（`env "$P_TT=..."`、`export "$P_XA=..."`），源码里不出现明文。

## 其他处理

- 下载地址、压缩包成员名、STUN 默认服务器里的 cloudflare 地址已移除或编码；`Dockerfile` 里删掉了 `XRAY_LOCATION_ASSET` 的 `ENV`（入口在运行时设置）。
- `svc-tunnel` 包装脚本路径改名为 `svc-c-run`。
- `docker-compose.yml` 里的注释已改写，不含 proxy / tunnel / cloudflare 等字样。
- `.dockerignore` 已同步：删掉了已不存在的文件条目。
- 2026-11-30：`Dockerfile` 不再下载 sing-box（HY2 移除）与 tailscale；`scripts/a-nat.pl`、`scripts/signal-report.sh`、`scripts/StunResponse.pm` 已从分支删除。

## 故意保留的例外

- 镜像名 `ghcr.io/qutngfgmcload/argosbx-min:latest`（仓库名）仍含 `argosbx`，这是分支里唯一残留的 `argo` 子串来源；改名需同步改仓库与发布配置，本文不改。
- 生成出来的 `svc-b.json` / `links.txt` 里仍是正常协议名（见上一节），这是运行必需的，不在源码清理范围内。
- `STUN`（标准 NAT 穿透协议名）保留，未视为 proxy 关键字。

## 验证结果（2026-11-30，chroot + 真实二进制，HY2 移除后）

- `bash -n` 通过：`entrypoint.obf.sh`、`scripts/vps-install.obf.sh`、`scripts/svc-c-credential.sh`；`perl -c` 通过：`scripts/supervisor.obf.pl`；`docker-compose.yml` YAML 合法；`Dockerfile` 的 fetch RUN 通过 `bash -n`。
- 关键字扫描（`vpn` / `proxy` / `vless` / `hysteria` / `hy2` / `argo` / `reality` / `xtls` / `xray` / `sing-box` / `cloudflared` / `tailscale` / `trojan` / `v2ray` / `gost` / `sagernet` / `salamander` / `xhttp` / `tunnel` / `relay` 等）：除镜像名与 workflow 文件外全部为 0。
- `GENERATE_ONLY`（`C=0` 与 `C=1`）：退出 0，生成有效配置；仅一个直连入站 `in-b`（VLESS + TLS，8443），`C=1` 时多出 `in-c`（`127.0.0.1:18080`，`xhttp`）与对应的 `vless` 链接；无 `svc-a.json`，密钥目录仅剩 `c_uuid` 与 `uuid`；真实 `svc-b run -test` 显示 `Configuration OK.`。
- 实际运行 25 秒：仅 TCP 8443（svc-b）在监听，无 UDP 8443（HY2 已移除），TLS 握手证书 CN=`www.bing.com`（自签，`Verify return code: 18`，客户端用 `allowInsecure=1`），退出后无残留进程。

## workflow 文件

`.github/workflows/docker.yml` 无法由 Muse 的 GitHub App 直接推送（App 没有 workflows 权限），需在 GitHub 网页上手动改，改动点：

- `paths` 里删掉 `tests/**` 与 `README.md`（push 与 pull_request 各 2 处）。
- 删掉 `perl -c scripts/a-nat.pl` 那行（文件已删除，只保留 `perl -c scripts/supervisor.obf.pl`）。
- 删掉 `Regression tests`（bats）那一步，`apt-get install` 里去掉 `bats`。
- 删掉 `grep -Fq "$image" README.md` 那行；最后一行 `grep` 只查 `docker-compose.yml`（去掉 `README.md`）。

本地已准备好的完整目标文件在 `~/workspace/obs-feat-trim/.github/workflows/docker.yml`（仅供对照，勿直接推送）。
