import plistlib, zipfile, sys, os
ipa = sys.argv[1]
z = zipfile.ZipFile(ipa)
names = z.namelist()
app = [n for n in names if n.endswith("/Info.plist") and n.startswith("Payload/")][0]
a = plistlib.loads(z.read(app))
print("plist:", app)
for k in ("CFBundleIdentifier", "CFBundleDisplayName", "CFBundleExecutable", "CFBundleName",
          "CFBundlePackageType", "CFBundleShortVersionString", "CFBundleVersion", "MinimumOSVersion"):
    print(f"  {k} = {a.get(k)}")
print("  icon:", a.get("CFBundleIconName"))
print("  mic:", bool(a.get("NSMicrophoneUsageDescription")),
      "speech:", bool(a.get("NSSpeechRecognitionUsageDescription")),
      "camera:", bool(a.get("NSCameraUsageDescription")))
binp = "Payload/TextreamiOS.app/TextreamiOS"
b = z.read(binp)
print("  magic:", b[:4].hex(), "arm64:", b[:4] == b"\xcf\xfa\xed\xfe")
print("  Assets.car:", any(n.endswith("Assets.car") for n in names))
print("  top:", sorted(set(n.split('/')[0] for n in names)))
print("  CodeSignature:", [n for n in names if "_CodeSignature" in n])
