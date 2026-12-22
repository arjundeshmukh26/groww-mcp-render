# syntax=docker/dockerfile:1

FROM ghcr.io/astral-sh/uv:0.12.10 AS uv

FROM node:22-bookworm-slim

COPY --from=uv /uv /uvx /usr/local/bin/

# Pinned so that a rebuild never silently picks up new code that can see your
# trading credentials. Review upstream changes before bumping these.
ARG SUPERGATEWAY_VERSION=4.5.0
ARG GROWWMCP_REF=b0ef530c6629efbcad0dae29ab297da034517e70

# Install into shared locations so the non-root user can run the tools.
ENV UV_PYTHON_INSTALL_DIR=/opt/uv/python \
    UV_TOOL_DIR=/opt/uv/tools \
    UV_TOOL_BIN_DIR=/usr/local/bin \
    UV_LINK_MODE=copy \
    PYTHONUNBUFFERED=1

RUN npm install -g "supergateway@${SUPERGATEWAY_VERSION}" \
    && npm cache clean --force

# git is only needed to fetch the package, so it is removed in the same layer.
# mcp is held below 2.x because growwmcp imports the 1.x FastMCP API.
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates git \
    && uv tool install \
        --python 3.12 \
        --compile-bytecode \
        --no-cache \
        --with "mcp[cli]>=1.26,<2" \
        "git+https://github.com/abhijeetmohanan/growwmcp.git@${GROWWMCP_REF}" \
    && apt-get purge -y --auto-remove git \
    && rm -rf /var/lib/apt/lists/*

COPY supergateway.json /etc/supergateway.json

USER node
WORKDIR /home/node

EXPOSE 8000

# Transport, secret path and the tool allowlist are set in supergateway.json.
# Refuses to start without a secret path of at least 16 characters after "/".
# Logging is off by default because "info" writes full responses, including
# holdings, to the logs.
CMD ["sh", "-c", "case \"$MCP_SECRET_PATH\" in /????????????????*) ;; *) echo 'MCP_SECRET_PATH must be \"/\" followed by at least 16 characters' >&2; exit 1 ;; esac; exec supergateway --config /etc/supergateway.json --port \"${PORT:-8000}\" --healthEndpoint /healthz --logLevel \"${LOG_LEVEL:-none}\""]
