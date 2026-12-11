# Coach Backend (`webapi.hexgen.in`) — Admin Status, Retainer Plan & Franchise Sync Spec

## Overview

`HexgenSportsTech/hexgen-admin-backend` (`admin-api.hexgen.in`, commit `233fa33`) now persists and returns the following Admin-managed fields on `admin_panel.coaches`:
1. **Retainer Pass & Subscription Status:** `subscription_plan`, `subscription_status`, `subscription_expires_on`, `sessions_remaining`, `subscription_price`
2. **Assigned Franchise Arenas:** `assigned_franchise_ids` (plus arena metadata from `admin_panel.franchises`)
3. **Admin Request Notes & Rejection Reasons:** `missing_info_note`, `rejection_reason`, `rejected_by`
4. **Detailed Coach Statuses:** `PENDING_VERIFICATION`, `APPROVED`, `ON_HOLD`, `REJECTED`, `DISABLED`

To surface these details inside **HexGen Coach App** (`https://webapi.hexgen.in`), the **Coach Backend** endpoints below must expose them consistently.

> **Privacy Boundary:** Never expose `missing_info_note`, `rejection_reason`, `rejected_by`, `subscription_price`, `sessions_remaining`, or raw `assigned_franchise_ids` on public Player App endpoints (`GET /api/v1/player/coaches` or `GET /api/v1/player/coaches/{coach_id}`). Keep them strictly on authenticated Coach endpoints and application status endpoints.

---

## 1. Response Fields to Add

Add these fields to:
- `GET /api/v1/coach/profile`
- `PUT /api/v1/coach/profile`
- `POST /api/v1/coach/login` (both approved session payload and non-approved status/error payload)
- `GET /api/v1/coach-applications/{application_id}/status`

### Field Contract (Snake Case Canonical; Coach App also accepts CamelCase aliases)

| Field (`snake_case`) | Type | Example | Notes |
|---|---|---|---|
| `status` / `approval_status` | `string` | `"ON_HOLD"` | One of `PENDING_VERIFICATION`, `APPROVED`, `ON_HOLD`, `REJECTED`, `DISABLED` |
| `missing_info_note` | `string \| null` | `"Upload BCCI Level 2 Certificate scan"` | Set when Admin clicks **Request Info** (`ON_HOLD` / `PENDING_VERIFICATION`) |
| `rejection_reason` | `string \| null` | `"Incomplete coaching accreditation"` | Set when Admin rejects coach |
| `rejected_by` | `string \| null` | `"Madhu (Super Admin)"` | Actor label who rejected |
| `assigned_franchise_ids` | `list[string]` | `["f1", "f2"]` | Array of assigned franchise IDs (`admin_panel.coaches`) |
| `assigned_franchises` | `list[object]` | `[{"id": "f1", "name": "HexGen Chennai Turf Arena", "city": "Chennai"}]` | Recommended join against `admin_panel.franchises` so Coach App renders arena names directly |
| `subscription_plan` | `string \| null` | `"Pro Coach Retainer"` | Retainer tier assigned by Admin |
| `subscription_status` | `string \| null` | `"ACTIVE"` | `"ACTIVE"`, `"EXPIRING SOON"`, `"EXPIRED"`, `"PAY_AS_YOU_GO"` |
| `subscription_expires_on` | `string \| null` | `"31 Dec 2026"` | Human-readable or ISO expiry date |
| `sessions_remaining` | `integer \| null` | `20` | Remaining monthly review/session quota |
| `subscription_price` | `integer \| null` | `4999` | Plan price in INR |

> **Write Protection:** Coaches must **not** be able to self-modify `status`, `approval_status`, `missing_info_note`, `rejection_reason`, `rejected_by`, `assigned_franchise_ids`, or `subscription_*` via `PUT /api/v1/coach/profile`. Those fields are Admin-managed only; keep `PUT /api/v1/coach/profile` restricted to public/editable coach profile fields and return the latest Admin-managed fields in the response.

---

## 2. Endpoint Behavior by Detailed Status

### A. `GET /api/v1/coach-applications/{application_id}/status`

Return HTTP `200 OK` with exact `approval_status` (`PENDING_VERIFICATION`, `APPROVED`, `ON_HOLD`, `REJECTED`, `DISABLED`) plus any Admin notes and assigned arenas:

```json
{
  "application_id": "aaaa1111-bbbb-4ccc-8ddd-eeeeeeeeeeee",
  "coach_id": "8f7348ab-d5d3-5195-a7c9-c6f2c3def0a8",
  "application_status": "ON_HOLD",
  "status": "ON_HOLD",
  "message": "Admin requested additional documents before approval.",
  "missing_info_note": "Upload BCCI Level 2 Certificate scan",
  "rejection_reason": null,
  "rejected_by": null,
  "assigned_franchise_ids": ["f1", "f2"],
  "assigned_franchises": [
    {
      "id": "f1",
      "name": "HexGen Chennai Turf Arena",
      "city": "Chennai",
      "address": "Anna Nagar, Chennai"
    }
  ],
  "submitted_at": "2026-12-09T11:20:00Z",
  "updated_at": "2026-12-10T10:15:00Z"
}
```

