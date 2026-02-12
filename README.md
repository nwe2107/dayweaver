# DayWeaver

DayWeaver is a Flutter calendar assistant that turns open tasks into proposed work blocks inside your device calendar.

## MVP Scope

- Create and manage tasks (due date, estimate, priority, status)
- Optional per-task availability constraints (allowed weekdays + time window)
- Read device calendar busy times
- Generate a deterministic plan for tomorrow (or next 7 days)
- Preview the proposed blocks and unscheduled tasks
- Confirm and sync assistant-created blocks into a selected calendar
- Store tasks/plans/settings in Firestore under each authenticated user

## Tech Stack

- Flutter + Material 3
- Riverpod for state management
- go_router for routing
- Firebase Auth (anonymous) + Cloud Firestore
- `device_calendar_plus` for on-device calendar read/write

## Repository Tree (MVP)

```text
.
├── firestore.rules
├── lib
│   ├── app.dart
│   ├── main.dart
│   ├── features
│   │   ├── auth/presentation/onboarding_page.dart
│   │   ├── home/presentation/home_page.dart
│   │   ├── planning/presentation/plan_preview_page.dart
│   │   ├── review/presentation/daily_review_page.dart
│   │   ├── root/presentation/root_gate_page.dart
│   │   ├── settings/presentation/settings_page.dart
│   │   └── tasks/presentation
│   │       ├── task_editor_sheet.dart
│   │       └── tasks_page.dart
│   ├── models
│   │   ├── app_settings.dart
│   │   ├── plan_block.dart
│   │   ├── plan_model.dart
│   │   ├── plan_status.dart
│   │   ├── task_model.dart
│   │   ├── task_status.dart
│   │   └── time_interval.dart
│   ├── router/app_router.dart
│   ├── services
│   │   ├── auth_service.dart
│   │   ├── calendar_service.dart
│   │   ├── firestore_service.dart
│   │   └── planning_service.dart
│   └── state
│       ├── plan_controller.dart
│       └── providers.dart
└── pubspec.yaml
```

## Firestore Data Model

```text
users/{uid}/tasks/{taskId}
users/{uid}/plans/{planId}
users/{uid}/settings/preferences
```

### Task fields

- `id: string`
- `title: string`
- `dueAt: Timestamp?`
- `estimateMinutes: int`
- `priority: int (1..3)`
- `status: "todo" | "done"`
- `availability: { enabled, allowedWeekdays, startMinute, endMinute }`
- `scheduledEventIds: string[]`
- `createdAt: Timestamp`
- `updatedAt: Timestamp`

### Plan fields

- `id: string`
- `rangeStart: Timestamp`
- `rangeEnd: Timestamp`
- `createdAt: Timestamp`
- `status: "proposed" | "confirmed" | "rejected"`
- `blocks: PlanBlock[]`
- `unscheduledTaskIds: string[]`
- `explanation: string`
- `inputsSnapshot: map`
- `taskTitles: map<string,string>`

## Scheduling Heuristic (Deterministic)

1. Take open tasks (`status == todo`).
2. Sort by:
   - constrained tasks first (tightest availability first)
   - due date ascending (nulls last)
   - priority descending
   - createdAt ascending
3. Build work windows (tomorrow or next 7 days, from settings).
4. Pull busy intervals from device calendar (excluding existing DayWeaver-managed blocks), expand each with dynamic pre/post buffer, and subtract from windows.
5. For restricted tasks, further intersect with task-level allowed weekdays/hours.
6. Place each task in earliest free slot that can fit `estimateMinutes` + required buffer.
7. If task has `dueAt`, only accept placements where block end is not after due time.
8. Tasks that do not fit go to `unscheduledTaskIds` (with unscheduled reasons).

The app never edits non-DayWeaver events. Created blocks are prefixed with `[DayWeaver]`. On confirm, DayWeaver replaces its own previously created blocks inside the current plan range.

## Setup

## 1) Install dependencies

```bash
flutter pub get
```

## 2) Configure Firebase

This project uses FlutterFire client SDKs only. Do **not** add admin keys.

- Create a Firebase project.
- Enable:
  - Anonymous Authentication
  - Cloud Firestore
- Add Android + iOS apps in Firebase console.
- Download config files and place:
  - `android/app/google-services.json`
  - `ios/Runner/GoogleService-Info.plist`

Android Gradle is already configured with `com.google.gms.google-services`.

## 3) Deploy Firestore rules

Use the included `firestore.rules` and deploy through Firebase CLI.

```bash
firebase deploy --only firestore:rules
```

## 4) iOS calendar permissions

`ios/Runner/Info.plist` already includes calendar usage strings.

## 5) Run app

```bash
flutter run
```

## Notes

- iOS minimum platform is set to 15.0 (`ios/Podfile`) because current FlutterFire iOS pods require it.
- Android `minSdk` is set to 23.
- `.gitignore` is hardened to avoid committing secrets and local build artifacts.

## Future Improvements

- Editable planning rules (breaks, deep work windows, hard deadlines)
- Smarter rescheduling policies when users edit confirmed blocks manually
- Rich task filtering and analytics
- Local caching/offline mode
