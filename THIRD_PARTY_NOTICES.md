# Third-party notices

TunnelBar bundles, unmodified, the official OpenAI `tunnel-client` v0.0.23 (darwin-arm64) and the `cloudflared` companion supplied with it.

- tunnel-client: Copyright 2026 OpenAI, Apache License 2.0 (see `Resources/tunnel-client/LICENSE` and `NOTICE`).
- Third-party licenses and SBOM shipped upstream: `tunnel-client-v0.0.23-darwin-arm64-licenses.txt`, `tunnel-client-v0.0.23-darwin-arm64.spdx.json`.
- cloudflared version and update policy: `cloudflared-manifest.json` (upstream, owned by the tunnel-client maintainers).
- Integrity: `SHA256SUMS` lists the pinned digests; TunnelBar refuses to start a bundled client whose SHA-256 differs.

TunnelBar is unofficial and not affiliated with OpenAI or Cloudflare.
