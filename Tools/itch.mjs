import {createHash, createPublicKey, verify} from 'node:crypto'
import {execFileSync} from 'node:child_process'
import {readFileSync, writeFileSync} from 'node:fs'
import {join} from 'node:path'
import {setTimeout as wait} from 'node:timers/promises'

const key = createPublicKey("-----BEGIN PUBLIC KEY-----\nMFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEG2xmazUTuSfi2d12xjK/HF7orX/V\nhdCQpUlUgFXhUlEBk1F8cM043pM+HA0BMk7+lRZhH0q1p2siNNL4azSUbQ==\n-----END PUBLIC KEY-----\n")
const pinned = {
  "mac": {
    "version": "1.13.0",
    "size": 12947463,
    "sha256": "cff2116c0551aacb5f9f06f6e5201eb1548132cc9e4dd79ea9fc6d9d408d5e20",
    "url": "https://deskpond.app/files/Deskpond-1.13.0-macOS-universal.zip"
  },
  "windows": {
    "version": "1.13.0",
    "size": 12408239,
    "sha256": "af5369cf3941691faa96adfb9c6c4a211139346429830fe86b4a783a2306885e",
    "url": "https://deskpond.app/files/Deskpond-1.13.0-Windows-x64-preview.zip"
  }
}
const repo = 'sants2001/deskpond'
const releases = 'https://github.com/' + repo + '/releases'
const suffix = {mac:'macOS-universal.zip',windows:'Windows-x64-preview.zip'}
const tag = /^v(0|[1-9]\d{0,3})\.(0|[1-9]\d{0,3})\.(0|[1-9]\d{0,3})$/
function approved(item, platform, version, file, signingKey) {
  if (!Number.isSafeInteger(file.size) || !/^sha256:[0-9a-f]{64}$/.test(file.digest)) return false
  const message = ['deskpond-release-v1',repo,version,file.name,String(file.size),file.digest].join('\n')
  for (const line of (item.body || '').split(/\r?\n/)) {
    const match = /^<!-- deskpond-(mac|windows):([A-Za-z0-9+/]{90,96}={0,2}) -->$/.exec(line)
    if (match && match[1] === platform && verify('sha256', Buffer.from(message), signingKey, Buffer.from(match[2],'base64'))) return true
  }
  return false
}


const platforms = Object.keys(suffix)
const target = repo
const compare = (a,b) => a.localeCompare(b,'en',{numeric:true})

export function select(rows, signingKey = key) {
  // The 1.13.4 Finder move prompt shipped only for direct Mac downloads.
  const release = rows.filter(r => r.tag_name !== 'v1.13.4' && r.draft === false && r.prerelease === false && r.published_at && tag.test(r.tag_name))
    .sort((a,b) => compare(b.tag_name,a.tag_name))[0]
  if (!release) throw Error('No published stable release')
  const version = release.tag_name.slice(1)
  if (version === pinned.mac.version) return pinned
  if (compare(version,pinned.mac.version) < 0 || release.immutable !== true) throw Error('Expected a newer immutable release')
  const pair = {}
  for (const platform of platforms) {
    const name = 'Deskpond-' + version + '-' + suffix[platform]
    const url = releases + '/download/' + release.tag_name + '/' + name
    const file = release.assets.find(a => a.name === name && a.state === 'uploaded' && a.size > 0 && a.browser_download_url === url)
    if (!file || !approved(release,platform,version,file,signingKey)) throw Error('Missing approved file for ' + platform)
    pair[platform] = {version, size:file.size, sha256:file.digest.slice(7), url}
  }
  return pair
}

export function check(bytes, file) {
  if (bytes.length !== file.size || createHash('sha256').update(bytes).digest('hex') !== file.sha256)
    throw Error('Wrong size or SHA-256 for ' + file.url)
}

async function get(url, headers = {}) {
  const response = await fetch(url,{headers, signal:AbortSignal.timeout(90000)})
  if (!response.ok) throw Error('HTTP ' + response.status + ' for ' + url)
  return response
}

const dir = process.env.RUNNER_TEMP
const zip = platform => join(dir,platform + '.zip')

async function prepare() {
  const rows = []
  for (let page=1;;page++) {
    const headers = process.env.GH_TOKEN ? {Authorization:'Bearer ' + process.env.GH_TOKEN} : {}
    const response = await get('https://api.github.com/repos/' + repo + '/releases?per_page=100&page=' + page, headers)
    const batch = await response.json()
    rows.push(...batch)
    if (batch.length < 100) break
  }
  const pair = select(rows)
  for (const platform of platforms) {
    const file = pair[platform]
    const bytes = Buffer.from(await (await get(file.url)).arrayBuffer())
    check(bytes,file)
    writeFileSync(zip(platform),bytes)
    execFileSync('unzip',['-tq',zip(platform)])
    console.log('Verified',platform,file.version,file.sha256)
  }
  writeFileSync(join(dir,'pair.json'),JSON.stringify(pair))
}

export function plan(channels,version) {
  const changes = []
  for (const platform of platforms) {
    const channel = channels.find(c => c.name === platform)
    if (channel?.pending) throw Error('Build still processing on ' + platform)
    if (!channel) {
      if (version !== pinned.mac.version) throw Error('Missing channel ' + platform)
      changes.push({platform,hidden:true})
      continue
    }
    const current = channel.head?.userVersion
    if (channel.head?.state !== 'completed' || !tag.test('v' + current)) throw Error('Unverified channel ' + platform)
    if (compare(current,version) > 0) throw Error('Refusing downgrade on ' + platform)
    if (current !== version) changes.push({platform,hidden:false})
  }
  return changes
}

function status() {
  const output = execFileSync(join(dir,'butler'),['status',target,'--json'],{encoding:'utf8'})
  const result = output.trim().split('\n').map(line => JSON.parse(line)).find(row => row.type === 'result')
  if (result?.value.target !== target || !Array.isArray(result.value.channels)) throw Error('Unexpected Butler response')
  return result.value.channels
}

async function publish() {
  if (!process.env.BUTLER_API_KEY) throw Error('Missing Butler credential')
  const pair = JSON.parse(readFileSync(join(dir,'pair.json')))
  const version = pair.mac.version
  if (pair.windows.version !== version || !tag.test('v' + version)) throw Error('Expected matching stable versions')
  for (const platform of platforms) check(readFileSync(zip(platform)),pair[platform])
  const changes = plan(status(),version)
  for (const {platform,hidden} of changes) {
    const args = ['push',zip(platform),target + ':' + platform,'--userversion',version]
    if (hidden) args.push('--hidden')
    execFileSync(join(dir,'butler'),args,{stdio:'inherit'})
  }
  for (let i=0; i<40; i++) {
    const channels = status()
    if (platforms.every(p => channels.some(c => c.name === p && !c.pending && c.head?.state === 'completed' && c.head.userVersion === version))) {
      console.log('Both itch.io channels verified at',version,'with',changes.length,'uploads')
      return
    }
    await wait(10000)
  }
  throw Error('Check itch.io processing and rerun the sync')
}

if (process.argv[2] === 'prepare') await prepare()
if (process.argv[2] === 'publish') await publish()
