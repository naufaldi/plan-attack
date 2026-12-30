#!/usr/bin/env bash
# Build the four runtime files used by the site on Linux x86-64.
# The editor still exports all game code and resources into index.pck.
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
mkdir -p "$root/.tools" "$root/build/web-runtime"
work=$(mktemp -d "$root/.tools/web-XXXXXX")
trap 'rm -rf "$work"' EXIT
cd "$work"
export HOME="$work" TMPDIR="$work"

unpack() {
    curl --fail --location --retry 3 --silent --show-error "$2" -o "$1.tar"
    echo "$3  $1.tar" | sha256sum --check
    mkdir "$1"
    tar -xf "$1.tar" -C "$1" --strip-components=1
}

unpack engine https://github.com/godotengine/godot/releases/download/4.8-stable/godot-4.8-stable.tar.xz \
    c2686fa37cee39830d25424722d9d17a2c942e062efab5792cc0faeae43303d4
unpack sdk https://codeload.github.com/emscripten-core/emsdk/tar.gz/35ff8a6d150541276abbc6bae512ca90bcfbe220 \
    b1d10c3d4a5dc714cc558622f9828f591635aec3f9172a63925f0a71280ec07a
sdk/emsdk install 6.0.12
sdk/emsdk activate 6.0.12

# Limit Python dependencies to pinned Linux wheels for 3.11 through 3.13.
python3 -m pip install --target "$work/python" --only-binary=:all: --no-deps --require-hashes -r /dev/stdin <<'REQ'
scons==4.10.1 --hash=sha256:bd9d1c52f908d874eba92a8c0c0a8dcf2ed9f3b88ab956d0fce1da479c4e7126
zstandard==0.25.0 --hash=sha256:9300d02ea7c6506f00e627e287e0492a5eb0371ec1670ae852fefffa6164b072 --hash=sha256:5a56ba0db2d244117ed744dfa8f6f5b366e14148e00de44723413b2f3938a902 --hash=sha256:8e735494da3db08694d26480f1493ad2cf86e99bdd53e8e9771b2752a5c0246a
REQ

# Scope all compiler settings to the build. JavaScriptBridge supplies browser saves
# and the pixel ratio. Keep it even though the game never calls eval().
cd engine
env PATH="$work/sdk/upstream/emscripten:$PATH" EM_CONFIG="$work/sdk/.emscripten" \
    PYTHONPATH="$work/python" python3 "$work/python/bin/scons" -j"$(nproc)" \
    platform=web build_profile="$root/tools/web-profile.json" target=template_release threads=no optimize=size_extra lto=full \
    use_closure_compiler=yes javascript_eval=yes deprecated=no builtin_certs=no \
    disable_3d=yes disable_advanced_gui=yes disable_navigation_2d=yes disable_physics_2d=yes \
    brotli=no modules_enabled_by_default=no module_gdscript_enabled=yes \
    module_freetype_enabled=yes module_text_server_fb_enabled=yes module_webp_enabled=yes \
    module_ogg_enabled=yes module_vorbis_enabled=yes

for suffix in js wasm audio.worklet.js audio.position.worklet.js; do
    cp "bin/.web_zip/godot.$suffix" "$root/build/web-runtime/index.$suffix"
done
