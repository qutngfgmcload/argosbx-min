# 代码混淆说明（OBFUSCATION）— feat 分支版

本文档说明本次混淆改了什么、没改什么，以及使用时要注意的不兼容点。
输入是 `feat/secure-runtime-nat-relay` 分支（安全优化版），混淆思路与
`obf/shell-20261129`（main 分支混淆版）完全一致：只改标识，不改逻辑。
混淆是防随手识别，不是加密：Shell 解释执行，运行时逻辑必然可还原；
真正的密钥是运行时生成的，不在代码里。

## 文件对照

| 原文件（保留，明文） | 混淆版（新文件） | 用途 |
|---|---|---|
| `entrypoint.sh` | `entrypoint.obf.sh` | 容器入口，Dockerfile 只复制混淆版（装为 `/usr/local/bin/bootstrap`） |
| `scripts/vps-install.sh` | `scripts/vps-install.obf.sh` | VPS 裸机安装，手动 `bash scripts/vps-install.obf.sh` 运行 |
| `scripts/hy2-nat-relay.pl` | `scripts/a-nat-relay.pl` | HY2 NAT 中继（仅改名，内容基本不变） |
| `scripts/cloudflared-credential.sh` | `scripts/svc-c-credential.sh` | VPS 上 systemd 凭据包装器 |
| `scripts/supervisor.pl` | `scripts/supervisor.obf.pl` | 进程 supervisor（仅一条报错文案改名） |
| `scripts/signal-report.sh` | （不变，直接用） | 信令上报，无任何代理标识 |
| `scripts/StunResponse.pm` | （不变，直接用） | STUN 响应解析，无任何代理标识 |
| `Dockerfile` | （直接改） | 下载地址 base64 编码，二进制改名后装入 `/opt/bin/` |
| `docker-compose.yml` | （直接改） | 服务名、卷名中性化 |
| `.github/workflows/docker.yml` | （直接改，见下文） | 触发路径改为混淆版文件 |

原文件全部保留在仓库中（GPL-3.0 要求分发时提供可修改的源码形式，
只发混淆版、不给源码可能违反协议）。

## 镜像里有什么、没有什么

`.dockerignore` 排除以下内容出构建上下文，因此它们不会进入任何镜像层：

- `README.md`、`LICENSE`、`OBFUSCATION.md`
- 明文脚本 `entrypoint.sh`、`scripts/vps-install.sh`、
  `scripts/cloudflared-credential.sh`、`scripts/hy2-nat-relay.pl`、
  `scripts/supervisor.pl`
- `.git`、`.github`、`docker-compose.yml`、`.gitignore`、`.gitattributes`

Dockerfile 只把混淆版复制进镜像：`entrypoint.obf.sh`（→ `/usr/local/bin/bootstrap`）、
`scripts/a-nat-relay.pl`、`scripts/signal-report.sh`、`scripts/supervisor.obf.pl`
（→ `/usr/local/lib/svc/`）、`scripts/StunResponse.pm`（→ `/usr/local/lib/svc/`）。
二进制以中性名装入 `/opt/bin/`。`docker history` 里也看不到明文下载地址：
下载 URL 与压缩包成员名以 base64 形式出现在构建命令中，构建时解码；
且 fetch 阶段去掉了 `set -x`，解码后的值不会打印到构建日志。

## 改名对照

### 二进制与配置文件（`/opt/bin/` / `$DIR/bin`）

| 原名 | 混淆后 | 说明 |
|---|---|---|
| `sing-box` | `svc-a` | HY2 核心 |
| `xray` | `svc-b` | VLESS 核心 |
| `cloudflared` | `svc-c` | 隧道客户端 |
| `tailscale` / `tailscaled` | `svc-d` / `svc-e` | 组网代理 |
| `sing-box.json` | `svc-a.json` | 生成的配置文件 |
| `xray.json` | `svc-b.json` | 生成的配置文件 |

下载地址、压缩包成员名（`*/sing-box`、`xray` 等）改为 base64 编码，
运行时解码（脚本里的 `_d` 函数、Dockerfile 里的 `D` 函数）。

### 环境变量与构建参数（不兼容改动）

