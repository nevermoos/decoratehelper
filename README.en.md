# decorateHelper · AR Interior Design Preview Assistant

An iOS app that uses **ARKit + RealityKit + AI** to help you preview interior-decoration ideas before committing: open the app and scan the room → place preset furniture on detected planes (floor/wall) → rotate/scale to adjust → take a photo and let AI blend it into a photorealistic effect image.

## Feature Flow

1. **Scan the space**: On launch the app prompts you to turn on the rear camera and perform an AR plane scan of the whole room.
2. **Pick furniture**: A bottom panel offers preset items such as *table* / *chair* (generated procedurally — no external USDZ assets needed).
3. **Place & interact**: Tap the screen and the furniture drops onto the hit plane along the ray; supports drag-to-move, rotate, and scale.
4. **AI render**: Tap "Capture", which screenshots the current AR scene and calls the AI endpoint to blend it into a photorealistic preview. When the endpoint is unavailable it automatically falls back to the original screenshot so the flow still completes.
5. **Save**: The effect image can be saved to the system photo library with one tap.

## Software Architecture (4 Layers)

| Layer | Directory | Responsibility |
|-------|-----------|----------------|
| Network | `Sources/App/Network` | `APIClient` wraps the AI render request (mock/real switch) and error mapping. |
| Business Logic | `Sources/App/Business` | AR session management, plane visualization, furniture data model & procedural generation, placement interaction, capture & AI orchestration, and all ViewModels. |
| UI | `Sources/App/UI` | SwiftUI views (scan, furniture panel, properties panel, result), design tokens, and glassmorphism components. |
| Siri Intent Handling | `Sources/Shared` + `Sources/Intents` | Pure-code `PlaceFurnitureIntent` / `CapturePreviewIntent` and their response classes; an Intents extension handles the intents (P0 is a skeleton; cross-process driving of the App is P1). |

The shared intent definitions (`Sources/Shared`) are compiled into **both** the App and Intents targets, avoiding the fragile `.intentdefinition` approach.

## Tech Stack

- Swift 6 · SwiftUI · RealityKit · ARKit · Intents / IntentsUI
- State management uses `@Observable` (Observation framework) — **not** `ObservableObject` / `@Published`
- **Zero third-party dependencies**, system frameworks only
- Deployment target iOS 17.0

## Directory Structure

```
decorateHelper/
├── generate_xcodeproj.rb        # Generate the Xcode project with Ruby + xcodeproj (no XcodeGen needed)
├── Config/                      # Info.plist for App / Intents
├── Sources/
│   ├── App/                     # Main app (network / business / UI layers)
│   ├── Intents/                 # Siri intent handling extension
│   └── Shared/                  # Cross-target intent & response definitions
├── Tests/                       # Unit tests (Dimensions / FurnitureCatalog / APIClient)
└── docs/                        # Architecture design, class diagram, sequence diagram
```

## Build & Run

> This project uses `generate_xcodeproj.rb` to generate `decorateHelper.xcodeproj` (XcodeGen is unavailable in some environments, so Ruby `xcodeproj` is used instead).

1. Generate the project (skip if already generated):
   ```bash
   ruby generate_xcodeproj.rb
   ```
2. Open `decorateHelper.xcodeproj` in Xcode.
3. Select a **physical device** (ARKit needs a real camera; simulator AR support is limited).
4. Configure signing: for targets `decorateHelper` and `decorateHelperIntents` set Team / Bundle Identifier (`com.decoratehelper` and `com.decoratehelper.intents`).
5. Press `⌘R` to run on the device.

### Command-line build check (CI / headless)

```bash
xcodebuild -project decorateHelper.xcodeproj -scheme decorateHelper \
  -configuration Debug -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

## AI Render Configuration

In `Config/App-Info.plist`:

- `AI_USE_MOCK` (default `true`): mock mode returns the original screenshot directly — no backend required to run the whole flow.
- `AIEndpointBaseURL` / `AIEndpointAPIKey`: fill in the real AI endpoint and auth key, then set `AI_USE_MOCK=false` to use a real network request (multipart POST, Bearer auth, 30s timeout; timeout/offline maps to a friendly error and falls back gracefully).

## Unit Tests

```bash
xcodebuild test -project decorateHelper.xcodeproj -scheme decorateHelper \
  -configuration Debug -sdk iphonesimulator \
  -destination 'platform=iOS Simulator,name=iPhone 17' CODE_SIGNING_ALLOWED=NO
```

Coverage: dimension conversion (`Dimensions`), furniture catalog & entity generation (`FurnitureCatalog`), `APIClient` mock return.

## Current Scope (P0) & Next

- **P0**: scanning, placement, basic interaction, capture-to-image (with fallback), Siri intent skeleton, unit self-tests.
- **P1+**: Siri cross-process driving of the App (needs App Group), more furniture & materials, real AI backend integration with style params, live plane size reconstruction, undo/redo.
