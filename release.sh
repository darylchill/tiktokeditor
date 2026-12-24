#!/bin/bash
# Tests and builds dist/tiktokeditor-v<version>: a web app that runs without Flutter or this project.
set -e
cd "$(dirname "$0")"
version=$(sed -n "s/^const appVersion = '\(.*\)';/\1/p" lib/src/version.dart)
[ -n "$version" ] || { echo "No version found in lib/src/version.dart"; exit 1; }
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
for skill in $(sed -n "s/^ *skillFolder: '\(.*\)',/\1/p" lib/src/styles.dart); do
  mkdir "$work/skills/$skill"
  cp -R "../.claude/skills/$skill/SKILL.md" "../.claude/skills/$skill/references" \
    "../.claude/skills/$skill/scripts" "$work/skills/$skill/"
done
cp CHANGELOG.md "$work/"
cat > "$work/start.sh" <<'START'
#!/bin/bash
# Runs tiktokeditor. Open the address it prints; press Control-C to stop.
cd "$(dirname "$0")"
WEB_DIR=web STYLE_SKILLS_DIR=skills exec ./server
START
chmod +x "$work/start.sh"
chmod 755 "$work"
mv "$work" "$out"
echo "Built $out"
