#!/usr/bin/env python3
"""Re-pack an APK with maximum deflate compression, then zipalign + re-sign it.

Usage: shrink_apk.py IN.apk OUT.apk

Why: Godot's exporter leaves a lot of data lightly compressed or stored. Re-zipping
(what phone "APK signer" apps do) can cut the file a lot without changing any
code or assets. Rules kept so the APK still installs:
  * resources.arsc stays STORED (Android 11+ requires it for modern targetSdk).
  * native libs (.so) stay STORED when the manifest says extractNativeLibs=false
    (they must be page-aligned then); otherwise they are compressed too.
  * the old signature (META-INF) is dropped and a new one is made by apksigner.
Prints a size breakdown so the result can be judged from the CI log.
"""
import os, re, subprocess, sys, zipfile, glob, shutil, tempfile

src, dst = sys.argv[1], sys.argv[2]
sdk = os.environ.get("ANDROID_HOME") or os.environ.get("ANDROID_SDK_ROOT") or "/usr/local/lib/android/sdk"
bt = sorted(glob.glob(os.path.join(sdk, "build-tools", "*")))[-1]
print("build-tools:", bt)

def sh(args, **kw):
    return subprocess.run(args, check=True, text=True, capture_output=True, **kw).stdout

# Does the manifest require stored native libs?
extract_false = False
try:
    tree = sh([os.path.join(bt, "aapt2"), "dump", "xmltree", "--file", "AndroidManifest.xml", src])
    m = re.search(r"extractNativeLibs[^\n]*", tree)
    print("manifest extractNativeLibs:", m.group(0) if m else "(not set -> default true)")
    extract_false = bool(m and re.search(r"=(false|0x0)\b", m.group(0)))
except Exception as e:
    print("could not read manifest (%s); keeping .so STORED to be safe" % e)
    extract_false = True

tmp = tempfile.mkdtemp()
packed = os.path.join(tmp, "packed.apk")
by_group = {}
with zipfile.ZipFile(src) as zin, zipfile.ZipFile(packed, "w") as zout:
    for info in zin.infolist():
        name = info.filename
        if name.startswith("META-INF/") and re.search(r"\.(SF|RSA|DSA|EC)$|MANIFEST\.MF$", name):
            continue
        data = zin.read(name)
        if info.is_dir():
            continue
        keep_stored = name == "resources.arsc" or (extract_false and name.endswith(".so"))
        zi = zipfile.ZipInfo(name, date_time=(2020, 1, 1, 0, 0, 0))
        zi.external_attr = info.external_attr
        if keep_stored:
            zi.compress_type = zipfile.ZIP_STORED
            zout.writestr(zi, data)
        else:
            zi.compress_type = zipfile.ZIP_DEFLATED
            zout.writestr(zi, data, compresslevel=9)
        g = "native libs" if name.endswith(".so") else ("assets (.pck etc.)" if name.startswith("assets/") else "other")
        a = by_group.setdefault(g, [0, 0, 0])
        a[0] += info.compress_size; a[1] += len(data)
        a[2] += 0

print("\nBreakdown (before -> uncompressed size):")
for g, (c, u, _) in by_group.items():
    print("  %-20s %8.1f MB compressed before, %8.1f MB uncompressed" % (g, c / 1e6, u / 1e6))

aligned = os.path.join(tmp, "aligned.apk")
sh([os.path.join(bt, "zipalign"), "-p", "-f", "4", packed, aligned])
sh([os.path.join(bt, "apksigner"), "sign",
    "--ks", os.environ["GODOT_ANDROID_KEYSTORE_RELEASE_PATH"],
    "--ks-key-alias", os.environ["GODOT_ANDROID_KEYSTORE_RELEASE_USER"],
    "--ks-pass", "pass:" + os.environ["GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD"],
    "--out", dst, aligned])
print(sh([os.path.join(bt, "apksigner"), "verify", "--verbose", dst]))
print("zipalign check:", subprocess.run([os.path.join(bt, "zipalign"), "-c", "4", dst]).returncode == 0)
print("SIZE  before: %.1f MB   after: %.1f MB" % (os.path.getsize(src) / 1e6, os.path.getsize(dst) / 1e6))
shutil.rmtree(tmp, ignore_errors=True)
