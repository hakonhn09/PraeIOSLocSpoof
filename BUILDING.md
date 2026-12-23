# Building and signing

## Option 1 — GitHub Actions (no Mac needed)

1. Create a new GitHub repository and upload the contents of this folder.
2. Open the repository **Actions** tab and run **Build unsigned IPA**.
3. Download the `PraeSpoof-2.0.0-unsigned-ipa` artifact when it finishes.
4. Sign that IPA with Signulous (below).

The workflow restores the 95 MB MIT idevice static library from the pinned upstream Locus commit if it is not present, installs XcodeGen, generates `PraeSpoof.xcodeproj`, builds Release for `generic/platform=iOS` with code signing disabled, checks that `PraeSpoof.app/PlugIns/LocusTunnel.appex` was embedded, and packages `Payload/` into `PraeSpoof-2.0.0-unsigned.ipa`.

The first successful build used the `macos-26-intel` runner because GitHub's macOS arm64 runners were capacity-constrained and timed out. It selects the newest stable Xcode installed on that image. If you need a specific Xcode version or label, change `runs-on` / `xcode-version` in `.github/workflows/build-ipa.yml` and rerun.

## Option 2 — Local Mac

```sh
brew install xcodegen
bash scripts/build-unsigned-ipa.sh
```

Output: `dist/PraeSpoof-2.0.0-unsigned.ipa`.

For a direct Xcode install instead:

```sh
xcodegen generate
open PraeSpoof.xcodeproj
```

Set your paid Apple Developer team for both the **PraeSpoof** app target and the **LocusTunnel** extension target, then run on the iPhone. Both targets must have the Network Extension capability with `packet-tunnel-provider`. The internal source folder is still named `Locus`; the Xcode target, scheme and app are now named `PraeSpoof` / `Prae Spoof`.

## Signing with Signulous

Sign with a **development certificate** so iOS Developer Mode is available. The operator's WrapPin Tunnel test already confirmed that Signulous signs an app + embedded Packet Tunnel `.appex`, shows the VPN prompt, and runs on iOS 27.2.1. Prae Spoof's own bundle IDs still need the same treatment.

Use the two App IDs above. The signing service must apply the Network Extension entitlement to **both** the main app and its embedded `.appex`, each with a provisioning profile matching its own bundle ID:

- `com.epileptichurts.praespoof` — has `com.apple.developer.networking.networkextension = [packet-tunnel-provider]`
- `com.epileptichurts.praespoof.tunnel` — same entitlement, same team

If Signulous can only sign the main app, or you see `NEVPNErrorDomain` code 2/5, it is not applying the extension entitlement correctly. That exact case needs a paid Apple Developer team and Xcode, or a signing service that explicitly supports Packet Tunnel app extensions.

Do not use a distribution certificate to try to avoid Developer Mode. Prae Spoof still needs the developer pairing path.

See `SIGNULOUS.md` for what is publicly confirmed about Signulous, what is not, and how to test the extension-signing capability in one step.

## After signing

Install, trust the developer if needed, and follow `SETUP.md`. The first time the tunnel starts iOS asks to allow a VPN configuration. Prae Spoof's configuration is scoped to the local `10.7.0.1` peer and is not an internet VPN.
