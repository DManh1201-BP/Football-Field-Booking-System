# SportHub — Sports Field Booking and Community Platform

SportHub is a CSW 306 Backend Development course project built with ASP.NET Core 8, Entity Framework Core, SQL Server, and a plain HTML/CSS/JavaScript frontend.

Players can find fields, manage bookings, and organize matches. Field owners manage their assigned venues and bookings. Administrators manage users, venue verification, booking decisions, and system announcements.

## Run the submitted project

Start with [QUICKSTART.md](QUICKSTART.md). It covers database restore or fresh initialization, the required SQL Server login **sa / 123456**, JWT configuration, and starting both servers.

| Service | Local address |
|---|---|
| Frontend, when serving the repository root | http://127.0.0.1:5500/Frontend/index.html |
| Backend API | http://localhost:8081/api |
| Swagger, Development mode | http://localhost:8081/swagger |
| API process health | http://localhost:8081/api/health |

The database login `sa` is separate from an application account. The Development seed account is `admin@sporthub.com` / `Admin@123` when sample seeding is enabled with the default settings.

## Implemented functionality

| Area | Features in the source |
|---|---|
| Accounts | Registration, JWT login, optional Google ID-token login, profile name/address/bio updates and avatar uploads; email and phone are not editable through the profile update API |
| Venues | Field search, availability filters, field management, partner venue verification, community venue suggestions, ownership claims, and field reports |
| Bookings | Pending bookings and temporary holds, overlap checks, rescheduling, cancellation policies, owner/admin confirmation or rejection, walk-in bookings, check-in, and rain-out handling |
| Matches | Team challenges, private matches, solo lobbies, participants/waitlists, check-in/no-show handling, proposed scores, opponent confirmation, disputes, and sport-specific Elo |
| Community | Public-profile views for supported role pairs, friend requests, friendship acceptance, and direct messages between accepted friends |
| Notifications | Booking and social events, unread counts, marking notifications as read, administrator announcements, and user feedback |
| Dashboards | Player booking/activity overview, owner venue/booking/revenue overview, and administrator account/booking management |

Online payment-gateway settlement, automatic team expense splitting, recommendation algorithms, and tournament management are not provided as completed integrations. Payment-related fields in bookings do not constitute a live payment gateway. Field reports are moderation reports, not a customer star-review system.

## Roles and ownership

- **CUSTOMER** is the database/API role used for players. Registration creates this role.
- **OWNER** can manage venues assigned through `fields.owner_id` and the bookings for those venues. Merely assigning the OWNER role does not assign any existing fields.
- **ADMIN** can change roles, assign field owners, review venue claims/verification, and manage bookings.

Use the Admin Dashboard to change a registered user's role and assign fields. Sign in again after a role change: the API validates the token's role against the current database role.

## Architecture

```text
Browser (HTML/CSS/JavaScript)
    -> HTTP/JSON + JWT
    -> ASP.NET Core controllers
    -> Services
    -> Repositories / EF Core DbContext
    -> SQL Server
```

Controllers accept requests and enforce authentication/role requirements. Services implement business rules and resource-ownership checks. Repositories and EF Core read and persist data. The API also runs a periodic lifecycle worker while the server is running.

## Repository layout

```text
Backend/SportHub.API/   Controllers, services, models, DTOs, data access, configuration
Frontend/              Seven HTML pages plus shared/page-specific CSS and JavaScript
Database/              Full schema for a fresh database and incremental SQL scripts
Documentation/         Architecture and development notes
README.md              Project overview
QUICKSTART.md          Installation and demo instructions
report.md              Existing project report
```

SQL scripts, C# entities, and DbContext mappings are maintained together. This repository already contains working source; no project generation or EF scaffolding is required to run it.

## Documentation

- [Installation and demonstration](QUICKSTART.md)
- [Backend configuration and API overview](Backend/SportHub.API/README.md)
- [Database restore, schema, and migrations](Database/README.md)
- [Frontend pages and serving instructions](Frontend/README.md)
- [Architecture diagram](Documentation/Sprint1/C4_Context_Container_Diagram.md)

The separate testing deliverable under `reports/testing`, when supplied, contains the recorded 26 November 2026 API test run: 34 cases, 33 PASS and 1 FAIL against the test criteria. That result applies to commit `288bb73`; it is not a new test run of later edits, a code-coverage figure, or proof of complete security/performance coverage. Read its English report for the evidence and limitations.

## Submission contents

Submit the source ZIP, the group report, and the intended database backup separately. This source tree includes SQL scripts, but a `.bak` file is not automatically produced by downloading or zipping the repository. Database backups do not contain filesystem uploads; include required demo images/documents separately if the restored records refer to them. Configure Google login separately if it is part of the demonstration.
