-- AutoPattern 0.5.1 for OC Craft Planner 0.5.0 and GTNH 2.9.1
local component=require("component")
local args={...}
local cmd=args[1] or "preview"
if cmd=="install" then
  local fs=require("filesystem")
  local src=assert(args[2],"Pass the program source to install")
  assert(load(src))
  local path="/bin/auto.lua"
  local function unique(base)
    local i=0
    while fs.exists(base.."."..i) do i=i+1 end
    return base.."."..i
  end
  local tmp=unique(path..".part")
  local f=assert(io.open(tmp,"wb"));assert(f:write(src));f:close()
  f=assert(io.open(tmp,"rb"));local ok=f:read("*a")==src;f:close()
  assert(ok,"Download incomplete. Check disk space.")
  local backup=unique(path..".bak")
  if fs.exists(path) then assert(fs.rename(path,backup));print("Previous copy: "..backup) end
  local success,why=fs.rename(tmp,path)
  if not success then
    if fs.exists(backup) then fs.rename(backup,path) end
    error(why)
  end
  print("AutoPattern installed. Run auto settings.")
  return
end
local function help()
  print("auto setup | settings | list | preview | apply | rules")
  print("slot=1 output=1 request=auto|interface|network|sample")
  print("form=cast|metal heat=ebf|molten cool=split|direct")
  print("gas=xenon includegas=true lubricant=false multiply=1 choices=4")
  print("quiet (use placeholders instead of prompting) root (one level)")
  print("addr=main source=reader chest=writer (address prefixes)")
  print("Read an offline full Interface. Use an empty staging")
  print("chest with AE2 blanks. Connect main grid separately.")
end
if cmd~="setup" and cmd~="settings" and cmd~="preview" and cmd~="apply" and cmd~="list" and cmd~="rules" then help();return end
local opt={slot=1,output=1,form="metal",heat="ebf",cool="direct",choices=4,max=4096,
  addr="",source="",chest="",gas="xenon",includegas=true,lubricant=false,multiply=1,request="auto",prefer="",quiet=false,root=false}
local path="/home/.auto-pattern.cfg"
local keys={"form","heat","cool","gas","choices","quiet","root","includegas","lubricant","multiply","prefer","slot","output","max","addr","chest","request","source"}
local labels={"Metal parts","Blast route","Cooling","Preferred gas","Prompt up to","Ambiguous recipes","Scope","Include blast gas","Include lubricant","Batch multiplier","Other priorities","Request slot","Output slot","Graph limit","ME address","Chest address","Request mode","Reader address"}
local options={
  request={"auto","interface","network","sample"},
  form={"cast","metal"},heat={"ebf","molten"},cool={"split","direct"},
  gas={"nitrogen","helium","argon","radon","neon","krypton","xenon"}
}
local desc={auto="Auto (named paper = interface proxy)",interface="Interface proxy",network="Network proxy",sample="Sample output",cast="Fluid solidifier",metal="Metal forming",ebf="Blast furnace",molten="Godforge Molten Module",
  split="Separate hot ingot",direct="Direct cooled output"}
local defaults={}
for k,v in pairs(opt) do defaults[k]=v end
local function parse(k,v)
  if type(defaults[k])=="boolean" then
    if v=="true" or v=="false" then return v=="true" end
  elseif type(defaults[k])=="number" then
    local n=tonumber(v)
    local cap=({choices=10,max=16384,multiply=2147483647,slot=512,output=64})[k]
    if n and n%1==0 and n>0 and n<=cap then return n end
  elseif k=="addr" or k=="chest" or k=="source" then
    if #v<=36 and v:match("^[%x%-]*$") then return v end
  elseif k=="prefer" then
    if #v<180 and v:match("^[%w%._,%-]*$") then return v end
  elseif options[k] then
    for _,value in ipairs(options[k]) do if value==v then return v end end
  end
  error("Bad setting: "..tostring(k).."="..v,0)
end
local function loadSettings()
  local f=io.open(path,"r")
  if not f then return end
  for line in f:lines() do
    local k,v=line:match("^(%a+)=(.*)$")
    if k then
      local ok,value=pcall(parse,k,v)
      if ok then opt[k]=value else print("Ignored "..line) end
    end
  end
  f:close()
