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

# 1) The platform predicate must accept Linux. Upstream v14.0.1 dropped the
#    `omarchy` parameter, so probe the modern signature first and fall back to
#    the old one, keeping this script valid either side of that change.
cat > "$tmp/CheckOmarchy.java" <<'JAVA'
import java.lang.reflect.Method;

public final class CheckOmarchy {
  public static void main(String[] args) throws Exception {
    Class<?> type = Class.forName("com.metrolist.desktop.utils.DesktopPlatformSupportKt");
    Method method;
    boolean supported;
    try {
      // v14.0.1 and later: (osName, windowsBuild)
      method = type.getMethod("isDesktopPlatformSupported", String.class, int.class);
      supported = (boolean) method.invoke(null, "Linux", 0);
    } catch (NoSuchMethodException modernSignatureMissing) {
      // v14.0.0 and earlier: (osName, windowsBuild, omarchy)
      method = type.getMethod("isDesktopPlatformSupported", String.class, int.class, boolean.class);
      supported = (boolean) method.invoke(null, "Linux", 0, true);
    }
    if (!supported) {
      throw new AssertionError("Omarchy is still blocked by isDesktopPlatformSupported");
    }
    System.out.println("isDesktopPlatformSupported accepts Linux");
  }
}
JAVA

javac -d "$tmp" "$tmp/CheckOmarchy.java"
java -cp "$tmp:$tmp/squashfs-root/lib/app/*" CheckOmarchy

# 2) The startup gate must no longer consult isOmarchy. This is the check that
#    matters: since v14.0.1 the platform predicate above is already Omarchy-safe,
#    so on its own it would pass against a tree where the gate is fully live.
#    Inspect MainKt's constant pool for a reference to isOmarchy instead -- that
#    follows the gate wherever upstream moves it.
command -v unzip >/dev/null || { echo "unzip is required" >&2; exit 1; }
main_class=com/metrolist/desktop/MainKt.class
unzip -Z1 "$jar" "$main_class" >/dev/null 2>&1 || {
  echo "$main_class not found in $jar; refusing to pass without checking it" >&2
  exit 1
}
if unzip -p "$jar" "$main_class" | grep -aq 'isOmarchy'; then
  echo "startup gate still references isOmarchy" >&2
  exit 1
fi
echo "startup gate no longer references isOmarchy"
