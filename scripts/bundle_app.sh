#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_DIR="$ROOT_DIR/build/SolarMon.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

echo "Building SolarMon (release)..."
swift build --package-path "$ROOT_DIR" -c release --disable-sandbox

BIN_PATH="$(swift build --package-path "$ROOT_DIR" -c release --disable-sandbox --show-bin-path)/SolarMon"

rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
cp "$BIN_PATH" "$MACOS_DIR/SolarMon"

# Generate AppIcon.icns using CoreGraphics + iconutil
ICONSET_DIR="$ROOT_DIR/build/AppIcon.iconset"
rm -rf "$ICONSET_DIR"
mkdir -p "$ICONSET_DIR"
ICON_PNG="$ROOT_DIR/build/icon_1024.png"

swift - "$ICON_PNG" << 'SWIFT'
import AppKit
import CoreGraphics
import Foundation

let outURL = URL(fileURLWithPath: CommandLine.arguments[1])
let size = 1024
let colorSpace = CGColorSpaceCreateDeviceRGB()
guard let ctx = CGContext(
    data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
    space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else { exit(1) }

let rect = CGRect(x: 0, y: 0, width: size, height: size)
let bgPath = CGPath(roundedRect: rect.insetBy(dx: 48, dy: 48), cornerWidth: 210, cornerHeight: 210, transform: nil)
ctx.addPath(bgPath)
ctx.clip()

let bgColors = [
    CGColor(red: 0.08, green: 0.09, blue: 0.16, alpha: 1.0),
    CGColor(red: 0.03, green: 0.03, blue: 0.07, alpha: 1.0)
] as CFArray
if let bgGrad = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0, 1]) {
    ctx.drawLinearGradient(bgGrad, start: CGPoint(x: 512, y: 1024), end: CGPoint(x: 512, y: 0), options: [])
}

let center = CGPoint(x: 512, y: 512)
let glowColors = [
    CGColor(red: 1.0, green: 0.55, blue: 0.1, alpha: 0.55),
    CGColor(red: 1.0, green: 0.3, blue: 0.0, alpha: 0.0)
] as CFArray
if let glow = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0, 1]) {
    ctx.drawRadialGradient(glow, startCenter: center, startRadius: 160, endCenter: center, endRadius: 430, options: [])
}

ctx.saveGState()
ctx.addEllipse(in: CGRect(x: 272, y: 272, width: 480, height: 480))
ctx.clip()
let sunColors = [
    CGColor(red: 1.0, green: 0.92, blue: 0.45, alpha: 1.0),
    CGColor(red: 1.0, green: 0.55, blue: 0.08, alpha: 1.0),
    CGColor(red: 0.92, green: 0.25, blue: 0.05, alpha: 1.0)
] as CFArray
if let sunGrad = CGGradient(colorsSpace: colorSpace, colors: sunColors, locations: [0, 0.55, 1]) {
    ctx.drawRadialGradient(sunGrad, startCenter: CGPoint(x: 450, y: 570), startRadius: 20, endCenter: center, endRadius: 250, options: [])
}
ctx.restoreGState()

if let cgImage = ctx.makeImage() {
    let rep = NSBitmapImageRep(cgImage: cgImage)
    if let data = rep.representation(using: .png, properties: [:]) {
        try? data.write(to: outURL)
    }
}
SWIFT

if [ -f "$ICON_PNG" ]; then
    for px in 16 32 128 256 512; do
        sips -z $px $px "$ICON_PNG" --out "$ICONSET_DIR/icon_${px}x${px}.png" >/dev/null
        px2=$((px * 2))
        sips -z $px2 $px2 "$ICON_PNG" --out "$ICONSET_DIR/icon_${px}x${px}@2x.png" >/dev/null
    done
    swift - "$ICONSET_DIR" "$RESOURCES_DIR/AppIcon.icns" << 'ICNS'
import Foundation

let iconsetDir = URL(fileURLWithPath: CommandLine.arguments[1])
let outURL = URL(fileURLWithPath: CommandLine.arguments[2])

let entries: [(String, String)] = [
    ("icp4", "icon_16x16.png"),
    ("ic11", "icon_16x16@2x.png"),
    ("icp5", "icon_32x32.png"),
    ("ic12", "icon_32x32@2x.png"),
    ("ic07", "icon_128x128.png"),
    ("ic13", "icon_128x128@2x.png"),
    ("ic08", "icon_256x256.png"),
    ("ic14", "icon_256x256@2x.png"),
    ("ic09", "icon_512x512.png"),
    ("ic10", "icon_512x512@2x.png")
]

var body = Data()
for (ostype, filename) in entries {
    let fileURL = iconsetDir.appendingPathComponent(filename)
    guard let pngData = try? Data(contentsOf: fileURL) else { continue }
    body.append(contentsOf: ostype.utf8)
    var chunkLen = UInt32(pngData.count + 8).bigEndian
    body.append(Data(bytes: &chunkLen, count: 4))
    body.append(pngData)
}

var icns = Data("icns".utf8)
var totalLen = UInt32(body.count + 8).bigEndian
icns.append(Data(bytes: &totalLen, count: 4))
icns.append(body)
try icns.write(to: outURL)
ICNS
    rm -rf "$ICONSET_DIR" "$ICON_PNG"
fi

cat > "$CONTENTS_DIR/Info.plist" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>SolarMon</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.steven.SolarMon</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>SolarMon</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
EOF

echo "Bundled: $APP_DIR"
echo "Run with: open \"$APP_DIR\""
