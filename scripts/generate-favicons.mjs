// Needs png-to-ico, which isn't in package.json: npm i --no-save png-to-ico
import sharp from 'sharp'
import pngToIco from 'png-to-ico'
import { readFileSync, writeFileSync } from 'fs'
import { resolve, dirname } from 'path'
import { fileURLToPath } from 'url'

const __dirname = dirname(fileURLToPath(import.meta.url))
const publicDir = resolve(__dirname, '..', 'public')
const svgPath = resolve(publicDir, 'favicon.svg')
const svgBuffer = readFileSync(svgPath)
// Square corners: iOS and Android round these themselves.
const flatBuffer = readFileSync(resolve(__dirname, '..', 'design', 'app-icon-flat.svg'))

const sizes = [
  { name: 'favicon-16x16.png', size: 16 },
  { name: 'favicon-32x32.png', size: 32 },
  { name: 'apple-touch-icon.png', size: 180, flat: true },
  { name: 'android-chrome-192x192.png', size: 192, flat: true },
  { name: 'android-chrome-512x512.png', size: 512, flat: true },
]

async function generate() {
  // Generate PNGs
  for (const { name, size, flat } of sizes) {
    await sharp(flat ? flatBuffer : svgBuffer, { density: flat ? 72 : Math.max(300, size * 4) })
      .resize(size, size)
      .png()
      .toFile(resolve(publicDir, name))
    console.log(`  ✓ ${name} (${size}x${size})`)
  }

  // Generate .ico (contains 16x16 and 32x32)
  const ico16 = await sharp(svgBuffer, { density: 300 })
    .resize(16, 16)
    .png()
    .toBuffer()
  const ico32 = await sharp(svgBuffer, { density: 300 })
    .resize(32, 32)
    .png()
    .toBuffer()

  const icoBuffer = await pngToIco([ico16, ico32])
  writeFileSync(resolve(publicDir, 'favicon.ico'), icoBuffer)
  console.log('  ✓ favicon.ico (16+32)')

  console.log('\nDone! All favicons generated in public/')
}

generate().catch(err => {
  console.error('Error:', err)
  process.exit(1)
})
