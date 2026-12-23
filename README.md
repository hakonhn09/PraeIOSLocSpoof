# Prae Spoof

A modified MIT fork of [ChrisMack32/Locus](https://github.com/ChrisMack32/Locus), renamed **Prae Spoof**. It teleports the location iOS reports through Apple's developer `LocationSimulation` service.

This fork changes three things:

1. **One app, no LocalDevVPN.** A Packet Tunnel extension is embedded in the IPA. Prae Spoof starts it itself and routes only `10.7.0.1` back to this iPhone.
2. **5G / cellular startup.** The old Locus depended on LocalDevVPN and a fixed RemoteXPC port, and its own README said to start on Wi-Fi first. This build:
   - starts the built-in tunnel before the first location write,
   - discovers the live `_remotepairing._tcp` port instead of trusting only `49152`,
   - tries the discovered port, a cached working port, and `49152` in order,
   - keeps the tunnel alive for the session and stops it after **Stop** confirms the real location is restored.
3. **Liquid Glass motion layer.** Native iOS 26 `.glassEffect` is retained; the map, status bar, transport selector, teleport/stop controls, setup flow, app icon and sheets were restyled with:
   - a dark aurora background and breathing top glow,
   - gradient primary/secondary controls,
   - matched-geometry travel-mode selection,
   - spring press handling, haptics, pulse rings, numeric coordinate transitions and animated state changes,
   - an accessibility Reduce Motion / Reduce Transparency path.

## 5G: what was actually wrong

The old Locus build used an external LocalDevVPN route to `10.7.0.1:49152`, required the user to start on Wi-Fi, and later used a hard-coded port. There was no embedded Packet Tunnel. On cellular that made the local pairing listener unreachable, and Locus reverted to the real location.

This build fixes that at the app layer:

- the tunnel is embedded, so there is no external VPN app to be unavailable,
- the tunnel is started before the location engine connects,
- the RemoteXPC port is discovered on `_remotepairing._tcp`, cached, and the old `49152` remains a fallback,
- the app starts the location session over the local tunnel whether Wi-Fi or cellular is active.

The remaining iOS-side limits are real: this is a local developer tunnel, not an internet VPN; the first run still shows iOS's one-time “Allow VPN configuration” prompt; and pairing still has to be confirmed in Developer Mode. Those are not something app code can remove.

## Project layout

| Path | Purpose |
| --- | --- |
| `Locus/` | Main app source (internal source folder keeps the upstream name) |
| `LocusTunnel/` | Embedded Packet Tunnel extension (`10.7.0.1` loopback only) |
| `Vendor/idevice/` | Headers/module map; the 95 MB MIT idevice FFI static library is present locally and is fetched at its pinned upstream commit by the GitHub workflow if absent |
| `AppIcon.icon/` | Icon Composer icon (dark, teal/orange) |
| `project.yml` | XcodeGen definition; run `xcodegen generate` to create `PraeSpoof.xcodeproj` |
| `.github/workflows/build-ipa.yml` | GitHub Actions unsigned-IPA build |
| `scripts/build-unsigned-ipa.sh` | Local macOS unsigned-IPA build |
| `BUILDING.md` | Build + Signulous signing instructions |
| `SIGNULOUS.md` | Signulous capability research |

## Bundle IDs

- App: `com.epileptichurts.praespoof`
- Tunnel extension: `com.epileptichurts.praespoof.tunnel`

Both targets need the **Network Extension / Packet Tunnel** entitlement from the same signing team. The app and extension each need a matching provisioning profile. A normal certificate or p12 alone is not enough. See `BUILDING.md` and `SIGNULOUS.md`.

## Status / honesty

**The unsigned IPA built successfully** on GitHub Actions on the `macos-26-intel` runner (run [51205881111](https://github.com/hakonhn09/PraeIOSLocSpoof/actions/runs/51205881111), source commit `009249608129ebcbbae56eba4d9f4c40d8a3a078`).

Verified from the artifact:

- `PraeSpoof.app` display name **Prae Spoof**, bundle `com.epileptichurts.praespoof`, version 2.0.0 (build 5), minimum iOS 18.0
- embedded `PlugIns/LocusTunnel.appex` with bundle `com.epileptichurts.praespoof.tunnel`
- no `_CodeSignature` or `embedded.mobileprovision` (it is unsigned, waiting for Signulous)
- RPPairing fallback and built-in tunnel strings present in the binary

What has been confirmed on the actual iPhone 17 Pro / iOS 27.2.1: Signulous signed the official WrapPin Tunnel IPA (main app + embedded Packet Tunnel `.appex`), installed it, the iOS "Allow VPN configuration" prompt appeared, and spoofing worked. That confirms the Signulous extension-signing route. The Prae Spoof IPA still needs its own signing and device test.

The pairing fallback used in that test — importing or pasting an RPPairing file that appears as `.txt` — is now exposed inside the Prae Spoof setup flow on iOS 27 as well.

## License

MIT. Original Locus by ChrisMack32; modifications in this folder are offered under the same MIT license. Prae Spoof bundles the MIT-licensed idevice FFI. See `LICENSE` and `Locus/Resources/THIRD_PARTY_NOTICES.txt`.
