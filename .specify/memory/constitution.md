<!--
Sync Impact Report
- Version change: None → 1.0.0
- Modified principles: N/A (initial ratification)
- Added sections:
  - Core Principles (5)
  - Operational Standards & Integrations
  - Development Workflow & Quality Gates
  - Governance
- Removed sections: None
- Templates requiring updates:
  - ✅ .specify/templates/plan-template.md (footer version + path aligned)
  - ✅ .specify/templates/spec-template.md (aligned; no version/path references)
  - ✅ .specify/templates/tasks-template.md (aligned; no version/path references)
  - ✅ .specify/templates/agent-file-template.md (aligned; no changes needed)
- Follow-up TODOs: None
-->

# CV Tailor API Constitution

## Core Principles

### Code Quality & Reliability (Typed, Modular, Well-Tested)

- All Python code MUST be modular, readable, and fully type-hinted (mypy clean).
- Minimum 80% test coverage across unit and integration tests using pytest.
- Robust error handling is REQUIRED for edge cases: invalid/unsupported PDF uploads, LLM timeouts/errors, and GCS upload failures; return precise 4xx/5xx codes with structured error bodies.
- Use clear domain boundaries: `api/`, `services/`, `ml/`, `adapters/` (e.g., `vertex_ai`, `gcs`, `redis`).
  Rationale: Strong typing, modularity, and tests reduce defects and enable safe iteration.

### Test-First Discipline (TDD) and Contract Validation

- Practice TDD wherever feasible: write failing tests before implementation; maintain Red→Green→Refactor cadence.
- API contract tests MUST cover: successful tailoring (200), bad input (400), and upstream failures (502/504) with consistent error schema.
- ML validation MUST include accuracy checks (e.g., cosine similarity for keyword matching ≥ 0.8 where applicable) and regression tests for deterministic components.
- Integration tests MUST cover Gemini Vertex AI (gemini-2.5-flash/pro) calls and GCS interactions (upload, signed URLs, TTL deletion flow) using fakes/mocks in CI and live smoke in staging.
  Rationale: Contract and integration tests guard external dependencies and ensure user-visible correctness.

### Performance & Scalability (Async, Bounded, Cache-Aware)

- Each request MUST complete within 30 seconds p99 under expected load.
- Use asynchronous IO (FastAPI + asyncio) for LLM calls and GCS operations.
- Enforce upload limits ≤ 5 MB and validate MIME types early.
- Introduce caching (e.g., Redis) for derived job description keywords to reduce repeated LLM extraction cost when scaling horizontally.
  Rationale: Async IO and bounded inputs deliver predictable latency and cost control; caching boosts throughput.

### Security & Privacy (GDPR-Oriented Minimal Retention)

- Encrypt in transit (HTTPS/TLS) and store uploads only as temporary objects in GCS with TTL-based deletion of 1 hour.
- Do not persist user-identifiable data in any database; keep processing ephemeral.
- Authenticate API access when needed via server-validated API key from the frontend; enforce rate limiting and basic abuse protections.
- Implement least privilege for service accounts; restrict GCS buckets and Vertex scopes to minimum required.
  Rationale: Minimal retention and strict access boundaries reduce privacy risk and compliance burden.

### Simplicity & Platform Choices (Default to Simple, Cloud-Ready)

- Favor the simplest robust design: a single POST endpoint for tailoring unless additional endpoints are proven necessary.
- Deploy via Docker to Google Cloud Run; configure concurrency and timeouts consistent with the 30s SLA.
- Use Gemini Vertex AI (gemini-2.5-flash or 2.5-pro preferred) for all LLM tasks.
- Manage Python dependencies exclusively with `uv`; run tests via `uv run pytest`.
- Default focus is backend-only; avoid frontend code in this repository.
  Rationale: Simplicity accelerates delivery and reduces operational surface area.

## Operational Standards & Integrations

- Language/Runtime: Python 3.11+; framework: FastAPI (async endpoints).
- Dependency Management: `uv` for installs, locking, and running tools.
- Testing: pytest with coverage ≥ 80%; hypothesis allowed for property tests; `uv run pytest -q` in CI.
- Typing/Lint: mypy, ruff/flake8; block on type/lint errors in CI.
- LLM: Vertex AI Gemini (gemini-2.5-flash or 2.5-pro); guardrails: timeouts, retries with jitter, idempotent request IDs, and structured error mapping.
- Storage: Google Cloud Storage with object TTL = 1 hour; server-side encryption; signed URLs if needed.
- Caching: Optional Redis for frequently reused derived artifacts (e.g., extracted keywords).
- Limits: Max upload 5 MB; PDF-only for CV input; early validation of file type/MIME and page count.
- Observability: Structured JSON logging, request IDs, latency histograms for LLM and parsing, error taxonomy (USER_ERROR, UPSTREAM_ERROR, INTERNAL_ERROR).
- Security: API key auth header when required; CORS restricted to known origins; OWASP headers; rate limiting at ingress.
- Performance: p99 < 30s; warm-start guidance; parallelizable steps should use asyncio tasks with bounded concurrency.

## Development Workflow & Quality Gates

- TDD: Write contract and critical-path tests first; unit → integration → smoke.
- Contracts: Maintain OpenAPI schema; validate requests/responses in tests.
- CI Gates: `uv run pytest --maxfail=1 --disable-warnings -q` with coverage threshold ≥ 80%; mypy and ruff must pass; no skipped critical tests in default profile.
- Error Handling: Central exception handlers yielding consistent JSON error bodies with trace IDs; retries limited and observable.
- Commits: Conventional Commits format `type(scope): summary`; small, logically isolated edits.
- Releases/Deploy: Build container image; deploy to Cloud Run; run post-deploy smoke against staging; rollback on regression.
- Documentation: Keep quickstart and API examples current; document error codes and limits.

## Governance

- This Constitution supersedes other practices for this service. All design and implementation decisions MUST be checked against the Core Principles before proceeding.
- Amendments require a PR updating this document, a Sync Impact Report at the top of the file, and updates to dependent templates. Approval from maintainers is required.
- Versioning Policy (for this Constitution): Semantic Versioning
  - MAJOR for incompatible principle removals or redefinitions.
  - MINOR for new principles/sections or materially expanded guidance.
  - PATCH for clarifications and non-semantic refinements.
- Compliance: Code reviews MUST verify adherence. CI MUST enforce tests, coverage, typing, and linting. Performance and security gates should be part of pipeline checks before deploy.
- Platform Mandates: Deploy on Google Cloud Run with Docker; use Vertex AI Gemini for LLM; use `uv` for all Python dependency and test execution.

**Version**: 1.0.0 | **Ratified**: 2025-09-24 | **Last Amended**: 2025-09-24
