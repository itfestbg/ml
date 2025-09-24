# Feature Specification: CV Tailor Backend

**Feature Branch**: `001-specify-develop-cv`  
**Created**: 2025-09-24  
**Status**: Draft  
**Input**: User description: "Develop CV Tailor Backend, an AI-powered API service that analyzes and tailors user CVs to job postings, improving ATS match rates without fabricating info—only rephrase, reorder, and emphasize from original..."

## Execution Flow (main)

```
1. Parse user description from Input
   → If empty: ERROR "No feature description provided"
2. Extract key concepts from description
   → Identify: actors, actions, data, constraints
3. For each unclear aspect:
   → Mark with [NEEDS CLARIFICATION: specific question]
4. Fill User Scenarios & Testing section
   → If no clear user flow: ERROR "Cannot determine user scenarios"
5. Generate Functional Requirements
   → Each requirement must be testable
   → Mark ambiguous requirements
6. Identify Key Entities (if data involved)
7. Run Review Checklist
   → If any [NEEDS CLARIFICATION]: WARN "Spec has uncertainties"
   → If implementation details found: ERROR "Remove tech details"
8. Return: SUCCESS (spec ready for planning)
```

---

## ⚡ Quick Guidelines

- ✅ Focus on WHAT users need and WHY
- ❌ Avoid HOW to implement (no tech stack, APIs, code structure)
- 👥 Written for business stakeholders, not developers

### Section Requirements

- **Mandatory sections**: Must be completed for every feature
- **Optional sections**: Include only when relevant to the feature
- When a section doesn't apply, remove it entirely (don't leave as "N/A")

### For AI Generation

When creating this spec from a user prompt:

1. **Mark all ambiguities**: Use [NEEDS CLARIFICATION: specific question] for any assumption you'd need to make
2. **Don't guess**: If the prompt doesn't specify something (e.g., "login system" without auth method), mark it
3. **Think like a tester**: Every vague requirement should fail the "testable and unambiguous" checklist item
4. **Common underspecified areas**:
   - User types and permissions
   - Data retention/deletion policies
   - Performance targets and scale
   - Error handling behaviors
   - Integration requirements
   - Security/compliance needs

---

## Clarifications

### Session 2025-09-24

- Q: When processing fails (e.g., invalid PDF, extraction error), what HTTP status and JSON error shape should the API return? → A: D — Taxonomy: 400/422 for validation; 502/504 for upstream/timeouts; 500 for internal; all with {error_code, message, request_id}.
- Q: How should we structure ephemeral GCS uploads and paths for raw/edited artifacts? → A: B — Date-partitioned: `ephemeral/YYYY/MM/DD/{request_id}/{raw|edited}.pdf`; 1h TTL.
- Q: What thresholds should trigger warnings about missing or weak keyword coverage vs job description? → A: D — Dynamic by seniority; default warn >20%, critical >40%.
- Q: Should the response include machine-readable diffs/highlights for the frontend to render changes? → A: C — No; only `changes_summary` text and file URLs.
- Q: If processing is predicted to exceed ~10s, should we switch to async with a job ID and polling? → A: C — No; keep synchronous request/response; allow up to 30s p99.

## User Scenarios & Testing (mandatory)

### Primary User Story

As a frontend developer, I want a single endpoint to tailor a user's CV to a given job description so that integrating the feature is simple and fast.

### Acceptance Scenarios

1. Given a valid PDF CV (≤5MB) and a job description, When I POST to `/tailor-cv`, Then I receive 200 OK with JSON containing `raw_cv_url`, `edited_cv_url`, `changes_summary` and the files auto-expire after 1 hour.
2. Given an invalid or oversized file, When I POST to `/tailor-cv`, Then I receive 400 or 422 with JSON `{error_code, message, request_id}` explaining the validation failure.
3. Given a transient LLM failure, When I POST to `/tailor-cv`, Then the system retries with bounded backoff and returns 502 or 504 with JSON `{error_code, message, request_id}` if still failing.
4. Given a malformed PDF, When text extraction fails, Then the service falls back to text-only extraction and continues processing, returning warnings if quality is degraded.
5. Given multilingual content, When I POST a non-English CV, Then the system detects language and tailors appropriately, preserving meaning without fabrication.

6. Optional alternative flow (when enabled): Given a valid PDF CV and a job description, When I POST to `/upload`, Then I receive 200 OK with JSON containing `session_id` and a temporary `raw_cv_url`.
7. Optional alternative flow (when enabled): Given a `session_id`, When I POST to `/process/{session_id}`, Then I receive 202 Accepted with JSON `{session_id, job_status: "queued"|"running"|"completed"|"failed", request_id}`.
8. Optional alternative flow (when enabled): Given a `session_id` with `job_status = completed`, When I GET `/download/{session_id}`, Then I receive 200 OK with JSON containing `raw_cv_url`, `edited_cv_url`, and `changes_summary`.
9. Optional alternative flow (when enabled): Given a `session_id` with `job_status` not yet `completed`, When I GET `/download/{session_id}`, Then I receive 202 Accepted with `{session_id, job_status}`.

### Edge Cases

