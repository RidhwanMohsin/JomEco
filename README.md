# JomEco

EV charging station map, wallet and driver reports for Johor. Flutter app
with a PHP + MySQL backend in `backend/`.

## Running it locally

Start these in two PowerShell windows, in this order:

1. **API** (always port 8080): `.\backend\run_api_server.ps1`
2. **App**:
   - Android emulator: `flutter run` (the emulator reaches the API at `10.0.2.2:8080`)
   - Chrome: `.\run_web.ps1` (serves the web app on port 8686)

Port 8080 belongs to the API. Never start the Flutter web app with
`--web-port 8080`: the app would get a web page back instead of data and
show "no connection" on sign-in and the station list. `run_api_server.ps1`
now refuses to start and names the program holding 8080 if that happens.

XAMPP MySQL must be running. Backend setup, endpoints and deployment are in
`backend/README.md`, `backend/API.md` and `backend/DEPLOY.md`.
