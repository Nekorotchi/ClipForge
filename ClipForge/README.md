# ClipForge

ClipForge is a native SwiftUI iPhone video-editor starter project. It includes a dark editing workspace, video import from Photos, a clip strip, preview playback, basic AVFoundation composition and MP4 export/share.

## Build and create an IPA

This workspace is on Windows, so Xcode/iOS SDK are unavailable here. The project source is ready to open on a Mac with Xcode 16 or newer.

1. Open `ClipForge.xcodeproj` in Xcode.
2. In **Signing & Capabilities**, choose your Apple development team and set a unique **Bundle Identifier** (replace `com.example.ClipForge`).
3. Connect the iPhone or choose **Any iOS Device (arm64)** for archive.
4. Use **Product → Archive**. In Organizer, choose **Distribute App** and follow the option matching your certificate (Development/Ad Hoc/Enterprise).
5. Xcode exports the signed `.ipa`; install it using the distribution method associated with that certificate.

A certificate installed on an iPhone alone cannot sign an app on this Windows machine: the matching signing identity/profile must be available to Xcode on the Mac that archives the app.

## Current scope

Implemented: importing up to 12 video selections, clip selection, preview, removing a clip, simple concatenation and MP4 share-sheet export. The visual treatment, text, transitions, music controls, undo/redo and real color-filter rendering are not implemented yet; the UI labels for those unfinished tools explain that they are planned. This is a starter editor, not feature parity with CapCut.
