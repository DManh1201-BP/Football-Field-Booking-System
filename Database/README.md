# SportHub Database

SportHub uses SQL Server through EF Core. SQL scripts, entity classes, and `SportHubDbContext` mappings are maintained together. Running the submitted project does not require scaffolding a new DbContext.

## Database preparation: choose one route

### A. Restore the submitted backup

1. Connect to the intended SQL Server instance in SSMS.
2. Restore the supplied `.bak` using **Databases > Restore Database > Device** and target database name `SportHubDb`. Adjust the physical data/log paths on the Files page for the recipient's machine.
3. Verify the restored tables before starting the API. Do not execute the full `schema.sql` over the restored database.
4. Use the SQL login/configuration described below. Application users come from the restored database; SQL `sa` is not a website user.

A backup from SQL Server 2025 cannot be restored into SQL Server 2022/2019. Check the database engine version, not just the SSMS version. When an older engine is required, prepare a schema-and-data export targeted to that version and validate it on that engine. The repository's schema script alone does not contain the data from a backup.

The source ZIP contains SQL scripts but does not automatically include a `.bak`. Supply the intended backup separately. Database backups also exclude uploaded files stored on disk.

### B. Create a fresh demonstration database

Open `schema.sql` in SSMS and execute it once for a new/empty `SportHubDb`. The script creates the database if missing, then creates tables and constraints. Its `CREATE TABLE` statements are not a safe rerun mechanism for an existing schema. It does not insert demo users/fields.

Alternatively, the Development initializer can create a fresh database from EF models. Do not run both initial-creation procedures over the same populated schema. Sample accounts/fields are supplied by application seeding, not by `schema.sql`.

## Coursework SQL login: sa / 123456

Use a normal SQL Server Developer or Express instance for this submission configuration. Enable **SQL Server and Windows Authentication mode** in the server's Security properties, restart the SQL Server service, and ensure `sa` is enabled.

On a dedicated coursework/demo instance, a SQL administrator can configure the required login using:

```sql
USE master;
GO
ALTER LOGIN [sa] WITH CHECK_POLICY = OFF, CHECK_EXPIRATION = OFF;
ALTER LOGIN [sa] WITH PASSWORD = '123456';
ALTER LOGIN [sa] ENABLE;
GO
```

These statements change the existing SQL Server administrator login. Use them only on the intended demo instance. The `sa` login is server-level configuration and is not created or configured by restoring `SportHubDb`.

Connection string for a default instance:

```text
Server=localhost;Database=SportHubDb;User Id=sa;Password=123456;MultipleActiveResultSets=True;TrustServerCertificate=True
```

For a named Express instance, replace `Server=localhost` with `Server=localhost\SQLEXPRESS`. In JSON, escape that backslash as `localhost\\SQLEXPRESS`. Remove `Trusted_Connection=True` when using the SQL login.

The API reads `ConnectionStrings:DefaultConnection`. Development JSON currently selects LocalDB, and User Secrets/environment variables can override JSON. The quickstart uses `ConnectionStrings__DefaultConnection` in the launch terminal to force the intended SQL instance. See [QUICKSTART.md](../QUICKSTART.md) for exact commands.

## Tables and relationships

| Table | Main purpose |
|---|---|
| `users` | Account credentials, role, profile, Google subject, headline Elo and reliability |
| `fields` | Venue details, price/capacity, availability, owner, verification and community/partner source |
| `bookings` | Player/venue/time slot, state, price, hold, cancellation and payment-related metadata |
| `matches` | Match mode, schedule, host/opponent, proposed/confirmed/disputed scores |
| `match_participants` | Participants, team side, guests, waitlist/check-in/no-show state |
| `user_sport_ratings` | Elo and match statistics per user and sport |
| `field_claim_requests` | Requests to claim ownership of community venues |
| `field_reports` | Venue moderation reports |
| `notifications` | Recipient, category/reference, message and read state |
| `friend_requests` | Social relationship requests and their state |
| `conversations` | Ordered pair of users in a direct conversation |
| `chat_messages` | Conversation messages, sender and creation time |

`fields.owner_id` links a field to its owner in `users`. Assign fields using the admin interface after changing the user's role to OWNER. A NULL owner means no owner is assigned. The owner's role alone does not grant ownership of every field.

Field `is_available` is a venue-level flag; time-slot occupancy is determined from booking dates, times, and blocking states. Do not set every field to unavailable merely because it has one booking.

## Upgrading an existing database

Back up the database first. Select the correct database in SSMS before running the scripts: they generally rely on the current database context. Review which changes are missing, and apply the applicable scripts in dependency order:

1. `migrations/20261119_add_notifications.sql`
2. `migrations/20261119_add_user_profile_fields.sql`
3. `migrations/20261119_add_social_features.sql`
4. `migrations/20261120_add_google_auth.sql`
5. `migrations/20261123_real_world_usecases.sql`

These scripts contain existence checks for their intended upgrades; they are not a universal repair tool for arbitrary schema differences. A current full schema or current backup normally already includes these changes. The Development initializer also runs upgrade logic, which requires schema-alteration permissions even if sample seeding is disabled. Production does not run that initializer automatically.

Do not use the full schema as an incremental migration. Keep changes to SQL scripts, models, mappings, and DTO/service expectations consistent.

## Verify the target database

Run this in SSMS to confirm the selected instance, database, and mapped user:

```sql
SELECT @@SERVERNAME AS ServerName,
       DB_NAME() AS DatabaseName,
       USER_NAME() AS DatabaseUser;

SELECT name AS TableName
FROM sys.tables
WHERE schema_id = SCHEMA_ID(N'dbo')
ORDER BY name;

SELECT f.id, f.name, f.owner_id, u.full_name, u.role
FROM dbo.fields AS f
LEFT JOIN dbo.users AS u ON u.id = f.owner_id;
```

Compare the selected instance/database with the API's effective connection configuration. A successful `/api/health` response alone does not confirm the database is correct; also request `/api/fields` and inspect backend errors.

## Data and asset handover

Include any demo assets referenced by the database, such as public images under `Backend/SportHub.API/wwwroot/uploads` and required private verification documents under `App_Data/verification-documents` in the current submission. Package only the intended demonstration data. Source downloads do not include files ignored by Git.

For a restored database, choose whether to enable sample seeding. With `SeedSampleData=true`, the configured demo administrator is synchronized, including password/role/active status; existing fields are not replaced. With `false`, use the accounts provided with the backup.
