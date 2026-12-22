set -eu
cd "$(dirname "$0")"
cache="${GROVE_CACHE:-${TMPDIR:-/tmp}/grove-motion-cache}"
compile() {
    swiftc -module-cache-path "$cache" Scene.swift Movie.swift Portable.swift "$@"
}
if [ "${1:-}" = test ]; then
    temp=$(mktemp -d)
    trap 'rm -f "$temp/test" "$temp/sample.mov"; rmdir "$temp"' EXIT
    compile Tests.swift -o "$temp/test"
    "$temp/test" "$temp/sample.mov"
    exit
fi
app="../Grove Motion.app"
if [ "${1:-}" = run ]; then app="${TMPDIR:-/tmp}/GroveMotion-$(id -u)/Grove Motion.app"; fi
mkdir -p "$app/Contents/MacOS"
cp Info.plist "$app/Contents/"
mkdir -p "$app/Contents/Resources"
pwd > "$app/Contents/Resources/project.txt"
compile AI.swift App.swift -o "$app/Contents/MacOS/GroveMotion"
xattr -cr "$app"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
if [ "${1:-}" = run ]; then open "$app" || exec "$app/Contents/MacOS/GroveMotion"; fi
