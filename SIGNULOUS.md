# Signulous capability research — 2026-12-22, updated 2026-12-23

This is what Signulous publicly claims plus the result of an actual signing test on the operator's iPhone 17 Pro / iOS 27.2.1.

## What Signulous is

Signulous is a paid iOS/tvOS sideloading and code-signing service. You register one device by UDID; you do not give it a Mac. It signs with Apple's tools on Apple Silicon and gives you an install link.

Publicly advertised capabilities:

- **Device registration and yearly plan**: iOS Code Signing is listed at **$19.99 for 1 year** on the register page; tvOS is $15.99/year. The plan advertises unlimited apps for that registered device for up to a year. [Register page](https://www.signulous.com/register)
- **Custom IPA upload**: "upload and sign your own IPA files"; the homepage also advertises uploading custom IPA files. [Register](https://www.signulous.com/register) · [Homepage](https://www.signulous.com/)
- **App library signing**: sign and install apps from Signulous's library without a computer. [Signing instructions](https://www.signulous.com/sign-apps)
- **Development and distribution certificates**: the homepage claims "instant access to both development and distribution certificates with all possible entitlements, including push notifications and JIT." [Homepage](https://www.signulous.com/)
- **App customization**: change name/icon, install duplicate copies, enable push notifications on a signed app. [Homepage](https://www.signulous.com/)
- **Certificate/provisioning files**: advanced users can directly download certificate and provisioning files. [Register](https://www.signulous.com/register)
- **Revoke protection**: if Apple revokes the certificate, Signulous says its automated system replaces it at no extra cost. [Register](https://www.signulous.com/register)
- **No computer for installation**: install links are delivered to the registered device. [Sign-app instructions](https://www.signulous.com/sign-apps)

## What it is not

- It is **not a compiler**. It cannot turn the Prae Spoof Xcode project into an IPA. The IPA has to be built first (GitHub Actions or a Mac with Xcode).
- It is **not a guaranteed permanent install**. Certificates can be revoked and the service has had temporary-certificate interruptions; its support page describes an ongoing migration to long-term certificates. [Support](https://www.signulous.com/support)
- It is **not an App Store replacement**. The device is tied to its UDID and the registration renews yearly. [Register](https://www.signulous.com/register)

## Operator test — Signulous works with a Packet Tunnel extension

On 2026-12-23 the operator signed the official **WrapPin Tunnel 1.0.29** IPA with Signulous using a development certificate.

Result:

- Signulous signed the main app **and** its embedded Packet Tunnel `.appex`.
- The app installed on the iPhone 17 Pro running iOS 27.2.1.
- When the built-in tunnel was started, iOS showed the one-time **Allow VPN configuration** prompt.
- After allowing it, the location spoof worked.

That answers the open question: Signulous can handle the embedded Packet Tunnel extension flow, at least for the WrapPin Tunnel app/extension pair.

Pairing detail from the test: on-device pairing was not the path used. The operator had an RPPairing file whose extension appeared as `.txt`, copied its contents, and used **Paste RPPairing** in the app. This is why Prae Spoof now exposes an RPPairing import/paste fallback inside the setup pairing page even on iOS 27, and the file picker accepts `.txt`/`plainText` in addition to `.plist`.

## What this means for Prae Spoof

Prae Spoof still has its own two bundle IDs:

1. `com.epileptichurts.praespoof` (main app)
2. `com.epileptichurts.praespoof.tunnel` (embedded Packet Tunnel `.appex`)

Each needs its own provisioning profile from the same signing team, and each profile must grant:

```
com.apple.developer.networking.networkextension
    -> packet-tunnel-provider
```

The operator test confirms Signulous can do this workflow. The remaining final check is that Signulous creates the two matching profiles for the Prae Spoof IDs and applies the entitlement to both. If it fails, use Xcode with a paid Apple Developer team.

## Test IPA kept for reference

[`WrapPin-Tunnel-1.0.29-build108-unsigned.ipa`](../WrapPin-Tunnel-1.0.29-build108-unsigned.ipa) remains in the workspace root as the confirmed working control.

## Prae Spoof signing plan

- Use a **development certificate** — developer pairing/Developer Mode is still required.
- App ID: `com.epileptichurts.praespoof`
- Extension App ID: `com.epileptichurts.praespoof.tunnel`
- Extension entitlement: Packet Tunnel (`packet-tunnel-provider`)
- Main app entitlement: same Network Extension entitlement (plus the app's normal entitlements).

Sign the final unsigned Prae Spoof IPA with Signulous, install, use the RPPairing import/paste fallback if on-device pairing does not produce the expected Settings entry, allow the tunnel VPN once, then test on 5G.