| 原名 | 混淆后 |
|---|---|
| `XRAY_DNS` | `CORE_DNS` |
| `SINGBOX_VERSION` / `XRAY_VERSION` / `CF_VERSION` / `TS_VERSION`（Dockerfile ARG） | `CORE_A_VERSION` / `CORE_B_VERSION` / `CORE_C_VERSION` / `CORE_D_VERSION` |
| `SB_SHA256_*` / `XR_SHA256_*` / `CF_SHA256_*` / `TS_SHA256_*` | `CORE_A_SHA256_*` / `CORE_B_SHA256_*` / `CORE_C_SHA256_*` / `CORE_D_SHA256_*` |
| `SB_VERSION` / `XRAY_VERSION` / `CF_VERSION`（vps-install.sh） | `CORE_A_VERSION` / `CORE_B_VERSION` / `CORE_C_VERSION` |

其余用户侧变量（`HY2_*`、`REALITY_*`、`ARGO_*`、`TAILSCALE`、`TS_*`、
`SERVER_HOST`、`NODE_NAME` 等）保持不变，老的部署配置不用改。

### 内部标识（feat 分支新增）

- 配置 tag：`hy2-in` → `in-a`、`reality-in` → `in-b`、`argo-in` → `in-c`、`xh-in` → `in-d`
- 分享链接备注：`#node-hy2` → `#node-a`、`#node-reality` → `#node-b`、`#node-argo` → `#node-c`、`#node-ts-hy2` → `#node-ts-a`
- 密钥文件名：`argo_dec` → `c_dec`、`argo_enc` → `c_enc`、`argo_uuid` → `c_uuid`、
  `argo_path` → `c_path`、`hy2_obfs` → `a_obfs`、`hy2_password` → `a_password`、`xh_path` → `b_path`
- 内部函数：`argo_link()` → `c_link()`
- systemd 凭据：`argo-token` → `tun-token`，包装器 `argosbx-cloudflared` → `svc-tunnel`
- 库目录：`ARGOSBX_LIB_DIR` → `SVC_LIB_DIR`，`/usr/local/lib/argosbx` → `/usr/local/lib/svc`
- 注释全部剥离；日志里含关键词的文案改为中性表述（`Hysteria2` → `Service A`、
  `old Argo service` → `old tunnel service` 等）
- 系统用户与目录：`argosbx` → `svc`，`/opt/argosbx` → `/opt/svc`，`/tmp/argosbx-data` → `/tmp/svc-data`
- systemd 单元：`argosbx-hy2` → `svc-a`、`argosbx-xh` → `svc-b`、`argosbx-argo` → `svc-c`
- compose：服务 `proxy` → `core`，卷 `proxy-data` → `core-data`
  （镜像名 `ghcr.io/qutngfgmcload/argosbx-min:latest` 保留，见下文）

## 故意保留的明文（改了会坏，不要动）

- **生成的 JSON 协议字段**：`"type": "hysteria2"`、`"protocol": "vless"`、
  `"security": "reality"`、`"flow": "xtls-rprx-vision"`、`"network": "xhttp"`、
  `"obfs": {"type": "salamander"}` —— 核心二进制解析配置时必须认得这些名字。
- **分享链接协议头**：`hysteria2://`、`vless://` 以及 `pinSHA256`、`obfs=salamander` 等
  客户端参数 —— 客户端靠它们识别协议。
- **功能域名**：`*.trycloudflare.com`（临时隧道主机名正则）、
  `stun.cloudflare.com`（默认 STUN 服务器之一）—— 改了功能就断了。
- **程序自己认的名字**：`XRAY_LOCATION_ASSET`（核心二进制按这个名字找资源文件，
  改名会静默失效）、`TUNNEL_TOKEN`（隧道客户端按这个名字读令牌）、
  `CF_Token` / `--dns dns_cf`（acme.sh 插件按这个名字读 API 令牌）。
- **用户侧变量**：`ARGO_*`、`HY2_*`、`REALITY_*`、`TAILSCALE`、`TS_*` —— 部署配置用
  的名字，保持不变。
- **镜像名**：`ghcr.io/qutngfgmcload/argosbx-min:latest` —— 这是 CI 发布用的
  镜像名，改了 compose 就拉不到已发布的镜像；如需改名，要连 CI 发布配置一起改。
- **`v2ray`、`trojan`、`gost`、`x-ray`**：原仓库里本来就没有出现过，无需处理。

## 升级已有部署（注意不兼容）

