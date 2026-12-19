# Validation — TunnelBar 0.1.0

Tested on Apple Silicon with macOS 27.3 and Xcode 27.3. The deployable release is source-only; the test build was local.

- The V3 candidate passed 33 XCTest cases, including isolated lifecycle and Keychain tests, light/dark offscreen renders, dark contrast, the four bundled V3 icon exports and state colors, and Connecting animation with Reduce Motion.
- The V3 app built successfully with the pinned tunnel-client v0.0.23. The packaged app, approved artwork and all seven vendored hashes were verified. The networking, Keychain storage, launch at login and retry code did not change for V3.
- Before the V3 visual update, the release candidate on the development Mac returned a ChatGPT MCP echo. After a Mac restart and login, it launched automatically, reconnected, showed Ready and returned a second echo while the Mac ChatGPT app stayed closed. This was an existing development setup, not a clean install.
- Not verified: first-time installation on another Mac, a direct iPhone cellular test, or the V3 icon and native Liquid Glass appearance in the live menu bar. Intel is unsupported; macOS 14–26 were not run as part of this verification. This release has no notarized binary.

For a new installation, build locally, use a test tunnel, check an MCP call from ChatGPT, and repeat after Mac restart with Launch at login and Connect on launch enabled. The Ready label alone is not proof of a remote connection.
