import { execFile } from 'node:child_process'
import { createHash } from 'node:crypto'
import { cp, mkdir, mkdtemp, readFile, rm, writeFile } from 'node:fs/promises'
import path from 'node:path'
import { promisify } from 'node:util'
import sharp from 'sharp'
import { manifest, processAssets, root } from './process-assets.mjs'
import { fallbackAtlas } from './fallback-atlas.mjs'

// Keep keys in the Node process. Vite and the standalone HTML only receive the images.
try {
  process.loadEnvFile(path.join(root, '.env'))
} catch (error) {
  if (error.code !== 'ENOENT') throw error
}

const { OPENAI_API_KEY, FAL_KEY, EMBERWATCH_IMAGE_CLI } = process.env
const provider = OPENAI_API_KEY ? 'openai' : FAL_KEY ? 'fal' : EMBERWATCH_IMAGE_CLI ? 'cli' : 'sources'
const model = {
  openai: process.env.OPENAI_IMAGE_MODEL || 'gpt-image-1',
  fal: 'fal-ai/flux/dev',
  cli: process.env.EMBERWATCH_IMAGE_MODEL || 'local image generator',
}[provider]
const art = path.join(root, 'art')
const sources = path.join(art, 'sources')
const groups = Object.entries(manifest.groups)

async function request(url, options = {}) {
  const response = await fetch(url, { signal: AbortSignal.timeout(300_000), ...options })
  if (!response.ok) throw new Error(`Image service returned HTTP ${response.status} (${new URL(url).hostname})`)
  return response
}

async function generate(id, group, destination) {
  const output = path.join(destination, id + '.png')
  console.log(`Generating ${id} with ${provider} (${model})`)
  if (provider === 'cli') {
    await promisify(execFile)(EMBERWATCH_IMAGE_CLI, ['--prompt', group.prompt, '--output', output], {
      timeout: 300_000, windowsHide: true,
    })
    return
  }

  let bytes
  if (provider === 'openai') {
    const response = await request('https://api.openai.com/v1/images/generations', {
      method: 'POST',
      headers: { Authorization: 'Bearer ' + OPENAI_API_KEY, 'Content-Type': 'application/json' },
      body: JSON.stringify({ model, prompt: group.prompt, size: '1024x1024', n: 1,
        background: group.alpha ? 'transparent' : 'opaque', output_format: 'png' }),
    })
    const { data } = await response.json()
    if (!data?.[0]?.b64_json) throw new Error('Image service returned no image bytes')
    bytes = Buffer.from(data[0].b64_json, 'base64')
  } else {
    const prompt = group.alpha ? group.prompt + ' Use a solid saturated magenta background throughout.' : group.prompt
    const response = await request('https://fal.run/' + model, {
      method: 'POST',
      headers: { Authorization: 'Key ' + FAL_KEY, 'Content-Type': 'application/json' },
      body: JSON.stringify({ prompt, image_size: { width: 1024, height: 1024 }, num_images: 1 }),
    })
    const { images } = await response.json()
    if (!images?.[0]?.url) throw new Error('Image service returned no image URL')
    bytes = Buffer.from(await (await request(images[0].url)).arrayBuffer())
  }
  if ((await sharp(bytes).metadata()).format === 'png') await writeFile(output, bytes)
  else await sharp(bytes).png().toFile(output)
}

await mkdir(art, { recursive: true })
if (provider === 'sources') {
  console.log('No OPENAI_API_KEY, FAL_KEY or EMBERWATCH_IMAGE_CLI configured. Processing available source atlases.')
  const prompts = Object.fromEntries(groups.map(([id, group]) => [id, group.prompt]))
  await writeFile(path.join(art, 'prompts.json'), JSON.stringify(prompts, null, 2) + '\n')
  const stage = await mkdtemp(path.join(art, '.offline-'))
  try {
    for (const [id, group] of groups) {
      const filename = id + '.png'
      const target = path.join(stage, filename)
      try {
        await cp(path.join(sources, filename), target)
      } catch (error) {
        if (error.code !== 'ENOENT') throw error
        console.log('Missing ' + filename + '. Using 128px procedural tiles for ' + id)
        await fallbackAtlas(group, manifest, target)
      }
    }
    await processAssets(stage)
  } finally {
    await rm(stage, { recursive: true, force: true })
  }
} else {
  // Validate every atlas and derive every map before replacing any current artwork.
  const stage = await mkdtemp(path.join(art, '.generation-'))
  try {
    const originals = path.join(stage, 'sources')
    const derived = path.join(stage, 'assets')
    await mkdir(originals)
    const files = {}
    for (const [id, group] of groups) {
      await generate(id, group, originals)
      const filename = id + '.png'
      const bytes = await readFile(path.join(originals, filename))
      const { width, height } = await sharp(bytes).metadata()
      if (width < 1024 || height < 1024) throw new Error(`${filename} must be at least 1024 pixels on each side`)
      files[filename] = { width, height, sha256: createHash('sha256').update(bytes).digest('hex') }
    }
    await processAssets(originals, derived)
    const receipt = { provider, model, generatedAt: new Date().toISOString(), files }
    await writeFile(path.join(originals, 'provenance.json'), JSON.stringify(receipt, null, 2) + '\n')
    await cp(originals, sources, { recursive: true })
    await cp(derived, path.join(root, 'public/assets'), { recursive: true })
  } finally {
    await rm(stage, { recursive: true, force: true })
  }
}