- **Docker / compose**：卷名改了，旧数据在 `proxy-data` 卷里。
  要保留节点身份（密钥、链接不变），先 `docker compose down`，
  再把旧卷内容拷到新卷，或把 compose 里的 `core-data` 改回 `proxy-data`。
- **VPS 裸机**：混淆版默认装到 `/opt/svc`、单元名为 `svc-a/b/c`，
  与原版 `/opt/argosbx`、`argosbx-hy2/xh/argo` 并存。
  在旧机器上跑之前，先停掉并禁用旧单元，否则会抢端口：
  `systemctl disable --now argosbx-hy2 argosbx-xh argosbx-argo`，
  再跑 `bash scripts/vps-install.obf.sh`。
- **本分支继承 feat 的行为变化**（与 main 混淆版不同）：默认端口 443 → 8443；
  Reality 默认启用 VLESS Encryption（旧客户端/旧链接不能用）；
  HY2 链接为 `insecure=1` + `pinSHA256`；信令只接受 HTTPS 且令牌必须配地址；
  `vps-install.sh` 不再是单文件，需同目录的 `scripts/svc-c-credential.sh`。

## 验证

- `bash -n`：三个混淆版 shell 脚本均通过；`perl -c`：两个混淆版 Perl 脚本均通过。
- 关键词扫描（`x-ray` / `xray` / `sing-box` / `singbox` / `v2ray` / `trojan` /
  `gost` / `sagernet` / `cloudflared` / `tailscale` / `hysteria` / `hy2` / `argo`，
  忽略大小写）：五个混淆版文件均为 0，剩下的只有故意保留项——
  用户侧变量（`ARGO_*`、`HY2_*`、`TAILSCALE`）、`XRAY_LOCATION_ASSET`、
  JSON 协议字段与分享链接协议头（`hysteria2`）、功能域名。
  Dockerfile 与 compose 也扫过，同样只有故意保留项（用户侧变量与镜像名）。
- 冒烟测试（chroot + 真实二进制，非桩）：用与 feat 分支验证相同的 chroot 环境，
  把二进制改名为 `svc-a..svc-e`、把混淆版脚本装到 `/usr/local/lib/svc/` 后运行：
  `GENERATE_ONLY=1` 的 ARGO=0 与 ARGO=1 两种组合均正常退出，生成 `svc-a.json` /
  `svc-b.json` 与 `links.txt`；HY2 链接的 `pinSHA256` 与自签证书指纹一致；
  Reality 链接的加密密钥与真实 `xray vlessenc` 输出一致；真实 `svc-a check` 退出 0、
  真实 `svc-b run -test` 显示 Configuration OK；实际跑 25 秒，`svc-a`（UDP 8443）与
  `svc-b`（TCP 8443）均在监听，TLS 握手验证通过，超时后进程全部干净退出、无残留。
  密钥文件名已验证为混淆后名字（`a_obfs`、`a_password`、`c_dec`、`c_enc`、
  `c_path`、`c_uuid`）。
- `vps-install.obf.sh` 的 xray 下载分支：与 main 混淆版相同的漏改名问题
  （解压后仍叫原名，后续步骤找不到 `svc-b`）已在混淆时一并修复（解压后立即改名），
  解压成员名用 base64 解码传入。
- 未做完整 Docker 构建验证（构建环境无 Docker，容器无法运行）；首次构建建议在有 Docker
  的机器上跑一次，并用 `docker history` / `docker exec ... ls /opt/bin`
  核对镜像内容。`.github/workflows/docker.yml` 因 GitHub App 缺少 workflows 权限
  无法由 Muse 推送，需在 GitHub 网页上手动改触发路径（见下文）。

## workflow 文件（需手动改）

`.github/workflows/docker.yml` 在本分支的版本里应改为校验混淆版文件。
因 Muse 的 GitHub App 没有 workflows 权限，无法直接推送此文件，
请在 GitHub 网页上手动编辑（分支 `obs_feat`），共 7 处：
`entrypoint.sh` 出现 5 次，全部改成 `entrypoint.obf.sh`
（`paths` 里 2 处，validate 步骤里 `bash -n` / `shellcheck` / `shfmt` 各 1 处）；
另外 2 行 `perl -c` 分别改成 `perl -c scripts/a-nat-relay.pl` 和
`perl -c scripts/supervisor.obf.pl`。`bats tests/entrypoint.bats` 那行不用动，
测试文件本身测的是明文入口（原文件仍在仓库里）。
