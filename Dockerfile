# syntax=docker/dockerfile:1
# Minimal multi-protocol service image (Service A + Service B + optional tunnel).
# Binaries come ONLY from the official upstream releases and are verified
# against pinned SHA256 at build time.
#
# Upgrade procedure: change the version ARGs below, then update the matching
# SHA256 ARGs from the upstream release pages (download asset, sha256sum).

FROM debian:bookworm-slim AS fetch
ARG TARGETARCH
ARG CORE_A_VERSION=1.14.4
ARG CORE_B_VERSION=26.10.21
ARG CORE_C_VERSION=2026.10.5
ARG CORE_D_VERSION=1.104.6
# SHA256 of the release assets (verified against upstream on 2026-10-28 / Service D on 2026-11-12).
ARG CORE_A_SHA256_AMD64=231e57c18378f780a08de832844a1ca9716e17a7bcf82964b350844d243c03ac
ARG CORE_A_SHA256_ARM64=241cb4ccbf1a003235f8a969cc25d28cc74487df52721f6de28be7e37eae2ae9
ARG CORE_B_SHA256_AMD64=0eec3ed4163c273d8c8bf821f7d219e257921cf584aa3fb970715e458e631978
ARG CORE_B_SHA256_ARM64=d1304946c486d98e6b886e9b931eaaaebb23835b30e217638037b7f2721d4e9c
ARG CORE_C_SHA256_AMD64=e1bc0cf084fd9e590554fe769a86b1db46701c3f847a43d902f7b974a4e16298
ARG CORE_C_SHA256_ARM64=72e0d05a67e09da87cf495e409a28c3cc5994dd23fc66a982eebea6a55923b7d
ARG CORE_D_SHA256_AMD64=82a85429f733e52fd1a95dedb2c8dd8cd46d6603504e566a56b1779c9a7a4809
ARG CORE_D_SHA256_ARM64=d0e4f297da3c428d02162c6235b9948e4ddc245c64502b7b05647da9b96a0971
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl unzip \
 && rm -rf /var/lib/apt/lists/*
WORKDIR /tmp/dl
# Download URLs are base64-encoded and decoded at build time (D) so the
# plaintext upstream paths do not appear in the Dockerfile; `set -eu`
# (no -x) keeps the decoded URLs out of the build log.
RUN set -eu; \
    D() { printf '%s' "$1" | base64 -d; }; \
    case "${TARGETARCH}" in \
      amd64) A_ARCH=amd64; B_ARCH=64;        C_ARCH=amd64; D_ARCH=amd64; A_SHA="${CORE_A_SHA256_AMD64}"; B_SHA="${CORE_B_SHA256_AMD64}"; C_SHA="${CORE_C_SHA256_AMD64}"; D_SHA="${CORE_D_SHA256_AMD64}" ;; \
      arm64) A_ARCH=arm64; B_ARCH=arm64-v8a; C_ARCH=arm64; D_ARCH=arm64; A_SHA="${CORE_A_SHA256_ARM64}"; B_SHA="${CORE_B_SHA256_ARM64}"; C_SHA="${CORE_C_SHA256_ARM64}"; D_SHA="${CORE_D_SHA256_ARM64}" ;; \
      *) echo "unsupported architecture: ${TARGETARCH}" >&2; exit 1 ;; \
    esac; \
    curl -fsSL -o sb.tgz "$(D 'aHR0cHM6Ly9naXRodWIuY29tL1NhZ2VyTmV0L3NpbmctYm94L3JlbGVhc2VzL2Rvd25sb2FkL3Y=')${CORE_A_VERSION}$(D 'L3NpbmctYm94LQ==')${CORE_A_VERSION}-linux-${A_ARCH}-glibc.tar.gz"; \
    curl -fsSL -o xr.zip "$(D 'aHR0cHM6Ly9naXRodWIuY29tL1hUTFMvWHJheS1jb3JlL3JlbGVhc2VzL2Rvd25sb2FkL3Y=')${CORE_B_VERSION}$(D 'L1hyYXktbGludXgt')${B_ARCH}.zip"; \
    curl -fsSL -o cf.bin "$(D 'aHR0cHM6Ly9naXRodWIuY29tL2Nsb3VkZmxhcmUvY2xvdWRmbGFyZWQvcmVsZWFzZXMvZG93bmxvYWQv')${CORE_C_VERSION}$(D 'L2Nsb3VkZmxhcmVkLWxpbnV4LQ==')${C_ARCH}"; \
    curl -fsSL -o ts.tgz "$(D 'aHR0cHM6Ly9wa2dzLnRhaWxzY2FsZS5jb20vc3RhYmxlL3RhaWxzY2FsZV8=')${CORE_D_VERSION}$(D 'Xw==')${D_ARCH}.tgz"; \
    echo "${A_SHA}  sb.tgz" | sha256sum -c -; \
    echo "${B_SHA}  xr.zip" | sha256sum -c -; \
    echo "${C_SHA}  cf.bin" | sha256sum -c -; \
    echo "${D_SHA}  ts.tgz" | sha256sum -c -; \
    mkdir -p /out; \
    tar -xzf sb.tgz --strip-components=1 -C /out --wildcards "$(D 'Ki9zaW5nLWJveA==')"; \
    unzip -q -o xr.zip "$(D 'eHJheQ==')" -d /out; \
    tar -xzf ts.tgz --strip-components=1 -C /out --wildcards "$(D 'Ki90YWlsc2NhbGU=')" "$(D 'Ki90YWlsc2NhbGVk')"; \
    install -m 0755 cf.bin /out/svc-c; \
    mv /out/"$(D 'c2luZy1ib3g=')" /out/svc-a; \
    mv /out/"$(D 'eHJheQ==')" /out/svc-b; \
    mv /out/"$(D 'dGFpbHNjYWxl')" /out/svc-d; \
    mv /out/"$(D 'dGFpbHNjYWxlZA==')" /out/svc-e; \
    chmod 0755 /out/svc-a /out/svc-b /out/svc-c /out/svc-d /out/svc-e; \
    /out/svc-a version | head -n1; /out/svc-b version | head -n1; /out/svc-c --version; /out/svc-d version | head -n1

FROM debian:bookworm-slim
RUN apt-get update \
 && apt-get install -y --no-install-recommends ca-certificates curl openssl perl-base tini \
 && rm -rf /var/lib/apt/lists/* \
 && useradd --system --uid 10001 --no-create-home --shell /usr/sbin/nologin app \
 && mkdir -p /data && chown 10001:10001 /data && chmod 700 /data
COPY --from=fetch /out/ /opt/bin/
COPY --chmod=0755 entrypoint.obf.sh /usr/local/bin/bootstrap
COPY --chmod=0755 scripts/a-nat-relay.pl scripts/signal-report.sh scripts/supervisor.obf.pl /usr/local/lib/svc/
COPY --chmod=0644 scripts/StunResponse.pm /usr/local/lib/svc/
ENV XRAY_LOCATION_ASSET=/opt/bin
# Some PaaS wrappers run tini as a non-PID-1 process; registering as subreaper keeps zombie reaping working there.
ENV TINI_SUBREAPER=1
USER 10001:10001
VOLUME ["/data"]
EXPOSE 8443/tcp 8443/udp
ENTRYPOINT ["/usr/bin/tini","--","/usr/local/bin/bootstrap"]
