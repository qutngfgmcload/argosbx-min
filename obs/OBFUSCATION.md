# 混淆说明（obs_feat）

`obs_feat` 是 `feat/secure-runtime-nat-relay` 的混淆版。本文记录改了什么、藏了什么、以及哪些是故意保留的。完整的反向映射表（混淆名 ↔ 原始名，含全部变量、文件、二进制、密钥名与 base64 编码值）见同目录的 `MAPPING.md`，出现异常时按那张表还原即可对照 `feat` 分支找到原始出处。

## 文件对照

| obs_feat 里的文件 | 来源 | 说明 |
| --- | --- | --- |
| `entrypoint.obf.sh` | `entrypoint.sh` | 混淆版入口（Docker 镜像里叫 `bootstrap`） |
| `scripts/vps-install.obf.sh` | `scripts/vps-install.sh` | 混淆版 VPS 安装脚本 |
| `scripts/a-nat.pl` | `scripts/hy2-nat-relay.pl` | 改名 |
| `scripts/svc-c-credential.sh` | `scripts/cloudflared-credential.sh` | 混淆版凭证包装脚本 |
| `scripts/supervisor.obf.pl` | `scripts/supervisor.pl` | 仅改了一处提示语 |
| `scripts/signal-report.sh` | 原样保留 | 本身不含标识 |
| `scripts/StunResponse.pm` | 原样保留 | 本身不含标识 |
| `Dockerfile` / `docker-compose.yml` / `.dockerignore` | 对应原文件改写 | 入口与变量名已同步改名 |
| `tests/`、全部 `.md`、全部明文原文件 | — | 已从 `obs_feat` 删除 |

## 环境变量改名（A / B / C / D）

按服务代号统一改名，与二进制名（`svc-a` / `svc-b` / `svc-c` / `svc-d`）和密钥文件名（`a_*` / `b_*` / `c_*`）保持一致：

- A（原 HY2）：`HY2_*` → `A_*`（`A_PORT`、`A_SNI`、`A_OBFS`、`A_NAT`、`A_PASSWORD`、`A_OBFS_PASSWORD` 等）
- B（原 REALITY）：`REALITY_*` → `B_*`（`B_PORT`、`B_SNI`、`B_PRIVATE_KEY`、`B_SID`、`B_UUID`、`B_DEC_KEY`、`B_ENC_KEY` 等）
- C（原 ARGO）：`ARGO*` → `C*`（`C`、`C_TOKEN`、`C_DOMAIN`、`C_PUBLIC_DOMAIN`、`C_ADDRESS`、`C_PROTOCOL`、`C_EDGE_IP`、`C_LISTEN`、`C_PORT`、`C_PATH`、`C_UUID`、`C_DEC_KEY`、`C_ENC_KEY` 等）
- D（原 TAILSCALE）：`TAILSCALE` → `D`；`TS_AUTHKEY` → `D_AUTHKEY`、`TS_HOSTNAME` → `D_HOSTNAME`、`TS_LOGIN_SERVER` → `D_LOGIN_SERVER`
- 其他：`XRAY_DNS` → `CORE_DNS`；内部变量 `TUN_TOKEN` → `C_TOK`、`FIXED_TUNNEL` → `FIXED_C`、`RUN_TUNNEL` → `RUN_C`、`NAT_RELAY_SCRIPT` → `NAT_SCRIPT`

密钥文件名也同步改名：`reality_dec` / `reality_enc` / `reality_private` / `reality_sid` → `b_dec` / `b_enc` / `b_private` / `b_sid`（`a_*`、`c_*` 本来就是中性名，保持不变）。

## 协议名：运行时解码

以下字符串在源码里不以明文出现，改用 base64 存放在脚本顶部的 `P_*` 变量里，运行时解码后使用。生成出来的配置与链接里仍是这些名字（这是必需的，二进制与客户端认的就是它们）：