end
local function saveSettings()
  local rows={}
  for _,k in ipairs(keys) do rows[#rows+1]=k.."="..tostring(opt[k]) end
  local data=table.concat(rows,"\n").."\n"
  local fs=require("filesystem")
  local tmp,backup=path..".new",path..".old"
  local f=assert(io.open(tmp,"w"));assert(f:write(data));f:close()
  f=assert(io.open(tmp,"r"));local valid=f:read("*a")==data;f:close()
  assert(valid,"Cannot verify settings file")
  if fs.exists(path) then
    if fs.exists(backup) then assert(fs.remove(backup)) end
    assert(fs.rename(path,backup))
  end
  local ok,why=fs.rename(tmp,path)
  if not ok then
    if fs.exists(backup) then fs.rename(backup,path) end
    error(why)
  end
end
local function display(k)
  if k=="quiet" then return opt.quiet and "Always use placeholders" or "Ask for small sets" end
  if k=="root" then return opt.root and "Requested pattern only" or "Recursive" end
  if type(opt[k])=="boolean" then return opt[k] and "Yes" or "No" end
  if opt[k]=="" then return (k=="addr" or k=="chest" or k=="source") and "Auto-detect" or "No preference" end
  return desc[opt[k]] or tostring(opt[k])
end
local function settings()
  local term=require("term")
  local msg="Select a number to edit."
  local page=1
  while true do
    term.clear()
    print("AUTO PATTERN  /  Settings "..page.."/2")
    print("----------------------------------------------")
    for i=(page-1)*9+1,page*9 do
      print(string.format("%2d  %-18s %s",i,labels[i],display(keys[i])))
    end
    print("----------------------------------------------")
    print("N Next   S Save   D Defaults   Q Discard")
    print(msg)
    io.write("> ")
    local a=(io.read() or "q"):lower()
    local k=keys[tonumber(a)]
    msg="Enter a setting number, S, D or Q."
    if a=="n" then page=3-page;msg="Select a number to edit."
    elseif a=="q" then print("Changes discarded.");return
    elseif a=="s" then saveSettings();print("Saved. Run auto preview or auto apply.");return
    elseif a=="d" then for id,v in pairs(defaults) do opt[id]=v end;msg="Defaults loaded. Press S to save."
    elseif k then
      page=math.ceil(tonumber(a)/9)
      local values=options[k]
      if type(opt[k])=="boolean" then opt[k]=not opt[k]
      elseif values then
        local pos=0
        for j,v in ipairs(values) do if v==opt[k] then pos=j end end
        opt[k]=values[pos%#values+1]
      else
        if k=="prefer" then
          print("First matching machine wins. Use short IDs, e.g.")
          print("wiremill,lathe,cuttingsaw,hammer")
          print("Use auto rules to inspect candidates.")
        end
        local hint=({choices="1-10",max="1-16384",multiply="positive integer",slot="1-512",output="1-64"})[k] or "Enter clears"
        io.write(labels[tonumber(a)].." ("..hint.."): ")
        local v=(io.read() or ""):lower():gsub("%s+","")
        local ok,new=pcall(parse,k,v)
        if ok then opt[k]=new else msg=new end
      end
      if msg:sub(1,3)~="Bad" then msg=labels[tonumber(a)].." changed. Press S to save." end
    end
  end
end
loadSettings()
if cmd=="settings" then settings();return end

for i=2,#args do
  local k,v=args[i]:match("^(%a+)=(.*)$")
  if args[i]=="quiet" or args[i]=="root" then opt[args[i]]=true
  elseif k then opt[k]=parse(k,v:lower())
  else error("Unknown option "..args[i],0) end
end
local main,readers,chests={},{},{}
local setup=cmd=="setup"
local listing=cmd=="list"
local details={}
local function describe(addr,s)
  local info=addr:sub(1,8).." "..(s.block or "")
  if s.x then info=info.." ("..s.x..", "..s.y..", "..s.z..")" end
  if s.slots then info=info.." "..s.slots.." slots, "..s.blanks.." blanks, "..s.capacity.." writable" end
  details[addr]=info
  return info
end
local function detect(list,addr,prefix,role,s)
  if setup or listing then
    local info=describe(addr,s)
    if listing then print(role.."  "..info);print("  "..addr) end
  end
  if setup or listing or addr:sub(1,#prefix)==prefix then list[#list+1]=addr end
end
for addr,kind in component.list() do
  local methods=component.methods(addr)
  if methods and methods.plannerStatus~=nil then
    local ok,status=pcall(component.proxy(addr).plannerStatus)
    if not ok or not status then print("Cannot read planner "..addr)
    elseif status.online then
      detect(main,addr,opt.addr,"Main AE2 grid",status)
      if status.reader and opt.source~="" and not setup then
        if addr:sub(1,#opt.source)==opt.source then readers[#readers+1]=addr end
      end
    elseif status.reader then
      detect(readers,addr,opt.source,"Request interface",status)
    elseif listing or setup then print("Offline controller  "..describe(addr,status)) end
  elseif listing and (kind=="me_controller" or kind=="me_interface") then
    print(kind.." lacks plannerStatus. Check server addon and reconnect Adapter.")
  end
  if methods and methods.stagePattern~=nil then
    if listing or setup then
      local ok,cap=pcall(component.proxy(addr).patternCapacity)
      if ok and cap then detect(chests,addr,opt.chest,"Staging chest",cap)
      else print("Cannot inspect chest "..addr) end
    else detect(chests,addr,opt.chest) end
  end
end
if listing or setup then
  if #main==0 then print("Need an active Controller or full Interface on main AE2.") end
  if #readers==0 then print("Need a disconnected full ME Interface for requests.") end
  if #chests==0 then print("No staging chest. Preview only.") end
  if #main+#readers+#chests==0 then
    print("Check server addon, OC cables and Adapter adjacency.")
  end
  if listing then
    print("Run auto setup to choose blocks or replace old addresses.")
    return
  end
  -- Ignore old bindings while pairing. Never guess among multiple candidates.
  local function choose(label,list)
    table.sort(list)
    print(label)
    for i,a in ipairs(list) do print("  "..i..") "..details[a]) end
    if #list==1 then return list[1] end
    io.write("Number or Q to cancel: ")
    return list[tonumber(io.read() or "") or 0]
  end
  if #main==0 or #readers==0 then return end
  local m=choose("Main network",main)
  if not m then return end
  local r=choose("Request reader",readers)
  if not r then return end
  local w=""
  if #chests>0 then
    w=choose("Staging chest",chests)
    if not w then return end
  end
  print("Main   "..details[m]);print("Reader "..details[r])
  print("Chest  "..(details[w] or "Auto-detect when connected"))
  io.write("Save these adapters? Type yes: ")
  if io.read()=="yes" then
    opt.addr,opt.source,opt.chest=m,r,w
    saveSettings()
    print("Saved. Run auto preview.")
  else print("No settings changed.") end
  return
end
local function pick(list,option)
  assert(#list==1,"Found "..#list.." matches for "..option..". Run auto list, then auto setup.")
  return component.proxy(list[1])
end
local me=pick(main,"addr")
local reader=pick(readers,"source")
assert(me.address~=reader.address,"Use separate reader and main grid adapters.")
local writer
if cmd=="apply" or #chests==1 then writer=pick(chests,"chest") end
local function name(s)
  return (s.label and s.label~="" and s.label) or (s.name..(s.damage and ":"..s.damage or ""))
end
local function key(s)
  return table.concat({s.type or "item",s.name,tostring(s.damage or 0),s.tag or ""},"\0")
end
local function copy(s,q)
  local t={}
  for k,v in pairs(s) do t[k]=v end
  t.size=q or s.size
  return t
end
local function text(stacks)
  local t={}
  for _,s in ipairs(stacks) do
    t[#t+1]=tostring(s.size)..(s.type=="fluid" and "L " or "x ")..name(s)
  end
  return table.concat(t," + ")
end
local function ask(list,describe)
  if #list==1 then return list[1] end
  if opt.quiet or #list>opt.choices or #list==0 then return end
  for i,r in ipairs(list) do print(i..") "..describe(r)) end
  while true do
    io.write("Choose 1-"..#list..", Enter for placeholder, q to abort: ")
    local a=io.read()
    if a=="q" or not a then error("Cancelled before writing",0) end
    if a=="" then return end
    if list[tonumber(a)] then return list[tonumber(a)] end
  end
end
local function pages(fn,x,fnRow,production)
  local offset=0
  repeat
    local p
    if production then p=assert(fn(x,offset,16,true)) else p=assert(fn(x,offset,16)) end
    for _,r in ipairs(p.entries) do fnRow(r) end
    if p.done then return true end
    assert(p.next>offset,"Recipe page stalled")
    offset=p.next
    os.sleep(0)
  until offset>=65536
  return false
end
local function machine(r) return (r.machine:gsub("^gt%.recipe%.","")):lower() end
local function product(r,x)
  for _,s in ipairs(r.outputs) do if key(s)==key(x) then return s end end
end
local function selectIf(t,predicate)
  local a={}
  for _,r in ipairs(t) do if predicate(r) then a[#a+1]=r end end
  if #a>0 then return a end
  return t
end
local function has(t,id)
  for _,r in ipairs(t) do if machine(r)==id then return true end end
end
local function only(t,pred)
  local out={}
  for _,v in ipairs(t) do if pred(v) then out[#out+1]=v end end
  return out
end
local function by(t,m)
  return only(t,function(r)return machine(r)==m end)
end
local function manualMachine(r)
  local m=machine(r):gsub("[_%.]","")
  if r.chemicalPlant or m:find("chemicalplant") or m=="fluidchemicaleactor" then return "Chemical Plant" end
  if m:find("chemicalreactor") then return "Chemical Reactor" end
  if m:find("distill") or m:find("fluidseparator") or m:find("fluidseparation") then return "Fluid separation" end
  if m=="centrifuge" or m=="electrolyzer" then
    for _,s in ipairs(r.inputs) do if s.type=="fluid" then return "Fluid separation" end end
  end
end
local function form(x) return x.hotIngot and "ingotHot" or x.form or "" end
local function ore(x)
  local f=form(x)
  return f=="ore" or f=="rawOre" or f=="crushed" or f=="dustImpure" or f=="dustPure" or f=="dustRefined"
end
local function contains(r,f)
  for _,s in ipairs(r.inputs) do if form(s)==f and not s.reusable then return true end end
end
local function placeholder(x,reason,q)
  return {machine="manual",label="EDIT - "..reason,manual=true,
    inputs={{type="item",name="minecraft:bedrock",damage=0,size=1}},
    outputs={copy(x,q or 1)}}
end
local function warn(msg)
  local ok,gpu=pcall(function() return component.gpu end)
  local old,pal
  if ok and gpu then pcall(function() old,pal=gpu.setForeground(0xff5555) end) end
  print("ERROR: "..msg)
  if old then pcall(gpu.setForeground,old,pal) end
end
local function loopDraft(x)
  warn("Loop blocked for "..name(x)..". Staging a placeholder.")
  return placeholder(x,"LOOP")
end
local gasTier={}
for i,g in ipairs(options.gas) do gasTier[g]=i end
gasTier.oganesson=8
local function variant(r,s)
  if s.type~="fluid" then return end
  local m=machine(r)
  if (m=="blastfurnace" or m=="fog_molten") and gasTier[s.name] then return "gas" end
  if m=="cuttingsaw" and (s.name=="water" or s.name=="ic2distilledwater" or s.name=="distilledwater" or s.name=="lubricant") then return "cut" end
end
local function consumed(r)
  local list={}
  for _,s in ipairs(r.inputs) do
    local kind=variant(r,s)
    if not s.reusable and s.size~=0 and not (kind=="gas" and not opt.includegas)
        and not (kind=="cut" and s.name=="lubricant" and not opt.lubricant) then list[#list+1]=s end
  end
  return list
end
-- Group variants by the actual non-gas ingredients, including nonconsumed circuits.
local function group(t,r,x)
  local parts={machine(r),tostring(product(r,x).size)}
  for _,s in ipairs(r.inputs) do
    local kind=variant(r,s)
    if kind then r[kind]=s.name
    else parts[#parts+1]=key(s)..":"..s.size..":"..(r.crafting and s.slot or 0) end
  end
  local id=table.concat(parts,"\1")
  if r.crafting then id=id..":"..r.recipe end
  local g=t[id]
  if not g then g={};t[id]=g end
  local choice=r.gas or r.cut or "base"
  if not g[choice] or (r.ticks or 0)<(g[choice].ticks or 0) then g[choice]=r end
end
local function variants(groups)
  local t,blocked={},false
  for _,g in pairs(groups) do
    local best=g.lubricant or g[opt.gas]
    if not best then
      local count=0
      for _ in pairs(g) do count=count+1 end
      for _,r in pairs(g) do
        if count==1 or not r.gas or gasTier[r.gas]<=gasTier[opt.gas] then
          if not best or (r.ticks or 0)<(best.ticks or 0) then best=r end
        end
      end
    end
    if best then t[#t+1]=best else blocked=true end
  end
  -- Oganesson is never offered if an alternative can make this output.
  if blocked then t=only(t,function(r)return r.gas~="oganesson" end) end
  if #t>1 then t=selectIf(t,function(r)return r.gas~="oganesson" end) end
  return t,blocked
end
local function dustFeed(t,x)
  local dust=selectIf(t,function(r)return contains(r,"dust") end)
  return selectIf(dust,function(r)
    local n=0
    for _,s in ipairs(r.inputs) do
      if s.type~="fluid" and not s.reusable and s.size>0 then
        if form(s)~="dust" or x.material and x.material~="" and s.material~=x.material then return false end
        n=n+1
      end
    end
    return n==1
  end)
end
local function prioritize(t,x)
  local f=form(x)
  if has(t,"wiremill") then return by(t,"wiremill") end
  if f:match("^plate") then
    local m=opt.form=="metal" and "metalbender" or "fluidsolidifier"
    local alt=opt.form=="metal" and "fluidsolidifier" or "metalbender"
    return by(t,has(t,m) and m or alt)
  end
  if f=="stick" or f=="stickLong" then
    local m=opt.form=="metal" and "extruder" or "fluidsolidifier"
    if has(t,m) then return by(t,m) end
    if has(t,"extruder") then return by(t,"extruder") end
    if has(t,"fluidsolidifier") then return by(t,"fluidsolidifier") end
    if has(t,"lathe") then return by(t,"lathe") end
  end
  if f=="block" then
    if opt.form=="cast" and has(t,"fluidsolidifier") then return by(t,"fluidsolidifier") end
    if has(t,"compressor") then return by(t,"compressor") end
    if has(t,"fluidsolidifier") then return by(t,"fluidsolidifier") end
  end
  if f=="dust" then
    if has(t,"mixer") then return by(t,"mixer") end
    if has(t,"packager") then return by(t,"packager") end
  end
  if x.type=="fluid" then
    if opt.heat=="molten" and has(t,"fog_molten") then return dustFeed(by(t,"fog_molten"),x) end
    if has(t,"fluidextractor") then return by(t,"fluidextractor") end
    if has(t,"fog_molten") then return dustFeed(by(t,"fog_molten"),x) end
  end
  if f=="ingot" or f=="ingotHot" or has(t,"vacuumfreezer") then
    if opt.heat=="molten" and has(t,"fluidsolidifier") and (has(t,"vacuumfreezer") or has(t,"blastfurnace")) then
      return by(t,"fluidsolidifier")
    end
    for _,id in ipairs({"vacuumfreezer","blastfurnace","furnace"}) do
      if has(t,id) then return dustFeed(by(t,id),x) end
    end
  end
  if has(t,"assembler") then t=only(t,function(r)return not r.crafting end) end
  if has(t,"fluidsolidifier") then
    if opt.form=="cast" then return by(t,"fluidsolidifier") end
    t=selectIf(t,function(r)return machine(r)~="fluidsolidifier" and not r.crafting end)
  end
  if has(t,"cuttingsaw") then
    t=selectIf(t,function(r)return machine(r)~="cuttingsaw" or r.cut=="lubricant" end)
  end
  for id in opt.prefer:gmatch("[^,]+") do if has(t,id) then return by(t,id) end end
  return t
end
local visiting,done,rows,stats={},{},{},{}
local function candidates(x,blastOnly)
  local groups,loop,count={},false,0
  local f=form(x)
  local function accept(r)
    local m=machine(r)
    if blastOnly and m~="blastfurnace" then return end
    local out=product(r,x)
    if not out or out.slot and out.slot~=1 or not r.outputs[1] then return end
    if key(r.outputs[1])~=key(x) and not (m=="fog_molten" and x.type=="fluid" and out.slot==1) then return end
    if m=="macerator" or m=="orewasher" or m=="thermalcentrifuge" or m=="sifter" then return end
    if m=="packager" and not (f=="dust" and (contains(r,"dustTiny") or contains(r,"dustSmall"))) then return end
    if f=="dust" and m~="mixer" and m~="packager" then return end
    if (f=="ingot" or f=="ingotHot") and (contains(r,"block") or contains(r,"nugget")) then loop=true;return end
    if m=="fluidextractor" and x.type=="fluid" and not contains(r,"ingot") then return end
    for _,s in ipairs(r.inputs) do
      if ore(s) then return end
      if s.name and visiting[key(s)] and not s.reusable then loop=true;return end
    end
    stats[m]=(stats[m] or 0)+1
    if count<256 then group(groups,r,x) end
    count=count+1
  end
  local all=pages(me.getGTRecipes,x,accept,true)
  local t,blocked=variants(groups)
  if not blastOnly and f~="dust" and x.type~="fluid" and not has(t,"assembler") and not has(t,"wiremill")
      and not f:match("^plate") and f~="ingot" and f~="ingotHot" then
    all=pages(me.getTableRecipes,x,accept) and all
    t,blocked=variants(groups)
  end
  if not all or count>256 then return {},"many recipes" end
  if #t==0 then return {},blocked and "gas above ceiling" or loop and "loop" or nil end
  t=prioritize(t,x)
  table.sort(t,function(a,b)return machine(a)..text(a.inputs)<machine(b)..text(b.inputs) end)
  return t
end
local function direct(r,x)
  local ins=consumed(r)
  if #ins~=1 or #r.inputs~=1 or r.specialSlot or form(ins[1])~="ingotHot" then return end
  local cold,hot=product(r,x),ins[1]
  if cold.size~=hot.size or (cold.chance or 10000)~=10000 then return end
  local routes,why=candidates(hot,true)
  if #routes==0 then return nil,why end
  for _,b in ipairs(routes) do
    local source=product(b,hot)
    if source.size%hot.size~=0 or (source.chance or 10000)~=10000 then return nil,"check direct ratio" end
    b.outputs={copy(cold,source.size)}
    b.suggestedLabel="Direct "..b.suggestedLabel
  end
  return routes
end
local function tableInputs(x,r)
  local result={}
  for _,s in ipairs(r.inputs) do
    if s.unresolved or not s.name then return end
    local chosen=s
    if s.tool then
      if not s.singleUse then return end
      chosen=s.singleUse
    elseif s.choices and s.choices>1 then
      if s.choices>opt.choices then return end
      local choices=assert(me.getTableChoices(x,r.recipe,s.slot,0,opt.choices))
      if not choices.done then return end
      print("Grid slot "..s.slot.." for "..name(x))
      chosen=ask(choices.entries,name)
      if not chosen then return end
    end
    if chosen.wildcard or chosen.hasContainer or chosen.hasTag and not chosen.tag then return end
    chosen=copy(chosen,1);chosen.slot=s.slot;result[#result+1]=chosen
  end
  return result
end
local function resolve(x,root)
  local t,why=candidates(x)
  if #t==0 then
    if why=="loop" then return loopDraft(x) end
    if not why and (form(x)=="dust" or x.type=="fluid" and not root) then return end
    return placeholder(x,why or "unresolved")
  end
  if not root and form(x)=="dust" and not has(t,"mixer") then return end
  if not root and x.type=="fluid" and not has(t,"fog_molten") and not has(t,"fluidextractor") then
    local manual=false
    for _,r in ipairs(t) do if manualMachine(r) then manual=true end end
    if not manual then return end
  end
  local function choose(opts)
    return ask(opts,function(r)
      return (r.suggestedLabel or machine(r)).." | "..text(consumed(r)).." -> "..text({product(r,x)})
    end)
  end
  local r=choose(t)
  if not r then return placeholder(x,#t.." choices") end
  if machine(r)=="vacuumfreezer" and opt.cool=="direct" then
    local routes,reason=direct(r,x)
    if not routes then return placeholder(x,reason or "check direct cooling") end
    r=choose(routes)
    if not r then return placeholder(x,"direct EBF choice") end
  end
  local out=product(r,x)
  local function manual(why) return placeholder(x,why,out.size) end
  if manualMachine(r) then return manual(manualMachine(r)) end
  if r.specialSlot then return manual("special slot") end
  if (out.chance or 10000)~=10000 or out.size<1 then return manual("check yield") end
  local inputs
  if r.crafting then inputs=tableInputs(x,r)
  else inputs=consumed(r) end
  if not inputs or #inputs==0 then return manual("check inputs") end
  local factor=r.crafting and 1 or opt.multiply
  local scaled={}
  for _,s in ipairs(inputs) do
    if (s.chance or 10000)~=10000 or s.damage==32767 or s.hasTag and not s.tag then return manual("check inputs") end
    if visiting[key(s)] then return loopDraft(x) end
    if s.size>math.floor(2147483647/factor) then return manual("batch too large") end
    scaled[#scaled+1]=copy(s,s.size*factor)
  end
  if out.size>math.floor(2147483647/factor) then return manual("batch too large") end
  local label=r.suggestedLabel or "Crafting Table"
  if r.gas and not opt.includegas then label=label.." + "..r.gas end
  if r.cut=="lubricant" and not opt.lubricant then label=label.." + lubricant" end
  return {inputs=scaled,outputs={copy(out,out.size*factor)},label=label,machine=machine(r),crafting=r.crafting}
end
local function requestTarget()
  local request=assert(reader.patternRequest(opt.slot))
  for _,s in ipairs(request.outputs) do if s.slot==opt.output then return s,request.fingerprint,request.token end end
  error("No such request output. Check slot= and output=.",0)
end
assert(me.checkDraft,"Install OC Craft Planner 0.5.0 on the server first.")
local target,fingerprint,token=requestTarget()
local mode=opt.request
if mode=="auto" then mode=target.named and target.name=="minecraft:paper" and "interface" or "sample" end
local function unchanged()
  local x,stamp=requestTarget()
  return fingerprint==stamp and key(x)==key(target) and x.size==target.size
end
if cmd=="rules" then opt.quiet=true end
local function usable(s)
  return s.name and (not s.hasTag or s.tag) and not (s.type=="fluid" and s.hasTag) and s.damage~=32767
end
local function fastMissing(x,proxy)
  local ticket
  if proxy then ticket=assert(me.simulateRequest(token,opt.output,mode))
  else ticket=assert(me.simulateCraft(x,x.size or 1)) end
  local ok,missing=pcall(function()
    local offset,list=0,{}
    while true do
      local p=assert(me.getCraftPlan(ticket,offset,32,true))
      if p.state=="pending" then os.sleep(0.1)
      elseif p.state=="ready" then return {}
      elseif p.state=="error" then error(p.error or "Fast plan failed",0)
      else
        for _,s in ipairs(p.missing) do
          if proxy and s.isRequested then error("AE2 reported the proxy itself missing. Check the selected pattern and mode.",0) end
          if not s.emittable then list[#list+1]=copy(s,s.missing) end
        end
        if p.done then return list end
        assert(p.next>offset,"Invalid missing page")
        offset=p.next
      end
    end
  end)
  pcall(me.releaseCraftPlan,ticket)
  if not ok then error(missing,0) end
  return missing
end
local function known(x)
  return assert(me.craftStatus(x))
end
local function stage(row,write)
  local args={write,not not row.crafting,row.label,1,row.outputs[1]}
  for _,s in ipairs(row.inputs) do args[#args+1]=s end
  return assert(writer.stagePattern(table.unpack(args)))
end
-- Keep accepted edges in discovery order. A parent is already checked while
-- expanding its children, before it appears in the postorder staging list.
local accepted={}
local function probe(row,reset)
  local args={reset,0,0}
  if row then
    args[3]=1;args[4]=row.outputs[1]
    for _,s in ipairs(row.inputs) do args[#args+1]=s end
  end
  local called,result,why=pcall(me.checkDraft,table.unpack(args))
  if called and result~=nil then return result end -- false means a real cycle
  if not called then why=result end
  if tostring(why):find("AE2 patterns changed, check again",1,true) then return nil end
  error(why or "Cannot check dependencies",0)
end
local function replay()
  for i,r in ipairs(accepted) do
    local ok=probe(r,i==1)
    if ok==nil then return false end
    if not ok then
      error("AE2 change created a loop for "..name(r.outputs[1])..". Stopped. Review staged patterns.",0)
    end
  end
  return true
end
local function withRefresh(fn,row)
  for attempt=0,3 do
    if attempt>0 then
      print("AE2 refreshed. Rechecking "..#accepted.." drafts ("..attempt.."/3).")
      os.sleep(0.1*attempt)
    end
    if attempt==0 or replay() then
      local ok=fn(row)
      if ok~=nil then return ok end
    end
  end
  error("AE2 keeps refreshing. Pause pattern changes and review any staged patterns before retrying.",0)
end
local function addDraft(row)
  -- The addon can reset and check the first draft in one server call.
  return probe(row,#accepted==0)
end
local function safe(row)
  local ok=withRefresh(addDraft,row)
  if ok then accepted[#accepted+1]=row end
  return ok
end
local function check(row,x)
  if writer then
    local ok,why=pcall(stage,row,false)
    if not ok then
      warn("Validation failed for "..name(x)..": "..tostring(why))
      row=placeholder(x,"validation",row.outputs[1].size)
      if not pcall(stage,row,false) then warn("Cannot encode placeholder. Skipping.");return end
    end
  end
  if not safe(row) then
    row=loopDraft(x)
    if not safe(row) then warn("Even the placeholder would loop. Skipping.");return end
    if writer then stage(row,false) end
  end
  row.target=x
  return row
end
local visited=0
local work={}
print("Request "..opt.slot.."/"..opt.output..": "..name(target))
print(opt.form.." / "..opt.heat.." / "..opt.cool.." / x"..opt.multiply)
if mode=="sample" then work[1]={x=target,root=true}
else
  print("Fast simulation: "..mode.." proxy")
  local list=fastMissing(target,true)
  done[key(target)]=true
  if #list==0 then print("Proxy is fully craftable.") end
  for i=#list,1,-1 do work[#work+1]={x=list[i],root=true} end
end
-- Postorder with an explicit work stack. Fully craftable branches cost one fast job.
local function expand(task)
  local x=task.x
  local k=key(x)
  if task.finish then
    if task.row then rows[#rows+1]=task.row end
    visiting[k]=nil;done[k]=true
    return
  end
  if done[k] then return end
  if visiting[k] then warn("Existing cycle at "..name(x)..". Branch stopped.");return end
  if not usable(x) then warn("Unidentified output. Skipping "..name(x));return end
  if ore(x) or not task.root and x.type=="fluid" and (gasTier[x.name] or x.name=="lubricant" or x.name=="water" or x.name=="ic2distilledwater") then print("Raw resource: "..name(x));done[k]=true;return end
  visited=visited+1
  if visited>opt.max then error("Graph limit reached before writing. Increase max or use root.",0) end
  if visited%16==0 then os.sleep(0) end
  visiting[k]=true
  local p=known(x)
  local row,children
  if p.emittable then print("Externally supplied: "..name(x))
  elseif p.total>0 then
    if not opt.root then
      children=fastMissing(x)
      if #children==0 then print("Ready: "..name(x))
      else print(name(x).." needs "..#children.." ingredient(s).") end
    else print("Already patterned: "..name(x)) end
  else
    print("Looking up "..name(x))
    local ok,result=pcall(resolve,x,task.root)
    if not ok then
      if tostring(result):find("Cancelled before writing",1,true) or tostring(result):find("interrupted",1,true) then error(result,0) end
      warn("Lookup failed: "..tostring(result))
      result=placeholder(x,"unresolved")
    end
    if result then row=check(result,x) else print("Base resource: "..name(x)) end
    if row and not row.manual and not opt.root then children=row.inputs end
  end
  work[#work+1]={x=x,finish=true,row=row}
  if children then
    for i=#children,1,-1 do
      local s=children[i]
      if s.size>0 then work[#work+1]={x=s} end
    end
  end
end
while #work>0 do expand(table.remove(work)) end
if cmd=="rules" then
  local ids={}
  for m in pairs(stats) do ids[#ids+1]=m end
  table.sort(ids)
  for _,m in ipairs(ids) do print(m.." "..stats[m]) end
  print("Candidate counts in this request. No edits.")
  return
end
local manual=0
for i,r in ipairs(rows) do
  if r.manual then manual=manual+1 end
  print(i..". "..r.label.." | "..text(r.inputs).." -> "..text(r.outputs))
end
print(visited.." inspected, "..#rows.." drafts, "..manual.." manual.")
if cmd~="apply" or #rows==0 then
  if not writer then print("Preview only. Attach a staging chest for encoding checks.") end
  print("No changes.");return
end
local function capacity()
  local cap=assert(writer.patternCapacity())
  return cap.capacity or math.min(cap.free,cap.blanks)
end
if capacity()==0 then error("Put AE2 blanks in the chest and leave space for drafts.",0) end
io.write("Stage "..#rows.." patterns in chest "..writer.address:sub(1,8).."? Type yes: ")
if io.read()~="yes" then print("Cancelled.");return end
assert(unchanged(),"Request changed. Stopped.")
accepted={}
for _,r in ipairs(rows) do
  assert(safe(r),"Dependency graph changed. Run preview again.")
end
local function canWrite(r)
  -- Replay can be slow, so check the request and supply again after it.
  assert(unchanged(),"Request changed. Stopped.")
  local fresh=known(r.target)
  if fresh.total>0 or fresh.emittable then return false end
  local valid=probe(nil,false)
  if valid==false then error("Network changed. Stopped.",0) end
  return valid
end
for _,r in ipairs(rows) do
  while capacity()==0 do
    io.write("Empty drafts and refill blanks. Enter continues, q stops: ")
    if io.read()~="" then print("Stopped. Previous drafts remain encoded.");return end
  end
  if withRefresh(canWrite,r) then
    local slot=stage(r,true)
    print("Chest "..slot..": "..name(r.target))
  else
    print("Already supplied: "..name(r.target))
  end
end
print("Done. Remove the request and review staged patterns before installation.")
