# Sourced by the scripts that need the macOS 27 SDK: a DEVELOPER_DIR already set is kept, otherwise
# Xcode-beta.app, else Xcode.app, else whatever xcode-select points at.
if [[ -z "${DEVELOPER_DIR:-}" ]]; then
  for xcode in /Applications/Xcode-beta.app /Applications/Xcode.app; do
    if [[ -d "$xcode/Contents/Developer" ]]; then DEVELOPER_DIR="$xcode/Contents/Developer"; break; fi
  done
  DEVELOPER_DIR="${DEVELOPER_DIR:-$(xcode-select -p)}"
fi
export DEVELOPER_DIR