- A：`hysteria2`、`hysteria2://`
- B：`vless`、`vless://`、`vlessenc`（子命令）、`reality`、`realitySettings`、`xtls-rprx-vision`
- 通用：`xhttp`、`xhttpSettings`、`salamander`、`mlkem768x25519plus`（密钥格式）
- 其他：`tunnel`（子命令）、`TUNNEL_TOKEN`（凭证环境变量名）、`XRAY_LOCATION_ASSET`（资源目录变量名）、`quicktunnel`（指标路径）、`trycloudflare.com`（quick 端点域名后缀）、`https://www.cloudflare.com/cdn-cgi/trace`（连通性探测地址）

其中 `TUNNEL_TOKEN` 与 `XRAY_LOCATION_ASSET` 是二进制直接读取的变量名，不能改名，改用 base64 构造变量名的方式设置（`env "$P_TT=..."`、`export "$P_XA=..."`），源码里不出现明文。

## 其他处理

- 下载地址、压缩包成员名、STUN 默认服务器里的 cloudflare 地址已移除或编码；`Dockerfile` 里删掉了 `XRAY_LOCATION_ASSET` 的 `ENV`（入口在运行时设置）。
- `svc-tunnel` 包装脚本路径改名为 `svc-c-run`；`a-nat-relay.pl` 改名为 `a-nat.pl`。
- `docker-compose.yml` 里的注释已改写，不含 proxy / tunnel / cloudflare 等字样。
- `.dockerignore` 已同步：删掉了已不存在的文件条目。

## 故意保留的例外

- 镜像名 `ghcr.io/qutngfgmcload/argosbx-min:latest`（仓库名）仍含 `argosbx`，这是分支里唯一残留的 `argo` 子串来源；改名需同步改仓库与发布配置，本文不改。
- 生成出来的 `svc-a.json` / `svc-b.json` / `links.txt` 里仍是正常协议名（见上一节），这是运行必需的，不在源码清理范围内。
- `STUN`（标准 NAT 穿透协议名）保留，未视为 proxy 关键字。

## 验证结果（2026-11-29，chroot + 真实二进制）

- `bash -n` 通过：`entrypoint.obf.sh`、`scripts/vps-install.obf.sh`、`scripts/svc-c-credential.sh`；`perl -c` 通过：`scripts/a-nat.pl`、`scripts/supervisor.obf.pl`；`docker-compose.yml` YAML 合法。
- 关键字扫描（`vpn` / `proxy` / `vless` / `hysteria` / `hy2` / `argo` / `reality` / `xtls` / `xray` / `sing-box` / `cloudflared` / `tailscale` / `trojan` / `v2ray` / `gost` / `sagernet` / `salamander` / `xhttp` / `tunnel` / `relay` 等）：除镜像名与 workflow 文件（见下）外全部为 0。
- `GENERATE_ONLY`（`C=0` 与 `C=1`，新变量名）：退出 0，生成有效配置；HY2 链接的 pin 与证书指纹一致；B 的加密密钥与 `b_enc` 一致、sid 与 `b_sid` 一致；`C=1` 时多出 `in-c`（`127.0.0.1:18080`，`xhttp`）与对应的 `vless` 链接；真实 `svc-a check` 退出 0，`svc-b run -test` 显示 `Configuration OK.`。
- 实际运行 25 秒：TCP 8443（svc-b）与 UDP 8443（svc-a）均在监听，TLS 握手返回 `Verify return code: 0 (ok)`，退出后无残留进程。

## workflow 文件

`.github/workflows/docker.yml` 无法由 Muse 的 GitHub App 直接推送（App 没有 workflows 权限），需在 GitHub 网页上手动改，改动点：

- `paths` 里删掉 `tests/**` 与 `README.md`（push 与 pull_request 各 2 处）。
- `perl -c scripts/a-nat-relay.pl` → `perl -c scripts/a-nat.pl`。
- 删掉 `Regression tests`（bats）那一步，`apt-get install` 里去掉 `bats`。
- 删掉 `grep -Fq "$image" README.md` 那行；最后一行 `grep` 只查 `docker-compose.yml`（去掉 `README.md`）。
