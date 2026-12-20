#!/usr/bin/env bash
# 将上游源码包名 io.github.chimio.inxlocker 改为定制包名 com.custom.inxlocker
# 可重复执行；同步上游后调用本脚本即可重新应用改名
set -euo pipefail

OLD="io.github.chimio.inxlocker"
NEW="com.custom.inxlocker"
OLD_PATH="io/github/chimio/inxlocker"
NEW_PATH="com/custom/inxlocker"

# 1) 文本替换（跳过 .git 与本脚本自身）
grep -rl --exclude-dir=.git --exclude='rename-package.sh' "$OLD" . 2>/dev/null | while IFS= read -r f; do
  sed -i "s|$OLD|$NEW|g" "$f"
done

# 2) 移动 Java/Kotlin 源码目录
for base in app/src/main/java app/src/androidTest/java app/src/test/java; do
  if [ -d "$base/$OLD_PATH" ]; then
    mkdir -p "$base/com/custom"
    rm -rf "$base/$NEW_PATH" 2>/dev/null || true
    mv "$base/$OLD_PATH" "$base/$NEW_PATH"
    rmdir "$base/io/github/chimio" "$base/io/github" "$base/io" 2>/dev/null || true
  fi
done

# 3) 注入"版本号跟随上游"逻辑（同步会用上游 build.gradle.kts 覆盖，需重新应用）
python3 - <<'PYEOF'
p = "app/build.gradle.kts"
data = open(p, "rb").read().decode("utf-8")
if "upstreamVc" not in data:
    old = "        versionCode = gitCommitCountOrNull() ?: 12\r\n"
    if old not in data:
        old = "        versionCode = gitCommitCountOrNull() ?: 12\n"
        nl = "\n"
    else:
        nl = "\r\n"
    new = (
        "        val upstreamVc = try {" + nl +
        "            rootProject.file(\"version.properties\").readLines()" + nl +
        "                .firstOrNull { it.trim().startsWith(\"versionCode=\") }" + nl +
        "                ?.substringAfter(\"=\")?.trim()?.toIntOrNull()" + nl +
        "        } catch (_: Throwable) { null }" + nl +
        "        versionCode = upstreamVc ?: gitCommitCountOrNull() ?: 12" + nl
    )
    assert old in data, "versionCode line not found"
    data = data.replace(old, new, 1)
    open(p, "wb").write(data.encode("utf-8"))
    print("  已注入版本跟随逻辑")
else:
    print("  版本跟随逻辑已存在，跳过")
PYEOF

# 4) 兜底：确认没有旧包名残留
if grep -rl --exclude-dir=.git --exclude='rename-package.sh' "$OLD" . 2>/dev/null | grep -q .; then
  echo "ERROR: 仍有旧包名残留" >&2
  grep -rl --exclude-dir=.git --exclude='rename-package.sh' "$OLD" . >&2
  exit 1
fi

echo "OK: 包名已改为 $NEW"
