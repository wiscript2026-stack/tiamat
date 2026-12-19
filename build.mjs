// Build a single offline file. Source HTML can also be opened directly for development.
import { readFileSync, writeFileSync } from 'node:fs';
const file = name => new URL(name, import.meta.url);
const read = name => readFileSync(file(name), 'utf8');
const embed = (name, mime) => 'data:' + mime + ';base64,' + readFileSync(file(name)).toString('base64');
const fontDir = '../node_modules/@fontsource-variable/noto-sans-kr/';
const template = read('src/index.html');
const scripts = ['effects', 'game'].map(name => read('src/' + name + '.js')).join('\n');
const glyphs = new Set(Array.from(template + scripts, c => c.codePointAt(0)).filter(c => c >= 0x3000));
const fonts = read(fontDir + 'wght.css').match(/@font-face\s*{[^}]+}/g).filter(rule =>
  rule.match(/U\+[\da-f-]+/gi).some(range => {
    const [start, end = start] = range.slice(2).split('-').map(n => parseInt(n, 16));
    for (const cp of glyphs) if (start <= cp && cp <= end) return true;
    return false;
  })
).join('\n').replace(/url\(\.\/files\/([^)]+)\)/g, (_, f) => 'url(' + embed(fontDir + 'files/' + f, 'font/woff2') + ')');
const html = template
  .replace('<link rel="stylesheet" href="screen.css">', () => '<style>' + fonts + '\n' + read('src/screen.css') + '</style>')
  .replace('../assets/awakening.png', () => embed('assets/awakening.png', 'image/png'))
  .replace(/ *<script defer[^\n]+\n/g, '')
  .replace('</body>', () => '<script>\n' + scripts.replace(/<\/script/gi, '<\\/script') + '\n</script>\n</body>')
  .replace('</html>', () => '<!-- Noto Sans KR\n' + read(fontDir + 'LICENSE').replaceAll('--', '—') + '\n-->\n</html>');
writeFileSync(file('index.html'), html);
console.log('Tiamat/index.html · ' + (Buffer.byteLength(html)/1048576).toFixed(2) + ' MiB');
