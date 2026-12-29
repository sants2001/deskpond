import {test} from 'node:test'
import assert from 'node:assert/strict'
import {generateKeyPairSync, sign, createHash} from 'node:crypto'
import {select, check, plan} from './itch.mjs'

const {publicKey,privateKey} = generateKeyPairSync('ec',{namedCurve:'prime256v1'})
const base = {tag_name:'v1.13.0',draft:false,prerelease:false,published_at:'2026-12-27'}
const version = '2.0.0'
const signed = {...base,tag_name:'v'+version,immutable:true,assets:[],body:''}
for (const [platform,suffix] of [['mac','macOS-universal'],['windows','Windows-x64-preview']]) {
  const name = 'Deskpond-' + version + '-' + suffix + '.zip'
  const size = platform.length
  const digest = 'sha256:' + createHash('sha256').update(platform).digest('hex')
  const message = ['deskpond-release-v1','sants2001/deskpond',version,name,size,digest].join('\n')
  const signature = sign('sha256',Buffer.from(message),privateKey).toString('base64')
  signed.body += '<!-- deskpond-' + platform + ':' + signature + ' -->\n'
  signed.assets.push({name,size,digest,state:'uploaded',browser_download_url:
    'https://github.com/sants2001/deskpond/releases/download/v' + version + '/' + name})
}

test('legacy 1.13 only comes from pinned copies, skipping private or preview releases', () => {
  const pair = select([base,{...signed,draft:true},{...signed,prerelease:true},{...signed,tag_name:'v3.0.0-beta'}])
  assert.equal(pair.mac.url,'https://deskpond.app/files/Deskpond-1.13.0-macOS-universal.zip')
  assert.equal(pair.windows.version,'1.13.0')
  assert.throws(() => select([]))
})

test('both signatures and both ZIP contents must match', () => {
  const pair = select([base,signed],publicKey)
  for (const platform of ['mac','windows']) {
    assert.equal(pair[platform].version,version)
    check(Buffer.from(platform),pair[platform])
    assert.throws(() => check(Buffer.from(platform.toUpperCase()),pair[platform]))
    assert.throws(() => check(Buffer.from(''),pair[platform]))
  }
  assert.throws(() => select([signed]))
  for (const edit of [{immutable:false},{body:''},{assets:signed.assets.slice(0,1)}])
    assert.throws(() => select([base,{...signed,...edit}],publicKey))
  for (const edit of [{size:42},{digest:'sha256:'+'0'.repeat(64)},{browser_download_url:'https://example.org/'},{state:'new'}])
    assert.throws(() => select([{...signed,assets:[signed.assets[0],{...signed.assets[1],...edit}]}],publicKey))
})

const channel = (name,userVersion) => ({name,head:{state:'completed',userVersion}})
const mac = channel('mac',version)
const win = channel('windows',version)
test('bootstrap hidden, retry only missing update, no duplicate builds', () => {
  assert.deepEqual(plan([],'1.13.0'),[{platform:'mac',hidden:true},{platform:'windows',hidden:true}])
  assert.deepEqual(plan([mac,channel('windows','1.13.0')],version),[{platform:'windows',hidden:false}])
  assert.deepEqual(plan([mac,win],version),[])
})
test('reject downgrade, pending, missing and unversioned channels before pushing either', () => {
  for (const channels of [[mac,channel('windows','2.0.1')],[mac,{...win,pending:{}}],[mac],[mac,channel('windows','')]])
    assert.throws(() => plan(channels,version))
})

test('Mac-only 1.13.4 leaves the last paired release in place', () => {
  const standalone = {...base,tag_name:'v1.13.4',immutable:true,assets:[]}
  assert.equal(select([base,standalone]).mac.version,'1.13.0')
  assert.equal(select([base,standalone,signed],publicKey).mac.version,version)
  assert.throws(() => select([base,{...standalone,tag_name:'v1.13.5'}],publicKey))
})
