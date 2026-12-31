# ofxMacOSScreenSaver

Build a macOS `.saver` bundle from an openFrameworks sketch. The addon uses AppKit's public ScreenSaver framework and openFrameworks' OpenGL renderers. Each active display has its own sketch, frame callbacks, and OpenGL context.

The current development baseline is Xcode 16 or newer, openFrameworks 0.12.1, and macOS 12 or newer. In a standard openFrameworks installation, place this addon under `addons/` and open `example/ScreenSaverOF.xcodeproj`. Build the `ScreenSaverOF` scheme. The example uses the prebuilt openFrameworks Debug or Release library for the selected configuration. In the OF_uricat checkout, `Projects/ScreenSaverOF` is the reference project. It contains a desktop preview, a Saver target, the editable `Saver/ConfigureSheet.xib`, and an AppKit smoke test.

## Convert an existing openFrameworks project

You will end up with two products that share the sketch. The desktop target still builds an `.app`. A separate **Saver** target builds a `.saver` that macOS loads and animates.

### 1. Build the desktop project and record its dependencies

Run the desktop sketch first. Note its OpenGL version from `main.cpp`, the addons it compiles, the libraries and frameworks it links, and the directories it expects under `bin/data`. Use these when configuring the Saver target. Build the openFrameworks library for the configuration and architecture you will use. From the openFrameworks root, for a Release saver:

```sh
xcodebuild -project libs/openFrameworksCompiled/project/osx/openFrameworksLib.xcodeproj \
  -target openFrameworks -configuration Release
```

Build the Debug configuration too if you plan to build a Debug saver. A convenient first check is to open [the addon example](example/ScreenSaverOF.xcodeproj) and build its **ScreenSaverOF** scheme. In OF_uricat, build **Saver** in `Projects/ScreenSaverOF` instead. The two examples use different relative paths to openFrameworks.

### 2. Add a screen saver target

1. Open the existing project's `.xcodeproj`. Choose **File → New → Target**, then choose **macOS → Other → Screen Saver** and name the target **Saver**. A **macOS → Bundle** target with the settings below also works. If Xcode added a sample view class, clear its Saver target membership. The addon's Objective-C++ view supplies the principal class.
2. Copy [the example Info.plist](example/Info.plist) into your project as `Saver/Info.plist`. In the **Saver** target's Build Settings, set the following for both Debug and Release.

   | Build setting | Value |
   | --- | --- |
   | Product Name | The name you want to see in Finder and System Settings |
   | Product Bundle Identifier | A unique reverse-DNS identifier, such as `com.example.FlowSaver` |
   | Wrapper Extension | `saver` |
   | Info.plist File | `Saver/Info.plist` |
   | Generate Info.plist File | `NO`, so the target uses the supplied file |
   | Objective-C Automatic Reference Counting | `YES` |
   | Code Signing Style | Manual for this local build |
   | Code Signing Identity | `-` for an ad-hoc development build |

