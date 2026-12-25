# JomEco

EV charging station map, wallet and driver reports for Johor. Flutter app
with a PHP + MySQL backend in `backend/`.

## Demo

**Video:** [Watch the walkthrough on YouTube](https://youtu.be/N_R7ndI7kfk)

[![JomEco demo video](https://img.youtube.com/vi/N_R7ndI7kfk/hqdefault.jpg)](https://youtu.be/N_R7ndI7kfk)

What the video shows:

1. **Sign up and sign in**: create an account, sign in, change the password or delete the account.
2. **Map**: EV charging stations in Johor, with filters to narrow the list.
3. **Station details**: connectors, status and directions to the station.
4. **Saved stations**: keep the stations you use most.
5. **Driver reports**: mark a station "Charged fine" or "Not working".
6. **Wallet**: top up, balance and transaction history, using sample money only.
7. **Admin tools**: change a station's status when it is reported broken.

To try the app yourself, run it locally (below). It needs Flutter and XAMPP (PHP + MySQL).

## Running it locally

Start these in two PowerShell windows, in this order:

1. **API** (always port 8080): `.\backend\run_api_server.ps1`
2. **App**:
   - Android emulator: `flutter run` (the emulator reaches the API at `10.0.2.2:8080`)
   - Chrome: `.\run_web.ps1` (serves the web app on port 8686)

### On an iPhone or other phone (same Wi-Fi)

1. `.\backend\run_api_server.ps1 -Phone`
2. `.\run_web.ps1 -Phone`, which prints the link to open in Safari, e.g. `http://192.168.0.20:8686`

One-time setup (already done on this PC): run `backend\allow_phone_access.ps1`
in an Administrator PowerShell. It marks your home Wi-Fi as Private and lets
devices on that Wi-Fi reach ports 8080 and 8686. Safari only shares location
with `https` sites, so distances and "nearest charger" stay hidden on the
phone until the app is hosted with HTTPS (see `backend/DEPLOY.md`).

Port 8080 belongs to the API. Never start the Flutter web app with
`--web-port 8080`: the app would get a web page back instead of data and
show "no connection" on sign-in and the station list. `run_api_server.ps1`
now refuses to start and names the program holding 8080 if that happens.

XAMPP MySQL must be running. Backend setup, endpoints and deployment are in
`backend/README.md`, `backend/API.md` and `backend/DEPLOY.md`.
