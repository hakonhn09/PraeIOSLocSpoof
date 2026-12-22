# Setup and use

This build replaces the old LocalDevVPN requirement with a Packet Tunnel embedded in the app. There is no second app to install.

## First run

1. Install the signed Prae Spoof IPA and open it.
2. Allow **Local Network** and **Location**.
3. On the pairing step, tap **Start pairing**. Prae Spoof advertises a pairable host.
4. Open **Settings → Privacy & Security → Developer Mode → Pair with Prae Spoof**.
5. Enter the iPhone passcode, then the 6-digit code from Prae Spoof.
6. Return to Prae Spoof and tap **Continue**.
7. On the tunnel step, tap **Allow built-in tunnel**. iOS shows its one-time **Allow VPN configuration** prompt. Approve it.
8. You land on the map.

If you choose **Not now**, the same VPN prompt appears the first time you teleport.

### Pairing fallback (the path that worked in the WrapPin Tunnel test)

On this iPhone, the operator used an **RPPairing file** that appeared as a `.txt`. If the on-device `Pair with Prae Spoof` flow does not give you a working entry:

1. On the setup pairing page, tap **Or use an RPPairing file**.
2. Tap **Import .plist/.txt** and pick the file, or open the text file, copy its contents, and tap **Paste text**.
3. Once the pairing is accepted, continue to the built-in-tunnel step.

The file picker now accepts plain text, so a renamed RPPairing `.txt` is selectable. If you already have a working RPPairing text from the WrapPin or Locus setup, paste that.

## Teleport

1. Search for a place, type coordinates, or tap the map to drop a pin.
2. Tap **Teleport**. Prae Spoof starts its embedded tunnel, opens the developer pairing session, and applies the location.
3. Verify with Apple Maps first.
4. Change the location by selecting a new pin and tapping Teleport again, or use Joystick/route for continuous movement.
5. Tap **Stop** to clear the simulated location and restore the real one. Keep Prae Spoof open until it finishes.

## 5G / cellular

The tunnel is local and is started by Prae Spoof itself, so no separate LocalDevVPN app is needed. The location engine tries the Bonjour-discovered RemoteXPC port first, then the last known working port, then `49152`. This is intended to let the session start while the phone is on 5G/cellular.

Apple still requires the one-time Developer Mode pairing and the one-time VPN permission. Those are system prompts, not LocalDevVPN setup.

If a fresh install on cellular cannot find the remote-pairing listener:

- try once with Wi-Fi so the working port can be cached,
- reopen Prae Spoof and teleport again on 5G,
- or run Settings → Device tunnel → Start tunnel before teleporting.

Report whether the first cellular attempt worked; that is the one behavior this workspace could not test on an iPhone.

## Stop / recovery

- Always finish with **Stop**, not by force-quitting.
- Prae Spoof clears the simulated coordinate via the developer service and then stops the embedded tunnel.
- If the app was interrupted, reopen it and use the recovery prompt to continue or restore.

## Using shortcuts / GPX

Pairing files and GPX files can still be imported through the app's document handling. The old `locus://` URL callback used for LocalDevVPN was removed.
