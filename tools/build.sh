#!/bin/bash
# Baut Windows-ZIP, Linux-ZIP und Android-APK gleichzeitig: tools/build.sh 0.1.0 [windows|linux|android]
# Der App-Schlüssel liegt außerhalb des Repos (SCHLUESSEL). Er darf nie wechseln, sonst installiert Android keine Updates mehr.
set -eu
version=${1:?Version fehlt}; only=${2:-}
[[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Version als 1.2.3 angeben"; exit 1; }
root=$(cd "$(dirname "$0")/.." && pwd)
godot=${GODOT:-/d/DevCache/godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe}
keys=${SCHLUESSEL:-/d/DevCache/godot/chromeprotocol}
export APPDATA=${GODOT_DATEN:-$(cygpath -w /d/DevCache/godot/portable)}
IFS=. read -r a b c <<< "$version"
code=$((a * 1000000 + b * 1000 + c + 1))
sed -i "s/^config\/version=.*/config\/version=\"$version\"/" "$root/project.godot"
sed -i "s/^version\/name=.*/version\/name=\"$version\"/; s/^version\/code=.*/version\/code=$code/" "$root/export_presets.cfg"
out=$root/build; mkdir -p "$out"; touch "$out/.gdignore"
"$godot" --headless --path "$(cygpath -m "$root")" --import > "$out/import.log" 2>&1

one() {
	local dir=$out/kopie-$1; rm -rf "$dir"; mkdir -p "$dir"
	(cd "$root" && tar cf - --exclude=./build --exclude=./.git .) | tar xf - -C "$dir"
	if [ "$1" = windows ]; then
		rm -rf "$out/windows"; mkdir -p "$out/windows"
		"$godot" --rendering-method forward_plus --path "$(cygpath -m "$dir")" --export-release Windows "$(cygpath -m "$out/windows/ChromeProtocol.exe")" > "$out/windows.log" 2>&1
		rm -f "$out/ChromeProtocol-$version-windows-x86_64.zip"
		(cd "$out/windows" && python -c "import sys,zipfile
z=zipfile.ZipFile(sys.argv[1],'w',zipfile.ZIP_DEFLATED,compresslevel=9)
[z.write(f) for f in ('ChromeProtocol.exe','ChromeProtocol.pck')]" "../ChromeProtocol-$version-windows-x86_64.zip")
	elif [ "$1" = linux ]; then
		rm -rf "$out/linux"; mkdir -p "$out/linux"
		"$godot" --rendering-method forward_plus --path "$(cygpath -m "$dir")" --export-release Linux "$(cygpath -m "$out/linux/ChromeProtocol.x86_64")" > "$out/linux.log" 2>&1
		rm -f "$out/ChromeProtocol-$version-linux-x86_64.zip"
		# Ausführrecht mitgeben, das kennt Windows nicht
		(cd "$out/linux" && python -c "import sys,zipfile
z=zipfile.ZipFile(sys.argv[1],'w',zipfile.ZIP_DEFLATED,compresslevel=9)
for f,m in (('ChromeProtocol.x86_64',0o100755),('ChromeProtocol.pck',0o100644)):
    i=zipfile.ZipInfo.from_file(f); i.create_system=3; i.external_attr=m<<16; i.compress_type=zipfile.ZIP_DEFLATED
    z.writestr(i,open(f,'rb').read())" "../ChromeProtocol-$version-linux-x86_64.zip")
	else
		GODOT_ANDROID_KEYSTORE_RELEASE_PATH=$(cygpath -m "$keys/chromeprotocol.keystore") \
		GODOT_ANDROID_KEYSTORE_RELEASE_USER=chromeprotocol \
		GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=$(cat "$keys/passwort.txt") \
			"$godot" --rendering-method mobile --path "$(cygpath -m "$dir")" --export-release Android "$(cygpath -m "$out/ChromeProtocol-$version-android.apk")" > "$out/android.log" 2>&1
	fi
	rm -rf "$dir"
}

if [ -n "$only" ]; then
	one "$only"
else
	jobs=()
	for system in windows linux android; do one $system & jobs+=($!); done
	for job in "${jobs[@]}"; do wait "$job"; done
fi
grep -hE "ERROR|WARNING: .*export" "$out"/{windows,linux,android}.log 2>/dev/null | sort | uniq -c || true
(cd "$out" && ls -la *.zip *.apk 2>/dev/null && sha256sum *.zip *.apk 2>/dev/null)
