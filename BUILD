load("@rules_apple//apple:ios.bzl", "ios_application")

# Main application library - Objective-C part
objc_library(
    name = "KevsMoQObjCLib",
    srcs = glob([
        "kevsios/KevsMoQ/*.m",
        "kevsios/KevsMoQ/**/*.m",
    ]),
    hdrs = glob([
        "kevsios/KevsMoQ/*.h",
        "kevsios/KevsMoQ/**/*.h",
    ]),
    copts = [
        "-fobjc-arc",
        "-fmodules",
        "-Wno-deprecated-declarations",
    ],
    sdk_frameworks = [
        "UIKit",
        "WebKit",
        "AVFoundation",
        "CoreMedia",
        "CoreVideo",
        "Metal",
        "MetalKit",
        "CoreText",
        "CoreGraphics",
        "QuartzCore",
        "Foundation",
        "MobileCoreServices",
    ],
)

# Main application library - Objective-C++ part
objc_library(
    name = "KevsMoQObjCppLib",
    srcs = glob([
        "kevsios/KevsMoQ/*.mm",
        "kevsios/KevsMoQ/**/*.mm",
    ]),
    hdrs = glob([
        "kevsios/KevsMoQ/**/*.hpp",
    ]),
    copts = [
        "-std=c++20",
        "-fobjc-arc",
        "-fmodules",
        "-Wno-deprecated-declarations",
    ],
    deps = [":KevsMoQObjCLib"],
)

# Alias for the whole library
alias(
    name = "KevsMoQLib",
    actual = ":KevsMoQObjCppLib",
)

# iOS Application
ios_application(
    name = "KevsMoQ",
    bundle_id = "com.pyrmontbrewery.KevsMoQ",
    families = [
        "iphone",
        "ipad",
    ],
    infoplists = ["kevsios/KevsMoQ/Info.plist"],
    minimum_os_version = "17.0",
    provisioning_profile = None,  # Use automatic signing for simulator
    resources = glob([
        "kevsios/KevsMoQ/Resources/**",
        "kevsios/KevsMoQ/Assets.xcassets/**",
        "kevsios/KevsMoQ/Base.lproj/**",
    ]),
    visibility = ["//visibility:public"],
    deps = [":KevsMoQLib"],
)

# Device build with provisioning profile
ios_application(
    name = "KevsMoQ_Device",
    bundle_id = "com.pyrmontbrewery.KevsMoQ",
    families = [
        "iphone",
        "ipad",
    ],
    infoplists = ["kevsios/KevsMoQ/Info.plist"],
    minimum_os_version = "17.0",
    # Set your provisioning profile path here, or use automatic signing
    # provisioning_profile = "//path/to:YourProfile.mobileprovision",
    resources = glob([
        "kevsios/KevsMoQ/Resources/**",
        "kevsios/KevsMoQ/Assets.xcassets/**",
        "kevsios/KevsMoQ/Base.lproj/**",
    ]),
    visibility = ["//visibility:public"],
    deps = [":KevsMoQLib"],
)

# Deploy to simulator target
genrule(
    name = "deploy_simulator",
    srcs = [":KevsMoQ"],
    outs = ["deploy_simulator.log"],
    cmd = """
        echo "🚀 Deploying to iOS Simulator..." > $@
        echo "========================================" >> $@

        # Get app bundle path
        APP_PATH=$$(echo $(locations :KevsMoQ) | grep -o '[^ ]*\\.app' | head -1)
        if [ -z "$$APP_PATH" ]; then
            echo "❌ ERROR: Could not find .app bundle" >> $@
            echo "Available files: $(locations :KevsMoQ)" >> $@
            exit 1
        fi

        # Convert to absolute path
        APP_PATH=$$(cd "$$(dirname "$$APP_PATH")" && pwd)/$$(basename "$$APP_PATH")
        echo "📦 App bundle: $$APP_PATH" >> $@

        # Get simulator name from environment or use default
        SIMULATOR_NAME=$${SIMULATOR_NAME:-iPhone 17 Pro}
        echo "🔍 Looking for simulator: $$SIMULATOR_NAME" >> $@

        # Get simulator UDID
        SIMULATOR_UDID=$$(xcrun simctl list devices available | grep "$$SIMULATOR_NAME" | head -1 | grep -o '[A-F0-9-]\\{36\\}')
        if [ -z "$$SIMULATOR_UDID" ]; then
            echo "❌ ERROR: Could not find simulator: $$SIMULATOR_NAME" >> $@
            echo "" >> $@
            echo "Available simulators:" >> $@
            xcrun simctl list devices available | grep -i iphone >> $@
            exit 1
        fi

        echo "✅ Found simulator UDID: $$SIMULATOR_UDID" >> $@

        # Boot simulator if not already booted
        echo "🔄 Booting simulator..." >> $@
        xcrun simctl boot $$SIMULATOR_UDID 2>/dev/null || echo "   Already booted" >> $@
        sleep 1

        # Open Simulator app
        open -a Simulator --args -CurrentDeviceUDID $$SIMULATOR_UDID 2>/dev/null || true
        sleep 1

        # Uninstall old version if exists
        echo "🗑️  Removing old installation..." >> $@
        xcrun simctl uninstall $$SIMULATOR_UDID com.pyrmontbrewery.KevsMoQ 2>/dev/null || true

        # Install app
        echo "📲 Installing app..." >> $@
        xcrun simctl install $$SIMULATOR_UDID $$APP_PATH >> $@ 2>&1
        if [ $$? -ne 0 ]; then
            echo "❌ ERROR: Installation failed" >> $@
            exit 1
        fi

        # Launch app
        echo "🚀 Launching app..." >> $@
        xcrun simctl launch --console $$SIMULATOR_UDID com.pyrmontbrewery.KevsMoQ >> $@ 2>&1
        if [ $$? -ne 0 ]; then
            echo "⚠️  WARNING: Launch returned non-zero status" >> $@
        fi

        echo "" >> $@
        echo "✅ Deployment complete!" >> $@
        echo "========================================" >> $@

        # Show success in console
        echo "✅ App deployed to $$SIMULATOR_NAME"
        cat $@
    """,
    local = 1,
    tags = ["manual"],
)

