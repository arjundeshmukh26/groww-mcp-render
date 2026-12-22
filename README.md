# Groww MCP on Render

Runs [`growwmcp`](https://github.com/abhijeetmohanan/growwmcp) behind [`supergateway`](https://github.com/supercorp-ai/supergateway) as a remote Streamable HTTP MCP server that ChatGPT can connect to.

> **Treat the full server URL like a password.** Anyone who has it can read your portfolio, positions and order history. The server is read-only: `place_order`, `modify_order` and `cancel_order` are not exposed.

## 1. Get your Groww credentials

You need an active Groww Trading API subscription.

1. Log in to the [Groww API Keys page](https://groww.in/trade-api/api-keys).
2. Open the dropdown next to **Generate API Key** and choose **Generate TOTP token**.
3. Name the key and continue.
4. Copy both values:
   - TOTP token → `GROWW_TOTP_TOKEN`
   - TOTP secret → `GROWW_TOTP_SECRET` (the long text secret, not the 6-digit code)

## 2. Generate a secret path

```bash
echo "/mcp-$(openssl rand -hex 16)"
```

Keep the output for `MCP_SECRET_PATH`. It is required: the server refuses to start unless it is `/` followed by at least 16 characters. Length alone does not make it secret, so use the random value.

## 3. Push to GitHub

Skip this if the repo is already on GitHub.

```bash
git init -b main
git add .
git commit -m "Initial commit"
gh repo create groww-mcp-render --private --source=. --push
```

## 4. Deploy on Render

1. In the [Render Dashboard](https://dashboard.render.com), choose **New > Blueprint** and connect this repo.
2. Enter `GROWW_TOTP_TOKEN`, `GROWW_TOTP_SECRET` and `MCP_SECRET_PATH` when prompted.
3. Apply the Blueprint and wait for the service to go live.
4. Check that `https://<your-render-app>.onrender.com/healthz` returns `ok`.

## 5. Connect ChatGPT

Create a custom MCP connector in ChatGPT's settings (this may require developer mode, depending on your plan):

- **URL:** `https://<your-render-app>.onrender.com<MCP_SECRET_PATH>`
- **Authentication:** No authentication

For example: `https://groww-mcp.onrender.com/mcp-REPLACE-WITH-RANDOM-HEX`

The path already starts with `/`, so don't add another one.

## Limitations

- **Read-only.** The tools are limited by the `tools` list in `supergateway.json`. Separately, Groww only accepts orders from a static IP you have registered, which Render's default shared outbound IPs are not; read-only queries work from them.
- **No sign-in.** ChatGPT offers only OAuth or no authentication, and this setup uses the latter, so the secret URL is the only protection. Render may record the path in its request logs.
- **The free plan sleeps** after 15 idle minutes. Waking takes about a minute, so the first ChatGPT request may time out. Open `/healthz`, wait about 30 seconds, then retry, or set `plan: starter` in `render.yaml`.

## Run locally

Create a `.env` file (ignored by git) with the three variables, then:

```bash
docker build -t groww-mcp-render .
docker run --rm --env-file .env -p 8000:8000 groww-mcp-render
```

## Maintenance

- **Versions** are pinned in the `Dockerfile`. Review upstream changes before updating them, since this code handles your trading credentials.
- **Logs** are off by default because they include full responses, such as your holdings. To debug, set `LOG_LEVEL=info` in Render, then remove it.
- **To change a leaked URL**, set a new `MCP_SECRET_PATH` in Render and update the ChatGPT connector.
