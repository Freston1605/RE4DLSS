#!/bin/sh
# Builds bin/RE4DLSS.dll (REFramework plugin, no ReShade) on Linux.
# Mirrors build.ps1 with MSVC cl.exe + fxc.exe under Wine in the mstorsjo/msvc-wine image,
# the same way scripts/build-plugin-linux.sh does for RE3DLSS.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
IMAGE=${RE3DLSS_BUILD_IMAGE:-localhost/re3dlss-build:msvc14.52-sdk26100}

if [ "${RE3DLSS_IN_CONTAINER:-0}" != "1" ]; then
    command -v podman >/dev/null 2>&1 || { echo "error: podman not found" >&2; exit 1; }
    podman image exists "$IMAGE" || { echo "error: image $IMAGE missing" >&2; exit 1; }
    exec podman run --rm --userns=keep-id \
        -v "$ROOT:/src:Z" -w /src \
        -e RE3DLSS_IN_CONTAINER=1 -e HOME=/tmp/re3dlss-winehome \
        -e RE3DLSS_DEFS="${RE3DLSS_DEFS:-}" \
        "$IMAGE" sh /src/scripts/build-plugin-linux.sh "$@"
fi

check=0
[ "${1:-}" = "--check" ] && check=1

FXC=${FXC:-/opt/msvc/Windows Kits/10/bin/10.0.26100.0/x64/fxc.exe}
CL_DIR=/opt/msvc/bin/x64
export WINEDEBUG=-all
export PATH="$CL_DIR:$PATH"
export HOME=${HOME:-/tmp/re3dlss-winehome}
mkdir -p "$HOME"
[ -d "$HOME/.wine" ] || wineboot -i >/dev/null 2>&1 || true

OBJ=bin/obj2
mkdir -p "$OBJ" bin
say() { printf '  %s\n' "$*"; }

# ---------------------------------------------------------------- shaders (fxc), as in build.ps1
shader() {
    say "fxc $5 -> $OBJ/$4"
    wine "$FXC" /nologo /T "$1" /E "$2" /O3 /Vn "$3" /Fh "$OBJ/$4" "src/$5" >/dev/null
}
shader cs_5_1 main kUiAlphaCs    ui_alpha_cs.h    ui_alpha.hlsl
shader cs_5_1 main kHudComposeCs hud_compose_cs.h hud_compose.hlsl
shader cs_5_1 main kGuideCs      guide_cs.h       guide.hlsl
shader cs_5_1 main kGuideViewCs  guide_view_cs.h  guide_view.hlsl

INC="/I src/rdx /I $OBJ /I src /I third_party/imgui /I third_party/reshade/include \
     /I third_party/dlss/include /I third_party/streamline/include \
     /I third_party/fidelityfx/api/include /I third_party/fidelityfx/upscalers/include \
     /I third_party/fidelityfx/framegeneration/include"

CFLAGS="/nologo /std:c++17 /O2 /EHsc /MT /W3 /D_CRT_SECURE_NO_WARNINGS /DNOMINMAX /DRD_NO_RESHADE ${RE3DLSS_DEFS:-}"

say "cl rdx_slots.c"
cl /nologo /c /O2 /MT /W3 /Fo"$OBJ/" src/rdx/rdx_slots.c

SOURCES="src/main.cpp src/upscaler.cpp src/dlss.cpp src/fsr.cpp src/framegen.cpp src/fsrfg.cpp \
         src/refplugin.cpp src/rdx/rdx_events.cpp src/rdx/rdx_track.cpp src/rdx/rdx_api.cpp \
         src/rdx/rdx_hooks.cpp src/rdx/rdx_overlay.cpp"

if [ "$check" = "1" ]; then
    say "cl -c (compile only)"
    # shellcheck disable=SC2086
    cl $CFLAGS $INC /Fo"$OBJ/" /c $SOURCES
    say "compile ok"
    exit 0
fi

say "cl link -> bin/RE4DLSS.dll"
# shellcheck disable=SC2086
cl $CFLAGS $INC /Fo"$OBJ/" $SOURCES "$OBJ/rdx_slots.obj" \
    user32.lib advapi32.lib ole32.lib d3d12.lib dxgi.lib third_party/dlss/lib/nvsdk_ngx_s.lib \
    /link /DLL /OUT:bin/RE4DLSS.dll /PDB:"$OBJ/RE4DLSS.pdb" /DEBUG /OPT:REF

ls -l bin/RE4DLSS.dll
sha256sum bin/RE4DLSS.dll
