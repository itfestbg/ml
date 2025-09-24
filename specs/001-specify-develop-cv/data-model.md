# Phase 1: Data Model

## Entities

### Upload

- gcs_path: string (format: `ephemeral/YYYY/MM/DD/{request_id}/{raw|edited}.pdf`)
- signed_url: string (URL)
- expires_at: datetime (UTC)

### TailoringRequest

- file: PDF (≤ 5MB)
- job_description: string (non‑empty)
- optional_prompt: string (optional)
- language: string (ISO code, detected)
- request_id: string (UUID)

### TailoringResult

- raw_cv_url: string (URL)
- edited_cv_url: string (URL)
- changes_summary: string
- warnings: string[]
- request_id: string (UUID)

### ProcessingSession (optional/async)

- session_id: string (UUID)
- job_status: enum("queued","running","completed","failed")
- created_at: datetime (UTC)
- expires_at: datetime (UTC)
- raw_cv_path: string (optional)
- edited_cv_path: string (optional)

## Validation Rules

- PDF only, size ≤ 5MB, MIME `application/pdf`.
- `job_description` required; reject empty/too short input.
- Enforce keyword coverage thresholds for warnings: warn > 20%, critical > 40%; allow dynamic seniority adjustment when provided.

## State Transitions (optional flow)

queued → running → completed | failed
