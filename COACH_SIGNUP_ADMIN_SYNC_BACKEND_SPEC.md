# Coach Sign-Up Full Profile, Address & Verification Docs Sync — Backend Spec

## Problem Statement

Currently on `https://webapi.hexgen.in`:
1. `POST /api/v1/coach-applications` (`CoachApplicationCreate`) has `additionalProperties: false` and strictly accepts **only 4 fields**:
   - `full_name`, `email`, `mobile_number`, `pin`.
2. Because of this, when a new coach fills **Experience**, **Bio**, **Academy**, **Session Details**, **Fee Packages**, and **Awards** on the **Coach App Sign Up** screen and submits:
   - None of those fields reach the backend during Sign Up (`POST /api/v1/coach-applications`).
   - In the **Admin Panel** (`admin_panel.coaches` / Coach Approval & Edit screen), the newly registered coach appears with empty `experience_years`, empty `address`, empty `documents`, and empty **Extended Coach App Profile** fields before approval.
3. Additionally, **Address** (`address`) and **Verification Documents** (`documents`) already exist on `admin_panel.coaches` and `admin-api.hexgen.in` (`CoachFields`), but are missing from both `POST /api/v1/coach-applications` and `PUT /api/v1/coach/profile`.

---

## 1. Extend `POST /api/v1/coach-applications` (`CoachApplicationCreate`)

Keep `full_name`, `email`, `mobile_number`, and `pin` required for backward compatibility, and extend `CoachApplicationCreate` with the optional/nullable fields below (keeping `additionalProperties: false`):

### Request Schema Additions

| Field | Type | Validation / Notes |
|---|---|---|
| `display_name` | `string \| null` | Max 150 chars |
| `address` | `string \| null` | Max 500 chars (full residential / coaching address) |
| `experience_years` | `integer \| null` | `0` to `100` |
| `specialization` | `string \| null` | Max 255 chars (primary specialization) |
| `bio` | `string \| null` | Max 5000 chars |
| `coaching_philosophy` | `string \| null` | Max 5000 chars |
| `academy_name` | `string \| null` | Max 200 chars |
| `specializations` | `list[string] \| null` | Max 25 items, each trimmed non-empty `<= 250` chars (normalize `null` -> `[]`) |
| `certifications` | `list[string] \| null` | Max 25 items, each trimmed non-empty `<= 250` chars; mirror `certifications[0]` to legacy `certification` if `certification` is empty |
| `availability` | `string \| null` | Max 500 chars |
| `target_athletes` | `string \| null` | Max 500 chars |
| `session_formats` | `string \| null` | Max 500 chars |
| `coaching_locations` | `string \| null` | Max 500 chars |
| `fee_packages` | `list[CoachFeePackage] \| null` | Max 15 items (`title` 1..150, optional `tag` <= 40, `price` 1..80, `features` max 20 strings, `is_highlighted` bool) |
| `awards` | `list[string] \| null` | Max 25 items, each trimmed non-empty `<= 250` chars |
| `documents` | `list[CoachDocumentRef \| string] \| null` | Max 15 verification document object keys / file refs uploaded via pre-signed R2 endpoint (Section 2) |

### Example `POST /api/v1/coach-applications` Payload

```json
{
  "full_name": "Rahul Sharma",
  "email": "rahul@hexgen.in",
  "mobile_number": "9876543210",
  "pin": "4321",
  "display_name": "Coach Rahul",
  "address": "Plot 18, 5th Avenue, Anna Nagar, Chennai, Tamil Nadu - 600040",
  "experience_years": 6,
  "specialization": "Fast Bowling & Pace Analysis",
  "specializations": ["Yorker Execution", "Seam Presentation"],
  "academy_name": "HexGen Pace Academy",
  "certifications": ["BCCI Level-2", "AI Pose Certified"],
  "coaching_philosophy": "Precision movement before pace.",
  "bio": "Former state fast bowler focused on front-foot brace and release mechanics.",
  "availability": "Mon - Sat • 6:00 AM - 8:00 PM",
  "target_athletes": "U-15, U-19, Senior Club Pace Bowlers",
  "session_formats": "Video Reviews, 1-on-1 Net Sessions",
  "coaching_locations": "Chennai Turf Arena & Online Remote",
  "fee_packages": [
    {
      "title": "Video Delivery Review",
      "tag": "MOST POPULAR",
      "price": "₹799 / Review",
      "features": ["Frame-by-frame breakdown", "Custom drill routine"],
      "is_highlighted": true
    }
  ],
  "awards": ["TNCA Best Pace Mentor (2024)"],
  "documents": [
    {
      "key": "coaches/applications/temp-9876543210/documents/9c2f..._BCCI_Level2.pdf",
      "fileName": "BCCI_Level2.pdf",
      "contentType": "application/pdf",
      "sizeBytes": 248310
    }
  ]
}
```

