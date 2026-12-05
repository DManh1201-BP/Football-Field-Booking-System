# SportHub — Software Testing Report

This English report presents the results of the test run completed on 26 November 2026. It is a translation and presentation of the existing evidence, not a new test execution. Descriptions of Vietnamese error messages are translated into English; original responses remain unchanged in `http-evidence.json`.

## 1. Test objectives and scope

The objective was to verify the principal SportHub workflows through its HTTP API and confirm that the resulting data was persisted correctly in SQL Server. Testing covered account registration and login, field search, booking creation and cancellation, overlapping-booking rejection, owner and administrator booking decisions, match creation and participation, result confirmation, Elo updates, friendships, messaging, and notifications.

The executed tests were API-level functional and integration tests, with selected authentication and authorization checks. They used the running application and a real SQL Server database, rather than mocked API responses. This run did not include unit tests, browser-based end-to-end tests, or load tests.

## 2. Test environment

| Item | Configuration |
|---|---|
| Test date | 26 November 2026, UTC+7 |
| Tested version | `origin/main`, commit `288bb7356cfca2b4eb58515e891435d9713a7ea2` |
| Feature baseline | Includes the merged `feat/real-world-usecases` changes |
| Execution environment | Windows; PowerShell 7 test driver |
| Application runtime | .NET 10.0.12; application targets net8.0 with the project's RollForward setting |
| Database engine | SQL Server 2025 Express LocalDB, version 17.0.4025.3 |
| Isolated database | `SportHub_ReportTest_20261126` |
| Test API | `http://127.0.0.1:18081` |
| Test roles | Two players, one owner, and a seeded administrator |
| Evidence | HTTP responses, structured test results, and post-test SQL queries |

An isolated source snapshot and database were used. Existing demo data and uncommitted source changes in the working checkout were not used for the test run. The application was built and started successfully without modifying its source to make the tests pass.

## 3. Test method and data preparation

The script submitted real HTTP requests, checked response status codes and relevant response fields, and used subsequent API reads to verify persisted booking, message, notification, and leaderboard data. Additional SQL queries checked the final database state.

Players and the owner candidate were registered through the API. The administrator assigned the OWNER role, and the owner logged in again. The administrator then created an approved partner field assigned to that owner. Booking requests used a future date and a price of VND 200,000 per hour.

For this run, Player A had ID 2, Player B ID 3, the owner ID 4, the field ID 15, and the match ID 1. Booking requests were made for 3 December 2026.

**Time-dependent test preparation:** the match was created and joined through the API with a valid future date. After verifying that score submission before the match was rejected, SQL was used to move only that test match's date to the previous day. Scores, confirmation status, and Elo ratings were then updated through the actual API. No score or rating was directly changed in SQL. This procedure tests the result-confirmation workflow using prepared historical data; it does not demonstrate elapsed real-time scheduling or background-job behavior.

## 4. Results summary

| Metric | Result |
|---|---:|
| Executed test cases | 34 |
| Passed | 33 |
| Failed against the predefined test criteria | 1 |
| Pass rate | 97.06% |
| HTTP requests, including setup and verification | 41 |
| HTTP 5xx responses in the captured requests | 0 |

The requested positive workflows passed under the tested conditions. Selected negative cases also passed, including rejection of overlapping bookings, unauthorized administrative access, cancellation of another player's booking, self-confirmation of match results, and messaging before friendship acceptance.

A rejected request can correctly receive a PASS result when rejection is the expected outcome. The pass rate describes these 34 executed cases; it is not a code-coverage percentage or a measure of overall production readiness.

## 5. Finding: invalid-credentials status code

| Item | Observation |
|---|---|
| Test case | TC04 — Reject incorrect password |
| Request | `POST /api/auth/login` with an existing email and an incorrect password |
| Expected by the test suite | HTTP 401; no JWT issued |
| Actual | HTTP 400; `Invalid email or password`; no JWT issued |
| Classification | API response-contract discrepancy |
| Assessed severity | Low; the application still rejects invalid credentials |
| Status in this run | FAIL against the predefined criterion; not corrected during this test run |

