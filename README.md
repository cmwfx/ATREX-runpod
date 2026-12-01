# ARTEX on a VPS — one-script sandbox setup

A one-script bootstrap for running [ARTEX](https://github.com/BaaRai/ARTEX)
(an AI-driven penetration-testing platform) on a fresh Linux VPS. No manual
Docker setup, no fiddling with configs — one script installs everything.

## ⚠️ Before you run this

ARTEX is an offensive-security tool. Only point it at systems you own or
have explicit written permission to test. Misuse is illegal and this
script changes nothing about that.

This script exposes **only ARTEX's own login-protected console**. It does
**not** expose anything you later set up to test against — keep that bound
to `127.0.0.1` or an internal docker network, and never open its port in
your firewall.

## Get a VPS

Any provider with a real virtual machine works — DigitalOcean, Vultr,
Hetzner, Hostinger, Linode, etc. Pick a plain **Ubuntu 22.04** image.

> A handful of ultra-budget container-based VPS plans (OpenVZ/LXC instead
> of KVM/Xen) can't run nested Docker at all. If `docker compose up` fails
> with a permissions error around `iptables` or `overlayfs`, that's what's
> going on — use a different VPS.

Once it's running, SSH in as root.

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
2. Open the port in your firewall (ufw example):
   ```bash
   ufw allow 8787/tcp
   ```
3. Open `http://<YOUR_VPS_IP>:8787/setup`, enter the token, and set a
   password. **Do this immediately** — an unclaimed, exposed instance is
   only as safe as nobody else finding that URL first.

That's it — ARTEX is ready to use.

## What this script does

- Installs Docker + Compose if not already present (safe to re-run).
- Clones `github.com/BaaRai/ARTEX`.
- Copies `.env.example` → `.env`, sets a random `POSTGRES_PASSWORD`, and
  sets `ARTEX_BIND_ADDR=0.0.0.0` so it's reachable externally once you
  open the firewall.
- Optionally wires your model provider into that same `.env` if the
  `ARTEX_LLM_*` variables above are set.
- Runs `docker compose up -d --build` and waits for the console to respond.

## License

This script is provided as-is. ARTEX itself is licensed AGPL-3.0 by its
own project — see [BaaRai/ARTEX](https://github.com/BaaRai/ARTEX).
