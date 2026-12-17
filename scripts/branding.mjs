// SPDX-License-Identifier: AGPL-3.0-or-later
// Run from the repository root with Node, Inkscape and ImageMagick 6.
import { execFileSync } from 'node:child_process';
import { mkdirSync, mkdtempSync, readFileSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';

const master = readFileSync('assets/logo/vector/logo.svg', 'utf8');
const defs = master.match(/<defs>[\s\S]*<\/defs>/)[0];
const tmp = mkdtempSync(join(tmpdir(), 'aura-icons-'));
process.on('exit', () => rmSync(tmp, { recursive: true, force: true }));

function svg(size, body) {
  return `<svg xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink"
    width="${size}" height="${size}" viewBox="0 0 ${size} ${size}">${defs}${body}</svg>`;
}
function use(id, transform = '') {
  return `<use xlink:href="#${id}" transform="${transform}"/>`;
}
function render(source, width, file, opaque = false) {
  mkdirSync(dirname(file), { recursive: true });
  const png = execFileSync('inkscape', ['--pipe', '--export-type=png',
    '--export-width=' + width, '--export-filename=-'], {
    input: source, maxBuffer: 16 * 1024 * 1024, stdio: 'pipe',
  });
  execFileSync('convert', ['png:-', '-strip', (opaque ? 'PNG24:' : 'PNG32:') + file], { input: png });
}

const tile = svg(240, use('rounded'));
const mark = svg(240, use('mark'));
const mono = svg(240, use('mono'));
const bg = svg(108, '<rect width="108" height="108" fill="url(#tile)"/>');
// Optical centre (120,115.4), with both ends inside the 66dp safe circle.
const adaptive = id => svg(108, use(id, 'translate(17.4 18.8) scale(.305)'));
const notification = svg(24, use('mono', 'translate(-3.6 -3) scale(.13)'));
// Android 12 uses a 288dp canvas with a 192dp visible circle.
const light = svg(288, use('rounded', 'translate(88 88) scale(.46666667)'));
const dark = svg(288, use('mark', 'translate(72 75) scale(.6)'));
const res = 'android/app/src/main/res';
for (const [density, scale] of Object.entries({mdpi: 1, hdpi: 1.5, xhdpi: 2, xxhdpi: 3, xxxhdpi: 4})) {
  const dir = `${res}/drawable-${density}`;
  render(master, 48 * scale, `${res}/mipmap-${density}/ic_launcher.png`, true);
  render(bg, 108 * scale, dir + '/ic_launcher_background.png', true);
  render(adaptive('mark'), 108 * scale, dir + '/ic_launcher_foreground.png');
  render(adaptive('mono'), 108 * scale, dir + '/ic_launcher_monochrome.png');
  render(notification, 24 * scale, dir + '/notifications_icon.png');
  render(light, 288 * scale, dir + '/splash.png');
  render(dark, 288 * scale, `${res}/drawable-night-${density}/splash.png`);
}
render(master, 1024, 'assets/logo/img/logo.png', true);
render(bg, 1080, 'assets/logo/img/logo_background.png', true);
render(adaptive('mark'), 1080, 'assets/logo/img/logo_foreground.png');
render(adaptive('mono'), 1080, 'assets/logo/img/logo_mono.png');
render(tile, 1024, 'assets/logo/img/logo_standalone.png');
render(mark, 512, 'assets/logo/mini/logo_mini.png');
render(mono, 512, 'assets/logo/mini/logo_mono_mini.png');
render(tile, 256, 'assets/logo/mini/logo_tile.png');
render(master, 512, 'android/fastlane/metadata/android/en-US/images/logo.png', true);

for (const os of ['ios', 'macos']) {
  const dir = os + '/Runner/Assets.xcassets/AppIcon.appiconset/';
  const catalog = JSON.parse(readFileSync(dir + 'Contents.json', 'utf8'));
  for (const {size, scale, filename} of catalog.images) {
    if (!filename) continue;
    render(os === 'ios' ? master : tile, parseFloat(size) * parseFloat(scale), dir + filename, os === 'ios');
  }
}
for (const scale of [1, 2, 3]) {
  const suffix = scale === 1 ? '' : '@' + scale + 'x';
  render(mark, 144 * scale, 'ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage' + suffix + '.png');
}
render(tile, 512, 'snap/gui/fluffychat.png');
render(tile, 16, 'web/favicon.png');
for (const px of [16, 32, 48, 192, 512]) {
  render(tile, px, `web/icons/Icon-${px}.png`);
  if (px >= 192) render(master, px, `web/icons/Icon-maskable-${px}.png`, true);
}
render(notification, 96, 'web/icons/notification-badge.png');
const frames = [16, 24, 32, 48, 64, 128, 256].map(px => {
  const frame = join(tmp, px + '.png');
  render(tile, px, frame);
  return frame;
});
execFileSync('convert', [...frames, '-strip', 'windows/runner/resources/app_icon.ico']);