Source inspection explains the response: `AuthService.LoginAsync` throws an `ArgumentException`, which `ApiExceptionMiddleware` maps to HTTP 400. This observation does not show an authentication bypass.

The team should agree on and document the login error contract. If HTTP 401 is the intended contract, introduce specific handling for invalid credentials without changing all validation exceptions to 401. If HTTP 400 is deliberately retained, document that decision and revise the test specification explicitly. The recorded result of this run should not be silently changed to PASS.

## 6. Database verification

| Data checked | Observed final state |
|---|---|
| Booking 1 | CANCELLED after cancellation by its player |
| Booking 2 | CONFIRMED after administrator approval; reused the released slot |
| Booking 3 | CANCELLED with reason `Report: field maintenance` |
| Overlapping request | No additional booking was created for the test field |
| Match 1 | COMPLETED; score status CONFIRMED; final score 3–1 |
| Player A, FOOTBALL | Elo 1016; one match played and one win |
| Player B, FOOTBALL | Elo 984; one match played and one loss |
| Repeated score confirmation | Rejected; subsequent SQL verification still showed one rated match per player |
| Friend request 1 | ACCEPTED, from user 2 to user 3 |
| Message 1 | Correct sender and content persisted; recipient retrieved it through the API |
| Notification 10 | CHAT_MESSAGE for user 3; `is_read = 1` |

## 7. Limitations and follow-up testing

The results support the tested API workflows only. They do not establish that the entire application is defect-free or that all role combinations are secure.

The following areas were not evaluated in this run:

- Google OAuth with a real Google account.
- Browser interactions, responsive layouts, accessibility, and usability.
- Image and document uploads, and every role/resource-ownership combination.
- Concurrent requests competing for the same booking slot and high-load behavior.
- Background booking expiry, automatic score confirmation, and other scheduled behavior over real elapsed time.
- Migration from an existing database; the test database was newly initialized.
- Comprehensive security testing.

The `ElapsedMs` values in the results describe individual requests from one sequential local run, including warm-up effects. They must not be reported as load-test results, production latency guarantees, or SLA compliance.

## 8. Conclusion — ready to include in the group report

> A total of 34 API-level test cases were executed against SportHub commit 288bb73 using an isolated SQL Server database. Of these, 33 passed and one failed, giving a pass rate of 97.06%. The tested workflows for registration, valid login, field search, booking management, overlap rejection, match participation, result confirmation, Elo updates, friendships, messaging, and notifications behaved as expected. The failed case concerned an HTTP response-contract discrepancy: an incorrect password produced HTTP 400 instead of the expected HTTP 401, while authentication was still correctly rejected. Elo testing used a prepared historical match date, with score confirmation and rating updates performed through the actual API. Further browser-based, concurrency, performance, and security testing is required before making broader claims about system quality.

## Appendix A. Detailed test results

The HTTP column records the actual status received. Translated messages below are explanatory descriptions, not replacements for the original response evidence.

