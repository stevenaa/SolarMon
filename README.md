# SolarMon

A native macOS SwiftUI + Swift Charts application for monitoring real-time solar activity and space weather using public NOAA Space Weather Prediction Center (SWPC), NASA SDO, and SOHO telemetry.

## Features
- **Solar Activity Tab**:
  - **Space Weather Overview & NOAA Scales**: Live Radio Blackout (`R`), Solar Radiation (`S`), and Geomagnetic Storm (`G`) scale badges alongside a plain-English space weather summary.
  - **KPI Summary Cards**: Current X-ray flare class & 24h peak, Planetary Kp index, L1 solar wind speed & density, IMF `Bz`/`Bt`, and 10.7 cm solar radio flux (`F10.7`).
  - **Interactive Charts (with Hover Inspection)**:
    - **GOES X-Ray Flux (0.1–0.8 nm)**: 24-hour logarithmic chart with `C1`, `M1`, and `X1` flare thresholds.
    - **Planetary Kp Index & 3-Day Forecast**: Observed Kp bars alongside 3-day SWPC forecast bars and `G1` storm threshold.
    - **Real-Time Solar Wind & IMF Bz**: L1 upstream solar wind speed (`km/s`) and southward magnetic field (`nT`).
    - **GOES Proton Flux (≥10 MeV)**: Radiation storm monitor with `S1` (10 pfu) and `S2` (100 pfu) thresholds.
- **Solar & Aurora Tab**:
  - **Solar Disk & Coronagraph**: Switchable GOES SUVI (195 Å, 131 Å, 304 Å), NASA SDO HMI sunspots, and SOHO LASCO C2/C3 coronagraphs.
  - **OVATION Aurora Forecast**: Dedicated Northern and Southern Hemisphere aurora oval forecast panel.
  - **Flares, Regions & Alerts**: 7-day GOES flare log, NOAA active sunspot region classifications, and official SWPC alerts/watches feed.
- **Radio Propagation Tab**:
  - **HF & 6m Band Conditions**: Daytime and nighttime propagation estimates (`80m–40m`, `30m–20m`, `17m–15m`, `12m–10m`, `6m`) derived from `F10.7`, `Kp`, and `R`/`S` scales, plus estimated MUF.
  - **NOAA D-RAP Global Absorption Map**: Real-time D-region HF attenuation map.
  - **VLF / SuperSID Beacons**: Reference VLF transmitters (`NAA`, `NLK`, `NML`, `NPM`, `GQD`, `DHO38`) with live SID flare impact status.
- **Notifications, Themes & State Persistence**: Optional macOS threshold alerts (`M`/`X` flares, `Kp ≥ 5`, `Bz ≤ -10 nT`), System/Light/Dark appearance modes, configurable auto-refresh (`1m`, `5m`, `15m`), persisted preferences (including active tab), and cached telemetry on relaunch.

## Architecture
- `Sources/SolarMonCore`: Models, NOAA SWPC async client, HF propagation evaluator, and observable state store with `UserDefaults` + JSON cache persistence.
- `Sources/SolarMon`: SwiftUI + Swift Charts macOS dashboard (`Solar Activity`, `Solar & Aurora`, and `Radio Propagation` tabs).
- `Sources/SolarMonSelfTest`: Automated unit test suite for decoders, propagation logic, and state persistence.

## Requirements
- macOS 14.0+
- Swift 6.0+ (Command Line Tools or Xcode)

## Run, Test & Package
```bash
# Run self-tests
swift run SolarMonSelfTest

# Run directly
swift run SolarMon

# Package as a macOS .app bundle with custom icon
chmod +x scripts/bundle_app.sh
./scripts/bundle_app.sh
open dist/SolarMon.app

# Package as a distributable .dmg
chmod +x scripts/bundle_dmg.sh
./scripts/bundle_dmg.sh
open dist/SolarMon.dmg
```

## License
MIT License — see [LICENSE](LICENSE).
