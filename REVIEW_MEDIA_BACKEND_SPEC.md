# Coach Review Media Attachments API Spec (Audio Voice Memo, Snap Frame & Pro Reference Image)

This specification defines the backend changes needed on `https://webapi.hexgen.in` so that media captured in the **Coach Analysis Studio** (**Audio Voice Memo**, **Video Snapped Frame**, and **Pro Reference Attachment**) is persisted in Cloudflare R2 and delivered to both the **Coach App** and **Player App**.

It follows the exact same R2 presigned-upload pattern already implemented in `matrix_storage.py` (`create_upload_url`, `get_object_metadata`, `create_playback_url`) and `/api/v1/coach/profile/image/*`.

---

## 1. Database Schema Changes (Review Requests Table)

Add the following **nullable** columns to the review requests table (where `strength`, `focus`, `notes`, `drill` are stored):

| Column | Type | Nullable | Notes |
|---|---|---|---|
| `audio_path` | `VARCHAR(512)` | `YES` | R2 object key for voice memo (e.g. `reviews/{request_id}/audio.m4a`) |
| `audio_duration_seconds` | `INTEGER` | `YES` | Recorded memo duration in seconds (`1..180`) |
| `snap_frame_path` | `VARCHAR(512)` | `YES` | R2 object key for snapped video frame (`reviews/{request_id}/snap_frame.png`) |
| `reference_image_path` | `VARCHAR(512)` | `YES` | R2 object key for pro reference image (`reviews/{request_id}/reference_image.jpg`) |

---

## 2. Request R2 Upload URL (Coach App -> Backend -> R2)

`POST /api/v1/coach/review-requests/{request_id}/media/upload-request?coach_id={coach_uuid}`

- **Auth:** Same auth as existing coach review endpoints (`X-Review-Demo-Key` and/or Coach `Bearer` JWT). Verify that `request_id` exists, belongs to `coach_id`, and is still editable (`status == "pending"`).

### Request Body (`ReviewMediaUploadRequest`)
```json
{
  "media_type": "audio",
  "content_type": "audio/mp4",
  "file_size_bytes": 248310,
  "sha256": "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
}
```

#### Validation Rules
- `media_type`: Enum `"audio" | "snap_frame" | "reference_image"`
- `content_type`:
  - When `media_type == "audio"`: allow `"audio/mp4"`, `"audio/m4a"`, `"audio/aac"`
    *(Coach App records AAC-LC `.m4a` at 44.1 kHz, 128 kbps, max 90s)*
  - When `media_type == "snap_frame"` or `"reference_image"`: allow `"image/png"`, `"image/jpeg"`, `"image/webp"`
    *(Coach App captures `snap_frame` as PNG and picks `reference_image` as JPEG/PNG)*
- `file_size_bytes`: `> 0` and `<= 15728640` (15 MB max; images typically < 5 MB, 90s AAC audio ~1.5 MB)
- `sha256`: `^[a-fA-F0-9]{64}$`

### Recommended R2 Object Key Layout
- `audio` -> `reviews/{request_id}/audio.m4a`
- `snap_frame` -> `reviews/{request_id}/snap_frame.png` (or `.jpg`/`.webp` matching `content_type`)
- `reference_image` -> `reviews/{request_id}/reference_image.jpg` (or `.png`/`.webp` matching `content_type`)

### Response (`200 OK`)
```json
{
  "upload_url": "https://<account>.r2.cloudflarestorage.com/...",
  "object_key": "reviews/f81b34c4-b710-401f-9ba9-160b9a3c42c4/audio.m4a",
  "expires_in_seconds": 900,
  "required_headers": {
    "Content-Type": "audio/mp4",
    "x-amz-meta-sha256": "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
  }
}
```
*(Client uploads bytes directly via HTTP `PUT` to `upload_url` with `Content-Type` and `x-amz-meta-sha256`, matching `matrix_storage.create_upload_url`.)*

---

## 3. Update Publish Reply Endpoint (`ReviewReply`)

