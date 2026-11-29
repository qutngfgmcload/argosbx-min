# 代码混淆说明（OBFUSCATION）

本文档说明本次混淆改了什么、没改什么，以及使用时要注意的不兼容点。
混淆是防随手识别，不是加密：Shell 解释执行，运行时逻辑必然可还原；
真正的密钥是运行时生成的，不在代码里。

## 文件对照

| 原文件（保留，明文） | 混淆版（新文件） | 用途 |
|---|---|---|
| `entrypoint.sh` | `entrypoint.obf.sh` | 容器入口，Dockerfile 只复制混淆版 |
| `scripts/vps-install.sh` | `scripts/vps-install.obf.sh` | VPS 裸机安装，手动 `bash scripts/vps-install.obf.sh` 运行 |
| `Dockerfile` | （直接改） | 下载地址 base64 编码，二进制改名后装入 `/opt/bin/` |
| `docker-compose.yml` | （直接改） | 服务名、镜像名、卷名中性化 |
| `.github/workflows/docker.yml` | （直接改） | 触发路径改为混淆版文件 |

原文件全部保留在仓库中（GPL-3.0 要求分发时提供可修改的源码形式，
只发混淆版、不给源码可能违反协议）。

## 镜像里有什么、没有什么

`.dockerignore` 排除以下内容出构建上下文，因此它们不会进入任何镜像层：

- `README.md`、`LICENSE`、`OBFUSCATION.md`
- 明文脚本 `entrypoint.sh`、`scripts/vps-install.sh`
- `.git`、`.github`、`docker-compose.yml`、`.gitignore`、`.gitattributes`

Dockerfile 只把 `entrypoint.obf.sh` 复制进镜像（`/usr/local/bin/bootstrap`），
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
| `SINGBOX_VERSION` / `XRAY_VERSION` / `CF_VERSION`（Dockerfile ARG） | `CORE_A_VERSION` / `CORE_B_VERSION` / `CORE_C_VERSION` |
| `SB_SHA256_*` / `XR_SHA256_*` / `CF_SHA256_*` | `CORE_A_SHA256_*` / `CORE_B_SHA256_*` / `CORE_C_SHA256_*` |
| `SB_VERSION` / `XRAY_VERSION` / `CF_VERSION`（vps-install.sh） | `CORE_A_VERSION` / `CORE_B_VERSION` / `CORE_C_VERSION` |

其余用户侧变量（`HY2_*`、`REALITY_*`、`ARGO_*`、`SERVER_HOST`、`NODE_NAME` 等）
保持不变，老的部署配置不用改。

### 内部标识

- 配置 tag：`hy2-in` → `in-a`、`reality-in` → `in-b`、`argo-in` → `in-c`、`xh-in` → `in-d`
- 分享链接备注：`#node-hy2` → `#node-a`、`#node-reality` → `#node-b`、`#node-argo` → `#node-c`
- 注释全部剥离；日志里含关键词的文案改为中性表述
- 系统用户与目录：`argosbx` → `svc`，`/opt/argosbx` → `/opt/svc`，`/tmp/argosbx-data` → `/tmp/svc-data`
- systemd 单元：`argosbx-hy2` → `svc-a`、`argosbx-xh` → `svc-b`、`argosbx-argo` → `svc-c`
- compose：服务 `proxy` → `core`，镜像 `hy2-reality-min` → `core-min`，卷 `proxy-data` → `core-data`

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

## 验证

- `bash -n`：两个混淆版脚本均通过。
- 关键词扫描（`x-ray` / `xray` / `sing-box` / `singbox` / `v2ray` / `trojan` /
  `gost` / `sagernet` / `cloudflared`，忽略大小写）：两文件均为 0，
  仅剩 `XRAY_LOCATION_ASSET` 这一行（见上文“程序自己认的名字”）和
  `xtls-rprx-vision`（协议字段，必须保留）。
- 冒烟测试：用桩二进制（只模拟 `check` / `x25519` / `vlessenc` / `run -test`）
  跑混淆版入口（`GENERATE_ONLY=1`），HY2 + Reality 与 Argo 两种组合均正常
  生成 `svc-a.json` / `svc-b.json` 与 `links.txt`，与原版输出结构一致。
- 2026-11-29 修复：`vps-install.obf.sh` 下载 xray 的分支漏了改名（解压后仍叫原名，
  后续步骤找不到 `svc-b`，全新安装会在此退出）。已补上解压后改名一步（与 Dockerfile
  相同做法），并用假压缩包实测下载分支：解压出的文件被改名为 `svc-b` 且可执行，
  原名文件已消失，临时压缩包已清理。之前冒烟测试没发现，是因为桩文件让下载分支没跑到。
- 未做完整 Docker 构建验证（构建环境无 Docker）；首次构建建议在有 Docker
  的机器上跑一次，并用 `docker history` / `docker exec ... ls /opt/bin`
  核对镜像内容。
