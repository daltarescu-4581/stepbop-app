#!/bin/sh
# Build phase: copies the gitignored Stepbop/Config/Secrets.plist into the app when it exists on this Mac.
# The demo account fields are always removed so they never ship. Never prints values.
SRC="${SRCROOT}/Stepbop/Config/Secrets.plist"
DEST="${TARGET_BUILD_DIR}/${UNLOCALIZED_RESOURCES_FOLDER_PATH}/Secrets.plist"
if [ -f "$SRC" ]; then
  cp "$SRC" "$DEST"
  /usr/libexec/PlistBuddy -c "Delete :DemoEmail" "$DEST" >/dev/null 2>&1 || true
  /usr/libexec/PlistBuddy -c "Delete :DemoPassword" "$DEST" >/dev/null 2>&1 || true
  echo "Secrets.plist bundled (demo fields removed)."
else
  rm -f "$DEST"
  echo "No Secrets.plist on this Mac: signed-out build only."
fi
