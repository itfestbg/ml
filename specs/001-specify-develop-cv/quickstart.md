# Quickstart: CV Tailor Backend

## Prerequisites

- Python 3.12
- Google Cloud project with Vertex AI and GCS enabled
- `uv` package manager installed

## Install & Run Locally

```bash
# Create virtual environment and install deps via uv
uv venv
uv pip install fastapi uvicorn google-cloud-aiplatform google-cloud-storage langchain langchain-google-vertexai pdfplumber sentence-transformers redis pytest

# Run API (once implemented)
uv run uvicorn app.main:app --reload --port 8000
```

Environment variables (examples):

```bash
export VERTEX_PROJECT_ID="your-project-id"
export VERTEX_LOCATION="us-central1"
export VERTEX_MODEL_PRIMARY="gemini-2.5-flash"
export VERTEX_MODEL_FALLBACK="gemini-2.5-pro"
export GCS_BUCKET="your-ephemeral-bucket"
export API_KEY="optional-api-key"
```

## Docker (Multi-stage with uv)

```Dockerfile
FROM ghcr.io/astral-sh/uv:python3.12-bookworm AS build
WORKDIR /app
COPY pyproject.toml uv.lock* ./
RUN uv sync --frozen --no-dev || uv pip install --requirement requirements.txt
COPY . .

FROM python:3.12-slim AS runtime
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
WORKDIR /app
COPY --from=build /app /app
EXPOSE 8080
CMD ["uv", "run", "uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8080"]
```

Build and run:

```bash
docker build -t cv-tailor:dev .
docker run -p 8080:8080 --env-file .env cv-tailor:dev
```

## Deploy to Cloud Run

```bash
gcloud builds submit --tag gcr.io/$VERTEX_PROJECT_ID/cv-tailor:latest
gcloud run deploy cv-tailor \
  --image gcr.io/$VERTEX_PROJECT_ID/cv-tailor:latest \
  --region $VERTEX_LOCATION \
  --platform managed \
  --allow-unauthenticated \
  --set-env-vars VERTEX_PROJECT_ID=$VERTEX_PROJECT_ID,VERTEX_LOCATION=$VERTEX_LOCATION,VERTEX_MODEL_PRIMARY=$VERTEX_MODEL_PRIMARY,VERTEX_MODEL_FALLBACK=$VERTEX_MODEL_FALLBACK,GCS_BUCKET=$GCS_BUCKET,API_KEY=$API_KEY \
  --concurrency 10 \
  --timeout 30s
```

## Testing

```bash
uv run pytest -q
```
