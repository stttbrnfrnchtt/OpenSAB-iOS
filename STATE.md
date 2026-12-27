# OpenSAB-iOS — STATE.md

- **Project path**: `/Users/mba/Work/OpenSAB-iOS`
- **Source baseline**: OpenSAB v1.2.0 (`sab/protocol`, `sab/session`, `cluster`, `app`)
- **Structure**:
  - `Packages/OpenSABCore/`: Pure Swift 5.9 package (`Protocol/`, `Session/`, `Features/`, `Tests/OpenSABCoreTests/`)
  - `OpenSABApp/`: iOS 16+ SwiftUI app (`OpenSABApp.swift`, `Info.plist`, `Services/`, `Views/`)
  - `OpenSAB.xcodeproj/`: Xcode project referencing local `Packages/OpenSABCore`
  - `project.yml`: XcodeGen spec
  - `.github/workflows/build-ios.yml`: runs `swift test` + builds unsigned `.ipa`
- **Key verification**:
  - `cd Packages/OpenSABCore && swift test`
  - `find OpenSABApp -name '*.swift' -exec swiftc -parse {} +`
  - `plutil -lint OpenSAB.xcodeproj/project.pbxproj OpenSABApp/Info.plist`
