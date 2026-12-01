#!/usr/bin/env python3
"""编译后、codesign 之前，校正浮词（基于 Textream iOS）主 App 产物的 Info.plist。

单 target 独立 App（TextreamiOS），无键盘 / 无 Widget 扩展。
工程为原生 .xcodeproj（非 XcodeGen），GENERATE_INFOPLIST_FILE=YES，产物 plist
已合并 TextreamiOS-Info.plist 的权限与方向字段；本脚本只校正身份类关键字段，
并继承构建元数据（MinimumOSVersion / DTXxx / 图标名等）。

必须在 codesign 之前执行，否则 _CodeSignature/CodeResources 哈希对不上。
"""
import plistlib
import sys
from pathlib import Path

APP_ID = "app.mulberry6323.twilight7904"
APP_NAME = "浮词"
EXEC = "TextreamiOS"

BUILD_META_KEYS = (
    "MinimumOSVersion", "DTPlatformName", "DTPlatformVersion",
    "DTPlatformBuild", "DTSDKName", "DTSDKBuild", "DTXcode",
    "DTXcodeBuild", "DTCompiler", "BuildMachineOSBuild",
    "CFBundleSupportedPlatforms", "UIDeviceFamily", "CFBundleInfoDictionaryVersion",
    "CFBundleShortVersionString", "CFBundleVersion",
    "UISupportedInterfaceOrientations", "UISupportedInterfaceOrientations~ipad",
    "UILaunchScreen", "CFBundleIconName", "CFBundleIcons", "CFBundleIcons~ipad",
    "UIRequiredDeviceCapabilities",
)

REQUIRED = {
    "CFBundleDevelopmentRegion": "zh-Hans",
    "CFBundleDisplayName": APP_NAME,
    "CFBundleIdentifier": APP_ID,
    "CFBundleExecutable": EXEC,
    "CFBundleInfoDictionaryVersion": "6.0",
    "CFBundleName": APP_NAME,
    "CFBundlePackageType": "APPL",
    "CFBundleSignature": "????",
    "LSRequiresIPhoneOS": True,
}

PERMISSION_KEYS = (
    "NSCameraUsageDescription",
    "NSMicrophoneUsageDescription",
    "NSPhotoLibraryAddUsageDescription",
    "NSPhotoLibraryUsageDescription",
    "NSSpeechRecognitionUsageDescription",
)


def patch(prod_path):
    generated = plistlib.loads(Path(prod_path).read_bytes())
    print("[诊断] 原有顶层键: %s" % sorted(generated.keys()))
    result = dict(REQUIRED)
    for key in BUILD_META_KEYS:
        if key in generated and key not in result:
            result[key] = generated[key]
    # 保留源 plist 带入的权限文案与其它业务键
    for key, value in generated.items():
        if key not in result:
            result[key] = value
    Path(prod_path).write_bytes(plistlib.dumps(result, fmt=plistlib.FMT_XML,
                                               sort_keys=True))
    return result


def verify(data):
    print("[主 app] CFBundleIdentifier = %s" % data.get("CFBundleIdentifier"))
    print("[主 app] CFBundleExecutable = %s" % data.get("CFBundleExecutable"))
    print("[主 app] CFBundlePackageType= %s" % data.get("CFBundlePackageType"))
    print("[主 app] CFBundleDisplayName= %s" % data.get("CFBundleDisplayName"))
    print("[主 app] MinimumOSVersion   = %s" % data.get("MinimumOSVersion"))
    print("[主 app] CFBundleIconName   = %s" % data.get("CFBundleIconName"))
    ok = True
    if data.get("CFBundleIdentifier") != APP_ID or data.get("CFBundlePackageType") != "APPL":
        print("[FATAL] BundleID / 包类型不对")
        ok = False
    if data.get("CFBundleExecutable") != EXEC:
        print("[FATAL] 缺主程序 %s" % EXEC)
        ok = False
    for key in PERMISSION_KEYS:
        if not data.get(key):
            print("[警告] 缺权限说明 %s" % key)
    if not data.get("NSMicrophoneUsageDescription"):
        ok = False
    if not data.get("NSSpeechRecognitionUsageDescription"):
        ok = False
    return ok


def main():
    app = Path("../build/Build/Products/Release-iphoneos/TextreamiOS.app")
    app_plist = app / "Info.plist"
    if not app_plist.exists():
        print("[FATAL] 找不到 %s，先确认 xcodebuild 产物名是 TextreamiOS.app" % app_plist)
        sys.exit(1)

    main_app = patch(app_plist)
    (app / "PkgInfo").write_bytes(b"APPL????")

    if not verify(main_app):
        sys.exit("[FATAL] Info.plist 关键字段校验失败，终止构建")
    print("[OK] 浮词 Info.plist 已校正并通过自检（单 target，无扩展）")


if __name__ == "__main__":
    main()