| ID | Test case | Expected result | Actual result | HTTP status | Result |
|---|---|---|---|---|---|
| TC01 | Register account | 201; CUSTOMER account created with JWT | userId=2; role=CUSTOMER; JWT present=True | 201 | PASS |
| TC02 | Login | 200; JWT authenticates GET /auth/me | JWT present=True; userId=2 | 200 | PASS |
| TC03 | Use issued JWT | 200; authenticated profile is Player A | id=2; role=CUSTOMER | 200 | PASS |
| TC04 | Reject incorrect password | 401; no JWT | Invalid email or password | 400 | FAIL |
| TC05 | Reject duplicate email | 400 or 409; no second account | Email is already registered | 400 | PASS |
| TC06 | Require authentication | 401 without JWT | Anonymous request to own bookings | 401 | PASS |
| TC07 | Deny player admin access | 403 | Player requested admin user list | 403 | PASS |
| TC08 | Search fields | 200; search returns the matching test field | Returned ids=15; expected fieldId=15 | 200 | PASS |
| TC09 | Create booking | 201; PENDING; total price 200000 | bookingId=1; status=PENDING; totalPrice=200000 | 201 | PASS |
| TC10 | Reject overlapping booking | 400; overlapping request rejected | Selected time slot is already booked | 400 | PASS |
| TC11 | Deny cancelling another player booking | 403; booking remains PENDING | You are not allowed to cancel this booking | 403 | PASS |
| TC12 | Owner confirms booking | 200; CONFIRMED | bookingId=1; status=CONFIRMED | 200 | PASS |
| TC13 | Cancel booking | 200; CANCELLED | bookingId=1; status=CANCELLED | 200 | PASS |
| TC14 | Reuse cancelled time slot | 201; PENDING on released slot | replacementId=2; status=PENDING | 201 | PASS |
| TC15 | Admin confirms booking | 200; CONFIRMED | id=2; status=CONFIRMED | 200 | PASS |
| TC16 | Admin rejects booking | 200; CANCELLED; reason saved | id=3; status=CANCELLED; reason=Report: field maintenance | 200 | PASS |
| TC17 | Booking persistence and isolation | 200; rejected booking remains CANCELLED; no Player B booking | Own ids=3,1; rejected state=CANCELLED | 200 | PASS |
| TC18 | Create match | 201; OPEN ranked match with host participant | id=1; status=OPEN; ranked=True | 201 | PASS |
| TC19 | Join match | 200; MATCHED; Player B joins | status=MATCHED; participants=2,3 | 200 | PASS |
| TC20 | Reject score before match starts | 400 | Score submission was rejected because the match had not started. | 400 | PASS |
| TC21 | Propose match result | 200; PENDING_CONFIRMATION with score 3-1 | scoreStatus=PENDING_CONFIRMATION; proposed=3-1 | 200 | PASS |
| TC22 | Reject self-confirming result | 400; submitter cannot confirm own score | The score submitter cannot confirm their own result; confirmation by the opponent is required. | 400 | PASS |
| TC23 | Opponent confirms result | 200; COMPLETED; confirmed score 3-1 | status=COMPLETED; scoreStatus=CONFIRMED; score=3-1 | 200 | PASS |
| TC24 | Update sport Elo | 200; equal initial 1000 becomes 1016 / 984; 1 match each | A Elo=1016, matches=1; B Elo=984, matches=1 | 200 | PASS |
| TC25 | Reject duplicate score confirmation | 400; no second finalization | The match has no score awaiting confirmation; the repeated confirmation was rejected. | 400 | PASS |
| TC26 | Deny chat before friendship | 403 | The users must accept a friend request before they can chat. | 403 | PASS |
| TC27 | Send friend request | 200; PENDING request created | requestId=1; status=PENDING | 200 | PASS |
| TC28 | Deny unrelated friend acceptance | 403 | The unrelated user was not allowed to respond to this friend request. | 403 | PASS |
| TC29 | Accept friend request | 204 | Recipient accepts request | 204 | PASS |
| TC30 | Send message | 200; message id and original content | messageId=1; sender=2; content=Report 1795673729276: need one more player at 18:00 | 200 | PASS |
| TC31 | Read persisted message as recipient | 200; same message id/content | Message ids=1 | 200 | PASS |
| TC32 | View notifications | 200; BOOKING, FRIEND_REQUEST and CHAT_MESSAGE notifications present | Count=5; categories=CHAT_MESSAGE,FRIEND_REQUEST,MATCH,MATCH,BOOKING | 200 | PASS |
| TC33 | Mark notification read | 204 | notificationId=10 | 204 | PASS |
| TC34 | Persist read notification state | 200; isRead=true | isRead=True | 200 | PASS |

## Appendix B. Evidence and reproducibility

- `results_EN.csv`: English results table suitable for Excel and report formatting.
- `results.csv` and `results.json`: original recorded test results.
- `http-evidence.json`: ordered HTTP responses; JWTs are redacted and request passwords are not recorded.
- `database-evidence.txt`: post-test SQL verification.
- `run-metadata.json`: execution timestamp, version, database, and test entity identifiers.
- `Run-ReportTests.ps1`: test script.
- `README.md`: existing environment setup and rerun instructions.

Keep evidence files with the submission or in the project repository as appropriate. Do not include passwords, JWTs, OAuth client secrets, or private account data in screenshots or report appendices.