# Deploy to device target (requires codesigning)
genrule(
    name = "deploy_device",
    srcs = [":KevsMoQ_Device"],
    outs = ["deploy_device.log"],
    cmd = """
        echo "🚀 Deploying to iOS Device..." > $@
        echo "========================================" >> $@

        # Get app bundle path
        APP_PATH=$$(echo $(locations :KevsMoQ_Device) | grep -o '[^ ]*\\.app' | head -1)
        if [ -z "$$APP_PATH" ]; then
            echo "❌ ERROR: Could not find .app bundle" >> $@
            exit 1
        fi

        # Convert to absolute path
        APP_PATH=$$(cd "$$(dirname "$$APP_PATH")" && pwd)/$$(basename "$$APP_PATH")
        echo "📦 App bundle: $$APP_PATH" >> $@

        # Check for connected devices (try multiple methods)
        echo "🔍 Looking for connected devices..." >> $@

        # Try devicectl first (iOS 17+)
        DEVICE_UDID=$$(xcrun devicectl list devices 2>/dev/null | grep -E "iPhone|iPad" | grep -v "Simulator" | head -1 | grep -o '([A-F0-9-]\\{8\\}-[A-F0-9-]\\{4\\}-[A-F0-9-]\\{4\\}-[A-F0-9-]\\{4\\}-[A-F0-9-]\\{12\\})' | tr -d '()')

        # Fallback to xctrace
        if [ -z "$$DEVICE_UDID" ]; then
            DEVICE_UDID=$$(xcrun xctrace list devices 2>&1 | grep -E "iPhone|iPad" | grep -v "Simulator" | head -1 | grep -o '([A-F0-9-]\\{8\\}-[A-F0-9-]\\{4\\}-[A-F0-9-]\\{4\\}-[A-F0-9-]\\{4\\}-[A-F0-9-]\\{12\\})' | tr -d '()')
        fi

        # Use environment variable if set
        if [ -n "$$DEVICE_UDID_OVERRIDE" ]; then
            DEVICE_UDID="$$DEVICE_UDID_OVERRIDE"
            echo "📱 Using device from DEVICE_UDID_OVERRIDE: $$DEVICE_UDID" >> $@
        fi

        if [ -z "$$DEVICE_UDID" ]; then
            echo "❌ ERROR: No physical device connected" >> $@
            echo "" >> $@
            echo "Make sure your device is:" >> $@
            echo "  1. Connected via USB or WiFi" >> $@
            echo "  2. Paired with this Mac (check Xcode > Devices)" >> $@
            echo "  3. Has 'Connect via network' enabled (for WiFi)" >> $@
            echo "" >> $@
            echo "Available devices:" >> $@
            xcrun devicectl list devices 2>&1 >> $@ || xcrun xctrace list devices 2>&1 >> $@
            exit 1
        fi

        # Get device name
        DEVICE_NAME=$$(xcrun devicectl list devices 2>/dev/null | grep "$$DEVICE_UDID" | head -1 | awk '{print $$1}' || echo "Unknown Device")
        echo "✅ Found device: $$DEVICE_NAME ($$DEVICE_UDID)" >> $@

        # Code sign the app
        echo "🔐 Code signing app..." >> $@
        SIGN_SUCCESS=0

        # Try ad-hoc signing first
        codesign --force --sign - --timestamp=none --deep $$APP_PATH >> $@ 2>&1 && SIGN_SUCCESS=1

        # If ad-hoc fails, try to find a development identity
        if [ $$SIGN_SUCCESS -eq 0 ]; then
            echo "   Ad-hoc signing failed, trying development identity..." >> $@
            IDENTITY=$$(security find-identity -v -p codesigning | grep "iPhone Developer\\|Apple Development" | head -1 | grep -o '"[^"]*"' | tr -d '"')
            if [ -n "$$IDENTITY" ]; then
                echo "   Using identity: $$IDENTITY" >> $@
                codesign --force --sign "$$IDENTITY" --timestamp=none --deep $$APP_PATH >> $@ 2>&1 && SIGN_SUCCESS=1
            fi
        fi

        if [ $$SIGN_SUCCESS -eq 0 ]; then
            echo "⚠️  WARNING: Code signing may have issues" >> $@
            echo "Available identities:" >> $@
            security find-identity -v -p codesigning >> $@
        else
            echo "✅ Code signing successful" >> $@
        fi

        # Install using best available method
        echo "📲 Installing app on device..." >> $@
        INSTALL_SUCCESS=0

        # Method 1: Try devicectl (iOS 17+, preferred)
        if command -v devicectl &> /dev/null; then
            echo "   Trying devicectl..." >> $@
            xcrun devicectl device install app --device $$DEVICE_UDID $$APP_PATH >> $@ 2>&1 && INSTALL_SUCCESS=1
        fi

        # Method 2: Try ios-deploy if devicectl failed
        if [ $$INSTALL_SUCCESS -eq 0 ] && command -v ios-deploy &> /dev/null; then
            echo "   Trying ios-deploy..." >> $@
            ios-deploy --bundle $$APP_PATH --id $$DEVICE_UDID --justlaunch >> $@ 2>&1 && INSTALL_SUCCESS=1
        fi

        # Method 3: Try Xcode's simctl (may work for some cases)
        if [ $$INSTALL_SUCCESS -eq 0 ]; then
            echo "   Trying alternate installation method..." >> $@
            xcrun devicectl device process launch --device $$DEVICE_UDID --terminate-existing com.pyrmontbrewery.KevsMoQ >> $@ 2>&1 && INSTALL_SUCCESS=1
        fi

        if [ $$INSTALL_SUCCESS -eq 0 ]; then
            echo "❌ ERROR: Installation failed with all methods" >> $@
            echo "" >> $@
            echo "Try installing one of these tools:" >> $@
            echo "  brew install ios-deploy" >> $@
            echo "  Or ensure devicectl is available (Xcode 15+)" >> $@
            exit 1
        fi

        echo "" >> $@
        echo "✅ Deployment complete!" >> $@
        echo "========================================" >> $@

        # Show success in console
        echo "✅ App deployed to $$DEVICE_NAME"
        cat $@
    """,
    local = 1,
    tags = ["manual"],
)