---

## 2. Verification Document Upload (Pre-Signed R2 Flow)

Follow the same Cloudflare R2 pre-signed upload pattern already implemented for `/api/v1/coach/profile/image/upload-request` and `/api/v1/coach/review-requests/{request_id}/media/upload-request`.

### A. Pre-Approval Sign-Up Upload Endpoint
`POST /api/v1/coach-applications/documents/upload-request` (public with IP/rate limiting during Sign Up)

Request:
```json
{
  "file_name": "BCCI_Level2.pdf",
  "content_type": "application/pdf",
  "file_size_bytes": 248310,
  "sha256": "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
}
```

Validation:
- Allowed `content_type`: `application/pdf`, `image/jpeg`, `image/png`, `image/webp`.
- `file_size_bytes`: `1` byte to `15 MiB` (`15728640`).
- `sha256`: 64-char hex digest.

Response:
```json
{
  "upload_url": "https://...r2.cloudflarestorage.com/...",
  "object_key": "coaches/applications/<uuid>/documents/<uuid>_BCCI_Level2.pdf",
  "expires_in_seconds": 900,
  "required_headers": {
    "Content-Type": "application/pdf",
    "x-amz-meta-sha256": "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
  }
}
```

- Client PUTs binary bytes directly to `upload_url` using `required_headers`, then passes the returned `object_key` (or `{key, fileName, contentType, sizeBytes}`) in `documents[]` on `POST /api/v1/coach-applications`.
- Server verifies object existence and size in R2 when submitting the application.

### B. Authenticated Coach Document Upload Endpoint (Post-Approval Edits)
`POST /api/v1/coach/profile/documents/upload-request` (requires Coach `HTTPBearer` JWT)
- Same request/response contract as above, scoped under `coaches/{coach_id}/documents/{uuid}_{sanitized_filename}` so Admin Panel (`isAdminR2ObjectKey` + `AdminFileReference`) displays and downloads the files directly.

---

## 3. Database & Approval Persistence (`admin_panel.coaches` & Applications)

1. **Application Storage (before approval):**
   - Persist all submitted optional fields (`address`, `documents`, `experience_years`, `display_name`, `specialization`, `bio`, `coaching_philosophy`, `academy_name`, `specializations`, `certifications`, `availability`, `target_athletes`, `session_formats`, `coaching_locations`, `fee_packages`, `awards`) with the pending coach application (e.g., dedicated columns or `profile_payload JSONB` on the applications table, and/or directly on the `PENDING_VERIFICATION` row in `admin_panel.coaches`).
   - Return these fields in `GET /api/v1/coach-applications` so Admin reviewers can inspect Address, Experience, Verification Docs, and Extended Profile **before** clicking Approve.
2. **On `POST /api/v1/coach-applications/{application_id}/approve`:**
   - Atomically copy **all** submitted fields into `admin_panel.coaches` (including `address`, `documents`, `experience_years`, `certification`, `specialization`, `bio`, `coaching_philosophy`, `display_name`, and the 9 extended columns).
   - If `documents[]` contains `AdminFileReference`-shaped objects or keys matching `coaches/.../documents/...`, persist in the exact format expected by `admin-api.hexgen.in` (`documents` column on `admin_panel.coaches`) so the Admin Panel renders them immediately in the Coach Verification Docs card.

---

## 4. Extend `GET / PUT /api/v1/coach/profile` (Coach App Authenticated Sync)

Extend `CoachPublicProfileUpdate` (`PUT /api/v1/coach/profile`) and `GET /api/v1/coach/profile` response with:
- `address`: `string | null` (max 500 chars)
- `documents`: `list[CoachDocumentRef | string] | null` (max 15 items; verify keys exist in R2 under the coach/application prefix)

> **Privacy Note:** Keep `address` and `documents` restricted to **Coach App (`/api/v1/coach/profile`)** and **Admin Panel (`/api/v1/coaches`)**. Do **not** expose residential `address` or KYC/verification `documents` on public Player App endpoints (`GET /api/v1/player/coaches`, `GET /api/v1/player/coaches/{coach_id}`).

---

## 5. Coach App Client Follow-Up (Once Backend Redeploys)

Once `webapi.hexgen.in` deploys these changes:
1. Update `CoachLoginScreen` Sign Up form to add **Residential / Coaching Address** and **Verification Documents (PDF / Image Picker & R2 Upload)**.
2. Update `ReviewApi.coachSignup(...)` to send all collected profile fields, `address`, and uploaded `documents` directly in `POST /api/v1/coach-applications` (keeping the local draft fallback only if any field fails or for offline resilience).
3. Wire `address` & `documents` into `CoachDashboardScreen` profile editing via `PUT /api/v1/coach/profile`.
