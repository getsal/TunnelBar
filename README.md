<a id="readme-top"></a>

<h1 align="center">TunnelBar</h1>
<p align="center">A native macOS menu bar app for managing the OpenAI tunnel that connects ChatGPT to tools running on your Mac.</p>

<div align="center">

English · [日本語](README.ja.md)

[Release v0.1.0][release] · [Report a bug or suggest a feature][issues] · [Apache 2.0](LICENSE)

</div>

<details>
<summary>Table of Contents</summary>

- [About the Project](#about)
- [Getting Started](#getting-started)
- [Usage](#usage)
- [Roadmap](#roadmap)
- [Contributing](#contributing)
- [License](#license)
- [Contact and Acknowledgments](#credits)

</details>

<a id="about"></a>

## About the Project

I wanted to use tools running on my Mac from ChatGPT while away from my desk, without making my local MCP server (the service ChatGPT calls to use those tools) directly accessible on the public internet.

[OpenAI’s official `tunnel-client`][upstream] solved the connection part. The Mac opens the tunnel, and ChatGPT can call a tool through it. I was able to call a test tool from my iPhone without running the ChatGPT app on the Mac.

I still had to go back to the terminal to check the connection. I wanted to glance at the menu bar, see whether it was ready, and reconnect if needed. So I built TunnelBar: it leaves the official client unchanged and puts those everyday controls, including launch at login, in the menu bar.

![TunnelBar menu on macOS with a green Ready indicator](docs/images/tunnelbar-ready.png)

TunnelBar is unofficial and not affiliated with OpenAI. It has no analytics or account system.

### Built With

Swift and SwiftUI for the menu bar app, macOS Keychain for credential storage, and the official OpenAI `tunnel-client` v0.0.23 for transport. There are no third-party Swift dependencies.

<a id="getting-started"></a>

## Getting Started

> **v0.1.0 is a source-only release for Apple Silicon.** Build it locally; there is no prebuilt or notarized download.

### Prerequisites

- macOS 14 or later, Apple Silicon.
- Xcode (or the Swift toolchain) to build from source.
- The official tunnel-client v0.0.23 darwin-arm64 distribution folder (to bundle at build time).
- A **restricted runtime API key (Tunnels Read + Use)** and a tunnel ID created in your OpenAI account.

### Build and Install

```bash
export TUNNEL_CLIENT_DIR=/path/to/tunnel-client-v0.0.23-darwin-arm64   # read-only source
./script/test.sh                       # unit and isolated lifecycle tests
./script/build_and_run.sh --build-only # stages dist/TunnelBar.app, does not launch it
```

`build_and_run.sh` refuses to bundle files whose SHA-256 differs from `Vendor/tunnel-client/SHA256SUMS`. Without `TUNNEL_CLIENT_DIR` the app is built without a client and each profile must point to an external executable.

Why `script/test.sh` instead of `swift test`: on some macOS 27 / Xcode setups `swift test` starts an arm64e runner that cannot load arm64 test bundles. `script/test.sh` runs the same XCTest bundles with the arm64 `xctest`.

To prepare local, unpublished archives (nothing is uploaded):

- `./script/package_release.sh` writes `dist/TunnelBar-0.1.0-macos-arm64.zip` and its `.sha256` (runs the tests, needs `TUNNEL_CLIENT_DIR`).
- `./script/package_source.sh [output-dir]` writes `TunnelBar-0.1.0-source.tar.gz` and its `.sha256` from the committed tree (requires a clean working tree). The source archive contains no official binaries; add them at build time with `TUNNEL_CLIENT_DIR`.

Build the app using the instructions above, then move your locally built `dist/TunnelBar.app` to `/Applications` before enabling Launch at login. Open it and choose **Settings…** from the Tunnie menu bar icon. There is intentionally no Dock icon.

Local builds are ad-hoc signed. There is no Developer ID signature or notarization. Keychain access prompts may reappear after you replace the app with a differently signed build.

<a id="usage"></a>

## Usage

### Connect

1. Enter the **Tunnel ID** and the runtime API key. The key is stored as a per-profile Keychain item and passed to the client through its environment, never through arguments, UserDefaults or logs.
2. Leave **Official client** on to use the bundled v0.0.23 client, or turn it off and choose your own executable.
3. Choose **Embedded test** first (the client's stateless stub), press **Save**, then **Connect** from the menu.
4. For a real MCP server choose **HTTP server** and enter its streamable HTTP URL (HTTPS, or loopback HTTP). Save, then Disconnect and Connect again. OAuth, if required, is handled by your MCP server and connector.
5. Optional: Launch at login (macOS may ask for approval in System Settings → Login Items), Connect on app launch, Auto reconnect, Cloudflare companion, traffic byte counters.

If another process with the same executable name is already running (for example a client you started in a terminal), TunnelBar refuses to connect. It never stops, adopts or modifies a client it did not start.

### Read the Status

- **Ready**: `/healthz` and `/readyz` returned HTTP 200 on a private loopback listener. This is runtime readiness, not proof of cloud polling or successful remote MCP calls.
- **Ready for**: time since readiness was first seen in the current uninterrupted run of healthy samples.
- **Local probe**: time to receive `/healthz` locally. It is not tunnel latency.
- **MCP observation**: state from `/health/mcp`; historical, not a fresh remote probe.
- **Traffic**: rates from byte counters you select (from `/metrics`). Missing data, first samples and counter resets show an em dash.
- **Menu bar icon (Tunnie)**: four expressions (Disconnected, Connecting, Ready, Error) with a separate gray, yellow, green, or red status dot. While Connecting the face fades gently in and out; with System Settings → Accessibility → Display → Reduce motion it stays still.
- **Auto reconnect**: exponential backoff (2, 4, 8, 16, 32 s), at most 5 attempts until a run stays ready for 60 s. A failed launch or duplicate detection stops retries.
- **Logs**: grouped, in-memory lifecycle and health events with severity only. Raw client output is never displayed or stored.

### Uninstall

1. Tunnie menu bar icon → **Disconnect**, then **Quit TunnelBar**.
2. In Settings, turn off Launch at login (or remove it in System Settings → Login Items), and delete each profile (this removes its Keychain secrets).
3. Delete `/Applications/TunnelBar.app`.
4. Optional cleanup:
   ```bash
   defaults delete foo.suzuki.TunnelBar
   security delete-generic-password -s foo.suzuki.TunnelBar    # repeat until it reports not found
   ```

TunnelBar writes nothing else: runtime files live in a temporary per-run directory that is deleted on exit.

### Security and Scope

The transport is OpenAI's official binary; TunnelBar implements no VPN, E2EE or tunnel protocol. It launches only the verified bundled client (or a user-selected executable) with controlled arguments and an explicit environment. The environment is still visible to sufficiently privileged local processes; use a trusted Mac. The health client refuses non-loopback URLs and redirects. Quit/Disconnect sends SIGTERM only to the process TunnelBar launched and never force-kills; if the client does not exit, Quit is cancelled so nothing is left unmanaged.

Not included: importing external configs, tunnel enrollment, OAuth, stdio MCP, notarization, Intel builds.

See [VALIDATION.md](VALIDATION.md) for what has and has not been verified.

<a id="roadmap"></a>

## Roadmap

Next I want to explore a shared room where people and multiple AI agents can talk and use tools running on their own machines when needed. TunnelBar is the connection piece, not the room itself. That room is an idea, not a feature in v0.1.0.

<a id="contributing"></a>

## Contributing

Use [GitHub Issues][issues] for bug reports and suggestions. Include reproduction steps and your macOS and TunnelBar versions. Leave out API keys and private endpoints. Pull requests are welcome.

<a id="license"></a>

## License

TunnelBar is licensed under [Apache License 2.0](LICENSE). Upstream and third-party notices remain in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) and [Vendor/tunnel-client](Vendor/tunnel-client/). No upstream executables are distributed with this release.

<a id="credits"></a>

## Contact and Acknowledgments

Use [GitHub Issues][issues] to get in touch. The tunnel is provided by [OpenAI’s tunnel-client][upstream]. The README structure is adapted from [Best-README-Template][template].

### References

- https://github.com/openai/tunnel-client/releases/tag/v0.0.23
- https://github.com/openai/tunnel-client/blob/v0.0.23/docs/configuration.md
- https://github.com/openai/tunnel-client/blob/v0.0.23/docs/health.md
- https://github.com/openai/tunnel-client/blob/v0.0.23/docs/deployment/cloudflared.md

[Back to top](#readme-top)

[release]: https://github.com/getsal/TunnelBar/releases/tag/v0.1.0
[issues]: https://github.com/getsal/TunnelBar/issues
[upstream]: https://github.com/openai/tunnel-client/releases/tag/v0.0.23
[template]: https://github.com/othneildrew/Best-README-Template
