# Named stage rather than COPY --from=<image>: Dependabot only updates images
# in FROM lines.
FROM ghcr.io/astral-sh/uv:0.13.15@sha256:9e1afff0fa28872489c48436636abdb8b81f1a7cb4ad2052e73cb28b834f0027 AS uv

FROM python:3.14.7-slim@sha256:cad9a2c871761c413caa6fdd6441c783451e740a48aaeba60ae62a8b53525ef6 AS builder

COPY --from=uv /uv /bin/uv

WORKDIR /app
ENV UV_COMPILE_BYTECODE=1 \
    UV_LINK_MODE=copy \
    UV_PYTHON_DOWNLOADS=never

# Runtime dependencies first, resolved from uv.lock so the image matches CI
# exactly; this layer is cached until the lockfile changes.
COPY pyproject.toml uv.lock README.md /app/
RUN uv sync --frozen --no-dev --no-install-project

# Then the package itself, as a regular (non-editable) install. There is no
# .git directory in the build context, so hatch-vcs takes the version from
# SETUPTOOLS_SCM_PRETEND_VERSION.
COPY src /app/src
ARG VERSION=0.0.dev0
ENV SETUPTOOLS_SCM_PRETEND_VERSION=${VERSION}
RUN uv sync --frozen --no-dev --no-editable

FROM python:3.14.7-slim@sha256:cad9a2c871761c413caa6fdd6441c783451e740a48aaeba60ae62a8b53525ef6 AS runtime

ENV PYTHONDONTWRITEBYTECODE=1
ENV PYTHONUNBUFFERED=1

RUN apt-get update -qq && apt-get install -y --no-install-recommends \
    tzdata \
    ca-certificates \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

ARG VERSION=0.0.dev0
ENV EXPORTER_VERSION=${VERSION}

LABEL org.opencontainers.image.title="pmg-exporter" \
      org.opencontainers.image.description="Prometheus exporter for Proxmox Mail Gateway" \
      org.opencontainers.image.version="${EXPORTER_VERSION}" \
      org.opencontainers.image.authors="NatronTech <info@natron.io>, Nicolo Lüscher <nicolo.luescher@natron.io>"

COPY --from=builder /app/.venv /app/.venv
ENV PATH=/app/.venv/bin:$PATH

RUN useradd -u 1000 -r -s /usr/sbin/nologin pmg-exporter
USER pmg-exporter


EXPOSE 10069

CMD ["pmg-exporter"]
