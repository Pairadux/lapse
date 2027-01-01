# Default recipe: list available commands
default:
    @just --list

# Run the app with Supabase credentials
run *args:
    flutter run --dart-define-from-file=env.json {{args}}

# Run on a specific device (e.g., just device chrome)
device target:
    flutter run --dart-define-from-file=env.json -d {{target}}

# Build release APK
build-apk:
    flutter build apk --dart-define-from-file=env.json

# Create the Android upload key and store it as GitHub secrets (once; back up what it prints)
android-keystore:
    #!/usr/bin/env bash
    set -euo pipefail
    dir="$HOME/.local/share/lapse-android-signing"
    keystore="$dir/lapse-upload.jks"
    if [ -e "$keystore" ]; then
        echo "$keystore already exists; not replacing it (builds signed with a new key can't update installed ones)." >&2
        exit 1
    fi
    mkdir -p "$dir"
    chmod 700 "$dir"
    LAPSE_KEYSTORE_PASSWORD=$(openssl rand -base64 24)
    export LAPSE_KEYSTORE_PASSWORD
    keytool -genkeypair -keystore "$keystore" -storetype PKCS12 -alias upload \
        -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Lapse" \
        -storepass:env LAPSE_KEYSTORE_PASSWORD
    printf '%s\n' "$LAPSE_KEYSTORE_PASSWORD" > "$dir/password.txt"
    chmod 600 "$keystore" "$dir/password.txt"
    base64 -w0 "$keystore" | gh secret set ANDROID_KEYSTORE_BASE64
    printf '%s' "$LAPSE_KEYSTORE_PASSWORD" | gh secret set ANDROID_KEYSTORE_PASSWORD
    echo "Upload key created and stored as GitHub secrets."
    echo "Back up both files (e.g. in your password manager): $keystore and $dir/password.txt"

# Build release iOS
build-ios:
    flutter build ios --dart-define-from-file=env.json

# Build macOS
build-macos:
    flutter build macos --dart-define-from-file=env.json

# Build Linux
build-linux:
    flutter build linux --dart-define-from-file=env.json

# Run all tests
test *args:
    flutter test {{args}}

# Run tests with coverage
test-coverage:
    flutter test --coverage

# Drive the real app on Linux (integration_test/) against a throwaway data folder, without Supabase
smoke *args:
    XDG_DATA_HOME=$(mktemp -d) flutter test integration_test -d linux {{args}}

# Test the server's sync rules: runs the migrations on an embedded Postgres (needs Node, not Docker; nothing remote)
test-db:
    #!/usr/bin/env bash
    set -euo pipefail
    cache="${XDG_CACHE_HOME:-$HOME/.cache}/lapse-test-db"
    npm install --silent --no-fund --no-audit --prefix "$cache" @electric-sql/pglite@0.6.4
    PGLITE="$cache/node_modules/@electric-sql/pglite/dist/index.js" node --test 'supabase/tests/*.test.mjs'

# Analyze code
analyze:
    flutter analyze

# Format code
format:
    dart format lib/ test/

# Clean build artifacts
clean:
    flutter clean && flutter pub get

# Get dependencies
pub-get:
    flutter pub get

# Check outdated packages
outdated:
    flutter pub outdated

# Draw the app icons, splash images and wordmark from their SVG files (needs resvg)
icons:
    #!/usr/bin/env bash
    set -euo pipefail
    draw() { resvg --width "$2" "assets/icons/$1.svg" "$3"; }
    draw icon-other 1024 assets/icons/icon-other.png
    draw icon-apple 1024 assets/icons/icon-apple.png
    draw icon-other 192 android/app/src/main/res/drawable/launch_icon.png
    draw icon-other 288 android/app/src/main/res/drawable-v21/launch_icon.png
    splash=ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage
    draw icon-other 192 "$splash.png"
    draw icon-other 384 "$splash@2x.png"
    draw icon-other 576 "$splash@3x.png"
    resvg --width 1280 assets/LapseLogo.svg assets/LapseLogo.png
    dart run flutter_launcher_icons

# Push pending Supabase migrations to the linked project (asks to confirm)
db-push:
    npx supabase db push --remote

# Reset the local Supabase stack (Docker) to a clean state
db-reset:
    npx supabase db reset

