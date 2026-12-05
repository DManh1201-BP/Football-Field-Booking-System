# SportHub — Quickstart for the Submitted Project

Run commands below in **PowerShell from the extracted project root**, the folder containing `Backend`, `Frontend`, and `Database`. Keep the backend and frontend servers running in separate terminals.

## 1. Prerequisites

- Windows and .NET 8 SDK for the `net8.0` project. The project also has `RollForward=LatestMajor`; the recorded test run used .NET 10.0.12.
- A SQL Server Developer or Express instance and SQL Server Management Studio (SSMS).
- SQL Server Authentication enabled for the coursework login **sa / 123456**.
- VS Code with Live Server, or Python if using the alternative static-server command below.
- Internet access for the initial NuGet restore and frontend resources loaded from external hosts.

Git, Node.js, npm, and Python are not required to run the extracted frontend with Live Server.

## 2. Prepare SQL Server and the database

In SSMS, connect to the intended SQL Server instance with an administrator account. Enable **Server Properties > Security > SQL Server and Windows Authentication mode**, restart that SQL Server service, and ensure the `sa` login is enabled with the coursework password `123456`.

Choose one database preparation route:

- **With the submitted backup:** restore the `.bak` as `SportHubDb`. Do not run the full `Database/schema.sql` over the restored tables.
- **Fresh demonstration:** run `Database/schema.sql` once against an empty/new `SportHubDb`, or let the Development initializer create a new database when the configured login has permission. The SQL schema itself does not insert demo users or fields; application seeding is a separate step.

The machine previously used SQL Server 2025 LocalDB. A backup created there requires a SQL Server engine version that can restore it; SQL Server 2022/2019 cannot restore a 2025 backup. If the recipient uses an older engine, prepare a schema-and-data export compatible with that engine instead. See [Database/README.md](Database/README.md).

## 3. Set the database connection explicitly

Use this in the same terminal that will run the API:

```powershell
$env:ConnectionStrings__DefaultConnection = 'Server=localhost;Database=SportHubDb;User Id=sa;Password=123456;MultipleActiveResultSets=True;TrustServerCertificate=True'
```

If SSMS connects to `localhost\SQLEXPRESS`, use this value instead (PowerShell strings use a single backslash):

```powershell
$env:ConnectionStrings__DefaultConnection = 'Server=localhost\SQLEXPRESS;Database=SportHubDb;User Id=sa;Password=123456;MultipleActiveResultSets=True;TrustServerCertificate=True'
```

The environment variable intentionally overrides the JSON files and Development User Secrets. **The checked-in `appsettings.Development.json` selects LocalDB**, so changing only `appsettings.json` does not guarantee that a Development run uses `sa`. Existing User Secrets can also override JSON settings.

For a persistent file-based setup, update `ConnectionStrings:DefaultConnection` in both `appsettings.json` and `appsettings.Development.json`, and remove or update any conflicting User Secret/environment override. JSON requires two backslashes for a named instance:

```json
"ConnectionStrings": {
  "DefaultConnection": "Server=localhost\\SQLEXPRESS;Database=SportHubDb;User Id=sa;Password=123456;MultipleActiveResultSets=True;TrustServerCertificate=True"
}
```

Use the actual instance name visible in SSMS. Do not combine this SQL login with `Trusted_Connection=True`. `AllowedHosts` is unrelated to database credentials.

## 4. Configure JWT and demo seeding

Set a stable local JWT key once, from the project root:

```powershell
$jwtDemoBytes = New-Object byte[] 48
$jwtDemoRng = [Security.Cryptography.RandomNumberGenerator]::Create()
$jwtDemoRng.GetBytes($jwtDemoBytes)
$jwtDemoRng.Dispose()
$jwtDemoKey = [Convert]::ToBase64String($jwtDemoBytes)
dotnet user-secrets set 'Jwt:Key' "$jwtDemoKey" --project Backend/SportHub.API/SportHub.API.csproj
```

Do not rerun this command at every startup: changing the key invalidates existing tokens. A configured key shorter than 32 UTF-8 bytes causes Development to generate a temporary key, which also invalidates tokens on restart. Outside Development, a missing/short key prevents startup.

For a fresh demo with the default application administrator, explicitly set:

```powershell
$env:SeedSampleData = 'true'
$env:DemoAdmin__Email = 'admin@sporthub.com'
$env:DemoAdmin__Password = 'Admin@123'
```

With seeding enabled, the initializer creates or synchronizes this administrator's password, ADMIN role, and active status. It adds sample fields only if there are no fields. To preserve the accounts from a restored backup, use `$env:SeedSampleData = 'false'` and sign in with the application credentials supplied with that backup. Disabling seed data does not disable Development schema initialization/upgrades.

**SQL login:** `sa / 123456`. **Website demo login:** `admin@sporthub.com / Admin@123`. These are separate credentials.

## 5. Start the backend

```powershell
dotnet restore Backend/SportHub.API/SportHub.API.csproj
dotnet run --project Backend/SportHub.API/SportHub.API.csproj --launch-profile http
```

Wait for `Now listening on: http://localhost:8081`. Open:

- http://localhost:8081/swagger
- http://localhost:8081/api/health
- http://localhost:8081/api/fields

`/api/health` reports that the API process is responding; it does not perform a database query. A successful field-list request also checks the data-access path.

## 6. Start the frontend

**Without Python:** open the extracted project root in VS Code, then right-click `Frontend/index.html` and select **Open with Live Server**. Use port 5500. With the repository root served, the URL is:

```text
http://127.0.0.1:5500/Frontend/index.html
```

**Alternative, if Python is installed:** in a second terminal at the project root:

```powershell
python -m http.server 5500 --bind 127.0.0.1
```

Open the same URL above. The backend does not serve `Frontend/index.html` at port 8081. Do not open the HTML using `file://`.

## 7. Demonstrate the main workflow

1. Sign in as the seeded administrator, or an administrator from the restored backup.
2. Register player and owner-candidate accounts using the website.
3. As admin, change the owner candidate's role to OWNER and assign fields to that account. The owner must sign in again.
4. As player, find an available approved partner field and submit a future booking.
5. As owner/admin, confirm or reject it. Check the player's booking list and notifications.
6. Create/join a match, or send and accept a friend request before testing direct messages.

Google sign-in is optional for this workflow. See the [backend guide](Backend/SportHub.API/README.md) for its configuration.

## Troubleshooting

| Symptom | What to check |
|---|---|
| SQL login failed (18456) | Correct instance, Mixed Mode, enabled `sa`, password `123456`, and effective connection string |
| API still connects to LocalDB | Development JSON or User Secrets override; set the connection environment variable in the terminal launching the API |
| Missing table/column | Correct database and versioned upgrade scripts; do not rerun full schema over existing tables |
| `ERR_CONNECTION_REFUSED` | The server for that exact port is stopped or failed to start; inspect its terminal |
| Frontend `404 Not Found` | If serving project root, use `/Frontend/index.html`; if serving only `Frontend`, use `/index.html` |
| CORS error | Frontend origin must match `Cors:AllowedOrigins`, including hostname and port; restart API after changes |
| HTTP 401 after restart/role change | Sign in again; check JWT key stability and the user's current role/active status |
| Owner sees no fields | Assign `fields.owner_id` through the admin field editor; role assignment alone is insufficient |
| Google login unavailable | Configure a valid Google Web Client ID and the frontend origins; normal email/password login remains available |
