-- Run from build/ with OpenComputers' LuaJ. No Minecraft network is needed.
local auto=assert(loadfile("../program/auto.lua"))
local log=print
local input,output,fixtures={}, {}, {}
local config={}
local me,writer={address="aaaa"},{address="bbbb"}
local reader={address="cccc"}
function reader.plannerStatus()return {reader=true,online=false} end
function me.plannerStatus()return {reader=false,online=true} end
package.loaded.component={
 list=function()return pairs({aaaa="me_interface",bbbb="pattern_writer",cccc="me_interface"})end,
 proxy=function(a)return a=="aaaa" and me or a=="cccc" and reader or writer end,
 methods=function(a)if a~="bbbb" then return {plannerStatus=false} else return {stagePattern=false} end end
}
package.loaded.term={clear=function()end}
package.loaded.filesystem={
 exists=function(p)return config[p]~=nil end,
 remove=function(p)config[p]=nil;return true end,
 rename=function(p,q)config[q]=config[p];config[p]=nil;return true end
}
local open=io.open
io.open=function(p,mode)
  if p:sub(1,6)~="/home/" then return open(p,mode) end
  if mode=="r" and not config[p] then return nil end
  return {lines=function()return config[p]:gmatch("[^\n]+")end,read=function()return config[p] end,
    write=function(_,s)config[p]=s;return true end,close=function()end}
end
io.read=function()return table.remove(input,1)end
io.write=function()end
print=function()end
os.sleep=function()end
local function item(id,n)return {name=id,damage=0,type="item",size=n or 1,slot=1}end
local function recipe(id,x,y)
 return {machine="gt.recipe."..id,inputs={item(x)},outputs={item(y)},suggestedLabel=id}
end
local target=item("part")
local known={}
local planCount,blocked,short=0,nil,nil
function me.simulateCraft(x)planCount=planCount+1;return x.name end
function me.getCraftPlan(id,n,limit,fast)
 assert(fast)
 if short and id==short.name then return {state="missing",missing=short.list,done=true}end
 return {state="ready",done=true}
end
function me.releaseCraftPlan()return true end
function me.checkDraft(reset,slot,n,x,i)return not (blocked and i and i.name==blocked)end
local function clone(x)
 if type(x)~="table" then return x end
 local t={} for k,v in pairs(x)do t[k]=clone(v) end;return t
