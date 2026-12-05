# SportHub Frontend

The frontend is plain HTML, CSS, and JavaScript. It calls the ASP.NET Core API with JSON and bearer tokens. There is no frontend build or npm install step required for the submitted application.

## Pages

| Page | Purpose |
|---|---|
| `index.html` | Field discovery, authentication, booking entry, community venue suggestions/claims |
| `my-bookings.html` | Player profile sidebar, activity grid, bookings, rescheduling/cancellation and notifications |
| `admin.html` | Shared management page for ADMIN and OWNER; visible sections depend on the role |
| `matches.html` | Matches, participants, scoring workflows, and leaderboard |
| `profile.html?id=USER_ID` | View another supported user's profile and initiate social interaction |
| `community.html` | Friend requests, friends, and direct conversations |
| `notifications.html` | Notification inbox; administrator announcements and user feedback controls |

`js/config.js` resolves the API URL. `js/shared.js` contains shared UI/auth utilities. Other scripts handle their corresponding pages; `home-ui.js` handles additional home-page interactions. CSS files are under `css/` and are loaded through the page stylesheet setup.

## Run locally

First follow [QUICKSTART.md](../QUICKSTART.md) to configure and start the backend on port 8081. Then choose one frontend server:

### VS Code Live Server (no Python required)

Open the project root in VS Code. Right-click `Frontend/index.html` and choose **Open with Live Server**. Use port 5500 and open:

```text
http://127.0.0.1:5500/Frontend/index.html
```

### Python alternative

From the project root:

```powershell
python -m http.server 5500 --bind 127.0.0.1
```

Open the same URL above. If instead you use `--directory Frontend`, the server root changes and the correct address becomes `http://127.0.0.1:5500/index.html`, without `/Frontend`.

Keep the server running. Opening the file directly with `file://`, or using a stopped server, is not the supported demo setup.

## API configuration

`getSportHubApiBaseUrl()` in `js/config.js` checks these sources in order:

1. `apiBaseUrl` from the page's JSON script element with ID `sporthub-config`.
2. `localStorage.sporthubApiBaseUrl` if the page does not provide a value.
3. Default `http://localhost:8081/api`.

Example page configuration:

```html
<script id="sporthub-config" type="application/json">{"apiBaseUrl":"http://localhost:8081/api"}</script>
```

When changing the API port/host, update the configuration consistently across pages. A localStorage override will not override a value already embedded in a page. The setting is not `window.SPORTHUB_CONFIG`.

The API's `Cors:AllowedOrigins` must include the exact frontend origin, such as `http://127.0.0.1:5500`; it should not include a page path. `localhost` and `127.0.0.1` are different origins and browser-storage contexts. Use one consistently while demonstrating a logged-in session.

## Role and profile behavior

Players use the CUSTOMER role. Owners and administrators use `admin.html`, with different management scopes. A registered account must be promoted and assigned fields before it can demonstrate owner management. Sign in again after promotion.

Dashboard sidebars provide profile editing. The profile update request supports full name, address, and bio; avatars use a separate upload endpoint. Email and phone are not editable through that profile API.

Supported social pairs are player-player, player-owner, and admin-owner (in either direction). Accept a friend request before sending direct messages. Other role-pair combinations are not automatically supported by the social service. Frontend visibility never replaces backend permission checks.

## External resources and troubleshooting

Pages load some fonts, icons, images, and optionally Google sign-in resources from external hosts. An offline machine may show missing external assets even when the local API works.

| Symptom | Check |
|---|---|
| Page not found | Static-server root and URL path |
| API fetch fails | API running on 8081, page configuration, and CORS origin |
| Admin page returns 401 | Expired/old JWT, changed signing key, changed role, or inactive user; sign in again |
| Profile returns 404 | Correct user ID and running API version |
| Chat denied | Supported role pair and accepted friendship |
| Old month labels or layout after an update | Reload without cache and check that the browser serves the intended source folder |

The previous API test run did not establish browser E2E coverage, responsive-layout correctness, or WCAG compliance. These require separate UI/accessibility checks.
