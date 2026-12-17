"""Run Flutter on Android and preserve native screenshots as each UI arrives."""
from pathlib import Path
import re
import subprocess

out = Path('docs/screenshots/demo')
out.mkdir(parents=True, exist_ok=True)
process = subprocess.Popen(
    ['flutter', 'drive', '--driver=integration_test/readme_gallery_driver.dart',
     '--target=integration_test/readme_gallery_test.dart', '-d', 'emulator-5554'],
    stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, bufsize=1,
)
for line in process.stdout:
    print(line, end='', flush=True)
    match = re.search(r'GALLERY_READY_(home|insights|analytics|history|milestones|timer)\b', line)
    if match:
        name = match.group(1)
        image = subprocess.check_output(['adb', '-s', 'emulator-5554', 'exec-out', 'screencap', '-p'])
        assert image.startswith(b'\x89PNG\r\n\x1a\n')
        (out / f'{name}.png').write_bytes(image)
        print(f'Saved native screenshot: {name}', flush=True)
raise SystemExit(process.wait())