### B. `POST /api/v1/coach/login`

1. **When `status == "APPROVED"`:** Return HTTP `200 OK` with `access_token`, `coach_id`, and `coach` object containing all fields in Section 1 (or let Coach App immediately call `GET /api/v1/coach/profile`).
2. **When `status` is `PENDING_VERIFICATION`, `ON_HOLD`, `REJECTED`, or `DISABLED`:**
   - Do **not** issue an active dashboard JWT (`access_token: null`).
   - Return structured JSON (either HTTP `200` with `status` or HTTP `403` with JSON body) containing:

```json
{
  "detail": "Account is currently on hold pending verification info.",
  "status": "ON_HOLD",
  "approval_status": "ON_HOLD",
  "application_id": "aaaa1111-bbbb-4ccc-8ddd-eeeeeeeeeeee",
  "message": "Admin requested additional documents before approval.",
  "missing_info_note": "Upload BCCI Level 2 Certificate scan",
  "rejection_reason": null,
  "rejected_by": null
}
```

For `DISABLED`:
```json
{
  "detail": "Your coach account has been disabled by the administrator.",
  "status": "DISABLED",
  "approval_status": "DISABLED",
  "message": "Your coach account has been disabled by the administrator. Please contact HexGen Admin support."
}
```

For `REJECTED`:
```json
{
  "detail": "Your coach application was rejected.",
  "status": "REJECTED",
  "approval_status": "REJECTED",
  "application_id": "aaaa1111-bbbb-4ccc-8ddd-eeeeeeeeeeee",
  "rejection_reason": "Certificate scan unreadable",
  "rejected_by": "Madhu (Super Admin)"
}
```

### C. `GET /api/v1/coach/profile` (and `PUT /api/v1/coach/profile` response)

Include all fields in Section 1 alongside existing extended profile fields:

```json
{
  "id": "8f7348ab-d5d3-5195-a7c9-c6f2c3def0a8",
  "name": "Coach Kavin",
  "display_name": "Coach Kavin",
  "coach_code": "KV-101",
  "phone": "9876543210",
  "email": "kavin@hexgen.in",
  "status": "APPROVED",
  "approval_status": "APPROVED",
  "missing_info_note": null,
  "rejection_reason": null,
  "rejected_by": null,
  "assigned_franchise_ids": ["f1", "f2"],
  "assigned_franchises": [
    {
      "id": "f1",
      "name": "HexGen Chennai Turf Arena",
      "city": "Chennai",
      "address": "Plot 42, Anna Nagar, Chennai"
    },
    {
      "id": "f2",
      "name": "HexGen Velachery Nets",
      "city": "Chennai",
      "address": "Velachery Main Rd, Chennai"
    }
  ],
  "subscription_plan": "Academy Head Coach Tier",
  "subscription_status": "ACTIVE",
  "subscription_expires_on": "31 Dec 2026",
  "sessions_remaining": 38,
  "subscription_price": 7500,
  "academy_name": "HexGen Cricket Arena",
  "specializations": ["Senior Batting Specialist", "High Elbow Drive"],
  "certifications": ["BCCI Level 2 Certified"],
  "availability": "Mon - Sat • 6:00 AM - 8:00 PM",
  "target_athletes": "U-15, U-19, Senior Club Batters",
  "session_formats": "Video Reviews, 1-on-1 Net Sessions",
  "coaching_locations": "Chennai Turf Arena & Online Remote",
  "fee_packages": [],
  "awards": []
}
```

---

## 3. Coach App Client Status (`HexGen_Coach_App`)

The Coach App (`lib/core/network/review_api.dart`, `lib/models/coach_profile_data.dart`, `lib/features/coach/coach_login_screen.dart`, and `lib/features/coach/coach_dashboard_screen.dart`) is already wired to parse both `snake_case` and `camelCase` keys and render:
- **Retainer Plan & Review Quota Card** in Profile tab
- **Assigned Franchise Arenas Card** in Profile tab (shows `assigned_franchises[].name` or falls back to `assigned_franchise_ids`)
- **Admin Notice / Action Required Banner** (`missing_info_note`, `rejection_reason`, `rejected_by`)
- **5-State Account Status Handling** (`PENDING_VERIFICATION`, `APPROVED`, `ON_HOLD`, `REJECTED`, `DISABLED`) in Sign-In, Application Status polling, and Dashboard Profile