`POST /api/v1/coach/review-requests/{request_id}/reply?coach_id={coach_uuid}`

Extend the existing `ReviewReply` request schema with optional fields (backward-compatible — existing text-only clients continue working unchanged):

```json
{
  "strength": "Strong front knee brace at release.",
  "focus": "Keep leading elbow elevated towards mid-off.",
  "notes": "Coach Rating: 4.8/5.0\n...",
  "drill": "Brace Leg Stability Hold • Video: https://youtu.be/...",
  "audio_path": "reviews/f81b34c4-b710-401f-9ba9-160b9a3c42c4/audio.m4a",
  "audio_duration_seconds": 28,
  "snap_frame_path": "reviews/f81b34c4-b710-401f-9ba9-160b9a3c42c4/snap_frame.png",
  "reference_image_path": "reviews/f81b34c4-b710-401f-9ba9-160b9a3c42c4/reference_image.jpg"
}
```

### Server-Side Verification on Reply
For each non-null path (`audio_path`, `snap_frame_path`, `reference_image_path`):
1. Ensure prefix matches `reviews/{request_id}/` (prevents attaching another request's object).
2. Verify the object actually exists in R2 via `get_object_metadata(object_key)` (`head_object`). Return `400`/`404` if missing.
3. Save the verified paths and `audio_duration_seconds` on the review record.

---

## 4. Return Signed Playback URLs on Read Endpoints

Update **both** read endpoints so Coach App and Player App receive usable, short-lived R2 `GET` URLs directly (generated via `create_playback_url(object_key, expires_in=3600)`):

1. `GET /api/v1/player/review-requests?player_id={player_id}`
2. `GET /api/v1/coach/review-requests?coach_id={coach_uuid}`

### Additional Fields in Each Item of `items[]`
```json
{
  "id": "f81b34c4-b710-401f-9ba9-160b9a3c42c4",
  "player_id": 1,
  "player_name": "Seenu",
  "coach_id": "8f7348ab-d5d3-5195-a7c9-c6f2c3def0a8",
  "coach_name": "kesav",
  "status": "published",
  "strength": "...",
  "focus": "...",
  "notes": "...",
  "drill": "...",
  "audio_url": "https://<account>.r2.cloudflarestorage.com/...?X-Amz-...",
  "audio_duration_seconds": 28,
  "snap_frame_url": "https://<account>.r2.cloudflarestorage.com/...?X-Amz-...",
  "reference_image_url": "https://<account>.r2.cloudflarestorage.com/...?X-Amz-...",
  "media_expires_in_seconds": 3600,
  "created_at": "2026-12-10T05:14:28.524270+00:00",
  "reviewed_at": "2026-12-10T05:25:15.551940+00:00"
}
```
- When an attachment was not provided (`*_path` is `NULL`), return `null` for the corresponding `*_url` (and `null` for `audio_duration_seconds`).
- *(Optional fallback)*: If URLs expire after 1 hour while the user keeps the screen open, a refresh endpoint `GET /api/v1/player/review-requests/{request_id}/media?player_id={player_id}` (and coach equivalent) or simply re-fetching `GET /api/v1/player/review-requests` works cleanly.

---

## 5. End-to-End Client Flow Summary

1. **Coach submits in Studio:**
   - Upload any attached media (`audio`, `snap_frame`, `reference_image`) -> `POST .../media/upload-request` -> `PUT` binary to `upload_url`.
   - Call `POST .../reply` with text fields + uploaded `*_path` keys.
2. **Player opens Feedback Report:**
   - `GET /api/v1/player/review-requests?player_id=...` returns `audio_url`, `snap_frame_url`, `reference_image_url`.
   - Player App renders an **Audio Voice Memo Player** + **Visual Comparison Card (Snapped Frame vs Pro Reference)**.
3. **Coach opens Published Review:**
   - `GET /api/v1/coach/review-requests?coach_id=...` returns the same `*_url` fields so the Coach can also inspect sent attachments in read-only mode.
