# Coach Sign Up, Admin Approval & Sign In API Spec

Currently `https://webapi.hexgen.in` provides `GET /api/v1/player/coaches` (approved coaches list) and `/api/v1/coach/review-requests`, while `/api/auth/*` is Admin-only.

The Coach App now implements full **Sign Up -> Admin Approval Queue -> Mobile/Email + PIN Sign In** wired to the 3 endpoints below. Implement these routes on the backend and wire the pending coach applications into the Admin Panel.

---

## 1. New Coach Sign Up (Submits Full Coach Data to Admin Queue)

`POST /api/v1/coach/auth/signup`

### Request Body (`application/json`)
```json
{
  "name": "Kavin Kumar",
  "display_name": "Coach Kavin",
  "phone": "9876543210",
  "email": "kavin@hexgen.in",
  "pin": "1234",
  "academy_name": "HexGen Cricket Arena",
  "coaching_locations": "Chennai Turf Arena & Online",
  "specialization": "Fast Bowling & Pace Analysis",
  "experience_years": 4,
  "bio": "Ex-state pace bowler specializing in release mechanics and run-up rhythm.",
  "certifications": ["BCCI Level-2", "AI Pose Certified"],
  "specializations": ["Seam Position", "Front Foot Brace"],
  "availability": "Mon - Sat • 6:00 AM - 8:00 PM",
  "target_athletes": "U-15, U-19, Club Bowlers",
  "session_formats": "Video Reviews, 1-on-1 Net Sessions",
  "awards": ["State League Mentor 2024"]
}
```

### Expected Response (`201 Created` or `200 OK`)
```json
{
  "request_id": "app-uuid-or-id",
  "status": "pending",
  "identifier": "9876543210",
  "message": "Application sent to Admin Panel for approval."
}
```
- Hash `pin` securely server-side (bcrypt/argon2) — never return `pin`.
- Reject duplicate phone/email cleanly with `409 Conflict` and `{"detail": "..."}`.

---

## 2. Admin Panel Approval Flow

When Admin opens the Coach Requests queue in Admin Panel and clicks **Approve**:
1. Mark the request `status = "approved"`.
2. Insert/activate the coach record in `coaches` (with `status = "active"` / `is_approved = true`) so:
   - The Coach can log in via `POST /api/v1/coach/auth/login`
   - The Player App sees the coach immediately in `GET /api/v1/player/coaches`!

When Admin clicks **Reject**:
- Mark `status = "rejected"` and optionally store `rejection_reason` returned in `message`.

---

## 3. Coach Sign In (Mobile Number or Email + PIN)

`POST /api/v1/coach/auth/login`

### Request Body (`application/json`)
```json
{
  "identifier": "9876543210",
  "phone": "9876543210",
  "pin": "1234"
}
```
*(When user enters an email, `email` is sent instead of `phone`, alongside `identifier`.)*

### Expected Responses
- **Approved Coach (`200 OK`):**
```json
{
  "status": "approved",
  "coach_id": "fbc0fe8f-61b2-5978-ac6d-9aebbb695635",
  "access_token": "<optional-jwt>",
  "coach": {
    "id": "fbc0fe8f-61b2-5978-ac6d-9aebbb695635",
    "name": "Kavin Kumar",
    "display_name": "Coach Kavin",
    "coach_code": "KV-101",
    "phone": "9876543210",
    "email": "kavin@hexgen.in",
    "academy_name": "HexGen Cricket Arena",
    "coaching_locations": "Chennai Turf Arena & Online",
    "specialization": "Fast Bowling & Pace Analysis",
    "experience_years": 4,
    "bio": "Ex-state pace bowler specializing in release mechanics and run-up rhythm.",
    "certifications": ["BCCI Level-2", "AI Pose Certified"],
    "specializations": ["Seam Position", "Front Foot Brace"],
    "availability": "Mon - Sat • 6:00 AM - 8:00 PM",
    "target_athletes": "U-15, U-19, Club Bowlers",
    "session_formats": "Video Reviews, 1-on-1 Net Sessions",
    "awards": ["State League Mentor 2024"],
    "profile_image_url": null,
    "average_rating": 4.8
  }
}
```
- **Still Pending Admin Approval (`200 OK` or `403 Forbidden`):**
```json
{
  "status": "pending",
  "request_id": "app-uuid-or-id",
  "identifier": "9876543210",
  "message": "Your coach application is pending Admin Panel approval."
}
```
- **Rejected (`200 OK` or `403 Forbidden`):**
```json
{
  "status": "rejected",
  "request_id": "app-uuid-or-id",
  "identifier": "9876543210",
  "message": "Please upload a valid coaching certificate and re-apply."
}
```
- **Invalid Credentials (`401 Unauthorized`):**
```json
{
  "detail": "Invalid mobile/email or PIN."
}
```

---

## 4. Check Approval Status (Polling / Refresh Button)

`GET /api/v1/coach/auth/status?identifier=9876543210&request_id=app-uuid-or-id`

### Expected Response (`200 OK`)
- Same JSON structure as Login (`status: "pending" | "approved" | "rejected"`, plus `coach_id` & `coach` object when `approved`).
