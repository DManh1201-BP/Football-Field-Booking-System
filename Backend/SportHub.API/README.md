# SportHub.API

ASP.NET Core 8 Web API with EF Core SQL Server, JWT bearer authentication, BCrypt password hashing, Swagger, and background booking/match lifecycle processing.

## Start the API

Follow [the root quickstart](../../QUICKSTART.md) first. Its commands configure the coursework SQL login `sa / 123456`, JWT, and demo accounts. From the project root:

```powershell
$env:ConnectionStrings__DefaultConnection = 'Server=localhost;Database=SportHubDb;User Id=sa;Password=123456;MultipleActiveResultSets=True;TrustServerCertificate=True'
dotnet restore Backend/SportHub.API/SportHub.API.csproj
dotnet run --project Backend/SportHub.API/SportHub.API.csproj --launch-profile http
```

The HTTP profile sets Development and listens on `http://localhost:8081`. Swagger is at `/swagger`. Both `/api/health` and `/api/fields/health` are process/status endpoints; use `/api/fields` to exercise database access.

## Configuration behavior

| Setting | Purpose |
|---|---|
| `ConnectionStrings:DefaultConnection` | Actual connection key read by Program.cs; `DBConnection` is not used |
| `Jwt:Issuer`, `Jwt:Audience` | Values used when issuing and validating SportHub JWTs |
| `Jwt:Key` | Signing key, at least 32 UTF-8 bytes |
| `Jwt:ExpirationMinutes` | Token lifetime; base configuration uses 1440 minutes |
| `Cors:AllowedOrigins` | Permitted frontend origins; local defaults include localhost:5500 and 127.0.0.1:5500 |
| `SeedSampleData` | Enables Development demo administrator synchronization and initial field data |
| `DemoAdmin:Email`, `DemoAdmin:Password` | Demo website credentials; separate from SQL Server login |
| `Google:ClientId` | Optional Google Web Client ID for ID-token verification |

For the normal builder configuration, later sources override earlier ones: base JSON, environment-specific JSON, Development User Secrets, environment variables, then command-line arguments. `appsettings.Development.json` currently selects LocalDB. Therefore use the explicit environment variable above for the submitted `sa` setup, or align the JSON files and any existing overrides.

Development generates a temporary signing key if the configured JWT key is missing/too short. Set a stable key in User Secrets as shown in the quickstart to avoid invalidating logins on every restart. Production requires a valid configured key and does not automatically initialize/seed the database or expose Swagger.

The JWT validation callback loads the current user from the database and rejects inactive/missing users or a role that no longer matches the token. Sign in again after a role change.

## Initialization and lifecycle

`DbInitializer` runs in Development. It applies pending EF migrations if any are available; otherwise it calls `EnsureCreated`, then runs the project's schema upgrade logic. The repository supplies versioned SQL scripts rather than a complete EF migration-history workflow; do not assume `dotnet ef database update` replaces those scripts for an existing database.

When sample seeding is enabled, it creates or synchronizes the configured demo admin, including password, role, and active status. It seeds fields only when the fields table is empty. With seeding disabled, Development schema initialization still runs.

`BookingMatchLifecycleService` performs a sweep approximately every 60 seconds while the API runs: releasing expired holds, closing elapsed bookings, and processing eligible score-confirmation deadlines. This is not an external scheduler that runs while the application is stopped.

## Source organization

| Directory | Responsibility |
|---|---|
| `Controllers` | Routes, request/response handling, authentication and role attributes |
| `Services` | Booking, venue, match, social, notification, authentication and ownership rules |
| `Repositories` | Query and persistence operations for the main entities |
| `Data` | DbContext mappings and initialization/upgrade logic |
| `Models` | Database entities and role/settings models |
| `DTOs` | Request/response shapes and input validation |
| `Middleware` | API error responses and TimeOnly JSON conversion |
| `wwwroot/uploads` | Public uploaded assets such as field/avatar images |

The current submission also stores venue-verification and ownership-claim documents privately under `App_Data/verification-documents`, with authenticated download endpoints. A database backup does not include these filesystem assets.

## API overview

Swagger is the authoritative browsable list of request schemas and endpoints for the running build. The table below summarizes representative routes; service-level ownership checks apply in addition to role attributes.

