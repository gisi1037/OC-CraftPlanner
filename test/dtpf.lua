-- Run from build/ using OpenComputers' own LuaJ, with fake component endpoints.
local run=assert(loadfile("../program/dtpf.lua"))
local log,files,lines,answers=print,{},{},{}
local me,reader,chest={address="aaa"},{address="bbb"},{address="ccc"}
local devices={aaa=me,bbb=reader,ccc=chest}
local writes,checks,previews,slots,recipes,cycle,refresh,cap={},{},0,{},{},false,false,10
local changed
function me.plannerStatus() return {online=true,reader=false,block="Controller",x=1,y=2,z=3} end
function reader.plannerStatus() return {online=false,reader=true,block="Interface",x=2,y=2,z=3} end
function reader.patternRequest(slot)
  if slot>4 then error("invalid request slot") end
  if not slots[slot] then error("put an encoded pattern in interface slot "..slot) end
  return {outputs={slots[slot]},fingerprint=changed and 2 or 1}
end
function me.getGTRecipes(s,offset,limit,quick)
  assert(quick==false and limit==8)
  if offset==0 then return {done=false,next=1,entries={{machine="gt.recipe.fake"}}} end
  assert(offset==1)
  return {done=true,next=2,entries=recipes[s.name] or {}}
end
function me.checkDraft(reset,slot,n,out,...)
  assert(slot==0 and n==1)
  if refresh then refresh=false;error("AE2 patterns changed, check again") end
  checks[#checks+1]=reset
  return not cycle
end
function chest.patternCapacity() return {capacity=cap,block="Chest",x=1,y=2,z=4} end
function chest.stagePattern(write,craft,label,count,out,...)
  assert(not craft and label:find("^DTPF") and count==1)
  if not write then previews=previews+1;return true end
  writes[#writes+1]={out=out,ins={...},label=label}
  return #writes
end
package.loaded.component={
  list=function()return pairs(devices) end,proxy=function(a)return devices[a] end,
  methods=function(a) return a=="ccc" and {stagePattern=false} or {plannerStatus=false} end
}
package.loaded.filesystem={
  exists=function(p)return files[p]~=nil end,remove=function(p)files[p]=nil;return true end,
  rename=function(p,q)files[q]=files[p];files[p]=nil;return true end
}
io.open=function(p,m)
  if m=="r" and not files[p] then return nil end
  return {lines=function()return files[p]:gmatch("[^\n]+")end,read=function()return files[p]end,
    write=function(_,s)files[p]=s;return true end,close=function()end}
end
io.read=function()
  local value=table.remove(answers,1)
  if value=="change" then changed=true;return "yes" end
  return value
end
io.write=function()end
print=function(s)lines[#lines+1]=tostring(s)end
io.stderr={write=function(_,s)print(s)end}
os.sleep=function()end
local count=0
local function check(expected,match,...)
  lines,writes,checks,previews={},{},{},0
  changed=false
  local ok=run(...)
  local result=table.concat(lines,"\n")
  assert(ok==expected and result:find(match,1,true),result.." expected "..match)
  if not expected then assert(#writes==0) end
  count=count+1
end
local function item(name,size,slot)
  return {type="item",damage=0,name=name,size=size,slot=slot or 1,chance=10000}
end
local function fluid(name,size,slot)
  return {type="fluid",name=name,size=size,slot=slot or 1,chance=10000}
end
local function recipe(inputs,outputs,eut,ticks)
  return {machine="gt.recipe.plasmaforge",inputs=inputs,outputs=outputs,
    suggestedLabel="Plasmaforge Circuit 4",specialValue=13500,eut=eut or 512000000,ticks=ticks or 400}
end
local space=recipe({item("energised",1),item("core",0),fluid("dimensionallytranscendentresidue",5000),
  fluid("molten.infinity",1152)}, {fluid("molten.spacetime",576)},2000000000)
local target=item("part",1)
local sample=recipe({item("input",3),item("circuit",0),fluid("exciteddtsc",1000)},
  {item("part",16),fluid("dimensionallytranscendentresidue",2000)})
recipes["molten.spacetime"]={space}
recipes.part={sample}
slots[1]=fluid("molten.spacetime",1)
check(false,"laser first","preview")
check(true,"offline interface","list")
check(false,"must be an integer","set","amps=0","tier=uiv")
check(false,"must be an integer","set","multiply=1.5")
check(false,"Use tier=","set","tier=IV")
check(false,"Use catalyst=","set","catalyst=bad")
files["/home/.auto-pattern.cfg"]="addr=aa\nsource=b\nchest=c\nmultiply=99\n"
devices.add=me
answers={"UIV","256","64","1"}
check(true,"Saved","settings")
check(true,"27557 L/craft, 1763648 L/pattern","preview")
assert(#writes==0 and previews==1)
answers={"yes"}
check(true,"1 staged","apply")
local d=writes[1]
assert(d.out.size==36864 and #d.ins==4 and d.ins[1].size==64 and d.ins[2].size==320000 and d.ins[3].size==73728)
assert(d.ins[4].name=="exciteddtcc" and d.ins[4].size==1763648)
check(true,"0 OC","calc","eut=2000000000","ticks=400","amps=238")
check(true,"1 OC","calc","eut=2000000000","ticks=400","amps=239")
check(true,"0 L/pattern","calc","eut=2000000000","ticks=400","amps=64")
check(true,"6 OC | DTSC 1000 + 3016 extra","calc","tier=UXV","amps=4096","eut=512000000","ticks=400","base=1000","catalyst=5")
check(false,"Underpowered","preview","amps=32")
check(false,"Reduce multiply","apply","multiply=2147483647")
slots[1]=target
check(true,"Saved","set","multiply=3","catalyst=DTPC")
for i,id in ipairs({"dtcc","dtpc","dtrc","dtec","dtsc"}) do
  sample.inputs[3].name="excited"..id
  answers={"yes"}
  check(true,"1 staged","apply")
  d=writes[1]
  assert(d.label=="DTPF Circuit 4" and #d.ins==2 and d.ins[1].size==9 and d.out.size==48)
  assert(d.ins[2].name=="excited"..id and d.ins[2].size==({21664,5101,1641,786,572})[i]*3)
  assert(sample.inputs[3].size==1000 and sample.outputs[1].size==16)
end
local other=recipe({item("alternative",1)}, {item("part",2)})
recipes.part={sample,other}
answers={"2","yes"}
check(true,"1 staged","apply")
assert(writes[1].ins[2].name=="exciteddtpc" and writes[1].ins[2].size==4600*3)
answers={"","yes"}
check(true,"No drafts","apply")
assert(#writes==0)
recipes.part={sample}
slots[3]=fluid("molten.product",1,2)
recipes["molten.product"]={recipe({fluid("exciteddtcc",7)},
  {fluid("dimensionallytranscendentresidue",20),fluid("molten.product",100,2)})}
answers={"yes"}
check(true,"1 staged","apply","slot=3","output=2")
assert(writes[1].out.name=="molten.product" and writes[1].out.size==300)
slots[3].slot=1
slots[4]=target
answers={"yes"}
refresh=true
check(true,"2 staged","apply","slot=all")
assert(#writes==2 and checks[1] and not checks[2] and checks[3] and not checks[4])
answers={"change"}
check(false,"Request changed","apply")
answers={"no"}
check(true,"No changes","apply")
assert(#writes==0)
cap=0
check(false,"Add AE2 blanks","apply")
cap=10
cycle=true
check(false,"AE2 loop blocked","apply")
cycle=false
sample.inputs[1].chance=5000
check(false,"Non-guaranteed","apply")
sample.inputs[1].chance=10000
sample.inputs[1].hasTag=true
check(false,"Unavailable NBT","apply")
sample.inputs[1].tag="tag"
answers={"yes"}
check(true,"1 staged","apply")
assert(writes[1].ins[1].tag=="tag")
check(false,"2 matches","preview","addr=")
log("DTPF LuaJ: "..count.." scenarios passed")