- Malformed PDF structure or encrypted PDF; attempt fallback extraction and warn.
- CV missing critical sections (e.g., Skills); warn with `warnings: ["Missing 'Skills' section"]`.
- Job description is empty or too short; return 400 with guidance.
- Excessive job description length; truncate with notice while preserving key terms.
- Repeated requests with identical inputs; response should be consistent; cached keyword extraction may be used (internal).

## Requirements (mandatory)

### Functional Requirements

- **FR-001**: System MUST provide a single endpoint `POST /tailor-cv` accepting multipart form: `file` (PDF ≤5MB), `job_description` (string), `optional_prompt` (string optional).
- **FR-002**: System MUST validate file type, size, and presence of `job_description`; return 400 or 422 with structured JSON error `{error_code, message, request_id}` on failure.
- **FR-003**: System MUST store the raw CV temporarily in GCS and return a signed URL. Storage layout: `ephemeral/YYYY/MM/DD/{request_id}/{raw|edited}.pdf` with 1-hour TTL.
- **FR-004**: System MUST extract CV structure (Summary, Experience, Skills) and parse job description keywords.
- **FR-005**: System MUST generate tailored HTML (inline CSS) and render a PDF; store edited PDF in GCS and return a signed URL.
- **FR-006**: System MUST produce `changes_summary` and `warnings` (e.g., missing key skills) in the response, using gap analysis thresholds: default warn if missing >20% of required keywords, critical if >40%; allow dynamic adjustment by seniority when provided. Do not include per-character diffs/highlights in the JSON; frontend derives visuals from `changes_summary` and file URLs.
- **FR-007**: System MUST auto-delete stored objects after 1 hour (TTL policy).
- **FR-008**: System MUST not fabricate content; only rephrase, reorder, and emphasize existing information.
- **FR-009**: System MUST support multi-language detection for CV and job description.
- **FR-010**: System MUST include a demo endpoint or test fixture for integration testing.
- **FR-011**: Default simplicity: provide a single endpoint `POST /tailor-cv` for synchronous processing as primary integration path.
- **FR-012**: Optional alternative (configurable): provide a three-endpoint asynchronous flow — `POST /upload` → returns `session_id`; `POST /process/{session_id}` → returns `job_status`; `GET /download/{session_id}` → returns signed URLs and `changes_summary` when ready. This mode MUST NOT change the synchronous semantics of `POST /tailor-cv` when the alternative flow is disabled.
- **FR-013**: Multi‑modal PDF handling MUST use Vertex AI Gemini models supporting text+layout (prefer `gemini-2.5-flash`; allow `gemini-2.5-pro` when quality requires).

### Non-Functional Requirements

- **NFR-001**: 99% uptime target; graceful degradation on upstream failures.
- **NFR-002**: Performance p99 < 30s per request. Default mode is synchronous request/response via `POST /tailor-cv`. An alternative asynchronous flow MAY be enabled using separate endpoints (`/upload`, `/process/{session_id}`, `/download/{session_id}`); `/tailor-cv` remains synchronous.
- **NFR-003**: Max upload 5MB; reject larger uploads early.
- **NFR-004**: Security/Privacy: Encrypt in transit; ephemeral storage in GCS with 1-hour TTL; no persistent PII.
- **NFR-005**: Use API key auth if required by deployment; rate limiting to prevent abuse.
- **NFR-006**: Observability: Structured logs without sensitive content; request IDs propagated; standardized error taxonomy; error responses use JSON `{error_code, message, request_id}`.
- **NFR-007**: Testing: 80%+ coverage with pytest; contract tests for 200/400/5xx cases; ML checks include cosine similarity ≥ 0.8 for keyword matching.
- **NFR-008**: Compliance with Constitution v1.0.0: uv-only deps, Cloud Run deploy. LLM: Vertex AI Gemini — prefer `gemini-2.5-flash`; allow `gemini-2.5-pro` for higher quality; models MUST support multi‑modal PDF (text + layout) handling.

### Key Entities

- **Upload**: Temporary CV file reference; attributes: `gcs_path` (format: `ephemeral/YYYY/MM/DD/{request_id}/{raw|edited}.pdf`), `signed_url`, `expires_at`.
- **TailoringRequest**: Inputs (`file`, `job_description`, `optional_prompt`), validation state, language.
- **TailoringResult**: `raw_cv_url`, `edited_cv_url`, `changes_summary`, `warnings`.
- **ProcessingSession** (optional flow): `session_id` (unique), `job_status` (`queued`|`running`|`completed`|`failed`), `created_at`, `expires_at`, `raw_cv_path?`, `edited_cv_path?`.

---

## Review & Acceptance Checklist

_GATE: Automated checks run during main() execution_

### Content Quality

- [ ] No implementation details (languages, frameworks, APIs)
- [x] Focused on user value and business needs
- [ ] Written for non-technical stakeholders
- [x] All mandatory sections completed

### Requirement Completeness

- [x] No [NEEDS CLARIFICATION] markers remain
- [x] Requirements are testable and unambiguous
- [x] Success criteria are measurable
- [ ] Scope is clearly bounded
- [ ] Dependencies and assumptions identified

---

## Execution Status

_Updated by main() during processing_

- [ ] User description parsed
- [ ] Key concepts extracted
- [ ] Ambiguities marked
- [ ] User scenarios defined
- [ ] Requirements generated
- [ ] Entities identified
- [ ] Review checklist passed

---