# Generate a migration from schema changes
db-diff name:
    npx supabase db diff --use-migra -f {{name}}

# Show migration status on the linked project (applied vs pending)
db-status:
    npx supabase migration list --remote

# Bump version: `just bump --minor`, `just bump 1.2.3`
# Add -m/--migration to also generate a Supabase min_app_version migration
# Add -n/--dry-run to preview changes without modifying anything
bump *args:
    #!/usr/bin/env bash
    set -euo pipefail
    current=$(grep '^version:' pubspec.yaml | sed 's/version: //' | cut -d'+' -f1)
    build=$(grep '^version:' pubspec.yaml | sed 's/version: //' | cut -d'+' -f2)
    IFS='.' read -r major minor patch <<< "$current"
    generate_migration=false
    dry_run=false
    version_action=""
    for arg in {{args}}; do
        case "$arg" in
            --major|--minor|--patch)
                if [ -n "$version_action" ]; then
                    echo "Error: cannot combine $version_action and $arg"; exit 1
                fi
                version_action="$arg"
                case "$arg" in
                    --major) major=$((major + 1)); minor=0; patch=0 ;;
                    --minor) minor=$((minor + 1)); patch=0 ;;
                    --patch) patch=$((patch + 1)) ;;
                esac
                ;;
            -m|--migration) generate_migration=true ;;
            -n|--dry-run) dry_run=true ;;
            --*|-*) echo "Unknown flag: $arg. Use --major/--minor/--patch, -m/--migration, -n/--dry-run, or a version string."; exit 1 ;;
            *)
                if [ -n "$version_action" ]; then
                    echo "Error: cannot combine $version_action and a version string"; exit 1
                fi
                version_action="$arg"
                IFS='.' read -r major minor patch <<< "$arg"
                ;;
        esac
    done
    if [ -z "$version_action" ]; then
        echo "Usage: just bump <version|--major|--minor|--patch> [-m|--migration] [-n|--dry-run]"
        exit 1
    fi
    new_version="${major}.${minor}.${patch}"
    new_build=$((build + 1))
    release_date=$(date -u +"%Y-%m-%d")
    if [ "$dry_run" = true ]; then
        echo "Dry run — no files will be modified"
        echo ""
        echo "Version: ${current}+${build} -> ${new_version}+${new_build}"
        echo ""
        echo "pubspec.yaml:"
        echo "  version: ${new_version}+${new_build}"
        echo ""
        echo "linux/packaging/co.lapseapp.Lapse.metainfo.xml:"
        echo "  + <release version=\"${new_version}\" date=\"${release_date}\">"
        if [ "$generate_migration" = true ]; then
            echo ""
            echo "Supabase migration:"
            echo "  + UPDATE public.app_config SET value = '${new_version}' WHERE key = 'min_app_version';"
        fi
        echo ""
        echo "Git: commit, tag v${new_version}, push"
        exit 0
    fi
    # -i.bak (not -i '') is the in-place form both GNU and BSD sed accept
    sed -i.bak "s/^version: .*/version: ${new_version}+${new_build}/" pubspec.yaml
    rm pubspec.yaml.bak
    metainfo="linux/packaging/co.lapseapp.Lapse.metainfo.xml"
    release_entry=$(mktemp)
    printf '    <release version="%s" date="%s">\n      <description>\n        <p>New release.</p>\n      </description>\n    </release>\n' "$new_version" "$release_date" > "$release_entry"
    sed -i.bak "/<releases>/r ${release_entry}" "$metainfo"
    rm "${metainfo}.bak"
    rm "$release_entry"
    files="pubspec.yaml $metainfo"
    if [ "$generate_migration" = true ]; then
        timestamp=$(date -u +"%Y%m%d%H%M%S")
        migration="supabase/migrations/${timestamp}_bump_min_app_version.sql"
        echo "UPDATE public.app_config SET value = '${new_version}' WHERE key = 'min_app_version';" > "$migration"
        files="$files $migration"
        echo "Generated migration: $migration"
    fi
    git add $files
    git commit -m "chore: bump version to ${new_version}+${new_build}"
    git tag "v${new_version}"
    git push && git push origin "v${new_version}"
    echo "Bumped to ${new_version}+${new_build} and pushed tag v${new_version}"
