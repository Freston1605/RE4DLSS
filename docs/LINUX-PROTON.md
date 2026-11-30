# RE4DLSS on Linux and Proton

This fork of RE4DLSS 2.0.0 contains experimental compatibility fixes for Resident Evil 4 Remake under Proton. It is not an official upstream release or a fix for a broken graphics session.

## Test the plugin

1. Install the upstream [RE4DLSS 2.0.0 release](https://github.com/GreatDanish1026/RE4DLSS/releases/tag/v2.0.0) and a REFramework build that supports plugin API 1.15. Keep the signed FidelityFX runtimes and the `reframework/autorun/RE4DLSS.lua` companion script. Do not stack this plugin with the 1.x ReShade add-on or another upscaler or frame-generation proxy.
2. Close the game, back up `reframework/plugins/RE4DLSS.dll`, and replace it with the plugin built from this fork. Keep the game's `local_config.ini` intact.
3. Preserve your normal Steam launch options and make sure they load REFramework. For an installation without an existing Wine DLL override, the usual Steam launch option is `WINEDLLOVERRIDES="dinput8=n,b" %command%`.
4. Turn on the game's **FidelityFX Super Resolution 2**. Start with **Frame generation** off in the RE4DLSS section of the REFramework menu. Confirm you can see and use the game title screen, not only the REFramework overlay.
5. Select **FSR 3.1 / FSR 4** as the upscaler and **FSR 2x** as the frame-generation mode in that same section. Restart the game and compare the picture and frame pacing with frame generation off. Turn it back off and restart if startup, HUD rendering, or gameplay regresses.

If the RE4DLSS menu section is missing, first check the plugin path and `re2_framework_log.txt` for whether REFramework loaded `RE4DLSS.dll`; the overlay alone does not prove it did. If Proton reports `Surface is not supported for presentation`, troubleshoot the display stack first. In testing, nested Gamescope on Wayland provided a hardware-backed Xwayland surface when the desktop's Xwayland lacked DRI3. That workaround does not repair the desktop session, and the normal Steam launch path was not part of the controlled A/B.

## What the fork changes

- Resolves original D3D12/DXGI methods for vtables wrapped by REFramework, and preserves the FidelityFX swapchain methods needed by frame generation during configure, presentation, resizing, and release.
- Recognizes alternate FSR 2 pass IDs observed on Steam build `22377325` without replacing the original IDs.
- Finds the scene camera in descriptor-table constant buffers when needed for frame generation. It bounds the search and retains existing projection validation.

## Build the plugin on Linux

The helper builds `bin/RE4DLSS.dll` with the Windows MSVC tools under Wine in a rootless Podman container. Provide an image based on [msvc-wine](https://github.com/mstorsjo/msvc-wine) with Wine, a shell, and the x64 `cl` and linker wrappers in `/opt/msvc/bin/x64`. The tested image uses MSVC 14.52 and Windows SDK 10.0.26100.0, including x64 `fxc.exe` in the SDK's standard directory under `/opt/msvc/Windows Kits/10/bin/`. Obtain and use the Microsoft tools under their license; the fork does not redistribute them.

From the repository root, run:

```sh
RE3DLSS_BUILD_IMAGE=IMAGE_NAME sh scripts/build-plugin-linux.sh
```

Replace `IMAGE_NAME` with the local image tag. If unset, the script looks for `localhost/re3dlss-build:msvc14.52-sdk26100`. To compile without linking, add `--check`. AMD and NVIDIA runtime DLLs are separate from the build and are not included in this fork.

## Validation and limits

An isolated startup comparison used REFramework API 1.15, Proton-CachyOS, an AMD Radeon RX 9070 XT (RADV), and nested Gamescope. At 1280×720, with a 60 FPS game cap and FSR 4.1.2 Quality, Gamescope measured about 60 composited frames per second with frame generation off and about 120 with FidelityFX frame generation 4.0.2 on. The frame-generation run tagged 539 frames in its first reporting window. Neither run recorded a REFramework exception. The RE Engine logo and the RE4DLSS overlay were visible in both runs. The picture went dark after the logo, and neither run established that the game reached its title menu. These results validate startup frame generation, not playability. HUD separation, long gameplay, and other Proton or driver combinations are not validated.

A control run with the RE4DLSS plugin and its companion script removed from the same isolated game copy also produced a dark frame. The remaining startup symptom is not specific to RE4DLSS or frame generation in that launcher. The underlying cause was not isolated; REFramework and Proton were still present in the control.

Relevant `RE4DLSS.log` markers include `FSR running`, `SceneInfo found`, `FSR frame generation on`, and a nonzero `tags set` count. Check a visible, responsive game image as well as the log before treating the setup as working.
