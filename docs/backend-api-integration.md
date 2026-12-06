# Fe Sekty Mobile API integration

The Flutter application uses the existing ABP/OpenIddict backend. The backend owns authentication, authorization, validation, persistence, trip state, seat availability, and emergency records. Flutter should not write directly to SQL Server. Sign-up is handled by the phone-aware web-auth controller at `/api/v1/auth/register`; this is the shared account-registration contract for mobile and Dashboard and returns the full name, e-mail and phone in its response.

## Base addresses

- Android emulator: `http://10.0.2.2:5000`
- iOS simulator: `http://localhost:5000`
- Real phone: use the development computer's LAN IP and open TCP port 5000 on the development firewall.
- Override with `--dart-define=API_BASE_URL=http://<host-ip>:5000`.

Production must use HTTPS. Do not deploy the development HTTP URL.

## Authentication already present

`AuthService.instance` handles:
- `GET /api/mobile/v1/system/ping`
- `POST /api/v1/auth/register` (mobile sign-up; includes phone number)
- `POST /connect/token` with `grant_type=password`
- `POST /connect/token` with `grant_type=refresh_token`
- `GET /api/mobile/v1/profile/me`

Access and refresh tokens are stored in `flutter_secure_storage`. The public OpenIddict client is `FeSekty_Mobile`; it has no client secret. Do not add a client secret to Flutter.

## New business API service

Use `TripService.instance` from `lib/services/trip_service.dart`. It attaches the stored bearer access token, refreshes once after a 401 using the existing `AuthService`, and throws `TripApiException` with an error code, message and HTTP status.

### Student profile
- `GET /api/mobile/v1/profile/details`
- `PUT /api/mobile/v1/profile/details` — `university`, `studentId`
- `POST /api/mobile/v1/profile/photo` — multipart field `file`, maximum 2 MB

Changing university or student ID resets the server-side verification status to Pending. An administrator must verify the student's identity before the student can request a driver role or book a ride.

### Driver application
- `POST /api/mobile/v1/driver-applications` — license, vehicle make/model, plate and seats
- `GET /api/mobile/v1/driver-applications/mine`

Applications are persisted and appear in the Dashboard's Driver Applications page. The backend checks that student identity has been verified.

### Trips and location
- `GET /api/mobile/v1/trips` — filters: `q`, `date`, `seats`, `page`, `pageSize`
- `GET /api/mobile/v1/trips/{id}`
- `POST /api/mobile/v1/trips`
- `GET /api/mobile/v1/trips/mine`
- `POST /api/mobile/v1/trips/{id}/start`
- `POST /api/mobile/v1/trips/{id}/location`
- `POST /api/mobile/v1/trips/{id}/complete`
- `POST /api/mobile/v1/trips/{id}/cancel`

Only approved active drivers with an approved active vehicle can publish trips. Departure time must be in the future; trip seats cannot exceed the vehicle capacity.

### Bookings
- `POST /api/mobile/v1/bookings`
- `GET /api/mobile/v1/bookings/mine`
- `GET /api/mobile/v1/trips/{tripId}/requests` — driver only
- `POST /api/mobile/v1/bookings/{id}/respond` — decision `accept` or `reject`
- `POST /api/mobile/v1/bookings/{id}/cancel`

A student must be verified before booking. Seat reservation is done atomically in SQL Server: the server decrements available seats only if enough seats remain. An active-booking unique index prevents duplicate active bookings for the same rider and trip. Rejection/cancellation restores the reserved seat count.

### Notifications, support and emergency
- `GET /api/mobile/v1/notifications`
- `POST /api/mobile/v1/notifications/{id}/read`
- `POST /api/mobile/v1/complaints`
- `POST /api/mobile/v1/reviews` — include `targetUserId` when a driver reviews a particular completed passenger; passenger reviews target the trip's driver.
- `POST /api/mobile/v1/emergency`

Emergency requests require valid latitude/longitude. When a trip ID is supplied, the caller must be the trip driver or one of its riders. The alert is stored and administrator notifications are created.

## Suggested screen integration order

1. After login, call `getMyProfile()`. If university/student ID are missing, show the student-profile completion screen.
2. If the verification status is Pending, show the pending verification state and do not show booking/driver-application submission actions as available.
3. When Verified, allow trip search and booking.
4. Show the driver application form to verified students. Poll/read `getMyDriverApplication()` to display Pending/Approved/Rejected.
5. Once the Driver role is granted and the vehicle is approved, show trip publishing and driver request management.
6. During an active trip, the driver app can call `updateTripLocation()` periodically while the trip is Open or In Progress. Do not run continuous background location collection without user consent and the relevant platform permissions.
7. Show notifications and emergency controls from the matching service methods.

## Required development setup

Start the backend from the solution's `src/FeSekty.Web` directory in Development mode listening on `0.0.0.0:5000` so the Android emulator can reach the host. Keep the server's internal token endpoint URL configured as `http://localhost:5000`. Start SQL Server LocalDB/SQL Server and run `FeSekty.DbMigrator` against the selected development database to apply EF Core migrations. Then run Flutter with its normal launch command or the Android emulator API override above.

Do not point DbMigrator at the only production database copy before taking and verifying a backup.

## Test checklist for the final integration run

- Create a new account and confirm it appears in ABP Identity tables.
- Complete student profile and confirm one `AppStudentProfiles` row exists for the user.
- Verify the student in Dashboard; profile status should change to Verified.
- Submit a driver application and confirm it appears in Dashboard.
- Approve it; confirm the Driver role and Vehicle row are created.
- Publish a trip; search it from another verified student account.
- Book the last available seat from two separate sessions concurrently; only one request should succeed.
- Reject/cancel a booking and confirm AvailableSeats is restored exactly once.
- Update driver location and verify the trip detail returns the latest location.
- Complete a trip, submit a review, and verify Dashboard metrics.
- Create an emergency alert and verify it appears in Dashboard and administrator notifications.
- Login with an incorrect password and confirm the UI shows the backend's invalid-credentials response.
- Expire an access token and confirm one refresh/retry succeeds; invalidate the refresh token and confirm the app returns to login.

These are test instructions, not claims that the test run has already happened.


## Sign-up request used by Flutter

The registration screen calls `POST /api/v1/auth/register` with:

```json
{
  "fullName": "First Last",
  "email": "student@example.com",
  "phone": "01012345678",
  "password": "StrongPass1"
}
```

The backend normalizes and persists the phone number on the ABP Identity user. Password policy is at least 8 characters with one uppercase letter and one digit. After a successful registration the Flutter app signs in using the same e-mail and password through OpenIddict.