| Area | Representative endpoints | Access/behavior |
|---|---|---|
| Authentication | `POST /api/auth/register`, `POST /api/auth/login`, `GET /api/auth/me` | Public registration/login; authenticated current profile |
| Profile editing | `PUT /api/auth/me/profile`, `POST /api/auth/me/avatar` | Current user; editable name/address/bio and avatar. Profile DTO does not allow email/phone changes |
| Public profiles | `GET /api/users/{userId}/profile` | Authenticated; supported role-pair rules |
| Field discovery | `GET /api/fields`, `GET /api/fields/search`, `GET /api/fields/{id}` | Public data |
| Field management | `GET /api/fields/manage`, `POST /api/fields`, `PUT /api/fields/{id}` | ADMIN or OWNER; owners restricted to their own fields |
| Community venues | `POST /api/fields/community-suggest`, `POST /api/fields/{id}/claim`, `POST /api/fields/{id}/report` | Authenticated requests, followed by applicable admin review |
| Verification | `PATCH /api/admin/fields/{fieldId}/verify`, `PATCH /api/admin/field-claims/{claimId}/review` | ADMIN |
| Personal bookings | `POST /api/bookings`, `GET /api/bookings/me`, `PUT /api/bookings/{id}`, `PATCH /api/bookings/{id}/cancel` | Authenticated; updates/cancellation require the booking creator or ADMIN, not merely the OWNER role |
| Field schedule | `GET /api/bookings/field/{fieldId}` | Public schedule |
| Owner decisions | `GET /api/owner/bookings`, `PATCH /api/owner/bookings/{id}/confirm`, `PATCH /api/owner/bookings/{id}/reject` | OWNER, restricted by field ownership |
| Admin decisions | `PATCH /api/admin/bookings/{id}/confirm`, `PATCH /api/admin/bookings/{id}/reject` | ADMIN |
| Role management | `GET /api/admin/users`, `PATCH /api/admin/users/{id}/role` | ADMIN; changing the current admin's own role is restricted |
| Matches | `POST /api/matches`, `POST /api/matches/{id}/join`, `POST /api/matches/{id}/leave` | Authenticated; participation/business checks |
| Match results | `POST /api/matches/{id}/score/propose`, `POST /api/matches/{id}/score/confirm`, `POST /api/matches/{id}/score/dispute` | Participant/administrative rules enforced in service; submitting a score does not normally finalize it immediately |
| Result resolution | `PATCH /api/matches/{id}/score/resolve` | ADMIN/OWNER with applicable service-level authority checks |
| Leaderboard | `GET /api/matches/leaderboard` | Public, including sport-specific Elo |
| Friendships | `POST /api/social/requests/{targetUserId}`, `PATCH /api/social/requests/{requestId}/accept` | Authenticated; only the recipient can accept |
| Messaging | `GET` or `POST /api/social/conversations/{otherUserId}/messages` | Accepted friendship required |
| Notifications | `GET /api/notifications/me`, `GET /api/notifications/unread-count`, `PATCH /api/notifications/{id}/read` | Current user's notifications; list returns up to 50 latest entries |
| Announcements/feedback | `POST /api/notifications/announcements`, `POST /api/notifications/feedback` | Admin announcements; CUSTOMER/OWNER feedback (ADMIN feedback is rejected) |

The legacy `PATCH /api/matches/{id}/result` delegates to the score-proposal workflow. Ranked results depend on eligible partner venues and the scoring rules; friendly matches do not automatically affect Elo.

## Google sign-in (optional)

The frontend uses Google Identity Services. It sends the resulting ID token to `POST /api/auth/google`; the backend verifies it and issues a SportHub JWT. The server identifies linked Google accounts using `users.google_sub`. New users receive CUSTOMER. Existing email-account linking is subject to the checks in `AuthService`.

1. Create a Google OAuth Web application client for the demo.
2. Add the actual frontend origins, typically `http://127.0.0.1:5500` and `http://localhost:5500`.
3. From the project root, set:

   ```powershell
   dotnet user-secrets set 'Google:ClientId' 'YOUR_CLIENT_ID.apps.googleusercontent.com' --project Backend/SportHub.API/SportHub.API.csproj
   ```

4. For an older database, apply the relevant Google-auth SQL upgrade. Restart the API and reload the frontend.

This integration uses a Google ID token, not a server-side OAuth client-secret exchange. Client ID is public configuration; no client secret is required by this flow. Normal email/password registration and login can be demonstrated without Google configuration.

## Error handling and test scope

`ApiExceptionMiddleware` returns structured errors. Invalid JWTs produce 401 and role/ownership denials normally produce 403. In the recorded test run, incorrect login credentials produced 400 via `ArgumentException`; that differed from the test's expected 401 and is documented as a contract discrepancy. Do not describe it as a successful unauthorized login.

See the separately supplied testing report for the 26 November 2026 results. Merely building this project is not equivalent to running the API tests or UI/security/performance tests.
