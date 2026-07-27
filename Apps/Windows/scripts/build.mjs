import { build } from 'esbuild';
import { cp, mkdir } from 'node:fs/promises';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const output = resolve(root, 'dist');

await mkdir(resolve(output, 'renderer'), { recursive: true });
await build({
  entryPoints: [resolve(root, 'src/renderer/app.js')],
  bundle: true,
  minify: true,
  sourcemap: false,
  platform: 'browser',
  target: ['chrome142'],
  outfile: resolve(output, 'renderer/app.js')
});

await Promise.all([
  cp(resolve(root, 'src/backup.cjs'), resolve(output, 'backup.cjs')),
  cp(resolve(root, 'src/main.cjs'), resolve(output, 'main.cjs')),
  cp(resolve(root, 'src/preload.cjs'), resolve(output, 'preload.cjs')),
  cp(resolve(root, 'src/renderer/index.html'), resolve(output, 'renderer/index.html')),
  cp(resolve(root, 'src/renderer/styles.css'), resolve(output, 'renderer/styles.css')),
  cp(resolve(root, 'assets/icon.png'), resolve(output, 'renderer/icon.png'))
]);

console.log(`Renderer built at ${output}`);
