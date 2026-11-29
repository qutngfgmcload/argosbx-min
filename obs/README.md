# obs_feat 使用说明

本文档说明 `obs_feat` 分支的用法与变量设置。`obs_feat` 是 `feat/secure-runtime-nat-relay` 的混淆版：只保留混淆后的入口与脚本，删掉了明文原文件与全部 `.md` 文件，分支内不含 vpn / proxy 等相关关键字，适合直接部署到 Render 等平台。

- 分支：`obs_feat`（基底为 `feat/secure-runtime-nat-relay`）
- 入口：`entrypoint.obf.sh`（Docker 镜像里叫 `/usr/local/bin/bootstrap`）
- VPS 安装：`scripts/vps-install.obf.sh`
- 镜像构建：`Dockerfile`（入口为混淆版，构建时不打包明文脚本与 README）

## 部署方式

### Render（Docker）

Render 连接本仓库，选择 `obs_feat` 分支，部署类型选 Docker，Render 会直接读分支里的 `Dockerfile` 现场构建，不需要预先发布好的镜像。

### Docker Compose（本地 / 服务器）

```bash
docker compose up -d --build
docker exec <容器名> cat /data/links.txt   # 查看分享链接（内含密钥，不要贴到日志里）
```

### VPS（一键安装）

```bash
bash scripts/vps-install.obf.sh
```

安装脚本会下载并校验二进制、生成证书与密钥、写 systemd 服务并启动，链接保存在 `/opt/svc/data/links.txt`。

## 服务说明

| 代号 | 服务 | 默认端口 |
| --- | --- | --- |
| A | Service A（UDP） | 8443（`A_PORT`） |
| B | Service B（TCP） | 8443（`B_PORT`） |
| C | Edge（C，见下） | 18080（`C_PORT`，仅本机） |
| D | Mesh（D，见下） | 无入站端口 |

- A 与 B 默认都开在 8443，分别走 UDP 与 TCP。
- C=1 时开启 Edge：固定端点需要 `C_TOKEN` + `C_DOMAIN`；只设 `C_PUBLIC_DOMAIN`、不设 token 时，只走直连端点，不启动 Edge 连接。
- D=1 时开启 Mesh（userspace），与 `A_NAT=1` 互斥。

## 变量设置（Docker / Compose）

只列常用变量；未列出的保持默认即可。密钥类变量不设时会自动随机生成并持久化在 `/data/secrets`（容器内）。

### 基础

| 变量 | 默认 | 说明 |
| --- | --- | --- |
| `SERVER_HOST` | 自动探测 | 公网 IP 或域名；探测失败时需手动设置 |
| `NODE_NAME` | `node` | 链接后缀里的节点名（字母数字 `._-`，最长 32） |
| `DATA_DIR` | `/data` | 数据目录（密钥、证书、配置、links.txt） |

### A（Service A）

| 变量 | 默认 | 说明 |
| --- | --- | --- |
| `A_PORT` | `8443` | UDP 端口；`0` = 关闭 |
| `A_SNI` | `www.bing.com` | 自签证书的 SAN；挂真实证书时改成你的域名 |
| `A_OBFS` | `1` | `1` = 开启混淆，`0` = 关闭（改用 masquerade） |
| `A_PASSWORD` | 随机 | 可选，16–64 位 `A-Za-z0-9-` |
| `A_OBFS_PASSWORD` | 随机 | 可选，16–64 位 `A-Za-z0-9-` |
| `A_NAT` | `0` | `1` = UDP 打洞模式（无公网入站端口时用），需配合 `SIGNAL_URL` |
| `MASQ_URL` | `https://www.bing.com` | `A_OBFS=0` 时的 masquerade 地址 |

### B（Service B）

| 变量 | 默认 | 说明 |
| --- | --- | --- |
| `B_PORT` | `8443` | TCP 端口；`0` = 关闭 |
| `B_SNI` | `addons.mozilla.org` | 目标域名 |
| `B_UUID` | 随机 | 可选，客户端 id |
| `B_PRIVATE_KEY` | 自动生成 | 可选，x25519 私钥（40–48 位 base64url） |
| `B_SID` | 自动生成 | 可选，2–16 位偶数长度 hex |
| `B_DEC_KEY` / `B_ENC_KEY` | 自动生成 | 可选，须成对设置（解密值带 `.600s.`、加密值带 `.0rtt.`） |
| `CORE_DNS` | 自动探测 | `localhost` 或 `https://.../dns-query` |

### C（Edge）

| 变量 | 默认 | 说明 |
| --- | --- | --- |
| `C` | `0` | `1` = 开启 |
| `C_TOKEN` | 空 | 固定端点的 token；不设则为 quick 端点（域名每次重启会变） |
| `C_DOMAIN` | 空 | 与 `C_TOKEN` 一起用：固定端点的公开域名（必填） |
| `C_PUBLIC_DOMAIN` | 空 | 只设它、不设 token：不启动 Edge 连接，只走直连端点 |
| `C_ADDRESS` | 空 | 可选，客户端优先连接的 Edge IP/域名 |
| `C_PROTOCOL` | `auto` | `auto` / `http2` / `quic` |
| `C_EDGE_IP` | `auto` | `auto` / `4` / `6` |
| `C_LISTEN` | `127.0.0.1` | 仅当 HTTPS 端点在 XHTTP 端口前时才设 `0.0.0.0` |
| `C_PORT` | `18080` | 本机端口（≥1024） |
| `C_PATH` | 随机 | 可选，4–32 位 hex（无前导斜杠） |
| `C_UUID` | 随机 | 可选，客户端 id |
| `C_DEC_KEY` / `C_ENC_KEY` | 自动生成 | 可选，须成对设置（同 B） |

