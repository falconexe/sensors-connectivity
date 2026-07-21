# syntax=docker/dockerfile:1
#
# Image for the Sensors Connectivity provider node.
# Runs the `sensors_connectivity` entry point with a JSON config mounted at
# /app/config.json. Depends on an IPFS daemon reachable via the `ipfs`
# service name (see docker-compose.yml).
#
FROM python:3.10-slim AS base

ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    PIP_NO_CACHE_DIR=1 \
    PIP_DISABLE_PIP_VERSION_CHECK=1 \
    POETRY_VERSION=1.8.3 \
    POETRY_VIRTUALENVS_CREATE=false \
    POETRY_HOME=/opt/poetry \
    PATH=/opt/poetry/bin:$PATH

# Build toolchain for the C/Rust-backed wheels that don't ship manylinux
# wheels for this platform (netifaces, pynacl source fallback, etc.).
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        build-essential \
        curl \
        python3-dev \
    && rm -rf /var/lib/apt/lists/*

# Install Poetry.
RUN curl -sSL https://install.python-poetry.org | python3 -

WORKDIR /app

# 1) Install dependencies only (cached unless pyproject changes).
COPY pyproject.toml README.md ./
RUN poetry install --no-root

# 2) Install the project itself (provides the `sensors_connectivity` script).
COPY connectivity/ ./connectivity/
RUN poetry install --only-root

# Non-root user. Logs go to $HOME/.logs (see connectivity/config/logging.py),
# so $HOME must be writable. The datalog/ipfs sqlite DBs live in /data.
RUN useradd --create-home --home-dir /home/connectivity --shell /sbin/nologin connectivity \
    && mkdir -p /data /home/connectivity/.logs \
    && chown -R connectivity:connectivity /app /data /home/connectivity

USER connectivity
ENV HOME=/home/connectivity

EXPOSE 8001 8000

# The config file is bind-mounted from the host (see docker-compose.yml).
ENTRYPOINT ["sensors_connectivity", "/app/config.json"]