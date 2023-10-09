> # 🐙 Octopus
>
> iOS app for [LifeOS](https://github.com/lifeosm) from [OctoLab](https://www.octolab.org/).

**See your health history on iPhone. Bring it to your Mac with indexit.**

Octopus reads the HealthKit types you choose and shows how much history is visible for the period you choose. Browse sleep stages and nighttime vitals on your iPhone. Pair with an [indexit](https://github.com/lifeosm/indexit) receiver to send selected metrics over your local network.

[Website and guide](https://octopus.octolab.org/) · [Local documentation preview](docs/README.md)

Part of the [LifeOS](https://github.com/lifeosm) Data Governance series. Choose what leaves your iPhone and bring it directly to your Mac.

## Quick start

1. Open `ios/Octopus.xcodeproj` in Xcode 27.3 or newer. Select your development team and run Octopus on an iPhone with iOS 27 or newer.
2. On your Mac, open [indexit](http://indexit.localhost:17840/), go to **Apple → Apple Health** and start the receiver. Scan its QR code with Octopus.
3. Choose the metrics, pick a period and tap **Export to Mac**. Change either of them at any time without pairing again.

The receiver command `indexit apple health receive` requires an indexit build with Health sync. See the [receiver setup guide](ios/README.md#pair-with-indexit).

## Development

Run the synthetic history and sync tests from the repository root.

```sh
ios/Tests/run.sh
```

See the [iOS development guide](ios/README.md) for simulator builds, signing, and background delivery. The default configuration syncs while Octopus is open.
