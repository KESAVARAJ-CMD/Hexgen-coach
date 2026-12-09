# Coach Sign Up, Admin Approval, Sign In & Cloud Profile API (Live Option A)

`https://webapi.hexgen.in` now serves the live Option A Coach Authentication & Cloud Profile endpoints verified via `/openapi.json`. The Flutter Coach App (`ReviewApi`, `CoachLoginScreen`, `CoachDashboardScreen`) is wired directly to these live endpoints.

---

## 1. New Coach Sign Up (Application Queue)

`POST /api/v1/coach-applications`

### Request Body (`CoachApplicationCreate`, `additionalProperties: false`)
```json
{
  "full_name": "Kavin Kumar",
  "email": "kavin@hexgen.in",
  "mobile_number": "9876543210",
  "pin": "1234"
}
```

### Response (`201 Created`)
```json
{
  "application_id": "app-uuid",
  "application_status": "pending",
  "submitted_at": "2026-12-09T11:20:00Z",
  "message": "Your application is being processed."
}
```

---

## 2. Poll Application Approval Status

`GET /api/v1/coach-applications/{application_id}/status`

### Response (`200 OK`)
```json
{
  "application_id": "app-uuid",
  "application_status": "pending",
  "submitted_at": "2026-12-09T11:20:00Z",
  "updated_at": "2026-12-09T11:25:00Z"
}
```
Supported `application_status` values: `pending`, `under_review`, `needs_documents`, `approved`, `rejected`, `withdrawn`.

---

## 3. Coach Sign In (Mobile Number + PIN)

`POST /api/v1/coach/login`

### Request Body (`CoachLogin`)
```json
{
  "phone": "9876543210",
  "pin": "1234"
}
```

### Response (`200 OK`)
```json
{
  "access_token": "<jwt>",
  "token_type": "bearer",
  "expires_in": 3600,
  "coach_id": "fbc0fe8f-61b2-5978-ac6d-9aebbb695635"
}
```
*Note: Existing Admin-provisioned coaches without a PIN yet require setting an initial PIN via `POST /api/v1/coach/admin/{coach_id}/initial-pin` before signing in with Phone + PIN (or can use Quick UUID Access).*

---

## 4. Authenticated Cloud Coach Profile (`Bearer` JWT)

- **Fetch Profile:** `GET /api/v1/coach/profile` (`Authorization: Bearer <access_token>`)
- **Public Profile Fallback:** `GET /api/v1/player/coaches/{coach_id}`
- **Update Profile:** `PUT /api/v1/coach/profile` (`Authorization: Bearer <access_token>`)

### Request Body (`CoachPublicProfileUpdate`, `additionalProperties: false`)
```json
{
  "display_name": "Coach Kavin",
  "bio": "Ex-state pace bowler specializing in release mechanics.",
  "specialization": "Fast Bowling & Pace Analysis",
  "experience_years": 4,
  "coaching_philosophy": "Blending biomechanical precision with match awareness."
}
```
Extended coach-app fields (`Academy`, `Certifications`, `About the Sessions`, `Fee & Packages`, `Awards`) are persisted per `coach_id` on the device via `SharedPreferences`.
