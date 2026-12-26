import { readFileSync, writeFileSync, mkdirSync } from 'node:fs'
import assert from 'node:assert/strict'
const source = readFileSync('../Sources/Game.swift', 'utf8')
const species = [...source.matchAll(/Species\((\d+), "([^"]+)", (\d+)\.\.\.(\d+), "([^"]+)"\)/g)]
const goods = [...source.matchAll(/case \.\w+: return \("([^"]+)", (\d+), 0x\w+, "([^"]+)"\)/g)]
assert.equal(species.length,105)
assert.equal(goods.length,23)
const rows = species.map(([,id,name,min,max,fact],index) => {
  assert.equal(+id,index)
  return 'new Fish("'+name+'",'+min+','+max+',"'+fact+'")'
})
mkdirSync('obj',{recursive:true})
writeFileSync('obj/Catalog.cs',
  'static class Catalog {\n public static Fish[] Fish = {\n'+rows.join(',\n')+
  '};\n public static Item[] Items = {\n'+goods.map(([,name,price,detail])=>
    'new Item("'+name+'",'+price+',"'+detail+'")').join(',\n')+'};\n}\n')