end
function reader.patternRequest(slot)assert(slot==1);return {outputs={target},token="exact"}end
function me.craftStatus(x,i,n,excluded)
 assert(excluded==nil)
 local entries=known[x.name] or {}
 return {entries=entries,total=#entries}
end
function me.getGTRecipes(x)return {entries=clone(fixtures[x.name]) or {},done=true}end
function me.getTableRecipes(x)return {entries=clone(fixtures["table"..x.name]) or {},done=true}end
function writer.patternCapacity()return {blanks=26,free=26}end
function writer.stagePattern(write,craft,label,n,...)
 if write then output[#output+1]={label=label,craft=craft,n=n,stacks={...}} end
 return #output+1
end
local function run(...)
 input={"yes"};output={};auto("apply","root","quiet",...)
 assert(#output==1,"expected a draft")
 return output[1]
end
input={"1","2","3","5","3","7","s"}
auto("settings")
local path="/home/.auto-pattern.cfg"
assert(config[path]:find("choices=3") and config[path]:find("root=true"))
local saved=config[path]
input={"1","q"};auto("settings");assert(config[path]==saved)
input={"d","s"};auto("settings");assert(config[path]:find("choices=4"))
assert(config[path]:find("sort=machine"))
input={"n","n","21","s"};auto("settings");assert(config[path]:find("sort=dependency"))
log("Settings save, discard and reset passed")
do
 local c=package.loaded.component
 local oldList,oldProxy,oldCap=c.list,c.proxy,writer.patternCapacity
 local other={address="dddd",plannerStatus=function()return {reader=true,online=false,block="Interface",x=17,y=65,z=-9} end}
 c.list=function()return pairs({aaaa="me_controller",bbbb="pattern_writer",cccc="me_interface",dddd="me_interface"})end
 c.proxy=function(a)if a=="dddd" then return other end;return oldProxy(a)end
 writer.patternCapacity=function()return {blanks=243,slots=243,capacity=243,free=239}end
 local lines={}
 local quietPrint=print
 print=function(msg)lines[#lines+1]=msg end
 local saved=config[path]
 config[path]=saved.."\naddr=dead\nsource=bad\nchest=beef\n"
 auto("list")
 local transcript=table.concat(lines,"\n")
 assert(transcript:find("17, 65, %-9") and transcript:find("243 writable"))
 input={"q"};auto("setup");assert(config[path]:find("addr=dead"))
 input={"2","yes"};auto("setup")
 assert(config[path]:find("addr=aaaa") and config[path]:find("source=dddd") and config[path]:find("chest=bbbb"))
 assert(not pcall(auto,"preview","source="))
 input={"1","yes"};auto("setup");assert(config[path]:find("source=cccc"))
 c.list,c.proxy,writer.patternCapacity=oldList,oldProxy,oldCap
 print=quietPrint
 config[path]=saved
 log("Adapter coordinates, stale addresses, cancellation, ambiguity and saved bindings passed")
end
fixtures.part={recipe("assembler","wire","part")}
fixtures.tablepart={{machine="crafting_table",crafting=true,inputs={item("dust")},outputs={item("part")},complete=true}}
assert(run().label=="assembler")
fixtures.tablepart=nil
fixtures.part={recipe("chemicalreactor","ore","part")}
assert(run().stacks[2].name=="minecraft:bedrock")
fixtures.part={recipe("extruder","ingot","part"),recipe("fluidsolidifier","molten","part")}
assert(run("form=cast").label=="fluidsolidifier")
assert(run("form=metal").label=="extruder")
fixtures.part={recipe("fog_molten","dust","part"),recipe("fluidextractor","ingot","part")}
fixtures.part[2].inputs[1].form="ingot"
target.type="fluid";for _,r in ipairs(fixtures.part) do r.outputs[1].type="fluid" end
assert(run("heat=molten").label=="fog_molten")
assert(run("heat=ebf").label=="fluidextractor")
target.type="item"
fixtures.part={recipe("vacuumfreezer","hot","part")}
fixtures.part[1].inputs[1].hotIngot=true
fixtures.hot={recipe("blastfurnace","dust","hot")}
fixtures.hot[1].outputs[1].size=3
local direct=run("cool=direct")
assert(direct.stacks[1].name=="part" and direct.stacks[1].size==3 and direct.stacks[2].name=="dust")
assert(run("cool=split").label=="vacuumfreezer")
fixtures.part={}
assert(run().stacks[2].name=="minecraft:bedrock")
fixtures.part={recipe("lathe","a","part"),recipe("hammer","b","part")}
input={"2","yes"};output={};auto("apply","root")
assert(output[1].label=="lathe")
assert(run("prefer=lathe").label=="lathe")
fixtures.part={recipe("assembler","wire","part")}
fixtures.wire={recipe("wiremill","ingot","wire")}
known.ingot={{inputs={}}}
output={};input={"yes"};auto("apply")
assert(#output==2 and output[1].label=="wiremill" and output[2].label=="assembler")
output={};auto("preview");assert(#output==0)
target.slot=2;assert(run("output=2").label=="assembler");target.slot=1
assert(target.name=="part" and target.size==1)
log("Request, route, choice, manual, recursion and preview tests passed")

local function fluid(id,q)return {name=id,type="fluid",size=q or 1000,slot=1} end
local function gas(id,ticks)
 local r=recipe("blastfurnace","dust","part")
 r.inputs[1].form="dust";r.inputs[2]=fluid(id);r.ticks=ticks
 r.inputs[3]={name="circuit",damage=4,size=0,reusable=true}
 r.outputs[2]=item("byproduct");r.outputs[2].slot=2;r.outputs[2].chance=500
 return r
end
fixtures.part={gas("argon",60),gas("krypton",30),gas("xenon",40),gas("oganesson",1)}
local result=run("multiply=8")
assert(result.stacks[3].name=="xenon" and result.stacks[3].size==8000)
assert(result.n==1 and #result.stacks==3 and result.stacks[1].size==8 and result.stacks[2].size==8)
assert(#run("includegas=false").stacks==2)
assert(run("gas=neon").stacks[3].name=="argon")
fixtures.part={gas("radon",85),gas("neon",40),gas("krypton",45)}
assert(run().stacks[3].name=="neon")
assert(run("gas=radon").stacks[3].name=="radon")
assert(run("gas=nitrogen").stacks[2].name=="minecraft:bedrock")
fixtures.part={gas("oganesson",10)}
assert(run("gas=argon").stacks[3].name=="oganesson")
local cut=recipe("cuttingsaw","plank","part")
local water=clone(cut);cut.inputs[2]=fluid("lubricant",5);water.inputs[2]=fluid("water")
fixtures.part={cut,water}
assert(#run().stacks==2)
assert(run("lubricant=true").stacks[3].name=="lubricant")
log("Gas tier, oganesson, lubricant, catalyst, yield and batch tests passed")
local function setRoutes(...)
 fixtures.part={}
 for _,m in ipairs({...}) do fixtures.part[#fixtures.part+1]=recipe(m,"stock","part") end
end
target.form="stick";setRoutes("lathe","fluidsolidifier","extruder")
assert(run().label=="extruder" and run("form=cast").label=="fluidsolidifier")
setRoutes("lathe");assert(run().label=="lathe")
target.form="plate";setRoutes("hammer","metalbender","fluidsolidifier")
assert(run().label=="metalbender" and run("form=cast").label=="fluidsolidifier")
do
 -- The 0.8.0 addon splits plateSuperdenseInfinity at "plate".
 target.material="SuperdenseInfinity"
 setRoutes("compressor")
 local plates=fixtures.part[1].inputs[1]
 plates.form,plates.material,plates.size="plate","Infinity",64
 local draft=run("multiply=64")
 assert(draft.label=="compressor" and draft.stacks[1].size==64 and draft.stacks[2].size==4096)
 assert(run("form=cast").label=="compressor")
 setRoutes("neutroniumcompressor")
 assert(run().label=="neutroniumcompressor")
 setRoutes("compressor","neutroniumcompressor","fluidsolidifier")
 assert(run().label=="compressor" and run("form=cast").label=="fluidsolidifier")
 target.material="SuperdenseProtoHalkonite"
 setRoutes("vacuumfreezer")
 fixtures.part[1].inputs[1].form="plate"
 fixtures.part[1].inputs[1].material="SuperdenseHotProtoHalkonite"
 assert(run("cool=direct").label=="vacuumfreezer")
 target.form,target.material="plateSuperdense","Hexanite"
 setRoutes("fluidsolidifier")
 assert(run().label=="fluidsolidifier")
 target.form,target.material="plate","Infinity"
 setRoutes("compressor")
 assert(run().stacks[2].name=="minecraft:bedrock")
 target.form,target.material="plateDense",nil
 setRoutes("compressor","metalbender")
 assert(run("form=cast").label=="metalbender")
 log("Superdense plate compression, batch sizing, special routes and ordinary plate rules passed")
end
target.form="block";setRoutes("packager","compressor","fluidsolidifier")
assert(run().label=="compressor" and run("form=cast").label=="fluidsolidifier")
target.form="wireGt01";setRoutes("extruder","wiremill","fluidsolidifier")
assert(run("form=cast").label=="wiremill")
do
 local function route(m,feed,count,yield)
   local r=recipe(m,feed.."Copper","part")
   r.inputs[1].form,r.inputs[1].size=feed,count
   r.inputs[2]={name="circuit",damage=count,size=0,reusable=true}
   r.outputs[1].size=yield
   return r
 end
 local wire=route("wiremill","ingot",1,2)
 local rod=route("wiremill","stick",1,1)
 local cast=recipe("fluidsolidifier","molten","part")
 fixtures.part={rod,cast,wire}
 local draft=run("form=cast","multiply=64")
 assert(draft.label=="wiremill" and #draft.stacks==2 and draft.stacks[1].size==128)
 assert(draft.stacks[2].name=="ingotCopper" and draft.stacks[2].size==64)
 target.form="wireFine";fixtures.part={wire,rod}
 assert(run().stacks[2].name=="ingotCopper")
 fixtures.part={rod,cast}
 assert(run("form=cast").stacks[2].name=="stickCopper")
 for suffix,n in pairs({Double=2,Triple=3,Quadruple=4,Quintuple=5,Dense=9}) do
   target.form="plate"..suffix
   local ingots=route("metalbender","ingot",n,1)
   local plates=route("metalbender","plate",n,1)
   fixtures.part={plates,ingots,cast}
   draft=run("form=metal","multiply=64")
   assert(draft.label=="metalbender" and draft.stacks[2].name=="ingotCopper")
   assert(#draft.stacks==2 and draft.stacks[2].size==64*n and draft.stacks[1].size==64)
   assert(run("form=cast").label=="fluidsolidifier")
   fixtures.part={ingots,plates}
   assert(run("form=cast").stacks[2].name=="ingotCopper")
   fixtures.part={plates}
   assert(run().stacks[2].name=="plateCopper")
 end
 log("Wiremill and 2x through 5x and dense plate bender ingots, yields, casting and fallback passed")
end
target.form="dust";setRoutes("packager","mixer","macerator")
fixtures.part[1].inputs[1].form="dustSmall"
assert(run().label=="mixer")
target.form="ingot";setRoutes("furnace","assembler")
fixtures.part[1].inputs[1].form="dust"
assert(run().label=="furnace")
setRoutes("unpackager");fixtures.part[1].inputs[1].form="block"
assert(run().label:find("LOOP"))
target.form=nil
setRoutes("unpackager","assembler")
assert(run("prefer=unpackager").label=="assembler")
setRoutes("unpackager")
assert(run().label=="EDIT - unresolved")
fixtures.tablepart={{machine="crafting_table",crafting=true,recipe=1,inputs={item("stock")},outputs={item("part")},complete=true}}
assert(run().craft)
fixtures.tablepart=nil
log("Unpackager exclusion, alternative machine, placeholder and crafting fallback passed")
for _,m in ipairs({"distillery","distillationtower","fluidchemicaleactor","largechemicalreactor"}) do
 setRoutes(m);assert(run().stacks[2].name=="minecraft:bedrock")
end
setRoutes("assembler");blocked="stock";assert(run().label:find("LOOP"));blocked=nil
local t={machine="crafting_table",crafting=true,recipe=1,inputs={item("real-hammer")},outputs={item("part")},complete=true}
t.inputs[1].tool="craftingToolHardHammer";t.inputs[1].singleUse=item("disposable-hammer")
t.inputs[1].hasContainer=true
fixtures.part={};fixtures.tablepart={t}
assert(run("multiply=7").stacks[2].name=="disposable-hammer" and run("multiply=7").stacks[1].size==1)
t.inputs[1].singleUse=nil;assert(run().manual or run().stacks[2].name=="minecraft:bedrock")
fixtures.tablepart=nil
log("Machine rules, loop rejection, chemical placeholders and single-use tools passed")
target=item("minecraft:paper");target.named=true;target.hasTag=true;target.label="My Proxy"
local usedMode
function me.simulateRequest(token,index,mode)
 assert(token=="exact" and index==1);usedMode=mode;return "proxy"
end
short={name="proxy",list={item("part")}};short.list[1].missing=1
setRoutes("assembler")
assert(run().stacks[1].name=="part" and usedMode=="interface")
assert(run("request=network").label=="assembler" and usedMode=="network")
short=nil;output={};auto("apply");assert(#output==0)
target=item("part");known.part={{inputs={item("do-not-expand")}}}
planCount=0;auto("apply")
assert(planCount==1 and #output==0)
log("Offline request, both exact proxy modes and fast ready short-circuit passed")
do
 local oldPrint,oldPlan,oldRelease=print,me.getCraftPlan,me.releaseCraftPlan
 local lines,released={},0
 print=function(s) lines[#lines+1]=s end
 function me.releaseCraftPlan() released=released+1;return true end
 local aspect={type="unsupported",name="",label="essentia ignis",slot=1,size=9,missing=6,exactMissing="6"}
 local part=item("part");part.missing=1
 target=item("proxy");known={}
 function me.getCraftPlan(id,n,limit,fast)
   assert(id=="proxy" and fast)
   if n==0 then return {state="missing",missing={aspect},next=32,done=false} end
   assert(n==32)
   return {state="missing",missing={part},done=true}
 end
 assert(run("request=network").label=="assembler" and released==1)
 assert(table.concat(lines,"\n"):find("essentia ignis %(missing 6%)"))
 me.getCraftPlan=oldPlan
 lines={};output={};short={name="proxy",list={aspect}}
 auto("apply","request=interface")
 local messages=table.concat(lines,"\n")
 assert(#output==0 and messages:find("Supply manually: essentia ignis") and not messages:find("fully craftable"))
 target=item("part");known.part={{inputs={aspect}}};short.name="part";lines={}
 auto("apply")
 messages=table.concat(lines,"\n")
 assert(#output==0 and messages:find("essentia ignis") and not messages:find("Ready: part"))
 target=aspect;lines={};auto("apply")
 assert(#output==0 and table.concat(lines,"\n"):find("Cannot encode essentia ignis") and released==3)
 target=item("part");lines={}
 function me.getCraftPlan()error("AEEssentiaStack cannot be cast to class appeng.api.storage.data.IAEFluidStack")end
 auto("apply")
 assert(#output==0 and released==4 and table.concat(lines,"\n"):find("Install OC Craft Planner 0.8.1"))
 print,me.getCraftPlan,me.releaseCraftPlan=oldPrint,oldPlan,oldRelease
 log("Mixed shortage pages, manual essentia, proxy and child status, unsupported root and old addon passed")
end
-- Full metal routes. The ore source and the secondary output never become drafts.
known={};fixtures={};short=nil
target=fluid("molten.alloy",144)
local extract=recipe("fluidextractor","alloy-ingot","unused")
extract.outputs={clone(target)};extract.inputs[1].form="ingot";extract.inputs[1].material="Alloy"
local melt=recipe("fog_molten","mixed","unused")
melt.outputs={clone(target),fluid("waste",10)}
melt.outputs[2].slot=2
melt.inputs[1].form="dust";melt.inputs[1].material="Alloy"
local furnace=recipe("furnace","mixed","alloy-ingot")
furnace.inputs[1].form="dust";furnace.inputs[1].material="Alloy"
local mixer=recipe("mixer","raw","mixed")
mixer.inputs[1].form="dust"
fixtures[target.name]={extract,melt}
local casting=recipe("fluidsolidifier","unused","alloy-ingot")
casting.inputs={item("mold",0),clone(target)}
casting.inputs[1].reusable=true
fixtures["alloy-ingot"]={furnace,casting}
fixtures.mixed={mixer}
-- Molten is already an ancestor. The cyclic casting option must never be offered.
input={"yes"};output={};auto("apply")
assert(#output==3 and output[1].label=="mixer" and output[2].label=="furnace" and output[3].label=="fluidextractor")
input={"yes"};output={};auto("apply","heat=molten")
assert(#output==2 and output[2].label=="fog_molten" and #output[2].stacks==2)
log("End-to-end mixer, furnace, fluid extraction and molten paths passed")
do
 local molten=target
 target=item("alloy-ingot");target.form="ingot";target.material="Alloy"
 local function pick(answer,...)
   input={answer,"yes"};output={};auto("apply","root",...)
   return output[1]
 end
 assert(pick("1","form=cast").label=="furnace")
 local cast=pick("2","form=metal","multiply=64")
 assert(cast.label=="fluidsolidifier" and #cast.stacks==2)
 assert(cast.stacks[2].name==molten.name and cast.stacks[2].size==9216)
 assert(pick("").stacks[2].name=="minecraft:bedrock")
 assert(not pick("b"))
 assert(not pcall(pick,"q") and #output==0)
 assert(run("form=cast").label=="furnace")
 local other=clone(furnace);other.inputs[1].name="alternate-dust"
 fixtures[target.name]={other,casting,furnace}
 assert(pick("2","choices=2").label=="fluidsolidifier")
 fixtures[target.name]={casting}
 input={"yes"};output={};auto("apply","root")
 assert(#output==1 and output[1].label=="fluidsolidifier")
 fixtures[target.name]={furnace,casting}
 fixtures[molten.name]={extract}
 input={"2","yes"};output={};auto("apply","heat=ebf")
 assert(#output==2 and output[1].label:find("LOOP") and output[2].label=="fluidsolidifier")
 fixtures[molten.name]={extract,melt}
 target=molten
 log("Furnace and casting choice, scaling, variant counts, base, cancel and loop checks passed")
end
-- The addon can return a stale snapshot as nil, reason or raise it as an OC error.
do
 local original=me.checkDraft
 local stale="AE2 patterns changed, check again"
 local resets,seen,probes=0,{},0
 local molten=clone(target);molten.missing=144
 target=item("mining-drone")
 short={name="proxy",list={molten}}
 local function apply()
   input={"yes"};output={}
   return pcall(auto,"apply","request=network","form=cast","heat=ebf","multiply=64")
 end
 function me.checkDraft(reset,slot,n,x)
   if reset then resets=resets+1;seen={};if n==0 then return true end end
   if n==0 then
     probes=probes+1
     if probes==2 then return nil,stale end
     assert(seen["molten.alloy"] and seen["alloy-ingot"] and seen.mixed)
     return true
   end
   if resets==1 and x.name=="alloy-ingot" then return nil,stale end
   if resets==2 and x.name=="alloy-ingot" then error(stale) end
   if resets==3 and x.name=="alloy-ingot" then assert(seen["molten.alloy"]) end
   if resets==4 and x.name=="alloy-ingot" then return nil,stale end
   assert(not seen[x.name]);seen[x.name]=true
   return true
 end
 local ok,why=apply()
 assert(ok,tostring(why))
 assert(#output==3 and resets==6 and probes==4)
 assert(output[1].label=="mixer" and output[3].label=="fluidextractor")
 -- A changed dependency that now loops must stop before encoding.
 resets=0
 function me.checkDraft(reset,slot,n,x)
   if reset then resets=resets+1 end
   if n==0 then return nil,stale end
   return resets<3 or x.name~="mixed"
 end
 ok,why=apply()
 assert(not ok and #output==0 and tostring(why):lower():find("loop"),tostring(why))
 -- Constant churn must be bounded. Other errors must not be retried.
 local calls=0
 function me.checkDraft()
   calls=calls+1;assert(calls<10)
   return nil,stale
 end
 ok,why=apply()
 assert(not ok and #output==0 and calls>1 and calls<10 and tostring(why):find("refresh"),tostring(why))
 calls=0
 function me.checkDraft()calls=calls+1;return nil,"AE2 grid offline" end
 ok,why=apply()
 assert(not ok and #output==0 and calls==1 and tostring(why):find("AE2 grid offline"))
 me.checkDraft=original
 log("Network proxy, stale draft replay, mid-write recovery, new loop and bounded retry passed")
end
do
 local path="/home/.auto-pattern-bases"
 local function apply(...)
  output={};auto("apply",...)
 end
 target=item("part");fixtures={};known={};short=nil
 setRoutes("lathe","hammer")
 input={"B"};apply("root");assert(#output==0 and not config[path])
 input={"" ,"yes"};apply("root");assert(output[1].stacks[2].name=="minecraft:bedrock")
 input={"r"};apply("root");assert(#output==0 and config[path]:find("part"))
 local old=me.craftStatus
 function me.craftStatus(x)assert(x.name~="part","visited a saved base");return old(x)end
 target.size=55;apply();assert(#output==0)
 target=item("product");fixtures.product={recipe("assembler","part","product")}
 input={"yes"};apply();assert(#output==1 and output[1].stacks[2].name=="part")
 me.craftStatus=old
 auto("base","remove","1");assert(config[path]=="")
 target=item("part");target.damage=2;target.hasTag=true;target.tag="\0\1\n\255"
 auto("base","add");apply();assert(#output==0)
 target.tag="\0\1\n\254"
 input={"yes"};apply("root","quiet");assert(#output==1)
 auto("base","remove","1")
 target=item("part");target.form="dust"
 setRoutes("packager","macerator")
 fixtures.part[1].inputs[1].form="dustTiny"
 fixtures.part[2].inputs[1].form="gem"
 input={"yes"};apply("root");assert(#output==0,"Tiny piles must not become a Packager draft")
 assert(run("prefer=macerator,packager").label=="macerator")
 assert(run("prefer=packager,macerator").label=="macerator")
 fixtures.part[2].inputs[1].form="ore"
 input={"yes"};apply("root","prefer=macerator,packager");assert(#output==0)
 fixtures.part[2].inputs[1].form="gem"
 local pair=clone(fixtures.part)
 for j=3,270 do fixtures.part[j]=recipe("macerator","scrap"..j,"part") end
 fixtures.part[271]=recipe("mixer","alloy","part")
 assert(run("prefer=macerator,packager").label=="mixer")
 fixtures.part=pair
 target=item("product");fixtures.product[1].inputs[1].form="dust"
 known.stock={{inputs={}}}
 input={"yes"};apply();assert(#output==1)
 input={"yes"};apply("prefer=macerator,packager");assert(#output==2 and output[1].label=="macerator")
 target=item("part");target.form="dust"
 auto("base","add");apply("prefer=macerator,packager");assert(#output==0)
 auto("base","remove","1")
 log("One-run skip, permanent base, exact NBT, parent recipe and dust priorities passed")
 local function example(slot,...)
   return {slot=slot,token="t"..slot,outputs={...},count=1}
 end
 local hidden=item("hidden");hidden.hasTag=true
 local slots={[2]=example(2,item("part"),fluid("water")),[3]=example(3,item("invalid"),hidden),
   [5]=example(5,item("part")),[7]={slot=7,error="malformed"}}
 local cleared={}
 function writer.nextBasePattern(first,last)
   for i=first,last do if slots[i] then return slots[i] end end
   return {done=true}
 end
 function writer.wipeBasePattern(i,token)
   assert(config[path]:find("part") and config[path]:find("water"),"wiped before saving list")
   assert(token=="t"..i)
   if i==5 then return nil,"changed" end
   cleared[#cleared+1]=i;slots[i]=nil;return true
 end
 function writer.patternCapacity()return {slots=243,free=238,blanks=0,capacity=0}end
 input={"no"};auto("base","import");assert(#cleared==0 and config[path]=="")
 local fs=package.loaded.filesystem
 local rename=fs.rename
 function fs.rename(a,b)
   if a==path..".new" then return nil,"disk full" end
   return rename(a,b)
 end
 input={"wipe"};assert(not pcall(auto,"base","import"))
 assert(#cleared==0 and config[path]=="");fs.rename=rename
 input={"wipe"};auto("base","import")
 assert(#cleared==1 and cleared[1]==2 and slots[3] and slots[5] and slots[7])
 assert(not config[path]:find("invalid"))
 local _,lines=config[path]:gsub("\n","");assert(lines==2)
 target=fluid("water",9000);apply("root");assert(#output==0)
 slots[243]=example(243,item("last"))
 input={"wipe"};auto("base","import","slot=243")
 assert(#cleared==2 and cleared[2]==243 and config[path]:find("last"))
 auto("base","list")
 log("Chest import, cancellation, save failure, changed slot, hidden outputs, duplicates, fluids and single slot passed")
end
-- A GT polymer has the display name "Pulp" but the dust ore prefix.
do
 function writer.patternCapacity()return {blanks=64,free=64}end
 local function polymer(form,label,n)
   local x=item("radox-"..form,n)
   x.form=form;x.material="RadoxPoly";x.label="Radox Polymer "..label
   return x
 end
 local pulp=polymer("dust","Pulp",1)
 local ingot=polymer("ingot","Ingot",1)
 local function route(id,src)
   local r=recipe(id,"src","out")
   r.inputs={src};r.outputs={clone(pulp)}
   return r
 end
 local small=route("packager",polymer("dustSmall","Small Pile",4))
 local tiny=route("packager",polymer("dustTiny","Tiny Pile",9))
 local grind=route("macerator",ingot)
 local scrap=route("macerator",polymer("plate","Plate",1))
 local mixer=route("mixer",item("stock"))
 target=pulp;short=nil;known={[ingot.name]={{}}}
 fixtures={[pulp.name]={small,tiny,grind,scrap}}
 local function checkIngot(row)
   assert(row.label=="macerator" and row.stacks[2].name==ingot.name,"Expected Radox ingot, got "..row.label)
 end
 checkIngot(run())
 checkIngot(run("prefer=macerator,packager"))
 fixtures[pulp.name]={scrap,grind,tiny,small}
 checkIngot(run("prefer=packager,macerator"))
 local saved=config[path].."\nprefer=packager,lathe,unpackager,cuttingsaw\n"
 config[path]=saved
 checkIngot(run())
 assert(config[path]==saved)
 input={"11","P","s"};auto("settings")
 assert(config[path]:find("prefer=lathe,cuttingsaw\n"))
 input={"11","M","11","","s"};auto("settings")
 assert(config[path]:find("prefer=macerator,lathe,cuttingsaw\n"))
 target=item("proxy");short={name="proxy",list={clone(pulp)}};short.list[1].missing=64
 input={"yes"};output={};auto("apply","request=network","multiply=64")
 assert(#output==1);checkIngot(output[1]);assert(output[1].stacks[2].size==64)
 short=nil;target=pulp
 for j=5,270 do fixtures[pulp.name][j]=scrap end
 checkIngot(run())
 fixtures[pulp.name][271]=mixer
 assert(run().label=="mixer")
 fixtures[pulp.name]={small,grind}
 blocked=ingot.name;assert(run().label:find("LOOP"));blocked=nil
 grind.outputs[1].chance=5000
 input={"yes"};output={};auto("apply","root","prefer=packager")
 assert(#output==0,"Small piles must not become a Packager draft")
 grind.outputs[1].chance=10000
 target=ingot;known={}
 local smelt=recipe("furnace","src","out")
 smelt.inputs={pulp};smelt.outputs={ingot};fixtures[ingot.name]={smelt}
 local oldPrint,lines=print,{}
 print=function(msg) lines[#lines+1]=msg end
 input={"yes"};output={};auto("apply","quiet")
 print=oldPrint
 assert(table.concat(lines,"\n"):find("ingot would loop"))
 assert(#output>0)
 for _,row in ipairs(output) do assert(row.label~="macerator","ingot fed itself through dust") end
 input={"11","-","s"};auto("settings");assert(config[path]:find("prefer=\n"))
 input={"d","21","s"};auto("settings")
 log("Radox pulp, saved priorities, scaled proxy, scrap, mixer and loop safety passed")
end
-- A freezer's fluid recipe is independent of the hot-ingot shortcut.
do
 local metal=fluid("molten.fermium",1000)
 local plasma=fluid("plasma.fermium",1000)
 local bar=item("fermium-ingot");bar.form="ingot";bar.material="Fermium"
 local powder=item("fermium-dust");powder.form="dust";powder.material="Fermium"
 local function process(id,src,dst)
   local r=recipe(id,"x","y");r.inputs={clone(src)};r.outputs={clone(dst)};return r
 end
 local freeze=process("vacuumfreezer",plasma,metal)
 local extract=process("fluidextractor",bar,fluid(metal.name,144))
 local function scrap(f,n)
   local src=item("fermium-"..f);src.material="Fermium";src.form=f
   local r=process("macerator",src,powder);r.outputs[1].size=n;return r
 end
 known={};short=nil;target=metal
 fixtures={[metal.name]={extract,freeze},[bar.name]={process("furnace",powder,bar)},
    [powder.name]={scrap("block",9),process("macerator",bar,powder),scrap("stickLong",1)}}
 local function checkFreeze(r,n)
   assert(r and r.label=="vacuumfreezer","Expected Fermium plasma, got "..tostring(r and r.label))
   assert(#r.stacks==2 and r.stacks[1].name==metal.name and r.stacks[2].name==plasma.name)
   assert(r.stacks[1].size==n and r.stacks[2].size==n)
 end
 local savedSettings=config[path]
 local decisions="/home/.auto-pattern-plasma"
 local function prompt(answer,...)
   input={answer,"yes"};output={};auto("apply","root",...)
   assert(#output<=1);return output[1]
 end
 assert(run("prefer=vacuumfreezer").label=="fluidextractor") -- quiet
 checkFreeze(prompt("1","cool=direct","heat=ebf","multiply=64"),64000)
 checkFreeze(prompt("1","cool=split","heat=molten"),1000)
 assert(prompt("2").label=="fluidextractor" and not config[decisions])
 assert(prompt("").label=="fluidextractor" and not config[decisions])
 assert(not prompt("b") and not config[decisions])
 assert(not pcall(prompt,"q") and #output==0)
 input={};auto("rules");assert(not config[decisions])
 target=item("drone");fixtures.drone={process("assembler",metal,target)}
 input={"1","yes"};output={};auto("apply","prefer=macerator,packager","cool=direct")
 assert(#output==2 and output[2].label=="assembler");checkFreeze(output[1],1000)
 target=item("network-proxy");short={name="proxy",list={clone(metal)}};short.list[1].missing=144
 input={"A","yes"};output={};auto("apply","request=network","multiply=64","prefer=macerator,packager")
 assert(#output==1);checkFreeze(output[1],64000)
 assert(config[path]==savedSettings and config[decisions]:find("molten.fermium=allow",1,true))
 short=nil;target=metal;checkFreeze(run(),1000)
 blocked=plasma.name;assert(run().label:find("LOOP"));blocked=nil
 freeze.inputs[1].name="plasma.other"
 assert(run().label=="fluidextractor")
 fixtures[metal.name]={extract}
 assert(run().label=="fluidextractor")
 input={"yes"};output={};auto("apply","prefer=macerator,packager")
 assert(#output==3 and output[1].label:find("LOOP") and output[2].label=="furnace")
 target=powder
 assert(run("prefer=macerator,packager").stacks[2].name==bar.name)
 target=fluid("molten.iron",144)
 local iron=process("vacuumfreezer",fluid("plasma.iron"),fluid(target.name))
 fixtures[target.name]={iron,process("fluidextractor",extract.inputs[1],target)}
 assert(run().label=="fluidextractor")
 assert(prompt("N","prefer=vacuumfreezer").label=="fluidextractor")
 assert(config[decisions]:find("molten.iron=avoid",1,true))
 input={"yes"};output={};auto("apply","root");assert(output[1].label=="fluidextractor")
 fixtures[target.name]={iron}
 input={};output={};auto("apply","root","quiet","prefer=vacuumfreezer");assert(#output==0)
 auto("plasma","list");auto("plasma","remove","2")
 assert(not config[decisions]:find("iron") and config[decisions]:find("fermium"))
 assert(not prompt("2"))
 assert(prompt("1").label=="vacuumfreezer")
 input={};output={};auto("apply","root","quiet");assert(#output==0)
 auto("plasma","remove","1");assert(config[decisions]=="")
 log("Plasma prompt, default avoid, quiet, per-fluid allow/avoid, reset and plasma-only route passed")
 log("Fermium plasma cooling, x64 proxy, child fluid, missing route, recycling and cycle checks passed")
end
-- Annealed Copper Bolt: hand saw, cutting saw and extruder.
do
 local saved=config[path]
 local oldTables=me.getTableRecipes
 target=item("annealed-bolt");target.form="bolt";known={};short=nil
 local function bolt(id,source,yield)
   local r=recipe(id,source,target.name)
   r.outputs[1].size=yield
   return r
 end
 local hand=bolt("crafting_table","rod",2)
 hand.crafting=true;hand.recipe=4;hand.complete=true
 hand.inputs[2]=item("single-use-saw");hand.inputs[2].slot=2
 local cutter=bolt("cuttingsaw","rod",4)
 cutter.inputs[2]=fluid("lubricant",5)
 local press=bolt("extruder","ingot",8)
 press.inputs[2]=item("bolt-shape",0);press.inputs[2].reusable=true
 fixtures={[target.name]={cutter,press},["table"..target.name]={hand}}
 local lookups=0
 function me.getTableRecipes(...)lookups=lookups+1;return oldTables(...)end
 input={"2","yes"};output={};auto("apply","root","choices=2")
 assert(#output==1 and output[1].label=="extruder" and lookups==0,"Machine recipes must exclude the hand saw")
 input={"11","macerator,packager,cuttingsaw,lathe","11","E","11","e","s"}
 auto("settings")
 assert(config[path]:find("prefer=extruder,macerator,cuttingsaw,lathe"))
 local result=run("multiply=64")
 assert(result.label=="extruder" and #result.stacks==2 and result.stacks[1].size==512)
 assert(result.stacks[2].name=="ingot" and result.stacks[2].size==64)
 local cut=run("prefer=cuttingsaw,extruder")
 assert(cut.label=="cuttingsaw + lubricant" and cut.stacks[1].size==4 and cut.stacks[2].name=="rod")
 fixtures[target.name]={press}
 assert(run("prefer=crafting_table").label=="extruder" and lookups==0)
 fixtures[target.name]={}
 local fallback=run("multiply=64")
 assert(fallback.craft and fallback.stacks[1].size==2 and lookups==1)
 me.getTableRecipes=oldTables;config[path]=saved
 log("Bolt machine priority, E shortcut, x64 extrusion, cutting saw and grid-only fallback passed")
end
do
 local previous=config[path]
 config[path]="sort=dependency\n"
 known={}; short=nil; blocked=nil
 local originalStatus,oldGT,oldTables=me.craftStatus,me.getGTRecipes,me.getTableRecipes
 function me.renamedItem(s,label)
   local x=clone(s); x.size=1
   x.named=label~=""; x.customName=x.named and label or nil
   x.label=x.customName or x.name
   x.hasTag=x.named or x.baseTag~=nil
   x.nameOnly=x.named and not x.baseTag
   x.tag=x.baseTag and x.baseTag..label or nil
   return x
 end
 function me.craftStatus(x)
   local supplied=known[x.customName or x.name]
   return {total=supplied and 1 or 0}
 end
 function me.getGTRecipes(x,start,n,quick,lines)
   assert(quick and lines)
   return oldGT(x)
 end
 function me.getTableRecipes(x,start,n,dire)
   assert(dire)
   return oldTables(x)
 end
 local uiv=item("dreamcraft:CircuitUIV",4)
 uiv.damage=5
 target=me.renamedItem(uiv,"Assline2")
 local draft=run("multiply=64")
 assert(not draft.craft and draft.label=="Assline2" and #draft.stacks==2)
 assert(draft.stacks[1].customName=="Assline2" and draft.stacks[1].size==1)
 assert(draft.stacks[2].name==uiv.name and not draft.stacks[2].named and draft.stacks[2].damage==5)
 uiv.baseTag="other-data";target=me.renamedItem(uiv,"Custom")
 draft=run()
 assert(draft.label=="Rename Custom")
 assert(draft.stacks[1].tag=="other-dataCustom" and draft.stacks[2].tag=="other-data")
 log("Name-only without raw NBT, renamed UIV circuit, metadata and unrelated NBT passed")
 local zpm="dreamcraft:CircuitZPM"
 target=item("fusion")
 local line=recipe("assemblyline","casing","fusion")
 line.assembly=true
 for i=2,5 do line.inputs[i]=item(zpm);line.inputs[i].slot=i end
 line.inputs[6]=item("wire",32)
 line.inputs[7]={name="solder",size=1152,type="fluid"}
 fixtures.fusion={line}
 known={[zpm]=true,casing=true,wire=true,solder=true}
 input={"n","yes"};output={};auto("apply","multiply=64")
 assert(#output==4)
 for i,label in ipairs({"Assline","Assline1","Assline2"}) do
   assert(output[i].label==label)
   assert(output[i].stacks[1].customName==label and output[i].stacks[2].name==zpm)
   assert(output[i].stacks[1].size==1 and output[i].stacks[2].size==1)
 end
 local normal=output[4]
 assert(not normal.craft and normal.label=="Assembly Line" and #normal.stacks==8)
 local t=normal.stacks
 assert(t[1].size==1 and t[2].name=="casing" and not t[3].named and t[3].name==zpm)
 for i=4,6 do assert(t[i].size==1 and t[i].slot==i-1 and t[i].customName==output[i-3].stacks[1].customName) end
 assert(t[7].size==32 and not t[7].named and t[8].type=="fluid" and t[8].size==1152)
 local savedLine=clone(line.inputs)
 for i=7,14 do line.inputs[i]=item(zpm);line.inputs[i].slot=i end
 input={"n","yes"};output={};auto("apply","sort=machine")
 assert(#output==12 and output[1].label=="Assembly Line")
 for i=0,10 do assert(output[i+2].label=="Assline"..(i==0 and "" or tostring(i))) end
 line.inputs=savedLine
 input={"q"};output={};assert(not pcall(auto,"apply") and #output==0)
 input={"n","n","19","TestLine","s"};auto("settings");assert(config[path]:find("alias=TestLine"))
 line.inputs[8]=item("wire",2);line.inputs[8].slot=7
 known.TestLine1=true
 input={"a","yes"};output={};auto("apply","multiply=64")
 assert(#output==4)
 local advanced=output[4];t=advanced.stacks
 assert(advanced.label=="Advanced Assembly Line" and t[1].size==64 and t[3].size==64)
 assert(t[4].customName=="TestLine" and t[5].customName=="TestLine1" and t[6].customName=="TestLine2")
 assert(t[7].size==2048 and t[8].size==73728 and t[9].size==128 and t[9].customName=="TestLine")
 assert(output[1].label=="TestLine" and output[2].label=="TestLine2" and output[3].label=="TestLine")
 assert(output[3].stacks[1].size==1 and output[3].stacks[2].name=="wire")
 input={"","yes"};output={};auto("apply","root","alias=MyLine","multiply=1024")
 assert(#output==1 and output[1].stacks[4].customName=="MyLine" and output[1].stacks[1].size==1)
 line.inputs[8]=me.renamedItem(item(zpm),"TestLine")
 input={"yes"};output={};auto("apply","root")
 assert(#output==1 and output[1].label:find("EDIT"))
 log("Assembly Line x1, advanced x64, slot names, alias reuse, saved prefix, collision and cancel passed")
 target=item("infinity")
 local grid={machine="dire_crafting",dire=true,recipe=2,inputs={},outputs={item("infinity",2)},suggestedLabel="Dire Crafting"}
 for i=1,81 do grid.inputs[i]=item(i==81 and "star" or "dust");grid.inputs[i].slot=i end
 fixtures.tableinfinity={grid,{machine="crafting_table",crafting=true,recipe=1,inputs={item("dust")},outputs={item("infinity")}}}
 draft=run("multiply=64")
 assert(not draft.craft and draft.label=="Dire Crafting" and #draft.stacks==3)
 assert(draft.stacks[1].size==128 and draft.stacks[2].size==5120 and draft.stacks[3].size==64)
 for i=1,81 do grid.inputs[i].name="part"..i end
 draft=run()
 assert(#draft.stacks==82 and draft.stacks[82].name=="part81")
 grid.inputs={item("star"),item("star")};grid.shaped=false
 grid.inputs[1].choices=2
 function me.getTableChoices(x,id,slot) assert(id==2 and slot==1);return {done=true,entries={item("dust"),item("star")}} end
 input={"2","yes"};output={};auto("apply","root")
 assert(#output[1].stacks==2 and output[1].stacks[2].size==2)
 grid.inputs[1].choices=nil;grid.inputs[1].wildcard=true
 assert(run().label:find("EDIT"))
 fixtures.infinity={recipe("assembler","other","infinity")}
 assert(run().label=="assembler")
 config[path]=previous
 me.craftStatus,me.getGTRecipes,me.getTableRecipes=originalStatus,oldGT,oldTables
 log("Dire 9x9, shapeless choices, 81 distinct inputs, grouping, multiplication, fallback and machine priority passed")
end
do
 local basePath="/home/.auto-pattern-bases"
 local oldConfig,oldBases=config[path],config[basePath]
 config[path]="sort=dependency\n";config[basePath]=""
 fixtures={};short=nil;blocked=nil;planCount=0
 local oldRequest=me.simulateRequest
 local called,lastMode,cancel,changed,rounds=0,nil,false,false,0
 local function id(s) return s.name.."/"..(s.tag or s.customName or "") end
 local queue,seen,bases
 local uploaded=0
 function me.beginChain(token,index,mode,max)
   assert(token=="exact" and index==1 and max==4096)
   called=called+1;lastMode=mode
   queue,seen,bases={target},{},{}
   return "chain"
 end
 function me.chainBases(ticket,...)
   assert(ticket=="chain")
   for _,s in ipairs({...}) do bases[id(s)]=true;uploaded=uploaded+1 end
   return true
 end
 function me.chainPage(ticket,...)
   assert(ticket=="chain")
   rounds=rounds+1
   for _,s in ipairs({...}) do queue[#queue+1]=s end
   local missing={}
   local s=table.remove(queue,1)
   if s and not bases[id(s)] and not seen[id(s)] then
     seen[id(s)]=true
     local patterns=known[s.name]
     if s==target and lastMode=="interface" then patterns={{inputs={item("stocked")}}} end
     if patterns then
       for _,child in ipairs(patterns[1].inputs) do queue[#queue+1]=child end
     else missing[1]=s end
   end
   return {missing=missing,checked=rounds,done=#queue==0}
 end
 function me.endChain(ticket,abort)
   assert(ticket=="chain");cancel=abort or false;return not changed
 end
 local tagged=item("base");tagged.tag="abc\0\255";tagged.hasTag=true
 local named=item("base");named.hasTag=true;named.nameOnly=true;named.customName="Assline"
 local function saveBase(x)
   target=x;auto("base","add")
 end
 saveBase(tagged);saveBase(named);saveBase(fluid("coolant"))
 target=item("machine")
 known={machine={{inputs={item("stocked"),item("stocked")}}},
        stocked={{inputs={item("unpatterned"),tagged,named,fluid("coolant")}}},
        source={{inputs={item("subpart")}}},supply={{inputs={}}}}
 fixtures.unpatterned={recipe("assembler","source","unpatterned")}
 fixtures.subpart={recipe("wiremill","supply","subpart")}
 input={};output={};auto("apply")
 assert(planCount==1 and #output==0 and called==0)
 input={"n","n","20","s"};auto("settings")
 assert(config[path]:find("plan=complete"))
 input={"yes"};output={};auto("apply")
 assert(#output==2 and output[1].stacks[1].name=="subpart" and output[2].stacks[1].name=="unpatterned")
 assert(uploaded==3 and rounds>3 and lastMode=="sample" and planCount==1 and not cancel)
 do
   local oldPrint,lines=print,{}
   print=function(s) lines[#lines+1]=s end
   known.machine[1].inputs[3]={type="unsupported",name="",label="essentia aer",size=7}
   input={"yes"};output={};auto("apply")
   assert(#output==2 and table.concat(lines,"\n"):find("Supply manually: essentia aer"))
   known.machine[1].inputs[3]=nil
   print=oldPrint
 end
 input={};output={};auto("apply","plan=missing")
 assert(planCount==2 and #output==0)
 target=item("minecraft:paper");target.named=true;target.label="Private proxy";target.hasTag=true
 function me.simulateRequest()error("complete checks must not request a craft")end
 input={"yes"};output={};auto("apply","root")
 assert(lastMode=="interface" and #output==1 and output[1].stacks[1].name=="unpatterned")
 known[target.name]={{inputs={item("subpart")}}}
 input={"yes"};output={};auto("apply","request=network")
 assert(lastMode=="network" and #output==1 and output[1].stacks[1].name=="subpart")
 target=item("unpatterned")
 input={"yes"};output={};auto("apply","request=sample")
 assert(#output==2 and output[2].stacks[1].name=="unpatterned")
 changed=true;input={"yes"};output={}
 assert(not pcall(auto,"apply") and #output==0)
 changed=false
 local page=me.chainPage
 function me.chainPage()error("limit reached")end
 assert(not pcall(auto,"apply") and cancel and #output==0)
 me.chainPage=page
 me.beginChain=nil
 assert(not pcall(auto,"apply") and #output==0)
 me.simulateRequest=oldRequest
 config[path]=oldConfig;config[basePath]=oldBases
 log("Stock-hidden missing patterns, complete chain settings, both proxies, recursive drafts, exact bases and stale scans passed")
end
do
 local cfg=config[path]
 config[path]=nil;short=nil;known={};fixtures={}
 target=item("assembly")
 local parent=recipe("assembler","unused","assembly")
 parent.machineName="Assembler";parent.suggestedLabel="Assembler Circuit 9"
 parent.inputs={item("wire"),item("case"),item("other"),item("missing"),item("advanced")}
 fixtures.assembly={parent}
 fixtures.wire={recipe("wiremill","raw","wire")}
 fixtures.case={recipe("assembler","raw","case")}
 fixtures.other={recipe("assembler","raw","other")}
 fixtures.advanced={recipe("blastfurnace","raw","advanced")}
 fixtures.advanced[1].machineName="EBF";fixtures.advanced[1].suggestedLabel="Direct EBF"
 for _,id in ipairs({"case","other"}) do
   fixtures[id][1].machineName="Assembler";fixtures[id][1].suggestedLabel="Assembler Circuit 4"
 end
 known.raw={{inputs={}}}
 local oldPrint=print
 local preview={}
 print=function(msg)if msg:match("^%d+%. ") then preview[#preview+1]=msg end end
 input={};output={};auto("preview");assert(#output==0)
 print=oldPrint
 input={"yes"};auto("apply")
 local expected={"case","other","assembly","advanced","wire","missing"}
 assert(#output==6 and #preview==6)
 for i,x in ipairs(expected) do
   assert(output[i].stacks[1].name==x and preview[i]:find("-> 1x "..x,1,true),i.." wrong order")
 end
 input={"yes"};output={};auto("apply","sort=dependency")
 assert(output[1].stacks[1].name=="wire" and output[6].stacks[1].name=="assembly")
 config[path]=cfg
 log("Default machine groups, circuit labels, direct EBF, output names, manual last, preview order and dependency override passed")
end
do
 local nextPattern,capacity=writer.nextBasePattern,writer.patternCapacity
 local labels={[2]="Wiremill",[6]="EDIT - check",[10]="Assembler Circuit 4",[14]="",[18]="Direct EBF"}
 local names={}
 local written=nil
 function writer.patternCapacity()return {slots=19,capacity=0,blanks=0,free=0} end
 function writer.nextBasePattern(first,last)
   for i=first,last do
     if labels[i] then
       local x=item("part");x.customName=names[i]
       return {slot=i,outputs={x},token="s"..i,label=labels[i]}
     end
   end
   return {done=true}
 end
 function writer.reorderPatterns(tokens)written=tokens;return 4 end
 input={"no"};auto("sort");assert(not written)
 input={"yes"};auto("sort");assert(written=="s10,s18,s2,s6")
 labels={"Assline10","Rename Assline2","Assline","Assline1"}
 names={"Assline10","Assline2","Assline","Assline1"}
 input={"yes"};auto("sort");assert(written=="s3,s4,s2,s1")
 names={}
 labels={[1]="Assembler",[2]="Wiremill"};written=nil
 input={};auto("sort");assert(not written)
 labels={[2]="Wiremill",[4]="Assembler"}
 function writer.reorderPatterns()return nil,"Chest changed" end
 input={"yes"};assert(not pcall(auto,"sort"))
 writer.nextBasePattern,writer.patternCapacity,writer.reorderPatterns=nextPattern,capacity,nil
 log("Existing chest sort, cancellation, ignored unlabeled stacks, no-op and stale preview passed")
end
do
 local old=config[path]
 config[path]=nil;known={};fixtures={};short=nil
 target=item("gregtech:gt.neutroniumHeatCapacitor")
 local cool=recipe("vacuumfreezer",target.name,target.name)
 cool.inputs[1].damage=32767
 local make=recipe("assembler","plateDenseNeutronium",target.name)
 make.inputs={item("plateDenseNeutronium",8),item("stickLongNetherite",4)}
 fixtures[target.name]={cool,make}
 local built=run("cool=direct","multiply=64")
 assert(built.label=="assembler","a wildcard capacitor is a refill, not production")
 assert(built.stacks[1].size==64 and built.stacks[2].size==512 and built.stacks[3].size==256)
 assert(run("cool=split","prefer=vacuumfreezer").label=="assembler")
 local used=clone(cool);used.inputs[1].damage=100
 fixtures[target.name]={used,make}
 assert(run("cool=direct").label=="assembler","prefer production over repair with fixed damage")
 fixtures[target.name]={cool}
 assert(run().label:find("LOOP"),"refill-only loop")
 target=item("cooled-component")
 fixtures[target.name]={recipe("vacuumfreezer","warm-component",target.name)}
 assert(run("cool=direct").label=="vacuumfreezer","ordinary cooling is not a direct blast")
 log("Neutronium heat capacitor production, wildcard recharge loop and non-ingot cooling passed")
 target=item("insulated-cable")
 local function coat(dust,rubber,ticks,batch)
   local r=recipe("cable","wire",target.name)
   r.ticks=ticks;r.eut=8;r.specialValue=0
   r.inputs={item("wire",batch),item(dust),fluid(rubber,batch*36)}
   r.outputs[1].size=batch;r.suggestedLabel="Cable";r.machineName="Cable"
   return r
 end
 local assembler=recipe("assembler","wire",target.name)
 local all={assembler}
 for _,dust in ipairs({"PVC","PDMS"}) do
   for _,rubber in ipairs({"SBR","silicone"}) do
     all[#all+1]=coat(dust,rubber,400,4)
     all[#all+1]=coat("small-"..dust,rubber,100,1)
   end
 end
 fixtures[target.name]=all
 local original=me.getGTRecipes
 local pages=0
 function me.getGTRecipes(x,offset)
   local out={}
   for n=offset+1,math.min(offset+3,#all) do out[#out+1]=clone(all[n]) end
   pages=pages+1
   return {entries=out,next=offset+#out,done=offset+#out==#all}
 end
 local result=run("multiply=64","choices=1")
 assert(pages==3 and result.label=="L.A.T.E.X.","pick the last NEI cable recipe across pages")
 assert(#result.stacks==4 and result.stacks[1].size==256 and result.stacks[2].size==256)
 assert(result.stacks[3].name=="PDMS" and result.stacks[3].size==64)
 assert(result.stacks[4].name=="silicone" and result.stacks[4].size==9216)
 assert(run("prefer=assembler").label=="assembler")
 me.getGTRecipes=original
 local high=coat("best","rubber",50,1);high.eut=32
 local bad=coat("invalid","rubber",500,4);bad.eut=64;bad.inputs[2].damage=32767
 fixtures[target.name]={high,all[2],bad}
 assert(run().stacks[3].name=="best","EU/t takes precedence and invalid inputs are skipped")
 local simple=coat("circuit","rubber",100,1)
 simple.inputs[2].size=0;simple.inputs[2].reusable=true;simple.suggestedLabel="Cable Circuit 24"
 fixtures[target.name]={simple,assembler}
 local single=run()
 assert(single.label=="L.A.T.E.X. Circuit 24" and #single.stacks==3)
 config[path]=old
 log("Cable NEI order, paged ties, x64 batches, circuit, explicit preference and unsafe input passed")
end
-- Install from the same string the addon returns, validate and restore backup.
local program=assert(open("../program/auto.lua","rb"))
local data=program:read("*a");program:close()
io.open=function(p,mode)
 if mode=="rb" and not config[p] then return nil end
 return {read=function()return config[p] end,write=function(_,s)config[p]=s;return true end,close=function()end}
end
config["/bin/auto.lua"]="old"
assert(load(data))("install",data)
assert(config["/bin/auto.lua"]==data and config["/bin/auto.lua.bak.0"]=="old")
log("In-game installation and backup passed")