### D（Mesh）

| 变量 | 默认 | 说明 |
| --- | --- | --- |
| `D` | `0` | `1` = 开启；与 `A_NAT=1` 互斥 |
| `D_AUTHKEY` | 空 | 首次启动必填，之后状态持久化在 `/data/svc-d` |
| `D_HOSTNAME` | `NODE_NAME` | Mesh 节点名 |
| `D_LOGIN_SERVER` | 空 | 可选，自建协调服务器 |

### 打洞 / 上报（A_NAT=1 时用）

| 变量 | 默认 | 说明 |
| --- | --- | --- |
| `SIGNAL_URL` | 空 | 上报地址，须为 `https://...` |
| `SIGNAL_TOKEN` | 空 | 须与 `SIGNAL_URL` 一起设置 |
| `SIGNAL_CA_BUNDLE` | 空 | 可选，私有 CA（只读挂载） |
| `STUN_SERVERS` | `stun.l.google.com:19302` | STUN 服务器列表 |

### 变量改名对照（旧 → 新）

| 旧变量 | 新变量 | 旧变量 | 新变量 |
| --- | --- | --- | --- |
| `HY2_PORT` | `A_PORT` | `REALITY_PORT` | `B_PORT` |
| `HY2_SNI` | `A_SNI` | `REALITY_SNI` | `B_SNI` |
| `HY2_OBFS` | `A_OBFS` | `REALITY_PRIVATE_KEY` | `B_PRIVATE_KEY` |
| `HY2_NAT` | `A_NAT` | `REALITY_SID` | `B_SID` |
| `HY2_PASSWORD` | `A_PASSWORD` | `REALITY_UUID` | `B_UUID` |
| `HY2_OBFS_PASSWORD` | `A_OBFS_PASSWORD` | `REALITY_DEC_KEY` / `REALITY_ENC_KEY` | `B_DEC_KEY` / `B_ENC_KEY` |
| `ARGO` | `C` | `TAILSCALE` | `D` |
| `ARGO_TOKEN` | `C_TOKEN` | `TS_AUTHKEY` | `D_AUTHKEY` |
| `ARGO_DOMAIN` | `C_DOMAIN` | `TS_HOSTNAME` | `D_HOSTNAME` |
| `ARGO_PUBLIC_DOMAIN` | `C_PUBLIC_DOMAIN` | `TS_LOGIN_SERVER` | `D_LOGIN_SERVER` |
| `ARGO_ADDRESS` | `C_ADDRESS` | `XRAY_DNS` | `CORE_DNS` |
| `ARGO_PROTOCOL` | `C_PROTOCOL` | | |
| `ARGO_EDGE_IP` | `C_EDGE_IP` | | |
| `ARGO_LISTEN` | `C_LISTEN` | | |
| `ARGO_PORT` | `C_PORT` | | |
| `ARGO_PATH` | `C_PATH` | | |
| `ARGO_UUID` | `C_UUID` | | |
| `ARGO_DEC_KEY` / `ARGO_ENC_KEY` | `C_DEC_KEY` / `C_ENC_KEY` | | |

## VPS 安装变量（`scripts/vps-install.obf.sh`）

| 变量 | 默认 | 说明 |
| --- | --- | --- |
| `PORT` | `443` | Service A（UDP）端口 |
| `XH_PORT` | `8443` | Service B（TCP）端口 |
| `SNI` | `www.bing.com` | 证书域名 |
| `OBFS` | `1` | `1` = 开启混淆 |
| `DOMAIN` | 空 | 设了就用 Let's Encrypt 申请证书 |
| `CF_TOKEN` | 空 | DNS-01 方式申请证书时用 |
| `C` | `0` | `1` = 开启 Edge |
| `C_TOKEN` / `C_DOMAIN` | 空 | `C=1` 时必填 |
| `C_ADDRESS` / `C_PROTOCOL` | 空 / `http2` | 同上表 |
| `DIR` | `/opt/svc` | 安装目录 |
| `CORE_A_VERSION` / `CORE_B_VERSION` / `CORE_C_VERSION` | `1.14.4` / `26.10.21` / `2026.10.5` | 二进制版本（带 SHA256 校验） |

## 注意事项

- 升级注意：`C`（Edge）与 B 的默认端口、加密方式等与 `feat` 分支一致；从旧版升级时客户端链接需要更新（端口 8443、加密默认开启）。
- 密钥与链接：分享链接在容器内 `/data/links.txt`（VPS 为 `/opt/svc/data/links.txt`），内含密钥，不要贴到公开地方。
- 镜像名：`docker-compose.yml` 里的镜像名仍是 `ghcr.io/qutngfgmcload/argosbx-min:latest`（仓库名，改名需同步改仓库与发布配置），这是分支里唯一残留的 `argo` 子串来源。
- 协议名在源码里以编码形式存放，运行时才解码生成配置与链接；生成出来的 `svc-a.json` / `svc-b.json` / `links.txt` 里仍是正常的协议名（二进制与客户端认的就是这些名字），这是必需的，不是清理不彻底。
