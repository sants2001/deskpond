import { readFileSync, writeFileSync, mkdirSync } from 'node:fs'
import assert from 'node:assert/strict'
const source = readFileSync('../Sources/Game.swift', 'utf8').replaceAll('\r\n', '\n')
const species = [...source.matchAll(/Species\((\d+), "([^"]+)", (\d+)\.\.\.(\d+), "([^"]+)"(?:, \.(\w+), \.(\w+))?\)/g)]
const goods = [...source.matchAll(/case \.\w+: return \("([^"]+)", (\d+), 0x\w+, "([^"]+)"\)/g)]
assert.equal(species.filter(row=>!row[6]).length,105)
assert.equal(new Set(species.map(row=>row[2])).size,species.length)
assert.equal(goods.length,23)
const rows = species.map(([,id,name,min,max,fact,tide,grade],index) => {
  assert.equal(+id,index)
  const pool=tide?['morning','afternoon','night'].indexOf(tide):Math.floor(index/35)
  const tier=grade?['common','uncommon','rare','epic','legendary'].indexOf(grade):Math.floor(index%35/7)
  assert(pool>=0 && tier>=0)
  return 'new Fish("'+name+'",'+min+','+max+',"'+fact+'",'+pool+','+tier+')'
})
const goals = JSON.parse(source.match(/static let costumeGoals = (\[[\d, ]+\])/)[1])
assert.equal(goals.length,5)
const bait = source.split('enum Bait:')[1].split('struct BaitTimer')[0]
const offers = [...bait.matchAll(/(\w+) = "([^"]+)"/g)].map(([,key,name]) => {
  const [stats,art] = bait.split('case .'+key+': return ').slice(1).map(line=>line.split('\n')[0])
  const rows = JSON.parse(art)
  assert(rows.length===10 && rows.every(row=>row.length===12))
  return '("'+name+'",'+stats.slice(1,-1)+',new string[]{'+art.slice(1,-1)+'})'
})
assert.equal(offers.length,4)
mkdirSync('obj',{recursive:true})
writeFileSync('obj/Catalog.cs',
  'static class Catalog {\n public static readonly int[] CostumeGoals={'+goals.join(',')+'};\n public static readonly (string Name,int Price,int Hours,int Rare,int Epic,int Legendary,string[] Art)[] Baits={'+offers.join(',\n')+'};\n public static Fish[] Fish = {\n'+rows.join(',\n')+
  '};\n public static Item[] Items = {\n'+goods.map(([,name,price,detail])=>
    'new Item("'+name+'",'+price+',"'+detail+'")').join(',\n')+'};\n}\n')
