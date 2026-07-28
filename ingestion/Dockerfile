# syntax=docker/dockerfile:1.7
###############################################################################
# Multi-stage, hardened image for the Snowflake ingestion job.
# Stage 1 builds wheels; Stage 2 is a slim runtime with a non-root user.
###############################################################################

# ---- Stage 1: builder ------------------------------------------------------
FROM python:3.11-slim AS builder

WORKDIR /build
COPY requirements.txt .

# Build wheels for all deps so the runtime layer needs no compiler toolchain.
RUN pip install --no-cache-dir --upgrade pip \
 && pip wheel --no-cache-dir --wheel-dir /wheels -r requirements.txt

# ---- Stage 2: runtime ------------------------------------------------------
FROM python:3.11-slim AS runtime

# Metadata labels (populated by CI at build time)
ARG GIT_COMMIT=unknown
ARG BUILD_DATE=unknown
ARG VERSION=0.1.0
LABEL org.opencontainers.image.title="snowflake-ingestion" \
      org.opencontainers.image.version="${VERSION}" \
      org.opencontainers.image.revision="${GIT_COMMIT}" \
      org.opencontainers.image.created="${BUILD_DATE}" \
      org.opencontainers.image.source="https://github.com/christiangallon/snowflake-secure-data-platform"

# Create a non-root user (UID 1000) and drop privileges.
RUN groupadd --gid 1000 appuser \
 && useradd --uid 1000 --gid appuser --shell /usr/sbin/nologin --create-home appuser

WORKDIR /app

# Install deps from prebuilt wheels only (no network, no build tools).
COPY --from=builder /wheels /wheels
COPY requirements.txt .
RUN pip install --no-cache-dir --no-index --find-links=/wheels -r requirements.txt \
 && rm -rf /wheels

# Copy application source.
COPY --chown=appuser:appuser . .

USER appuser

# Ingestion is a batch job; default to a dry-run help invocation.
ENTRYPOINT ["python", "main.py"]
CMD ["--help"]
