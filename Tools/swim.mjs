// Rebuild the shared Mac and Windows animation meshes with node Tools/swim.mjs.
import {readFileSync, writeFileSync} from 'node:fs'
import assert from 'node:assert/strict'

const {sin, cos, abs, min, max, PI} = Math
const names = [...readFileSync('Sources/Game.swift','utf8').matchAll(/Species\((\d+), "([^"]+)"/g)].map((m,i)=>{
  assert.equal(+m[1],i)
  return m[2]
})
assert.equal(names.length,105)
const clamp = x=>min(1,max(0,x))
function smooth(x) {
  x=clamp(x)
  return x*x*(3-2*x)
}
function tail(start,stroke,sweep) {
  return (x,y,p)=>{
    const t=clamp((x-start)/(203-start))
    const angle=p-2.55*t
    const flex=t*t
    const side=sin(angle)
    const fold=sweep*flex*side*side
    return [fold*(x-start)+flex*1.8*cos(angle), -stroke*flex*side + fold*(y-66)*.22]
  }
}

// Remove the resting S bend before sending a new travelling wave along the spine.
function eel(spine,neck=27) {
  return (x,y,p)=>{
    const i=min(spine.length-1.001,max(0,x/16))
    const bend=spine[i|0]+(spine[1+(i|0)]-spine[i|0])*(i%1)
    const t=clamp((x-neck)/(202-neck))
    const a=p-7.65*t
    const sway=(3+16*t)*sin(a)
    return [2.5*t*cos(a),smooth(t*4)*(bend-66-sway)-2*sin(p)]
  }
}
function jelly(x,y,p) {
  const down=smooth((y+.26*(x-85)-34)/67)
  const squeeze=max(0,sin(p))**2
  const flare=cos(p-.8)
  const lag=p-3*down
  const strand=sin(lag+(x-90)*.044)
  return [(x-84)*(.22*squeeze-.035)*(1-down)+down*(11*sin(lag)+5*strand),
          -(y-32)*.13*squeeze*(1-down)+down*(6*flare+4*strand)]
}
function crab(x,y,p) {
  const edge=abs(x-102)
  const feet=smooth((edge-46)/33)*smooth((y-43)/61)
  const step=p+(x<102?PI:0)+.146*(edge-76)
  const claw=smooth((y-50)/52)*(1-smooth((edge-46)/26))
  return [feet*7*sin(step)+claw*2*cos(p),feet*11*max(0,-cos(step))+claw*3*sin(p+.02*x)]
}
function legs(start,end) {
  return (x,y,p)=>{
    const foot=smooth((y-62)/52)*smooth((x-start)/25)*smooth((end-x)/25)
    const angle=p+.115*x
    return [foot*5*sin(angle),foot*8*max(0,-cos(angle))]
  }
}
function octopus(x,y,p) {
  const side=x-102
  const arms=smooth((y-54+.43*abs(side))/60)
  const wave=p-.043*side-2*arms
  const reach=sin(wave)
  return [arms*(reach*7+side*.07*cos(p))+(1-arms)*2*sin(p),
          arms*(6*cos(wave)+4*sin(p+.069*side))+(1-arms)*(y-54)*.065*cos(p)]
}
function dumbo(x,y,p) {
  const [dx,dy]=octopus(x,y,p)
  const fin=smooth((abs(x-102)-32)/35)*(1-smooth((y-30)/34))
  return [dx+fin*4*cos(p),dy+fin*12*sin(p)]
}
function squid(x,y,p) {
  const arms=smooth((100-x)/89)
  return [arms*5*sin(p+.043*x),arms*(10*sin(p+.046*x)+5*sin(p+.07*y))+(1-arms)*(y-57)*.09*sin(p)]
}
function ray(x,y,p) {
  const wing=smooth(abs(y-65)/67)
  return [wing*4*cos(p),wing*(y-65)*(.1+.225*sin(p-x*.026))+smooth((x-126)/73)*9*cos(p)]
}
function turtle(x,y,p) {
  const paddle=smooth((y-58)/53)
  return [paddle*13*sin(p-.022*x),paddle*11*cos(p-.022*x)]
}
function hover(x,y,p) {
  const fin=smooth((x-103)/48)*smooth((y-36)/26)
  return [fin*5*cos(p-y*.04),fin*4*sin(p-y*.04)]
}

const rigs=[tail(73,9,.135)]
const assignments=new Uint8Array(names.length)
function assign(rig,...species) {
  const id=rigs.push(rig)-1
  for(const name of species) {
    const n=names.indexOf(name)
    assert(n>=0 && assignments[n]===0,name)
    assignments[n]=id
  }
}
assign(tail(50,13,.175),'Betta','Goldfish','Guppy','Koi','Swordtail')
assign(tail(80,21,.05),'Bottlenose Dolphin','Beluga Whale','Orca','Sperm Whale','Narwhal','Humpback Whale','Manatee','Harbor Seal')
assign(tail(49,13,.105),'Whale Shark','Blue Shark','Tiger Shark','Great White Shark','Hammerhead','Blacktip Reef Shark','Goblin Shark','Sawfish','Bluefin Tuna')
assign(eel([66,74,71,64,58,56,59,67,77,83,79,66,57,57]),'Ribbon Eel')
assign(eel([66,67,65,63,60,58,62,69,75,77,71,57,50,50]),'Electric Eel','American Eel')
assign(eel([66,66,62,58,63,70,78,75,65,59,65,72,68,62]),'Spotted Moray')
assign(eel([66,66,66,66,62,61,65,78,86,81,70,63,70,78],67),'Gulper Eel')
assign(eel([66,66,66,66,66,66,66,66,66,66,66,66,66,66]),'Oarfish')
assign(crab,'King Crab','Blue Crab')
assign(legs(4,186),'Hermit Crab','Cleaner Shrimp','Mantis Shrimp','Axolotl')
assign(legs(102,177),'Lobster')
assign(jelly,'Moon Jelly','Sea Nettle')
assign(octopus,'Blue-ringed Octopus','Reef Octopus')
assign(dumbo,'Dumbo Octopus')
assign(squid,'Giant Squid','Vampire Squid','Cuttlefish','Nautilus')
assign(ray,'Manta Ray','Eagle Ray','Bluespotted Ray','Southern Stingray')
assign(turtle,'Green Turtle')
assign(hover,'Seahorse','Leafy Seadragon','Ocean Sunfish')

// Inverse sampling on 6 px cells keeps the connected silhouettes intact even at full flex.
const bytes=[...assignments]
for(const rig of rigs) for(let i=0;i<40;i++) {
  for(let y=-24;y<=156;y+=6) for(let x=-18;x<=222;x+=6) {
    const [u,v]=rig(x,y,i*PI/20)
    for(const d of [u,v]) bytes.push(min(255,max(0,128+Math.round(d*4))))
  }
}
writeFileSync('Assets/Swim.bin',Buffer.from(bytes))
