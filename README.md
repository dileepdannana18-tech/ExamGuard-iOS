# ExamGuard Native iOS

SwiftUI + Swift (iOS 16+) with Django REST Framework. AI-assisted portfolio starter for assessment and attendance. This is not the React Native version. It is not an official BodhiVerse product and does not guarantee employment.

## What is included

- SwiftUI student and teacher interfaces, MVVM-style observable store, async URLSession JSON networking, Keychain session storage.
- Native camera QR scanning (AVFoundation), Core Image QR generation, expiring signed attendance codes and duplicate-mark prevention on the server.
- Timed multiple-choice exams, server-authoritative scoring/deadlines, persisted offline drafts with revision tracking, conflict handling and scene-phase background event logging. Late offline answers are not counted by the server.
- Django admin for teachers to create exams. Teacher app can create attendance sessions; exam editing is not in the iOS interface.
- Pure Swift package and six unit tests, four Django tests, GitHub Actions workflow to compile an unsigned simulator app using Xcode, plus Windows backend setup.

## 1. Windows backend

Extract the ZIP so that `D:\ExamGuard-iOS` contains `backend`, `ios`, `.github`, `setup-backend.ps1`. Python 3.11 and Git are needed. In PowerShell:

```powershell
cd D:\ExamGuard-iOS
powershell -ExecutionPolicy Bypass -File .\setup-backend.ps1
cd backend
.\.venv\Scripts\python.exe manage.py runserver 0.0.0.0:8000
```

Open http://127.0.0.1:8000/api/health/ in a browser. Expected JSON: `{"status":"ok"}`. Admin: http://127.0.0.1:8000/admin/. Local demo users: `student` and `teacher`; password `ExamDemo123!`. Teacher is a demo superuser; do not use publicly.

On a trusted Wi-Fi network, run `ipconfig` and find the laptop's Wi-Fi private IPv4. On iPhone Safari open `http://<LAPTOP-IP>:8000/api/health/`. If blocked, check private-network Windows firewall and network isolation. Do not disable the firewall or expose the development server to the internet.

## 2. Compile SwiftUI from Windows (free public GitHub repository)

1. Create an EMPTY GitHub repository named `ExamGuard-iOS`, choose public only if you are comfortable sharing the source. Do not commit personal secrets, databases or credentials (demo credentials only are in source). Private repos have usage limits/billing.
2. From project root:

```powershell
git init
git add .
git commit -m "Initial native SwiftUI assessment MVP"
git branch -M main
git remote add origin https://github.com/YOUR_USERNAME/ExamGuard-iOS.git
git push -u origin main
```

3. On GitHub, Actions > Verify ExamGuard > open the run. Both `backend` and `ios` jobs should pass. If not, inspect logs and fix. The macOS job installs XcodeGen, generates `ExamGuard.xcodeproj` from `ios/project.yml`, tests ExamCore and builds for the iOS Simulator. It uploads a simulator app as an artifact. It is **not** an installable iPhone IPA and does not execute UI tests.

Source can be edited on Windows using VS Code or your editor. Optional: install Swift for Windows from https://www.swift.org/install/windows/ to test the core package, then run `swift test --package-path ios/Core`. SwiftUI, UIKit, AVFoundation and Xcode still require Apple's SDK on macOS.

## 3. Real iPhone build options

**Recommended zero-membership-cost route:** borrow a Mac with Xcode and connect your iPhone 13 by USB. Clone the repository, install XcodeGen (`brew install xcodegen`, if Homebrew is available), then run `cd ios && xcodegen generate && open ExamGuard.xcodeproj`. In Xcode select the ExamGuard target > Signing & Capabilities, choose your Personal Team with your Apple Account, change bundle identifier to something globally unique if necessary, select the connected iPhone and Run. Trust the Mac/device, enable Developer Mode if prompted. A free personal provisioning profile expires after seven days; re-run from Xcode as needed.

Without a borrowed Mac, paid Apple Developer membership plus a correctly configured macOS CI service can sign and distribute via TestFlight. This requires certificates/profiles or managed signing, App Store Connect configuration and possibly beta review. No signing workflow or TestFlight distribution has been configured. GitHub Actions alone cannot install an unsigned simulator artifact on iPhone; no Mac-free free physical installation is promised. Official references: https://developer.apple.com/help/account/basics/about-your-developer-account/ and https://developer.apple.com/help/account/membership/programs-overview/.

## 4. Run the demo

