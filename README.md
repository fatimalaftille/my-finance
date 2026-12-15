# My Finance

A Flutter finance app for managing income, expenses, monthly budgets and analytics.

## Features

- Track income and expenses with transaction search and filters
- Create and manage budgets with approaching-limit and over-budget alerts
- Review account summaries and trends on the dashboard and analytics pages
- Manage the user profile and save appearance preferences per account
- Add, preview and remove a private profile picture
- Choose Light, Dark or System mode and one of five accent themes

## Profile pictures

Profile pictures are resized and compressed to JPEG (up to 200 KB) and stored
as a Base64 data URL in the authenticated user's existing Firestore profile
document (`users/{uid}.profileImageUrl`). Existing Firestore ownership rules
protect access to the profile document; no Storage setup or deployment is
required.

## Run

```powershell
flutter run -d chrome
```

## Test

```powershell
flutter test
```
