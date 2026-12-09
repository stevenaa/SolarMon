# SolarMon

A native macOS SwiftUI + Swift Charts application for monitoring real-time solar activity and space weather using public NOAA Space Weather Prediction Center (SWPC) and NASA SDO telemetry.

## Features
- **Menu Bar Live Monitor**: Displays current X-ray flare class and Planetary Kp index in the macOS menu bar with a quick-glance popover.
- **GOES X-Ray Flux (0.1–0.8 nm)**: 24-hour logarithmic chart with C1, M1, and X1 flare thresholds and current/peak flare classification.
- **Planetary Kp Index**: Color-coded 3-hour geomagnetic activity bars with G1–G5 storm classification.
- **Real-Time Solar Wind & IMF**: L1 upstream solar wind speed (km/s), proton density (p/cm³), and interplanetary magnetic field (`Bt` / `Bz` in nT).
- **NOAA R/S/G Scales**: Current Radio Blackout (R), Solar Radiation (S), and Geomagnetic Storm (G) scale badges.
- **Live Solar Disk Imagery**: Switchable GOES SUVI (195 Å, 131 Å, 304 Å) and NASA SDO HMI sunspot imagery.

## Requirements
- macOS 14.0+
- Swift 6.0+ (Command Line Tools or Xcode)

## Run & Test
```bash
# Run self-tests
swift run SolarMonSelfTest

# Run directly
swift run SolarMon

# Or package as a macOS .app bundle
chmod +x scripts/bundle_app.sh
./scripts/bundle_app.sh
open build/SolarMon.app
```
