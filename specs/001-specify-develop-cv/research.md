# Phase 0 Research: CV Tailor Backend

## Decisions

- Vertex AI model: Prefer `gemini-2.5-flash` for latency; allow `gemini-2.5-pro` when quality requires (multi‑modal PDF understanding supported via Vertex AI Python SDK GenerativeModel).
- PDF extraction: Use `pdfplumber` as deterministic fallback for malformed/complex PDFs; primary extraction via Gemini layout reasoning.
- Multi‑agent orchestration: Use LangChain (agents: extractor, scorer, generator, evaluator). Scorer uses `sentence-transformers` (default: `all-MiniLM-L6-v2`) for keyword coverage; Evaluator uses Gemini for rubric check with non‑fabrication guardrails.
- Storage: Google Cloud Storage for raw/edited PDFs. Bucket layout: `ephemeral/YYYY/MM/DD/{request_id}/{raw|edited}.pdf`. TTL = 1 hour via lifecycle rules. Signed URLs for access.
- API: Single sync endpoint `POST /tailor-cv` (primary). Optional async triad (`/upload`, `/process/{session_id}`, `/download/{session_id}`) is feature‑flagged and off by default.
- Deployment: Google Cloud Run with concurrency and timeout aligned to p99 < 30s. Environment variables for project/region/model selection and GCS bucket. Use service account with least privilege.
- Package management: `uv` for all Python dependency management and tooling; `uv run pytest` for tests.

## Rationale

- `gemini-2.5-flash` provides strong multimodal quality with lower latency; `2.5-pro` favored when nuanced rewriting quality is needed.
- Fallback to `pdfplumber` ensures resilience against encrypted/malformed PDFs and decouples basic extraction from LLM availability.
- LangChain provides composable chains/agents; Sentence Transformer scoring gives deterministic keyword coverage metric for warnings and thresholds from spec.
- GCS signed URLs + lifecycle TTL enables ephemeral, private delivery that aligns with privacy principle (no persistent PII).
- Single endpoint simplifies integration and aligns with Simplicity principle; async flow is available without changing sync semantics.

## Alternatives Considered

- Use only rule‑based extraction (no LLM): rejected due to lower accuracy on varied CV formats.
- Persisting artifacts in DB: rejected; violates minimal retention; GCS ephemeral is sufficient.
- Using OpenAI/Anthropic models: rejected by platform mandate; Vertex AI Gemini required.
- Using Poetry/pip: rejected by constitution; `uv` mandated.

## Implementation Notes (SDK & Integrations)

- Vertex AI SDK: use `google-cloud-aiplatform` (`vertexai` high‑level import). Example (simplified):

```python
import vertexai
from vertexai.generative_models import GenerativeModel, Part

vertexai.init(project=PROJECT_ID, location=LOCATION)
model = GenerativeModel("gemini-2.5-flash")
pdf_part = Part.from_data(data=pdf_bytes, mime_type="application/pdf")
resp = model.generate_content([pdf_part, prompt_text], generation_config={"temperature": 0.3}, timeout=25)
```

- LangChain + Gemini: use provider integration for Vertex AI Gemini to orchestrate agents; tool for `pdfplumber` to extract text and layout cues; embedding/similarity via `sentence-transformers` locally.

- GCS signed URLs: use `google-cloud-storage` `Blob.generate_signed_url()` with 1 hour expiry; lifecycle rule on bucket for auto‑delete after 1 hour.

## Performance & Limits

- Enforce max upload 5MB. Target p99 latency < 30s. Use asyncio for I/O to Vertex + GCS. Parallelize extraction/scoring/generation steps where safe.

## Security & Privacy

- TLS enforced by Cloud Run; signed URLs with short expiry; restrict service account scopes; structured logs without sensitive content; propagate `request_id`.

## Versions & Libraries

- Vertex AI SDK (`google-cloud-aiplatform`): 1.x (GenerativeModel API; supports Gemini 2.x)
- Google Cloud Storage (`google-cloud-storage`): 3.x (V4 signed URLs)
- LangChain core: 0.2.x; `langchain-google-vertexai`: 1.x; `langchain-google-genai`: 1.x
- uv: 0.x (fast installer/manager; `uv sync`, `uv run`)
- pdfplumber: 0.11.x
- sentence-transformers: 3.x

## Findings (from docs)

- Vertex AI Gemini 2.x multimodal with PDFs: Use `vertexai.generative_models.GenerativeModel("gemini-2.5-flash"|"gemini-2.5-pro")` and `Part.from_data(data=pdf_bytes, mime_type="application/pdf")` in `generate_content([...])`. Include a text prompt alongside the PDF part; set `generation_config` and a client-side timeout (e.g., ≤ 25s).
  - Pattern mirrors SDK examples for image/video parts and is supported for PDF via `Part` with `application/pdf`.
- GCS signed URLs: Use V4 signing via `Blob.generate_signed_url()`; expiration can be up to 7 days, we will use 1 hour.
  - Bucket lifecycle TTL granularity is days; native lifecycle cannot delete at 1‑hour precision. For 1‑hour deletion, keep signed URLs at 1h and add a scheduled cleanup (Cloud Scheduler → Cloud Run/Function) to delete objects older than 1 hour by prefix.
- LangChain + Vertex AI: Use `langchain-google-vertexai` `ChatVertexAI(model_name="gemini-*")` for text workflows; for multimodal PDFs, orchestrate with Vertex AI SDK directly for the PDF part and keep LangChain for agent routing, tools, and evaluator prompts.
- uv in Docker: Copy `uv` from `ghcr.io/astral-sh/uv` and use layered `uv sync --locked` with cache mounts; run app/tests via `uv run ...`.

## Doc References (Context7)

- Vertex AI Python SDK usage and multimodal patterns: `/googleapis/python-aiplatform` (GenerativeModel, Part usage)
- GCS Python client signed URLs and lifecycle: `/googleapis/python-storage` (V4 signed URL samples; lifecycle management)
- LangChain Google integrations: `/langchain-ai/langchain-google` (ChatVertexAI, multimodal patterns)
- uv best practices in Docker and CI: `/astral-sh/uv` (Dockerfile snippets; `uv sync`/`uv run`)

## Open Questions: None

All clarifications satisfied per spec; proceed to Phase 1.
