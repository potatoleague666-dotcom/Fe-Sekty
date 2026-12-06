# Fe Sekty — Flutter Mobile App

Fe Sekty is a university student carpooling app. This Flutter client uses the ASP.NET Core / ABP backend for authentication, student verification, trips, ride requests, notifications and safety events.

## Development setup

Requirements: Flutter SDK compatible with the Dart SDK constraint in `pubspec.yaml`, Android Studio / Android Emulator or iOS Simulator, the Fe Sekty backend running in Development mode on port `5000`, and SQL Server LocalDB or SQL Server with the Fe Sekty database migrated.

```bash
flutter pub get
flutter run
```

### Emulator addresses

The app defaults to Android Emulator `http://10.0.2.2:5000` and iOS Simulator `http://localhost:5000`.

For a physical phone, use the development computer's LAN IP and start the backend listening on `0.0.0.0:5000`. Override the API address with:

```bash
flutter run --dart-define=API_BASE_URL=http://192.168.1.20:5000
```

Replace the sample IP with the development computer's LAN IP. Development HTTP must never be used in production; production must use HTTPS.

## Authentication

`AuthService.instance` handles:
- Phone-aware registration through `POST /api/v1/auth/register`
- OpenIddict login at `POST /connect/token`
- Refresh-token rotation at `POST /connect/token`
- Current-user lookup at `GET /api/mobile/v1/profile/me`
- Password recovery: check e-mail, send code, verify a 4-digit code, and reset password

Access and refresh tokens are stored in `flutter_secure_storage`. The mobile OpenIddict client is public and has no client secret; never embed a client secret in Flutter.

## Business APIs

Use `TripService.instance` from `lib/services/trip_service.dart` for the authenticated business API. It reuses secure access/refresh tokens and attempts one refresh/retry after an expired access token.

The service includes student profile details and photo, driver applications, trip search/publishing/lifecycle, bookings and driver responses, driver location updates, notifications, complaints, reviews, and emergency alerts.

The backend remains the source of truth. The Flutter client must not connect directly to SQL Server.

See [docs/backend-api-integration.md](docs/backend-api-integration.md) for the API routes, request fields, recommended screen flow and final integration checklist.

## Final integration checklist

- [ ] Create 3 different student accounts and confirm users and phone numbers are in ABP Identity tables.
- [ ] Confirm each registration signs in and loads the profile.
- [ ] Try duplicate e-mail and duplicate phone.
- [ ] Try an invalid password and confirm the backend error is shown.
- [ ] Complete the student profile; booking and driver application must be blocked while verification is Pending.
- [ ] Verify the student from the Dashboard.
- [ ] Submit and approve a driver application.
- [ ] Publish a trip and book from another account.
- [ ] Race two booking requests for the final seat; only one must succeed.
- [ ] Verify rejection/cancellation restores available seats once.
- [ ] Test location update, complaint, review and emergency alert.
- [ ] Complete password recovery using the 4-digit code.
- [ ] Test access-token refresh and invalid refresh-token logout.

These are final manual tests to run against the configured development environment; they are not claimed as already executed.
