#!/bin/bash
# Tests and builds dist/tiktokeditor-v<version>: a web app that runs without Flutter or this project.
set -e
cd "$(dirname "$0")"
version=$(sed -n "s/^const appVersion = '\(.*\)';/\1/p" lib/config/version.dart)
[ -n "$version" ] || { echo "No version found in lib/config/version.dart"; exit 1; }
out="dist/tiktokeditor-v$version"
[ ! -e "$out" ] || { echo "$out already exists. Raise the version or move it away first."; exit 1; }

dart analyze
flutter test
flutter build web --release --no-web-resources-cdn --no-wasm-dry-run

# Built aside, so a failed run never leaves a folder that looks finished.
mkdir -p dist
work=$(mktemp -d dist/.building-XXXXXX)
trap 'rm -rf "$work"' EXIT
mkdir "$work/skills"
dart compile exe bin/server.dart -o "$work/server"
cp -R build/web "$work/web"
for skill in $(sed -n "s/^ *skillFolder: '\([a-z0-9-]*\)',/\1/p" lib/config/video_styles.dart); do
  mkdir "$work/skills/$skill"
  cp -R "skills/$skill/SKILL.md" "skills/$skill/references" \
    "skills/$skill/scripts" "$work/skills/$skill/"
done
# Styles learned from example videos. They use the rules of product-video-style.
for style in skills/*/style.json; do
  [ ! -e "$style" ] || cp -R "$(dirname "$style")" "$work/skills/"
done
cp CHANGELOG.md LICENSE "$work/"
cat > "$work/start.sh" <<'START'
#!/bin/bash
# Runs tiktokeditor. Open the address it prints; press Control-C to stop.
cd "$(dirname "$0")"
WEB_DIR=web STYLE_SKILLS_DIR=skills exec ./server
START
chmod +x "$work/start.sh"
cp "Start tiktokeditor.command" "$work/"
chmod 755 "$work"
mv "$work" "$out"
echo "Built $out"
