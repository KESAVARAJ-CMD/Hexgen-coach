# Extended Coach Profile Sync API Spec (Sessions, Fee Packages & Awards)

This specification defines the **remaining** backend changes needed on `https://webapi.hexgen.in` so that the profile sections a coach edits in the **Coach App** (**About the Sessions**, **Fee & Packages**, **Awards & Recognitions**, **Academy Name**, and multi-tag **Specializations / Certifications**) are persisted in `admin_panel.coaches` and returned to the **Player App** (`Coach Profile` screen).

> **Already Live (No changes needed):** `display_name`, `bio`, `specialization`, `experience_years`, `coaching_philosophy`, `certification`, `profile_image_url`, `coach_code`, `average_rating`.

---

## 1. Database Schema Changes (`admin_panel.coaches`)

Add the following **nullable** columns to `admin_panel.coaches`:

```sql
ALTER TABLE admin_panel.coaches
  ADD COLUMN IF NOT EXISTS academy_name VARCHAR(200),
  ADD COLUMN IF NOT EXISTS specializations JSONB NOT NULL DEFAULT '[]'::jsonb,
  ADD COLUMN IF NOT EXISTS certifications JSONB NOT NULL DEFAULT '[]'::jsonb,
  ADD COLUMN IF NOT EXISTS availability VARCHAR(500),
  ADD COLUMN IF NOT EXISTS target_athletes VARCHAR(500),
  ADD COLUMN IF NOT EXISTS session_formats VARCHAR(500),
  ADD COLUMN IF NOT EXISTS coaching_locations VARCHAR(500),
  ADD COLUMN IF NOT EXISTS fee_packages JSONB NOT NULL DEFAULT '[]'::jsonb,
  ADD COLUMN IF NOT EXISTS awards JSONB NOT NULL DEFAULT '[]'::jsonb;
```

### Column Reference (`app/models/coach.py`)
| Column | Type | Default | Description |
|---|---|---|---|
| `academy_name` | `VARCHAR(200)` | `NULL` | Academy / Arena name (e.g., `"HexGen Cricket Arena"`) |
| `specializations` | `JSONB` | `[]` | Additional specialization tags (`list[str]`) |
| `certifications` | `JSONB` | `[]` | Coaching certifications (`list[str]`) |
| `availability` | `VARCHAR(500)` | `NULL` | Days & hours (e.g., `"Mon - Fri (9 to 6pm)"`) |
| `target_athletes` | `VARCHAR(500)` | `NULL` | Athlete groups (e.g., `"U15, U19"`) |
| `session_formats` | `VARCHAR(500)` | `NULL` | Formats (e.g., `"Video Reviews, 1-on-1 Net Sessions"`) |
| `coaching_locations` | `VARCHAR(500)` | `NULL` | Locations (e.g., `"Chennai Turf Arena & Online"`) |
| `fee_packages` | `JSONB` | `[]` | Pricing cards (`list[CoachFeePackage]`) |
| `awards` | `JSONB` | `[]` | Awards & recognitions (`list[str]`) |

---

## 2. Update Coach Profile Schema (`PUT /api/v1/coach/profile`)

Extend `CoachPublicProfileUpdate` (keep `additionalProperties: false` and all fields optional/nullable so partial updates work cleanly).

### Nested Model: `CoachFeePackage`
```json
{
  "title": "Video Delivery Review",
  "tag": "MOST POPULAR",
  "price": "₹799 / Review",
  "features": [
    "Frame-by-frame pose breakdown",
    "Custom drill routine"
  ],
  "is_highlighted": true
}
```
*Note: Accept `is_highlighted` (and optionally alias `isHighlighted` via `AliasChoices("is_highlighted", "isHighlighted")`).*

