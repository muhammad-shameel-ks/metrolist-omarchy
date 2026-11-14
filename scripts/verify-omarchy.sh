#!/usr/bin/env bash
set -euo pipefail

app=${1:?usage: verify-omarchy.sh <AppImage>}
app=$(realpath "$app")
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

(
  cd "$tmp"
  "$app" --appimage-extract 'lib/app/*.jar' >/dev/null
)

jar=$(find "$tmp/squashfs-root/lib/app" -maxdepth 1 -type f -name 'desktopApp-*.jar' -print -quit)
[ -n "$jar" ] || { echo "desktopApp jar not found" >&2; exit 1; }

cat > "$tmp/CheckOmarchy.java" <<'JAVA'
public final class CheckOmarchy {
  public static void main(String[] args) throws Exception {
    Class<?> type = Class.forName("com.metrolist.desktop.utils.DesktopPlatformSupportKt");
    var method = type.getMethod("isDesktopPlatformSupported", String.class, int.class, boolean.class);
    boolean supported = (boolean) method.invoke(null, "Linux", 0, true);
    if (!supported) {
      throw new AssertionError("Omarchy is still blocked by isDesktopPlatformSupported");
    }
    System.out.println("Omarchy platform gate is disabled");
  }
}
JAVA

javac -d "$tmp" "$tmp/CheckOmarchy.java"
java -cp "$tmp:$tmp/squashfs-root/lib/app/*" CheckOmarchy
