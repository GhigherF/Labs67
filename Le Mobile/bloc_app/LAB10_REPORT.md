# Lab #10 BLoC Flutter Project — Completion Report

## Project
- **Name:** bloc_app
- **Path:** `C:\LABS67\labs67\Le Mobile\bloc_app`
- **Flutter:** 3.47.2, Dart 3.13.2
- **Target:** Android (debug APK)

---

## Summary of Work

### 1. Consolidated UI into single `lib/main.dart`
All models, services, Hive storage logic, BLoCs (events + states + blocs), widgets, screens, `MyApp`, and `main()` were moved into a single `lib/main.dart` file (4,174 lines). The original separate directories (`lib/bloc/`, `lib/models/`, `lib/screens/`, `lib/services/`, `lib/widgets/`) were deleted. `main.dart` is now the sole source file under `lib/`.

### 2. MultiBlocProvider in `main.dart` (`main.dart:4158`)
Four BLoCs are provided at the root:
- `AuthBloc` (initialized with `AuthInitialize`)
- `HotelBloc` (initialized with `HotelLoad`)
- `BookingBloc`
- `FavoriteBloc`

### 3. BlocBuilder usage (>= 2 places)
`BlocBuilder` is used in 8+ places:
- `UserSwitcher` — `BlocBuilder<AuthBloc, AuthState>`
- `FavoriteCountBadge` — `BlocBuilder<FavoriteBloc, FavoriteState>`
- `Carousel` — `BlocBuilder<HotelBloc, HotelState>`
- `FavoritesPage` — `BlocBuilder<AuthBloc, AuthState>` + `BlocBuilder<FavoriteBloc, FavoriteState>`
- `AdminPage` — `BlocBuilder<HotelBloc, HotelState>`
- `UsersPage` — `BlocBuilder<AuthBloc, AuthState>`
- `BookingsPage` — `BlocBuilder<BookingBloc, BookingState>`
- `Page1` appBar admin button — `BlocBuilder<AuthBloc, AuthState>`

### 4. BlocListener for side effects
- `BookingPage` — `BlocListener<BookingBloc, BookingState>` shows `SnackBar` on `BookingError`
- `FavoritesPage` — `BlocListener<FavoriteBloc, FavoriteState>` shows `SnackBar` on `FavoriteError`
- `AdminPage` — `BlocListener<HotelBloc, HotelState>` shows `SnackBar` on `HotelError`
- `UsersPage` — `BlocListener<AuthBloc, AuthState>` shows `SnackBar` on `AuthError`
- `UserFormPage` — `BlocListener<AuthBloc, AuthState>` shows `SnackBar` on `AuthError`
- `HotelFormPage` — `BlocListener<HotelBloc, HotelState>` shows `SnackBar` on `HotelError`

### 5. `context.read<Bloc>()` for dispatching events
Used throughout for adding events (`AuthSwitchUser`, `FavoriteLoad`, `FavoriteToggle`, `HotelAdd`, `HotelUpdate`, `HotelDelete`, `BookingAdd`, `BookingCancel`, `BookingDelete`).

### 6. Async loading/success/error states
All four BLoCs implement `Loading` → `Loaded` / `Error` state transitions in their `on<Event>` handlers.

### 7. Fixed favorite refresh on user switch
`UserSwitcher.onChanged` now dispatches `FavoriteLoad(userId)` to `FavoriteBloc` immediately after `AuthSwitchUser`, so the favorites list and badge refresh when the user changes. The `await` was removed because `Bloc.add()` returns `void`; the `BlocBuilder` reactors pick up the state change automatically.

### 8. Asset images
Placeholder assets created in `assets/`:
- `assets/search.png`
- `assets/hans-hotel.jpg`
- `assets/tropics.jpg`
- `assets/beach.jpg`

`pubspec.yaml` declares `assets: - assets/` which covers all files in that directory. All `Image.asset(...)` calls include `errorBuilder` fallbacks showing a grey placeholder with a hotel icon.

### 9. Layout overflow prevention
- `Page1` body uses `SingleChildScrollView` so all content scrolls on small screens.
- `Page2` uses `SingleChildScrollView` with `padding: EdgeInsets.only(bottom: 180)` plus `Align.bottomCenter` for the persistent booking bar, preventing overlap.
- All image widgets use `BoxFit.cover` with bounded heights/widths.

---

## Verification Results

| Check | Result |
|-------|--------|
| `flutter analyze lib/` | **0 issues found** (clean) |
| `flutter build apk --debug` | **Success** — `app-debug.apk` built (~209 MB) |
| `flutter pub get` | **Success** — all dependencies resolved |
| Asset files present | **4/4** (`search.png`, `hans-hotel.jpg`, `tropics.jpg`, `beach.jpg`) |

---

## Remaining Notes
- `flutter analyze` shows 0 errors, 0 warnings, 0 infos — fully clean.
- The APK is a debug build at `build/app/outputs/flutter-apk/app-debug.apk`.
- Asset files are 28-byte placeholders; replace with real images for production use.
- No separate page/widget/bloc/service/model files remain — everything lives in `lib/main.dart`.