### `PUT /api/v1/coach/profile` Request Body (Example)
```json
{
  "display_name": "kesav",
  "bio": "Ex-state level batting coach focusing on balance and bat speed.",
  "specialization": "Senior Batting Specialist",
  "experience_years": 4,
  "coaching_philosophy": "Keep the head still and let the hands flow.",
  "academy_name": "HexGen Cricket Arena",
  "specializations": [
    "Senior Batting Specialist",
    "High Elbow Drive",
    "Spin Footwork"
  ],
  "certifications": [
    "BCCI Level 1 Certified",
    "AI Pose Certified"
  ],
  "availability": "Mon - Fri (9 to 6pm)",
  "target_athletes": "U15, U19",
  "session_formats": "Video Reviews, 1-on-1 Net Sessions",
  "coaching_locations": "Chennai",
  "fee_packages": [
    {
      "title": "Video Delivery Review",
      "tag": "MOST POPULAR",
      "price": "₹799 / Review",
      "features": [
        "Frame-by-frame pose breakdown",
        "Voice memo & drill plan"
      ],
      "is_highlighted": true
    }
  ],
  "awards": [
    "TNCA Best Youth Batting Coach (2024)",
    "State League Mentor"
  ]
}
```

### Validation Rules
- Only update fields that were explicitly sent (`model_dump(exclude_unset=True)`), so updating `About the Sessions` doesn't overwrite `fee_packages` or `awards`.
- Limits:
  - `specializations`, `certifications`, `awards`: `max_length=25` items, each item trimmed & non-empty (`<= 250` chars).
  - `fee_packages`: `max_length=15` items; `title` (`1..150` chars), `tag` (`<= 40` chars), `price` (`1..80` chars), `features` (`max_length=20` strings).
- If `certifications` is updated and `certification` (the existing single string column) is `NULL`/empty, optionally mirror `certifications[0]` (or `", ".join(certifications)`) into `certification` for backward compatibility.

---

## 3. Return Extended Fields on Read Endpoints

Include the 9 new fields in the response payload of **all** coach read/update endpoints:
1. `GET /api/v1/coach/profile`
2. `PUT /api/v1/coach/profile`
3. `GET /api/v1/player/coaches` (each item in `items[]`)
4. `GET /api/v1/player/coaches/{coach_id}`

### Example Response (`GET /api/v1/player/coaches/{coach_id}`)
```json
{
  "id": "8f7348ab-d5d3-5195-a7c9-c6f2c3def0a8",
  "name": "kesav",
  "display_name": "kesav",
  "coach_code": null,
  "specialization": "Senior Batting Specialist",
  "experience_years": 4,
  "bio": "Ex-state level batting coach focusing on balance and bat speed.",
  "profile_image_url": null,
  "cover_photo_url": null,
  "coaching_philosophy": "Keep the head still and let the hands flow.",
  "certification": "BCCI Level 1 Certified",
  "average_rating": 0,
  "academy_name": "HexGen Cricket Arena",
  "specializations": [
    "Senior Batting Specialist",
    "High Elbow Drive",
    "Spin Footwork"
  ],
  "certifications": [
    "BCCI Level 1 Certified",
    "AI Pose Certified"
  ],
  "availability": "Mon - Fri (9 to 6pm)",
  "target_athletes": "U15, U19",
  "session_formats": "Video Reviews, 1-on-1 Net Sessions",
  "coaching_locations": "Chennai",
  "fee_packages": [
    {
      "title": "Video Delivery Review",
      "tag": "MOST POPULAR",
      "price": "₹799 / Review",
      "features": [
        "Frame-by-frame pose breakdown",
        "Voice memo & drill plan"
      ],
      "is_highlighted": true
    }
  ],
  "awards": [
    "TNCA Best Youth Batting Coach (2024)",
    "State League Mentor"
  ]
}
```

---

## 4. Client Wiring (After Backend Redeploy)

1. **Coach App (`HexGen_Coach_App`):**
   - `ReviewApi.updateMyCoachProfile(...)` and `ApprovedCoachSummary` will send & hydrate `academy_name`, `specializations`, `certifications`, `availability`, `target_athletes`, `session_formats`, `coaching_locations`, `fee_packages`, and `awards`.
2. **Player App (`Hexgen-Player-main`):**
   - `DemoState.mapBackendCoach(...)` and `ViewCoachProfileScreen` will render **About the Sessions**, **Fee & Packages**, and **Awards & Recognitions** cards whenever non-empty.
