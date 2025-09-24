FROM python:3.12-slim AS base
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

# Install uv binary
COPY --from=ghcr.io/astral-sh/uv:latest /uv /uvx /bin/

WORKDIR /app

# Install dependencies first for better caching
# If using uv.lock / pyproject.toml, bind/copy them for layer caching
COPY pyproject.toml uv.lock* requirements.txt* ./
RUN --mount=type=cache,target=/root/.cache/uv \
    sh -lc 'if [ -f uv.lock ] || [ -f uv.lock.toml ]; then uv sync --locked --no-install-project; \
            elif [ -f requirements.txt ]; then uv pip install -r requirements.txt; \
            else echo "No lock or requirements found; skipping preinstall"; fi'

# Copy project
COPY . .

# Final sync including project itself (creates .venv)
RUN --mount=type=cache,target=/root/.cache/uv \
    sh -lc 'if [ -f uv.lock ] || [ -f uv.lock.toml ]; then uv sync --locked; else uv pip install .; fi'

EXPOSE 8080

# Default command (placeholder app path)
CMD ["uv", "run", "uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8080"]


