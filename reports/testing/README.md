# SportHub — Recorded API Test Results

The files in this directory document a real HTTP API/SQL Server test run performed on **26 November 2026 (UTC+7)**. There were **34 test cases: 33 PASS and 1 FAIL** against the predefined criteria. Editing or translating this documentation does not constitute another test execution.

## Version and scope

- Tested snapshot: `origin/main` commit `288bb7356cfca2b4eb58515e891435d9713a7ea2`.
- Isolated API: `http://127.0.0.1:18081`.
- Isolated database: `SportHub_ReportTest_20261126` on `(localdb)\MSSQLLocalDB` using Windows Authentication.
- Runtime: .NET 10.0.12 running the net8.0 application with its RollForward setting.
- Database engine: SQL Server 2025 Express LocalDB 17.0.4025.3.
- Coverage: API-level functionality/integration and selected authorization checks; no browser E2E, unit-test, Google OAuth, load-test, or comprehensive security results are claimed.

The isolated test database/Windows Authentication setup is intentionally different from the **sa / 123456** configuration used to demonstrate the submitted application. The script's SQL time-fixture step uses LocalDB with Windows Authentication and must not be pointed at the coursework/demo database.

## Deliverables

| File | Contents |
|---|---|
| [TEST_REPORT_EN.md](TEST_REPORT_EN.md) | English report, conclusion, limitations, and all 34 test cases |
| [results_EN.csv](results_EN.csv) | English results table for Excel/report formatting |
| [TEST_REPORT.md](TEST_REPORT.md) | Original Vietnamese report |
| [results.csv](results.csv), [results.json](results.json) | Original expected/actual/status/pass-fail results |
| [http-evidence.json](http-evidence.json) | Ordered real HTTP responses; JWTs redacted; request passwords/Authorization not stored |
| [database-evidence.txt](database-evidence.txt) | SQL verification of final booking, score/Elo, friendship, message and notification data |
| [run-metadata.json](run-metadata.json) | Version, timestamp, database, totals and test entity IDs |
| [Run-ReportTests.ps1](Run-ReportTests.ps1) | PowerShell 7 test driver |

TC04 rejected an incorrect password but returned HTTP 400 instead of the expected 401. The report records this as a response-contract discrepancy, not an authentication bypass. Preserve the historical result when discussing a later fix.

## Reproduce the recorded setup

Requirements: Git access to the tested commit, a compatible .NET SDK/runtime, PowerShell 7, SQL Server LocalDB, and `sqlcmd`. The following source-extraction step is only needed if `.test-runtime/source` has not already been prepared.

From the repository root, prepare an isolated snapshot at the exact tested commit. Use a new directory if the destination already contains a different version:

```powershell
New-Item -ItemType Directory -Path .test-runtime -Force | Out-Null
Set-Content -Path .test-runtime/.gitignore -Value '*'
git archive --format=zip --output=.test-runtime/source.zip 288bb7356cfca2b4eb58515e891435d9713a7ea2
Expand-Archive -LiteralPath .test-runtime/source.zip -DestinationPath .test-runtime/source
```

If using the submission ZIP without Git history, extract a separately retained copy of that exact original source snapshot for historical reproduction. The revised submission documentation does not change the tested application code, but do not assume future code edits are covered by the old results. When testing another commit, update the hard-coded commit metadata in the script.

Start the isolated API in a dedicated PowerShell 7 terminal:

```powershell
$env:ASPNETCORE_ENVIRONMENT = 'Development'
$env:ConnectionStrings__DefaultConnection = 'Server=(localdb)\MSSQLLocalDB;Database=SportHub_ReportTest_20261126;Trusted_Connection=True;TrustServerCertificate=True'
$env:Jwt__Key = [Convert]::ToBase64String([Security.Cryptography.RandomNumberGenerator]::GetBytes(48))
$env:SeedSampleData = 'true'
$env:DemoAdmin__Email = 'report-admin@example.test'
$env:DemoAdmin__Password = '<test-admin-password>'
dotnet run --project .test-runtime/source/Backend/SportHub.API/SportHub.API.csproj --no-launch-profile --urls http://127.0.0.1:18081
```

Wait for the listening message, then run in a second PowerShell 7 terminal at the repository root:

```powershell
./reports/testing/Run-ReportTests.ps1 -AdminPassword '<test-admin-password>' -OutputDirectory './reports/testing/rerun'
```

With seeding enabled, the initializer synchronizes the configured demo admin password even if that administrator already exists. Use the same password in the test driver as in the server's seed configuration. Test player emails and the test field name are unique to each run; old test data is retained.

The rerun directory preserves the original evidence. Running without `-OutputDirectory` overwrites the original result JSON/CSV files. The script does not regenerate the English translations, Markdown report, or separate SQL evidence automatically; those must be reviewed against the new run. Its metadata uses a hard-coded commit identifier and must be changed if a different source version is tested.

PASS/FAIL is recorded in the result files. Exit code 0 alone does not mean that every assertion passed: the script normally aborts only on execution/setup errors. Inspect both test totals and failed rows.

## Test data and time fixture

The script registers two players and an owner candidate through the API. An administrator assigns the OWNER role and creates an approved partner field. The owner logs in again. Booking requests use the current date plus seven days.

A match is created and joined through the API. After verifying rejection of a premature score submission, SQL changes **only that test match's date to yesterday**. All score proposals, confirmations, status changes and Elo updates then use the actual API. This is a prepared-time integration test, not a test of waiting for a real match or a background scheduler deadline.

`ElapsedMs` values describe one sequential local run, including warm-up effects. They are not load-test or production latency claims. Keep `.test-runtime`, local build outputs, and secrets out of the submission; keep test source and sanitized evidence when submitting the testing deliverable.
