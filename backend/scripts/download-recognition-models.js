const fs = require('node:fs/promises');
const path = require('node:path');
const crypto = require('node:crypto');
const root = path.join(__dirname, '../models');
const sources = [
  { repo: 'Heliosoph/mobilenetv2-onnx', revision: 'c0ec47a7c78d4a60f37c2cd8c65d6bd5e5e6289c', files: ['mobilenetv2-12.onnx', 'imagenet-classes.json', 'LICENSE.md'] },
];
async function main() {
  await fs.mkdir(root, { recursive: true });
  let manifest = [];
  try { manifest = JSON.parse(await fs.readFile(path.join(root,'manifest.json'),'utf8')).filter(item => item.source === 'user-trained model'); } catch (error) { if (error.code !== 'ENOENT') throw error; }
  for (const source of sources) {
    const metadata = await fetch(`https://huggingface.co/api/models/${source.repo}/revision/${source.revision}?blobs=true`).then(r => { if (!r.ok) throw Error(`Metadata: ${r.status}`); return r.json(); });
    for (const file of source.files) {
      const url = `https://huggingface.co/${source.repo}/resolve/${source.revision}/${file}`;
      const expected = metadata.siblings.find(s => s.rfilename === file)?.lfs?.sha256;
      let buffer;
      try { buffer = await fs.readFile(path.join(root, file)); } catch {}
      if (!expected || !buffer || crypto.createHash('sha256').update(buffer).digest('hex') !== expected) {
        const response = await fetch(url);
        if (!response.ok) throw Error(`${file}: HTTP ${response.status}`);
        buffer = Buffer.from(await response.arrayBuffer());
      }
      const sha256 = crypto.createHash('sha256').update(buffer).digest('hex');
      if (expected && expected !== sha256) throw Error(`Checksum mismatch: ${file}`);
      await fs.writeFile(path.join(root, file), buffer);
      manifest.push({ file, url, sha256, bytes: buffer.length });
      console.log(`Downloaded ${file} (${buffer.length} bytes)`);
    }
  }
  await fs.writeFile(path.join(root, 'manifest.json'), JSON.stringify(manifest, null, 2) + '\n');
}
main().catch(error => { console.error(error.message); process.exitCode = 1; });
