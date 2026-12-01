# ARTEX on RunPod — one-script sandbox setup

A one-script bootstrap for running [ARTEX](https://github.com/BaaRai/ARTEX)
(an AI-driven penetration-testing platform) on a fresh RunPod pod. No
one-click template needed — this script installs everything a plain CPU
pod needs: Docker, ARTEX itself, and (optionally) your model provider.

## ⚠️ Before you run this

ARTEX is an offensive-security tool. Only point it at systems you own or
have explicit written permission to test. Misuse is illegal and this
script changes nothing about that.

This script exposes **only ARTEX's own login-protected console**. It does
**not** expose anything you later set up to test against — keep that bound
to `127.0.0.1` or an internal docker network, and never add its port to
RunPod's "Expose HTTP/TCP Ports" list.

## Get a pod

1. Sign up on [RunPod](https://runpod.io) if you haven't already.
2. Deploy a **CPU pod** — a plain Ubuntu image is fine, no GPU required
   (the model runs over an API, not locally).
3. Once it's running, open a terminal on the pod (RunPod's web terminal, or
   SSH).

## Run the script

```bash
curl -fsSL https://raw.githubusercontent.com/cmwfx/ATREX-runpod/main/setup-artex-sandbox.sh | sudo bash
```

Or clone and run it directly:

```bash
git clone https://github.com/cmwfx/ATREX-runpod.git
cd ATREX-runpod
sudo bash setup-artex-sandbox.sh
```

### Optional — configure your model provider non-interactively

Set these before running the script and it'll wire up ARTEX's OpenAI-
compatible provider support for you, instead of leaving it for the UI:

```bash
export ARTEX_LLM_PROVIDER=openai
export ARTEX_LLM_BASE_URL="https://your-provider.example/v1"   # must end in /v1
export ARTEX_LLM_API_KEY="sk-..."
export ARTEX_LLM_MODEL="your-model-id"
sudo -E bash setup-artex-sandbox.sh
```

(`-E` passes your exported variables through to the `sudo` environment.)

## When it finishes

1. Get your one-time setup token:
   ```bash
   cd /opt/artex && docker compose logs artex | grep "Setup token"
   ```
2. In RunPod: **Edit Pod → Expose HTTP Ports → add `8787`**.
3. Open `https://<YOUR_POD_ID>-8787.proxy.runpod.net/setup`, enter the
   token, and set a password. **Do this immediately** — an unclaimed,
   exposed instance is only as safe as nobody else finding that URL first.

That's it — ARTEX is ready to use.

## What this script does

- Installs Docker + Compose if not already present (safe to re-run).
- Clones `github.com/BaaRai/ARTEX`.
- Copies `.env.example` → `.env`, sets a random `POSTGRES_PASSWORD`, and
  sets `ARTEX_BIND_ADDR=0.0.0.0` so RunPod's proxy can reach it.
- Optionally wires your model provider into that same `.env` if the
  `ARTEX_LLM_*` variables above are set.
- Runs `docker compose up -d --build` and waits for the console to respond.

## License

This script is provided as-is. ARTEX itself is licensed AGPL-3.0 by its
own project — see [BaaRai/ARTEX](https://github.com/BaaRai/ARTEX).