# List available simulators
genrule(
    name = "list_simulators",
    outs = ["list_simulators.txt"],
    cmd = """
        echo "📱 Available iOS Simulators:" > $@
        echo "========================================" >> $@
        xcrun simctl list devices available | grep -E "iPhone|iPad" | grep "iOS" >> $@ || true
        echo "========================================" >> $@
        cat $@
    """,
    local = 1,
    tags = ["manual"],
)

# List connected devices
genrule(
    name = "list_devices",
    outs = ["list_devices.txt"],
    cmd = """
        echo "📱 Connected iOS Devices:" > $@
        echo "========================================" >> $@
        if command -v devicectl &> /dev/null; then
            xcrun devicectl list devices 2>&1 | grep -E "iPhone|iPad" | grep -v "Simulator" >> $@ || echo "No devices found" >> $@
        else
            xcrun xctrace list devices 2>&1 | grep -E "iPhone|iPad" | grep -v "Simulator" >> $@ || echo "No devices found" >> $@
        fi
        echo "========================================" >> $@
        cat $@
    """,
    local = 1,
    tags = ["manual"],
)

# Clean build artifacts
genrule(
    name = "clean",
    outs = ["clean.log"],
    cmd = """
        echo "🧹 Cleaning Bazel build artifacts..." > $@
        echo "Note: Run 'bazel clean' for a full clean" >> $@
        cat $@
    """,
    local = 1,
    tags = ["manual"],
)
