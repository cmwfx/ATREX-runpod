#!/usr/bin/env bash
# setup-artex-sandbox.sh
#
# Bootstraps an ARTEX pentesting sandbox on a fresh RunPod CPU pod (or any
# bare Ubuntu/Debian host). Run this once, as root, right after renting your
# pod — CPU pods don't reliably offer a one-click template, so this script
# IS the template: install Docker, clone ARTEX, configure it, bring it up.
#
# Safety, read before you run this against anything:
#   - ARTEX is an offensive-security tool. Only point it at systems you own
#     or have explicit written permission to test. Misuse is illegal.
#   - This script exposes ONLY ARTEX's own login-protected console. It does
#     NOT expose any target/demo app you build later — keep that bound to
#     127.0.0.1 or an internal docker network, and never add its port to
#     RunPod's "Expose HTTP/TCP Ports" list.
#   - ARTEX's setup token (printed to the container log on first start) is
#     the only thing standing between an exposed console and anyone who
#     guesses your pod's proxy URL. Claim it immediately after this script
#     finishes — don't leave a freshly-started, unclaimed instance sitting
#     exposed.
#
# Usage:
#   sudo bash setup-artex-sandbox.sh
#
# Optional environment variables (set before running, or export them):
#   ARTEX_LLM_PROVIDER   default: openai
#   ARTEX_LLM_BASE_URL   your model provider's OpenAI-compatible base URL
#                         (must end in /v1) — leave unset to configure the
#                         model later from the UI (System -> LLM) instead.
#   ARTEX_LLM_API_KEY     your model provider's API key (mapped to
#                         OPENAI_API_KEY in ARTEX's .env)
#   ARTEX_LLM_MODEL       model id to use, e.g. a model your provider lists
#
# What you get at the end: ARTEX running on port 8787, reachable through
# RunPod's pod proxy at https://<YOUR_POD_ID>-8787.proxy.runpod.net once
# you've added 8787 to your pod's exposed HTTP ports (Edit Pod -> Expose
# HTTP Ports). Find YOUR_POD_ID on the pod's RunPod dashboard page.

set -euo pipefail

ARTEX_REPO="https://github.com/BaaRai/ARTEX.git"
INSTALL_DIR="/opt/artex"
ARTEX_PORT=8787

log() { printf '\n== %s ==\n' "$1"; }

if [ "$(id -u)" -ne 0 ]; then
  echo "Run this as root (e.g. 'sudo bash setup-artex-sandbox.sh')." >&2
  exit 1
fi

log "Checking for Docker"
if ! command -v docker >/dev/null 2>&1; then
  log "Installing Docker"
  for pkg in docker docker-engine docker.io containerd runc; do
    apt-get remove -y "$pkg" >/dev/null 2>&1 || true
  done
  apt-get update -y
  apt-get install -y ca-certificates curl gnupg git
  install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
  chmod a+r /etc/apt/keyrings/docker.asc
  # shellcheck disable=SC1091
  . /etc/os-release
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu ${VERSION_CODENAME} stable" \
    > /etc/apt/sources.list.d/docker.list
  apt-get update -y
  apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
else
  echo "Docker already present, skipping install."
fi

if ! command -v git >/dev/null 2>&1; then
  apt-get update -y && apt-get install -y git
fi

log "Cloning ARTEX"
if [ -d "$INSTALL_DIR/.git" ]; then
  echo "Already cloned at $INSTALL_DIR, pulling latest."
  git -C "$INSTALL_DIR" pull
else
  git clone "$ARTEX_REPO" "$INSTALL_DIR"
fi
cd "$INSTALL_DIR"

log "Configuring .env"
if [ ! -f .env.example ]; then
  echo "No .env.example found in this checkout — the repo layout may have" >&2
  echo "changed since this script was written. Check INSTALL.md by hand." >&2
  exit 1
fi
cp .env.example .env

POSTGRES_PASSWORD="$(openssl rand -hex 24)"
# Portable in-place edit (works with both GNU and BSD sed, since we always
# write to a temp file rather than relying on sed -i's differing syntax).
set_env() {
  local key="$1" val="$2"
  if grep -q "^${key}=" .env; then
    awk -v k="$key" -v v="$val" -F'=' 'BEGIN{OFS="="} $1==k{$0=k"="v} {print}' .env > .env.tmp
    mv .env.tmp .env
  else
    printf '%s=%s\n' "$key" "$val" >> .env
  fi
}

set_env "POSTGRES_PASSWORD" "$POSTGRES_PASSWORD"
set_env "ARTEX_BIND_ADDR" "0.0.0.0"

if [ -n "${ARTEX_LLM_BASE_URL:-}" ]; then
  set_env "ARTEX_LLM_PROVIDER" "${ARTEX_LLM_PROVIDER:-openai}"
  set_env "OPENAI_API_KEY" "${ARTEX_LLM_API_KEY:-}"
  set_env "ARTEX_LLM_BASE_URL" "${ARTEX_LLM_BASE_URL}"
  if [ -n "${ARTEX_LLM_MODEL:-}" ]; then
    set_env "ARTEX_LLM_MODEL" "${ARTEX_LLM_MODEL}"
  fi
  echo "Model provider configured from environment variables."
else
  echo "No ARTEX_LLM_BASE_URL set — configure your model provider later"
  echo "from the UI: System -> LLM -> new profile, format 'OpenAI'."
fi

log "Building and starting ARTEX (this can take several minutes)"
docker compose up -d --build

log "Waiting for ARTEX to come up on port ${ARTEX_PORT}"
for _ in $(seq 1 60); do
  if curl -fs "http://127.0.0.1:${ARTEX_PORT}" >/dev/null 2>&1; then
    break
  fi
  sleep 3
done

echo ""
echo "============================================================"
echo " ARTEX is up on port ${ARTEX_PORT}."
echo ""
echo " 1) Get your one-time setup token:"
echo "      cd ${INSTALL_DIR} && docker compose logs artex | grep 'Setup token'"
echo ""
echo " 2) In RunPod: Edit Pod -> Expose HTTP Ports -> add ${ARTEX_PORT}."
echo "    Then reach the console at:"
echo "      https://<YOUR_POD_ID>-${ARTEX_PORT}.proxy.runpod.net/setup"
echo "    (find YOUR_POD_ID on this pod's RunPod dashboard page)"
echo ""
echo " 3) Claim it with the setup token immediately and set a strong"
echo "    password — an unclaimed, exposed instance is only as safe as"
echo "    nobody else finding that URL first."
echo ""
echo " Only ARTEX's console (port ${ARTEX_PORT}) should ever be added to"
echo " your pod's exposed ports. Anything you deliberately set up to test"
echo " against should stay bound to 127.0.0.1 / an internal docker network"
echo " and OFF this list."
echo "============================================================"
