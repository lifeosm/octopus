# Octopus for iOS

Open `Octopus.xcodeproj` with Xcode 27.3 or later. The app targets iOS 27 because it reads the HealthKit RMSSD series and limited-history dates. The default Debug and Release builds sync while the app is open.

```sh
ios/Tests/run.sh
xcodebuild -project ios/Octopus.xcodeproj -scheme Octopus -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

To try it on an iPhone, select your development team in Xcode, choose the phone and run. Start with the default configuration. When the provisioning profile supports HealthKit background delivery, add `-xcconfig ios/Background.xcconfig` to the build. HealthKit determines when background updates arrive.

## One path

Octopus has one job and shows one next step at a time. The main button stays at the bottom of the screen.

1. **Connect.** On the Mac, open the [indexit dashboard](http://indexit.localhost:17840/), go to **Apple → Apple Health** and select **Start receiver and show QR**. Tap **Scan QR code** on the iPhone. Allow Local Network access if iOS asks. The scan connects at once. Health records leave the iPhone only with an export.
2. **Metrics.** All metrics start selected. **Deselect all** and **Select all** change them together. Vitals are matched to nights, so they need Sleep and leave with it.
3. **Export.** Pick a period and tap **Export to Mac**. In the Apple Health sheet choose **Select All** and **All Recorded Data**. With the 30-day option iOS hides older records from every longer period.

The export screen stays the home screen afterwards. It shows what is on the Mac, the command to analyze it there and the way to change the choice.

## Period and metrics

One choice of metrics and period drives the export and the preview. It is saved on the iPhone and survives a new pairing.

- Change it before, during or after an export. A running export switches to the new choice and continues.
- A wider choice sends only the records the Mac does not have. A narrower one leaves the received records on the Mac.
- Records follow a rolling period from its first export, so returning to the app reads only the changes.
- Octopus sends vitals from sleep episodes only. Episodes use a 90-minute gap threshold and prefer the source with the longest combined time asleep when they overlap.

**Preview on this iPhone** reads the same choice without sending it. It shows coverage by month, the dates iOS shares and the nights with their stages and vitals.

## When something stops

The status at the top says what happened and the main button is the way out. **Stop** keeps the queue, and the export continues from the same packet. If the Mac is unreachable, start the receiver at the same address and tap **Try again**. If it no longer accepts the connection, tap **Connect again** and scan a new code.

Tap **Mac** on the export screen for the address, the last receipt, the certificate fingerprint, **Read Apple Health again** and **Disconnect Mac**. Disconnecting removes local credentials and unsent packets. Records already received stay on the Mac. Revoke the binding separately in indexit to disable its token there.

If **Export history is missing** appears for a saved connection, try again. If the saved progress remains unavailable, connect again with a new code.

### Advanced Mac command

To run the receiver from Terminal on the Mac, replace this example address with your Mac’s address on the same local network as the iPhone. Omit `--pair` when restarting for an existing pairing.

```sh
indexit apple health receive --listen 192.168.1.20:17844 --pair
```

## UI automation

Run the `OctopusSmoke` scheme on an iOS simulator.

```sh
xcodebuild -project ios/Octopus.xcodeproj -scheme OctopusSmoke \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro Max,OS=27.3' \
  -parallel-testing-enabled NO CODE_SIGNING_ALLOWED=NO test
```

The Smoke configuration builds a separate app with bundle ID `org.octolab.octopus.smoke`. The tests walk the path from the connection to the export, change metrics and the period on an established connection and during an export, and go through the recovery screens. HealthKit, camera, Keychain and network operations are replaced with fictional records. The result bundle keeps a screenshot of every screen.

On a physical iPhone, enable **Settings → Developer → Enable UI Automation**, keep the phone unlocked and sign the app and the runner with your team.

```sh
xcodebuild -project ios/Octopus.xcodeproj -scheme OctopusSmoke \
  -destination 'platform=iOS,id=DEVICE' DEVELOPMENT_TEAM=TEAM test
```

To review a screen by hand, launch the Smoke app with these options. They exist only in this configuration.

| Option | State |
| --- | --- |
| none | Step 1, connection |
| `--octopus-paired` | Step 2, metrics |
| `--octopus-exported` | Export screen after a finished export |
| `--octopus-open-metrics`, `--octopus-open-mac`, `--octopus-open-preview` | Opens the screen on top |
| `--octopus-outcome-NAME` | Result of an export: `success`, `empty`, `failure`, `waiting`, `rejected`, `limited` |
| `--octopus-reject-invitation` | The first scanned code is rejected |
| `--octopus-saved-locked`, `--octopus-saved-missing` | Recovery screens |
| `--octopus-slow` | Two seconds per step of an export |