Use API URL `http://<LAPTOP-IP>:8000/api/` on iPhone; `http://127.0.0.1:8000/api/` only if the server runs on the simulator host. Prefer HTTPS outside a trusted local demo. Debug plist relaxes ATS for local HTTP; the API client restricts HTTP to private/local endpoints. Release config does not relax ATS. Never publish this development configuration.

- Sign in as student, start Computer Networks Â· Practice. Answer two questions. Disable Wi-Fi/cellular (after exam loaded), answer another, enable connectivity before deadline and confirm sync. Kill/reopen the app to check persisted draft and session; reconnect before deadline. Submit and verify server score. Start another exam using Django admin for repeat trials. Do not edit published exams with active attempts.
- Teacher signs in and creates a session, refreshes its QR code and views attendance count. Use a second screen or the following command to demonstrate scanning with a single iPhone. Keep server running and open another PowerShell in `backend`:

```powershell
.\.venv\Scripts\python.exe manage.py demo_qr
Start-Process .\demo-attendance.png
```

Scan within 60 seconds. Try repeat scan, expired code and permission denial (manual paste fallback exists). QR codes are bearer codes; they can be shared, so do not claim proxy-proof attendance.

## Validation status

Swift 6.2.1 on Linux compiled the platform-independent package; all six XCTest tests passed. All Swift source files parsed successfully (syntax only). Python compileall passed. Django dependencies could not be installed in the creation environment, so migrations and Django tests have not been executed here. The native app has not yet been type-checked or compiled with Xcode, signed, installed or tested on an iPhone. Use CI and physical tests before claiming a working application. An unsigned simulator build is not equivalent to physical testing.

## Architecture and known limitations

`SwiftUI views -> Store -> URLSession -> Django REST API -> SQLite`. Codable draft stores only the last active exam per account+server; it writes atomically to an app-private file. Keychain stores a persistent DRF token, not the password. Logout removes the Keychain entry but does not revoke the server token or erase the local draft; this is intentional for resuming the demo. Draft includes questions and answers; don't use on shared devices. Revisions detect conflicts, and user can accept the server version; no merge UI. A server response may finalize and discard unsent late edits. Server checks deadline on access (not a background scheduler), validates ownership and scores answers. Client-side timer uses an estimated server offset, not authoritative. Background event counts are advisory, not tamper-proof; iOS does not allow an ordinary app to prevent all switching or cheating. Camera scanning is physical-device-dependent. Demo SQLite is not for high concurrency. Teacher is staff and demo admin has broad access. Before production: per-class access control, immutable exam versions, TLS, secret management, token rotation/revocation and rate limits, PostgreSQL, audit logs, privacy policy, accessibility and UI integration tests.

## Application integrity and learning

Review and personally implement improvements; be transparent about AI assistance. Do not present starter code as independently written or untested features as verified. BodhiVerse's exact native iOS hiring criteria are not confirmed. Respect its application instructions for original CV/SOP and project submissions. For an interview, practice explaining Swift value types, Codable, optionals, async/await, @StateObject/@Published, Keychain, AVFoundation, app lifecycle, offline sync and server-authoritative deadlines.



## Application Screenshots

The native SwiftUI application was compiled using Xcode
through GitHub Actions and tested on a physical iPhone 13,
with a Django REST Framework backend running on Windows.

| Login Screen | Student Dashboard |
|:---:|:---:|
| <img src="screenshots/login.jpeg" width="250" alt="Login screen"> | <img src="screenshots/student-dashboard.jpeg" width="250" alt="Student dashboard"> |

| Examination Screen | Exam Results |
|:---:|:---:|
| <img src="screenshots/exam-screen.jpeg" width="250" alt="Timed examination"> | <img src="screenshots/exam-result.jpeg" width="250" alt="Server-verified results"> |

| Teacher Dashboard | Attendance QR Code |
|:---:|:---:|
| <img src="screenshots/teacher-dashboard.jpeg" width="250" alt="Teacher dashboard"> | <img src="screenshots/attendance-qr.jpeg" width="250" alt="Attendance QR code"> |

## Testing and Verification

- Successfully compiled a native iOS application using GitHub Actions.
- Installed and tested the application on an iPhone 13.
- Verified student and teacher authentication.
- Tested timed examinations and question navigation.
- Verified examination submission and server-side grading.
- Recorded application background events during examinations.
- Passed 6 Swift core unit tests and 4 Django backend tests.

## Development Environment

- Windows 11
- iPhone 13
- GitHub Actions with macOS and Xcode
- Swift and SwiftUI
- Python and Django REST Framework
- SQLite