3. Add these settings to the Saver target's `.xcconfig`, or set the equivalent values in Build Settings. In the copied plist, the `NSPrincipalClass` entry expands to this class name and `CFBundlePackageType` is `BNDL`.

   ```xcconfig
   SCREEN_SAVER_PRINCIPAL_CLASS = OFSaver_$(PRODUCT_BUNDLE_IDENTIFIER:c99extidentifier)
   GCC_PREPROCESSOR_DEFINITIONS = $(inherited) OF_SCREEN_SAVER SCREENSAVER_MAIN_CLASS=$(SCREEN_SAVER_PRINCIPAL_CLASS) SCREENSAVER_GLVIEW=$(SCREEN_SAVER_PRINCIPAL_CLASS)_GLView
   ```

   Keep these definitions on **Saver** so the desktop target continues to compile normally. If you use the Screen Saver target template, set its `INFOPLIST_KEY_NSPrincipalClass` to `$(SCREEN_SAVER_PRINCIPAL_CLASS)` or clear it so the copied plist supplies the value. After building, check that `NSPrincipalClass` in the bundle contains the expanded class name. [Xcode target setup](https://developer.apple.com/documentation/xcode/configuring-a-new-target-in-your-project/) and [build configuration files](https://developer.apple.com/documentation/xcode/adding-a-build-configuration-file-to-your-project).

### 3. Share the project code and dependencies

1. In the File inspector's **Target Membership**, add `ofApp.cpp` and supporting sketch sources to **Saver**. Keep `main.cpp` in the desktop target, including its `ofCreateWindow` and `ofRunApp` calls. With a synchronized `src/` folder, add a Saver membership exception for `main.cpp`. Confirm in **Saver → Build Phases → Compile Sources**.
2. Add the addon's [`src/`](src) directory to the project as a source reference. Include `ofxScreenSaver.mm`, `ofxScreenSaverGLView.mm`, `ofxScreenSaverWindow.mm`, and `ofxScreenSaverParameters.mm` in **Saver → Compile Sources**. Add the addon `src/` directory and the directory containing `ofApp.h` to Saver's **Header Search Paths**. The host includes `ofApp.h` to construct the sketch.
3. Inherit the same openFrameworks configuration the desktop target uses. In **Project → Info → Configurations**, either base Saver on that configuration or use a Saver `.xcconfig` that includes it. Carry over the C++ dialect, header paths, openFrameworks archive for the matching configuration, and linked libraries your sketch uses. Add **ScreenSaver.framework** in **Saver → Build Phases → Link Binary With Libraries**.
4. For each sketch addon, add its needed sources and headers to Saver and carry over the library or framework it links. Use `addons.make` as the dependency list, then verify the files and links in the Saver target. Keep desktop-specific dependencies in the desktop target. [Xcode build phases](https://developer.apple.com/documentation/xcode/customizing-the-build-phases-of-a-target).

### 4. Adapt the sketch to the saver host

Keep the existing creative code in `ofApp`. Change its base class in `ofApp.h` by building a saver-specific alias. The host offers **Options** once you add the panel in step 6.

```cpp
#include "ofMain.h"

#ifdef OF_SCREEN_SAVER
#include "ofxScreenSaverApp.h"
using SketchAppBase = ofxScreenSaverApp;
#else
using SketchAppBase = ofBaseApp;
#endif

class ofApp : public SketchAppBase {
public:
    void setup() override;
    void update() override;
    void draw() override;

#ifdef OF_SCREEN_SAVER
    void supplyWindowSettings(ofxScreenSaverWindowSettings & settings, bool isPreview) override;
#endif
};
```

In `ofApp.cpp`, match the OpenGL version from the existing desktop entry point. This example assumes the original sketch requests OpenGL 3.2. Choose 2.1 for a sketch that uses the compatibility renderer, or 4.1 if that is what the desktop sketch requests.

```cpp
#ifdef OF_SCREEN_SAVER
void ofApp::supplyWindowSettings(ofxScreenSaverWindowSettings & settings, bool) {
    settings.setGLVersion(3, 2);
}
#endif
```

- Keep shader, texture, and FBO initialization in `setup()`. Use `ofGetWidth()` and `ofGetHeight()` for the active framebuffer and rebuild size-dependent buffers in `windowResized()`.
- Move desktop-only controls, input-driven workflows, and device setup behind a desktop build guard when the animation can run independently. For example, substitute bundled footage for a live video input during the first saver build.
- Keep GL resources and mutable simulation state on `ofApp`. The host can instantiate one sketch per display. Stop sketch-owned threads and release resources in `exit()`, which runs with that view's context current.
- If the desktop `ofApp` assumes a GLFW window, initializes GUI backends, or starts services like RemoteUI, give Saver its own small `Saver/ofApp.h` and `Saver/ofApp.cpp`. Put that directory before the desktop `src/` in Saver's header search paths. Compile only the saver entry class plus the shared renderer and simulation in Saver. Keep the desktop `ofApp` and `main.cpp` in the desktop target. If shared sources use ofxTimeMeasurements only for timing macros, include `ofxTimeMeasurementsMacros.h` in the Saver build and define `TIME_MEASUREMENTS_DISABLED` to leave the profiler UI out of the bundle.
- For an instanced renderer that uses newer OpenGL features, start with a 4.1 core context (`settings.setGLVersion(4, 1)`) and conservative multisampling (`settings.numSamples = 0`). The addon explicitly attaches the context to its drawable before the timer drives OpenGL. With multiple displays, each view runs a separate simulation and allocates its own render targets. Set `OF_SAVER_RETINA=0` for one pixel per point while tuning a costly scene.

### 5. Package the assets, build, and install

1. Add `bin/data` to **Saver → Copy Bundle Resources** as a single folder reference called `data`. Keep shaders, textures, fonts, and settings in their original relative locations inside it. The bundle should contain `Contents/Resources/data/`. Keep loading assets with relative paths such as `image.load("images/particle.png")`. The addon sets the openFrameworks data path for saver callbacks. If the renderer only needs a subset of the desktop assets, add a **Copy Files** phase with destination **Resources** and subpath `data`, then add the relevant folder references. For example, a `shaders` folder reference becomes `Contents/Resources/data/shaders`.
2. Select the **Saver** scheme and choose **Product → Build**. Use **Product → Scheme → Manage Schemes** to find or create the scheme if needed. Right-click the `.saver` under **Products**, choose **Show in Finder**, and use **Show Package Contents** to check that `Contents/Info.plist`, `Contents/MacOS/<executable>`, and `Contents/Resources/data/` are present.
3. Double-click the `.saver` in Finder and install it for your user. In **System Settings → Screen Saver**, find it under **Other**, select it, and try Preview. Dismiss and reopen Preview, then test one real idle activation and dismissal. With all displays enabled, test mixed display resolutions if available. [Apple’s Screen Saver guide](https://support.apple.com/guide/mac-help/mchlp1227/mac).

### 6. Add the XIB Options sheet

1. Copy [`example/ConfigureSheet.xib`](example/ConfigureSheet.xib) into the project. Add it to **Saver → Copy Bundle Resources** so Xcode compiles it to `Contents/Resources/ConfigureSheet.nib`. If you override `hasConfigureSheet()`, return `true`.
2. Keep both display switches, the panel and the OK and Cancel connections in every saver. Replace the sample **Animation speed** and **Image size** menus with your sketch controls. For custom controls, declare `setupParameters()` and `reloadSSaverSettings()` as saver-only overrides in `ofApp.h`. In `ofApp.cpp`, include `ofxScreenSaverParameters.h` inside the `OF_SCREEN_SAVER` guard and implement both methods using the example below.
3. Rebuild and reinstall. Open **Options**, save a change, and reopen the panel to check that it persisted. Change it again and click **Cancel** to test that the saved value is restored. Restart the saver to verify that it reads the same value during setup.

## Options and sketch hooks

### Standard display controls

Every saver should offer these two checkboxes, even if it has no sketch-specific options. Edit [`example/ConfigureSheet.xib`](example/ConfigureSheet.xib) in the standalone example or `Projects/ScreenSaverOF/Saver/ConfigureSheet.xib` in OF_uricat. The [original ConfigureSheet.nib](example/data/ConfigureSheet.nib) shows the same outlet connections. The host loads the compiled XIB from the root of `Contents/Resources`.

In Interface Builder, keep File's Owner as `SCREENSAVER_MAIN_CLASS`. Connect the `NSPanel` to `configSheet`, **OK** to `okClick:` and **Cancel** to `cancelClick:`. Connect both checkboxes to File's Owner as shown below.

| Checkbox | Outlet | Tag | Preference key | Build default |
| --- | --- | --- | --- | --- |
| Show on all displays | `multiMonitorButton` | `1000` | `MultiScreen` | `OF_SAVER_ALL_DISPLAYS` |
| Use high resolution on Retina displays | `retinaButton` | `1001` | `wantsRetina` | `OF_SAVER_RETINA` |

The host reads and saves these switches through the outlets. Keep their tags outside the sketch range and leave them out of `ADD_SSAVER_PARAM`. Both build flags default to `0` unless defined by the target. Both examples enable Retina and start on the primary display only. Saved choices take precedence over the build flags.

**Show on all displays** runs a separate sketch on each display macOS supplies. With it off, only the primary display animates. System Settings previews always render on their host display. **Use high resolution on Retina displays** renders at the display’s backing scale. Turn it off for one pixel per point. After **OK**, a running preview in the same process recreates its drawable on the next frame if the Retina setting changed.

### Sketch controls

- Assign each sketch control a unique **control tag** from 1 through 999. In `setupParameters()`, register the tag, a stable preference key, and a typed default with `ADD_SSAVER_PARAM`. Sliders use integer or floating-point defaults. Checkboxes use Boolean defaults. Integer pop-ups use menu item indices by default. To store stable numeric values, give **every menu item** a distinct positive tag and register one of those tags as the default.
- For menus populated from disk, register a `std::string` default and set every menu item's `representedObject` to its stable string ID. The addon matches the saved string to that ID. The title can change independently. A string parameter on an `NSTextField` preserves empty input, which can represent an optional override.
- Read values with `GET_SSAVER_PARAM("key").get<T>()`. Saved values are available during `setup()`. Override `reloadSSaverSettings()` to apply settings after setup and after **OK**. The addon calls it with the sketch's GL context current. Opening Options can call `setupParameters()` before rendering starts, so register values there and allocate GL resources in `setup()`.
- Options use `ScreenSaverDefaults` with the bundle ID as the preference domain. Existing savers can keep an older domain with the `BUNDLE_IDENTIFIER` build definition. **Cancel** discards edits. Opening Options and starting the saver refresh preferences from disk so a reused macOS host picks up changes saved by another process.

For example, give a speed slider **control tag** `1` and a range of 50 to 200. Add a `float speed = 1.0f;` member to `ofApp`, and use it in the animation update.

```cpp
#ifdef OF_SCREEN_SAVER
void ofApp::setupParameters() {
    ADD_SSAVER_PARAM("SpeedPercent", 1, 100);
}

void ofApp::reloadSSaverSettings() {
    speed = GET_SSAVER_PARAM("SpeedPercent").get<int>() / 100.0f;
}
#endif
```

Override `hasConfigureSheet()` to disable the sheet for a sketch that ships the resource. Override `supplyWindowSettings()` to request a GL profile or framebuffer format. Use `windowResized()` for dimensions in framebuffer pixels and `exit()` for sketch-owned resource cleanup. On stop or detachment, the addon runs teardown with the view's context current before releasing it.

### Numeric fields and presets

An integer `NSTextField` can use the same control-tag binding as a slider. Give the field a `NumberFormatter` with integer input and a minimum and maximum. **OK** ends the current edit before reading the controls. Clamp saved values again in `reloadSSaverSettings()` since they can come from an older build or another process.

To combine presets with editable values, register the preset pop-up and each numeric field under separate keys. In the pop-up's action, fill in the fields for the chosen preset. A user can then edit a field before saving. Keep the action limited to updating the controls and leave persistence to **OK**. When the sheet reopens, the addon restores each saved field without running the preset action. In the sketch, apply the preset first and then the saved overrides.

SilverCurrent uses a bundle-specific `NSPopUpButton` subclass in `Projects/SilverCurrent/Saver/PresetMenu.mm`. Choosing a preset resets the Sardines and Sharks sliders. The two display switches keep their settings across preset changes.

Anemona2 uses the same XIB conventions. Its RemoteUI import is a separate work in progress.

## Verify rendered frames

A loaded shader, a running timer, and an existing `NSOpenGLView` can all coexist with a black preview if the context has no drawable attached. The [drawable smoke test](example/tests/drawable_smoke.m) reads pixels from two AppKit preview windows and checks rendering after resizing, hiding, stopping, and restarting a view. Run it from the addon root in a logged-in display session. The sample has a colored background, so it should produce a nonblack sample immediately.

```sh
xcodebuild -project example/ScreenSaverOF.xcodeproj -scheme ScreenSaverOF \
  -configuration Release -derivedDataPath ./Build/DrawableCheck \
  SAVER_GL_MAJOR=4 SAVER_GL_MINOR=1 ONLY_ACTIVE_ARCH=YES build
xcrun clang -fobjc-arc -Wno-deprecated-declarations -framework AppKit \
  -framework ScreenSaver -framework OpenGL example/tests/drawable_smoke.m -o /tmp/of-saver-drawable-smoke
/tmp/of-saver-drawable-smoke "$PWD/Build/DrawableCheck/Build/Products/Release/ScreenSaverOF.saver"
```

For a custom sketch that deliberately starts black, adapt the pixel check to sample visibly rendered content. Also test System Settings Preview and an idle activation, especially on more than one physical display.

### Dismissal on macOS Sonoma and later

The legacy host can keep a saver view alive after dismissal and omit its normal stop callback. For full-screen runs, the addon also listens for macOS's distributed `com.apple.screensaver.willstop` notification and stops the timer and releases the sketch and GL resources when it arrives. A hidden or ordered-out view releases its sketch on the next frame callback and checks for visibility at a reduced rate. Ordinary previews retain their own lifecycle. [Apple Developer Forums report](https://developer.apple.com/forums/thread/738547) and [dismissal notification behavior](https://wadetregaskis.com/how-to-make-a-macos-screen-saver/#stopping).

To verify a live install, dismiss the saver and check that CPU falls in Activity Monitor, then activate and dismiss it again. macOS may keep an idle `legacyScreenSaver` process available for later runs.

## Common build and install checks

| Symptom | Check |
| --- | --- |
| `ofApp.h` or `ofxScreenSaverApp.h` is missing | Check the sketch and addon header paths on the Saver target. |
| Undefined symbols from openFrameworks or an addon | Check the Saver target's sources, linked libraries and frameworks, and the architectures of the libraries. |
| The saver appears in System Settings and its preview is black | Check `NSPrincipalClass`, the GL profile, and the resource paths. Run the drawable smoke test to catch an incomplete default framebuffer even when shader compilation succeeds. |
| The Options button is absent | Check that the compiled `ConfigureSheet.nib` is at the root of `Contents/Resources` and that `hasConfigureSheet()` returns `true`. |
| Testing a rebuild still shows the previous version | Close System Settings after reinstalling. If the old code remains loaded, quit the stale `legacyScreenSaver` process in Activity Monitor and reopen System Settings. |

## Distribution

Use an ad-hoc signature for development. For external distribution, use Developer ID signing and notarization. A universal build requires both `arm64` and `x86_64` in openFrameworks and any linked libraries. Exercise Options, preview, idle activation and dismissal, and more than one physical display before distributing.

The addon is available under the [MIT License](https://opensource.org/license/mit).
