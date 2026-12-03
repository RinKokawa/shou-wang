"""Build a sideloadable APK from the official LÖVE 11.5 embed/no-recording template."""
import argparse
import hashlib
import os
import re
import shutil
import subprocess
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
APP_ID = 'io.github.rinkokawa.shouwang'
LABEL = '守·望'
ANDROID = 'http://schemas.android.com/apk/res/android'
TEMPLATE_SHA = 'c9d28a1e603b6b6067bf5abf16239e566e1c492c034e7da6c05f1f14f4f9b117'
APKTOOL_SHA = '56d59c524fc764263ba8d345754d8daf55b1887818b15cd3b594f555d249e2db'


def checked(path, sha):
    if hashlib.sha256(path.read_bytes()).hexdigest() != sha:
        raise SystemExit(f'Unexpected SHA-256: {path}')
    return str(path.resolve())


def customize(app, version, code):
    ET.register_namespace('android', ANDROID)
    manifest = ET.parse(app / 'AndroidManifest.xml')
    manifest.getroot().set('package', APP_ID)
    android = '{' + ANDROID + '}'
    for node in manifest.iter():
        for attr in ('name', 'authorities'):
            key = android + attr
            value = node.get(key, '')
            if value in ('org.love2d.android.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION',
                         'org.love2d.android.androidx-startup'):
                node.set(key, APP_ID + value[len('org.love2d.android'):])
        if node.tag in ('application', 'activity'):
            node.set(android + 'label', LABEL)
    # Keep the original Java class names; only the application's identity changes.
    manifest.write(app / 'AndroidManifest.xml', encoding='utf-8', xml_declaration=True)
    config = app / 'apktool.yml'
    yml = config.read_text(encoding='utf-8')
    for key, val in [('versionName', version), ('versionCode', str(code))]:
        yml, count = re.subn(rf'(?m)^  {key}: [^\n]+$', f'  {key}: {val}', yml)
        if count != 1:
            raise ValueError('Unexpected apktool.yml: ' + key)
    config.write_text(yml, encoding='utf-8')

    res = app / 'res'
    with Image.open(ROOT / 'artwork/icon.png') as src:
        for density, size in [('mdpi',48),('hdpi',72),('xhdpi',96),('xxhdpi',144),('xxxhdpi',192)]:
            src.resize((size,size), Image.Resampling.LANCZOS).save(res / f'drawable-{density}/love.png')
        # Adaptive foreground leaves a safe margin for the launcher's round/squircle mask.
        fg = Image.new('RGBA', (432,432))
        fg.alpha_composite(src.resize((224,224), Image.Resampling.LANCZOS), (104,104))
        (res / 'drawable-nodpi').mkdir(exist_ok=True)
        fg.save(res / 'drawable-nodpi/shouwang_foreground.png')
    (res / 'drawable-anydpi-v26').mkdir(exist_ok=True)
    (res / 'drawable-anydpi-v26/love.xml').write_text(
        f'<adaptive-icon xmlns:android="{ANDROID}"><background android:drawable="@color/shouwang_bg"/>'
        '<foreground android:drawable="@drawable/shouwang_foreground"/></adaptive-icon>', encoding='utf-8')
    (res / 'values/shouwang_colors.xml').write_text(
        '<resources><color name="shouwang_bg">#17232a</color></resources>', encoding='utf-8')

    assets = app / 'assets'
    for name in ('main.lua', 'main.love'):
        (assets / name).unlink()
    shutil.rmtree(assets / 'a')  # Sample games from the pinned template, not runtime code.
    # The 11.5 embed launcher reads the game directly from the APK's assets root.
    for lua in ROOT.glob('*.lua'):
        shutil.copyfile(lua, assets / lua.name)
    shutil.copytree(ROOT / 'assets', assets / 'assets')


def main():
    p = argparse.ArgumentParser(description=__doc__)
    for name in ('template', 'apktool', 'build-tools', 'keystore'):
        p.add_argument('--' + name, required=True, type=Path)
    p.add_argument('--alias', default='shouwang')
    p.add_argument('--version', default='0.1.0-preview.1')
    p.add_argument('--code', default=1, type=int)
    a = p.parse_args()
    if not re.fullmatch(r'[0-9][0-9A-Za-z.-]*', a.version) or a.code < 1:
        p.error('Invalid version name or version code')
    if not os.environ.get('SHOUWANG_KEYSTORE_PASS') or not a.keystore.is_file():
        p.error('Provide a signing keystore and SHOUWANG_KEYSTORE_PASS; do not commit either.')
    apktool = ['java', '-jar', checked(a.apktool, APKTOOL_SHA)]
    template = checked(a.template, TEMPLATE_SHA)
    signer = ['java', '-jar', str(a.build_tools.resolve() / 'lib/apksigner.jar')]
    align = a.build_tools.resolve() / ('zipalign.exe' if os.name == 'nt' else 'zipalign')
    dist = ROOT / 'dist'
    dist.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='shouwang-android-') as tmp:
        work = Path(tmp)
        def run(cmd): subprocess.run(cmd, cwd=work, check=True)
        run([*apktool, 'd', '-s', '-p', 'framework', '-o', 'app', template])
        customize(work / 'app', a.version, a.code)
        run([*apktool, 'b', '-p', 'framework', '-o', 'unsigned.apk', 'app'])
        run([align, '-f', '-p', '4', 'unsigned.apk', 'aligned.apk'])
        run([*signer, 'sign', '--ks', a.keystore.resolve(), '--ks-key-alias', a.alias,
             '--ks-pass', 'env:SHOUWANG_KEYSTORE_PASS', '--key-pass', 'env:SHOUWANG_KEYSTORE_PASS',
             '--out', 'signed.apk', 'aligned.apk'])
        run([*signer, 'verify', '--verbose', '--print-certs', 'signed.apk'])
        run([align, '-c', '-p', '4', 'signed.apk'])
        output = dist / f'shou-wang-{a.version}.apk'
        shutil.copyfile(work / 'signed.apk', output)
        digest = hashlib.sha256(output.read_bytes()).hexdigest()
        output.with_suffix('.apk.sha256').write_text(f'{digest}  {output.name}\n', encoding='ascii')
        print(output, digest)


if __name__ == '__main__':
    main()
