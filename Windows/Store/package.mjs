import { readFileSync, writeFileSync, existsSync, cpSync, mkdirSync, mkdtempSync } from 'node:fs'
import { resolve, join } from 'node:path'
import { execFileSync } from 'node:child_process'
import assert from 'node:assert/strict'

const [source, visuals, output, identityFile] = process.argv.slice(2)
assert(output, 'Pass the extracted Windows game, shell artwork, output directory and optional Partner Center identity JSON')
const identity = identityFile && JSON.parse(readFileSync(identityFile, 'utf8'))
const xml = value => {
  assert(typeof value === 'string' && value.trim().length > 0, 'Missing Partner Center field')
  return value.replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;').replaceAll('"','&quot;')
}
if (identity) {
  assert(/^CN=/.test(identity.publisher))
  assert(/^[A-Z0-9]{12}$/.test(identity.storeId))
  assert(/^[A-Za-z0-9.-]{3,50}$/.test(identity.name))
}
const field = k => identity ? xml(identity[k]) : '{{'+k+'}}'
const base = resolve(output)
mkdirSync(base,{recursive:true})
const run = mkdtempSync(join(base,identity?'package-':'prep-'))
const stage = join(run,'Content')
mkdirSync(stage)
for(const file of ['Deskpond.exe','Deskpond.exe.config','DeskpondStore.dll','Assets','LICENSE','NOTICE']) {
  cpSync(join(source,file),join(stage,file),{recursive:true})
}
assert(existsSync(join(stage,'Assets','Creatures.png')))
for(const [file,w,h] of [['Logo',150,150],['SmallLogo',44,44],['StoreLogo',100,100],['SplashScreen',1920,1080]]) {
  const png=readFileSync(join(visuals,file+'.png'))
  assert.equal(png.readUInt32BE(16),w)
  assert.equal(png.readUInt32BE(20),h)
  writeFileSync(join(stage,file+'.png'),png)
}
const version = readFileSync(new URL('../Deskpond.csproj',import.meta.url),'utf8').match(/<Version>([\d.]+)<\/Version>/)[1]
const config=`<?xml version="1.0" encoding="utf-8"?>
<Game configVersion="1">
  <Identity Name="${field('name')}" Publisher="${field('publisher')}" Version="${version}.0"/>
  <StoreId>${field('storeId')}</StoreId>
  <Resources><Resource Language="en-US"/></Resources>
  <ExecutableList><Executable Name="Deskpond.exe" Id="Game"/></ExecutableList>
  <ShellVisuals DefaultDisplayName="${field('gameName')}" PublisherDisplayName="${field('publisherDisplayName')}"
    StoreLogo="StoreLogo.png" Square150x150Logo="Logo.png" Square44x44Logo="SmallLogo.png"
    Description="Catch fish and build a quiet desktop aquarium." BackgroundColor="#0B1C31" SplashScreenImage="SplashScreen.png"/>
  <DesktopRegistration><ProcessorArchitecture>x64</ProcessorArchitecture></DesktopRegistration>
</Game>`
writeFileSync(join(stage,identity?'MicrosoftGame.config':'MicrosoftGame.config.template'),config)
console.log(run)
if (identity && process.platform === 'win32') {
  const gdk=(...args)=>execFileSync('makepkg.exe',args,{cwd:run,stdio:'inherit'})
  mkdirSync(join(run,'Output'))
  gdk('genmap','/f','layout.xml','/d','Content')
  gdk('pack','/f','layout.xml','/d','Content','/pc','/pd','Output','/l')
}
