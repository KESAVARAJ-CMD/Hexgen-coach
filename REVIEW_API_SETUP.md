# Coach review demo setup

The player-coach review API is for an isolated demo environment. The shared `X-Review-Demo-Key` does not authenticate coaches and can be extracted from an app build; do not use it for real-user data.

The backend developer must deploy the review routes (including `/api/v1/coach/review-requests/{request_id}/video`), configure `REVIEW_DEMO_KEY` and `MATRIX_R2_*` on the server, and provide an approved coach UUID from `GET /api/v1/player/coaches`. The legacy display ID (`CH-4092`) is not a UUID and is not used for reviews.

Run a debug build with build-time configuration:

```text
flutter run --dart-define=REVIEW_COACH_UUID=<actual-coach-uuid> --dart-define=REVIEW_DEMO_KEY=<demo-key> --dart-define=REVIEW_API_BASE_URL=<backend-origin>
```

Do not commit actual keys or pass them in shared build logs. When `REVIEW_API_BASE_URL` is omitted, Android uses `http://10.0.2.2:8002` (Android emulator host) and other platforms use `http://127.0.0.1:8002`. A physical device needs a reachable host address and appropriate backend/network configuration. Cleartext HTTP is enabled only in Android debug builds; use HTTPS for other builds.

## Supported flow

- **Queue (`GET /api/v1/coach/review-requests?coach_id=<uuid>`):** Returns up to 100 requests (`pending` and `published`).
- **Attached R2 video (`GET /api/v1/coach/review-requests/{request_id}/video?coach_id=<uuid>`):** When `video_path` is present, fetches a short-lived signed `playback_url` (`expires_in_seconds`) and plays it in `CoachReviewReplyScreen`.
- **Reply (`POST /api/v1/coach/review-requests/{request_id}/reply?coach_id=<uuid>`):** Submits `strength`, `focus` (required), `notes`, and `drill`. Media and studio annotations are not uploaded by this flow. After a successful reply, the queue refreshes automatically; refresh errors are displayed separately.
