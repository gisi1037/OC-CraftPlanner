-- AutoPattern 0.8.8 for OC Craft Planner 0.8.1 and GTNH 2.9.1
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
  print("auto setup | settings | list | preview | apply | rules | sort")
  print("auto plasma list | remove N  (remembered cooling choices)")
  print("auto base list | add | remove N | import [slot=N]")
  print("slot=1 output=1 request=auto|interface|network|sample")
  print("plan=missing|complete (use stock or check every production step)")
  print("form=cast|metal heat=ebf|molten cool=split|direct")
  print("gas=xenon includegas=true lubricant=false multiply=1 choices=4")
  print("alias=Assline (line prefix) sort=machine|dependency")
  print("quiet (skip ambiguous choices) root (one level)")
  print("addr=main source=reader chest=writer (address prefixes)")
  print("Read an offline full Interface. Use an empty staging")
  print("chest with AE2 blanks. Connect main grid separately.")
end
if cmd~="sort" and cmd~="plasma" and cmd~="base" and cmd~="setup" and cmd~="settings" and cmd~="preview" and cmd~="apply" and cmd~="list" and cmd~="rules" then help();return end
local opt={slot=1,output=1,form="metal",heat="ebf",cool="direct",choices=4,max=4096,
  addr="",source="",chest="",gas="xenon",includegas=true,lubricant=false,multiply=1,request="auto",alias="Assline",plan="missing",sort="machine",prefer="",quiet=false,root=false}
local path="/home/.auto-pattern.cfg"
local keys={"form","heat","cool","gas","choices","quiet","root","includegas","lubricant","multiply","prefer","slot","output","max","addr","chest","request","source","alias","plan","sort"}
local labels={"Metal parts","Blast route","Cooling","Preferred gas","Prompt up to","Ambiguous recipes","Scope","Include blast gas","Include lubricant","Batch multiplier","Other priorities","Request slot","Output slot","Graph limit","ME address","Chest address","Request mode","Reader address","Line name prefix","Planning mode","Chest order"}
local options={
  plan={"missing","complete"},sort={"machine","dependency"},
  request={"auto","interface","network","sample"},
  form={"cast","metal"},heat={"ebf","molten"},cool={"split","direct"},
  gas={"nitrogen","helium","argon","radon","neon","krypton","xenon"}
}
local desc={machine="Machine name (A-Z)",dependency="Dependencies first",missing="Missing only (AE2 fast)",complete="Complete chain (ignore stock)",
  auto="Auto (named paper = interface proxy)",interface="Interface proxy",network="Network proxy",sample="Sample output",cast="Fluid solidifier",metal="Metal forming",ebf="Blast furnace",molten="Godforge Molten Module",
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
  elseif k=="alias" then
    if #v<=40 and v:match("%S") and not v:find("%c") then return v end
  elseif k=="prefer" then
    if #v<180 and v:match("^[%w%._,%-]*$") then
      local keep={}
      for id in v:gmatch("[^,]+") do
        if id~="packager" and id~="unpackager" then keep[#keep+1]=id end
      end
      return table.concat(keep,",")
    end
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
local function saveFile(path,data)
  local fs=require("filesystem")
  local tmp,backup=path..".new",path..".old"
  local f=assert(io.open(tmp,"w"));assert(f:write(data));f:close()
  f=assert(io.open(tmp,"r"));local valid=f:read("*a")==data;f:close()
  assert(valid,"Cannot verify "..path)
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
local function saveSettings()
  local rows={}
  for _,k in ipairs(keys) do rows[#rows+1]=k.."="..tostring(opt[k]) end
  local data=table.concat(rows,"\n").."\n"
  saveFile(path,data)
end
local function display(k)
  if k=="quiet" then return opt.quiet and "Always use placeholders" or "Ask for small sets" end
  if k=="root" then return opt.root and "Requested pattern only" or "Recursive" end
  if type(opt[k])=="boolean" then return opt[k] and "Yes" or "No" end
  if opt[k]=="" then return (k=="addr" or k=="chest" or k=="source") and "Auto-detect" or "No preference" end
  if k=="alias" then return opt[k] end
  return desc[opt[k]] or tostring(opt[k])
end
local function settings()
  local term=require("term")
  local msg="Select a number to edit."
  local page,total=1,math.ceil(#keys/9)
  while true do
    term.clear()
    print("AUTO PATTERN  /  Settings "..page.."/"..total)
    print("----------------------------------------------")
    for i=(page-1)*9+1,math.min(#keys,page*9) do
      print(string.format("%2d  %-18s %s",i,labels[i],display(keys[i])))
    end
    print("----------------------------------------------")
    print("N Next   S Save   D Defaults   Q Discard")
    print("Saved choices: auto base / auto plasma")
    print(msg)
    io.write("> ")
    local a=(io.read() or "q"):lower()
    local k=keys[tonumber(a)]
    msg="Enter a setting number, S, D or Q."
    if a=="n" then page=page%total+1;msg="Select a number to edit."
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
          print("Current: "..display("prefer"))
          print("E puts Extruder first, keeping other priorities.")
          print("M puts Macerator first. Packager and Unpackager are disabled.")
          print("Enter keeps current. - clears. S saves on menu.")
        end
        local hint=({choices="1-10",max="1-16384",multiply="positive integer",slot="1-512",output="1-64"})[k] or "Enter clears"
        if k=="alias" then hint="e.g. Assline" end
        if k=="prefer" then hint="E/M or comma list" end
        io.write(labels[tonumber(a)].." ("..hint.."): ")
        local v=io.read() or ""
        if k~="alias" then v=v:lower():gsub("%s+","") end
        if k=="prefer" then
          local first=({e="extruder",m="macerator"})[v]
          if first then
            local order={first}
            for id in opt.prefer:gmatch("[^,]+") do
              if id~=first then order[#order+1]=id end
            end
            v=table.concat(order,",")
          elseif v=="" or v=="p" then v=opt.prefer
          elseif v=="-" then v="" end
        end
        local ok,new=pcall(parse,k,v)
        if ok then opt[k]=new else msg=new end
      end
      if msg:sub(1,3)~="Bad" then msg=labels[tonumber(a)].." changed. Press S to save." end
    end
  end
end
loadSettings()
if cmd=="settings" then settings();return end

-- Keep per-fluid decisions separate so remembering one never saves CLI overrides.
local plasmaPath="/home/.auto-pattern-plasma"
local plasmaChoices={}
local function readPlasma()
  local fs=require("filesystem")
  if not fs.exists(plasmaPath) then return end
  local file=assert(io.open(plasmaPath,"r"))
  for line in file:lines() do
    local id,choice=line:match("^(molten%.[%w._%-]+)=(%a+)$")
    if id and (choice=="allow" or choice=="avoid") then plasmaChoices[id]=choice end
  end
  file:close()
end
local function plasmaIds()
  local ids={}
  for id in pairs(plasmaChoices) do ids[#ids+1]=id end
  table.sort(ids)
  return ids
end
local function savePlasma()
  local lines={}
  for _,id in ipairs(plasmaIds()) do lines[#lines+1]=id.."="..plasmaChoices[id].."\n" end
  saveFile(plasmaPath,table.concat(lines))
end
if cmd=="plasma" or cmd=="preview" or cmd=="apply" or cmd=="rules" then readPlasma() end
if cmd=="plasma" then
  local ids=plasmaIds()
  if args[2]=="remove" then
    local id=assert(ids[tonumber(args[3]) or 0],"Use auto plasma remove N with a number from auto plasma list.")
    plasmaChoices[id]=nil;savePlasma()
    print("Forgot "..id..". Will ask again.")
  elseif not args[2] or args[2]=="list" then
    for i,id in ipairs(ids) do print(i..") "..id.." - "..plasmaChoices[id].." plasma") end
    print(#ids.." saved. Use auto plasma remove N to ask again.")
  else print("Use auto plasma list or auto plasma remove N.") end
  return
end

local baseCmd=cmd=="base" and (args[2] or "list")
local importSlot
for i=baseCmd and (baseCmd=="remove" and 4 or 3) or 2,#args do
  local k,v=args[i]:match("^(%a+)=(.*)$")
  if baseCmd=="import" then
    assert(k=="slot" or k=="chest","Use auto base import [slot=N] [chest=prefix]")
    if k=="slot" then importSlot=parse("slot",v) end
  end
  if args[i]=="quiet" or args[i]=="root" then opt[args[i]]=true
  elseif k then opt[k]=parse(k,k=="alias" and v or v:lower())
  else error("Unknown option "..args[i],0) end
end
local function name(s)
  return (s.label and s.label~="" and s.label) or (s.name..(s.damage and ":"..s.damage or ""))
end
local function key(s)
  return table.concat({s.type or "item",s.name,tostring(s.damage or 0),s.tag or (s.nameOnly and s.customName and "name:"..s.customName) or ""},"\0")
end
-- Store exact stack keys, never user-facing names or quantities as identity.
local basePath="/home/.auto-pattern-bases"
local bases={}
local function hex(s)
  return (s:gsub(".",function(c)return string.format("%02x",c:byte()) end))
end
local function readBases()
  local fs=require("filesystem")
  if not fs.exists(basePath) then
    assert(not fs.exists(basePath..".old"),"Base list missing. Restore "..basePath..".old")
    return
  end
  local f=assert(io.open(basePath,"r"))
  for line in f:lines() do
    local id,label=line:match("^(%x+)\t(.+)$")
    assert(id and #id%2==0,"Invalid base list. Check "..basePath)
    local k=id:gsub("..",function(pair)return string.char(tonumber(pair,16)) end)
    bases[k]=label
  end
  f:close()
end
local function baseKeys()
  local ids={}
  for k in pairs(bases) do ids[#ids+1]=k end
  table.sort(ids,function(a,b)
    if bases[a]==bases[b] then return a<b end
    return bases[a]<bases[b]
  end)
  return ids
end
local function saveBases()
  local lines={}
  for _,k in ipairs(baseKeys()) do lines[#lines+1]=hex(k).."\t"..bases[k].."\n" end
  local data=table.concat(lines)
  saveFile(basePath,data)
  local f=assert(io.open(basePath,"r"))
  local actual=f:read("*a");f:close()
  assert(actual==data,"Base list failed verification. No patterns cleared.")
end
local function identifiable(s)
  return s.type~="unsupported" and s.name and s.name~="" and s.damage~=32767 and not s.wildcard
    and (not s.hasTag or s.tag or s.nameOnly and s.customName) and not (s.type=="fluid" and (s.tag or s.hasTag))
end
local function baseLabel(s)
  local id=s.type=="fluid" and "fluid "..s.name or s.name..":"..(s.damage or 0)
  return (name(s).." ["..id..(s.tag and ", NBT" or "").."]"):gsub("%c"," ")
end
local function remember(s)
  assert(identifiable(s),"Cannot save ambiguous or hidden NBT. Pattern left intact.")
  bases[key(s)]=baseLabel(s)
end
if baseCmd or cmd=="apply" or cmd=="preview" or cmd=="rules" then readBases() end
if baseCmd=="list" or baseCmd=="remove" then
  local ids=baseKeys()
  if baseCmd=="remove" then
    local k=ids[tonumber(args[3]) or 0]
    assert(k,"Use auto base remove N with a number from auto base list.")
    print("Removing "..bases[k]);bases[k]=nil;saveBases()
  else
    for i,k in ipairs(ids) do print(i..") "..bases[k]) end
    print(#ids.." saved. auto base add | import [slot=N] | remove N")
  end
  return
elseif baseCmd and baseCmd~="add" and baseCmd~="import" then help();return end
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
local function lineSuffix(label)
  if not label or #label>80 or label:sub(1,#opt.alias)~=opt.alias then return end
  local suffix=label:sub(#opt.alias+1)
  if suffix=="" or suffix:match("^[1-9]%d*$") then return suffix end
end
local function sortMachines(rows)
  for i,r in ipairs(rows) do
    local machineName=r.machineName or r.machine
    local label,custom=r.label,r.target.customName
    local suffix=lineSuffix(custom)
    if suffix and (label==custom or label=="Rename "..custom) then
      -- Group old and new rename labels, ordering 2 before 10.
      machineName="rename"
      label=string.format("%02d",#suffix)..suffix
    end
    r.sortKey=table.concat({r.manual and "1" or "0",machineName:lower(),label:lower(),name(r.target):lower()},"\0")
    r.sequence=i
  end
  table.sort(rows,function(a,b)
    if a.sortKey==b.sortKey then return a.sequence<b.sequence end
    return a.sortKey<b.sortKey
  end)
  for _,r in ipairs(rows) do r.sortKey=nil end
end
if cmd=="sort" then
  local chest=pick(chests,"chest")
  assert(chest.reorderPatterns,"Chest sorting needs OC Craft Planner 0.8.0 on the server.")
  local cap=assert(chest.patternCapacity())
  print("Sorting "..describe(chest.address,cap))
  local start,patterns,skipped=1,{},0
  while start<=cap.slots do
    local r=assert(chest.nextBasePattern(start,cap.slots))
    if r.done then break end
    assert(r.slot>=start and r.slot<=cap.slots,"Invalid chest scan")
    start=r.slot+1
    if r.token and r.label and r.label~="" and r.outputs and r.outputs[1] then
      r.machineName=r.label:gsub("^Direct EBF","EBF")
      r.manual=r.label:match("^EDIT %-")
      r.target=r.outputs[1];r.outputs=nil
      patterns[#patterns+1]=r
    else skipped=skipped+1 end
  end
  sortMachines(patterns)
  local tokens,changed={},false
  for i,r in ipairs(patterns) do
    if r.sequence~=i then changed=true end
    tokens[i]=r.token
  end
  print(#patterns.." sortable stacks, "..skipped.." unlabeled or unreadable skipped.")
  if not changed then print("Already in order.");return end
  io.write("Reorder these patterns in their existing slots? Type yes: ")
  if io.read()~="yes" then print("Cancelled.");return end
  local n=assert(chest.reorderPatterns(table.concat(tokens,",")))
  print("Sorted "..n.." pattern stacks.")
  return
end
if baseCmd=="add" then
  local reader=pick(readers,"source")
  local request=assert(reader.patternRequest(opt.slot))
  for _,s in ipairs(request.outputs) do
    if s.slot==opt.output then
      remember(s);saveBases()
      print("Saved "..baseLabel(s)..". Reader pattern unchanged.")
      return
    end
  end
  error("No matching request output. Check slot= and output=.",0)
end
if baseCmd=="import" then
  local chest=pick(chests,"chest")
  assert(chest.nextBasePattern and chest.wipeBasePattern,"Chest import needs OC Craft Planner 0.6.0 on the server.")
  local cap=assert(chest.patternCapacity())
  local first,last=importSlot or 1,importSlot or cap.slots
  assert(last<=cap.slots,"Invalid chest slot")
  local pending,added,total={},0,0
  print("Import from "..describe(chest.address,cap))
  while first<=last do
    local row=assert(chest.nextBasePattern(first,last))
    if row.done then break end
    assert(row.slot>=first and row.slot<=last,"Invalid chest scan")
    first=row.slot+1
    local valid=row.token and row.outputs and #row.outputs>0
    for _,s in ipairs(row.outputs or {}) do if not identifiable(s) then valid=false end end
    if valid then
      print("Slot "..row.slot.." ("..row.count.." patterns)")
      for _,s in ipairs(row.outputs) do
        if not bases[key(s)] then added=added+1 end
        remember(s)
        print("  "..baseLabel(s))
      end
      pending[#pending+1]={slot=row.slot,token=row.token}
      total=total+row.count
    else print("Skipped "..row.slot.." - "..(row.error or "unidentified output or hidden NBT")) end
  end
  if total==0 then print("No eligible encoded patterns.");return end
  print(added.." new bases. ALL "..total.." listed patterns will become blanks.")
  io.write("Type wipe to save and clear, anything else cancels: ")
  if io.read()~="wipe" then print("Cancelled. Nothing changed.");return end
  saveBases()
  print("Base list saved.")
  local cleared=0
  for _,row in ipairs(pending) do
    local ok,why=chest.wipeBasePattern(row.slot,row.token)
    if ok then cleared=cleared+1 else print("Skipped "..row.slot.." - "..tostring(why)) end
  end
  print("Cleared "..cleared.." of "..#pending.." chest slots.")
  return
end
local me=pick(main,"addr")
local reader=pick(readers,"source")
assert(me.address~=reader.address,"Use separate reader and main grid adapters.")
local writer
if cmd=="apply" or #chests==1 then writer=pick(chests,"chest") end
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
local once,always={},{}
local function ask(list,describe,x,limit)
  if #list==1 then return list[1] end
  if opt.quiet or #list>(limit or opt.choices) or #list==0 then return end
  for i,r in ipairs(list) do print(i..") "..describe(r)) end
  print("Base resource: "..name(x).."  B this run / R remember")
  while true do
    io.write("1-"..#list..", Enter placeholder, B/R base, Q abort: ")
    local a=io.read()
    if a then a=a:lower() end
    if a=="b" then return once end
    if a=="r" then return always end
    if a=="q" or not a then error("Cancelled before writing",0) end
    if a=="" then return end
    if list[tonumber(a)] then return list[tonumber(a)] end
  end
end
local function pages(fn,x,fnRow,production)
  local offset=0
  repeat
    local p
    if production then p=assert(fn(x,offset,16,true,true)) else p=assert(fn(x,offset,16,true)) end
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
    else parts[#parts+1]=key(s)..":"..s.size..":"..((r.crafting or r.dire) and s.slot or 0) end
  end
  local id=table.concat(parts,"\1")
  if r.crafting or r.dire then id=id..":"..r.recipe end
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
-- Prefer the actual ingot-to-dust recipe over machine-part recycling.
-- "Pulp" is a display name. Match GT material IDs, never translated names.
local macerate=false
for id in opt.prefer:gmatch("[^,]+") do
  if id=="macerator" then macerate=true;break end
end
local function ingotFeed(r,x,out)
  local mat=x.material
  if not mat or mat=="" then mat=out.material end
  if not mat or mat=="" or r.specialSlot then return false end
  local found=false
  for _,s in ipairs(r.inputs) do
    if not s.reusable and s.size>0 then
      if found or form(s)~="ingot" or s.material~=mat or (s.chance or 10000)~=10000
          or not identifiable(s) then return false end
      found=true
    end
  end
  return found
end
local function dustRank(m,ingot)
  if m=="mixer" then return 1 end
  if m=="macerator" then
    if ingot then return 2 end
    if macerate then return 3 end
  end
end
-- Classify direct cooling separately from recipes that use plasma as an
-- additive. A malformed cooling recipe cannot bypass the prompt as a fallback.
local function coolingRoute(r,x,material)
  local inputs=consumed(r)
  for _,s in ipairs(inputs) do
    if s.type=="fluid" and s.name:match("^plasma%.") then
      local matches=s.name=="plasma."..material
      if #inputs==1 then
        local out=product(r,x)
        if matches and not r.specialSlot and identifiable(s) and s.size>0
            and (s.chance or 10000)==10000 and out.size>0 and (out.chance or 10000)==10000 then
          return "plasma"
        end
        return "invalid"
      end
      if matches or machine(r)=="vacuumfreezer" then return "invalid" end
    end
  end
  return "normal"
end
-- GTNH 2.9.1's L.A.T.E.X. uses GTRecipe.compareTo in NEI. Rows arrive
-- in registration order, so replace on ties before grouping loses that order.
local function cableOrder(r,out)
  if r.specialSlot or (out.chance or 10000)~=10000 or out.size<1 then return end
  local fluids,items=0,0
  for _,s in ipairs(r.inputs) do
    if s.type=="fluid" then fluids=fluids+1 else items=items+1 end
    if not s.reusable and s.size~=0 and (not identifiable(s) or (s.chance or 10000)~=10000) then return end
  end
  return {r.eut or 0,r.ticks or 0,r.specialValue or 0,fluids,items}
end
local function laterCable(a,b)
  if not b then return true end
  for i=1,#a do if a[i]~=b[i] then return a[i]>b[i] end end
  return true
end
local function hotCooling(r)
  return machine(r)=="vacuumfreezer" and contains(r,"ingotHot")
end
local multiPlate={plateDouble=true,plateTriple=true,plateQuadruple=true,plateQuintuple=true,plateDense=true}
local function preferIngots(routes)
  return selectIf(routes,function(r)return contains(r,"ingot") end)
end
local function prioritize(t,x)
  local f=form(x)
  if has(t,"wiremill") then return preferIngots(by(t,"wiremill")) end
  -- 0.8.0 splits plateSuperdenseX into plate + SuperdenseX. Match the
  -- ore dictionary fields so translated or renamed items work too.
  if f=="plateSuperdense" or f=="plate" and (x.material or ""):match("^Superdense[A-Z0-9]") then
    if opt.form=="cast" and has(t,"fluidsolidifier") then return by(t,"fluidsolidifier") end
    for _,id in ipairs({"compressor","neutroniumcompressor","fluidsolidifier","vacuumfreezer"}) do
      if has(t,id) then return by(t,id) end
    end
  end
  if f:match("^plate") then
    local m=opt.form=="metal" and "metalbender" or "fluidsolidifier"
    local alt=opt.form=="metal" and "fluidsolidifier" or "metalbender"
    local chosen=has(t,m) and m or alt
    local routes=by(t,chosen)
    if chosen=="metalbender" and multiPlate[f] then return preferIngots(routes) end
    return routes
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
  if x.type=="fluid" then
    if opt.heat=="molten" and has(t,"fog_molten") then return dustFeed(by(t,"fog_molten"),x) end
    if has(t,"fluidextractor") then return by(t,"fluidextractor") end
    if has(t,"fog_molten") then return dustFeed(by(t,"fog_molten"),x) end
  end
  local hot=false
  if x.type~="fluid" and has(t,"vacuumfreezer") then
    for _,r in ipairs(t) do if hotCooling(r) then hot=true;break end end
    if not hot and has(t,"assembler") then
      t=only(t,function(r)return machine(r)~="vacuumfreezer" end)
    end
  end
  -- Pick the machine before applying the per-machine recipe prompt limit.
  if f=="ingot" and not opt.quiet and has(t,"furnace") and has(t,"fluidsolidifier") then
    return dustFeed(by(t,"furnace"),x),by(t,"fluidsolidifier")
  end
  if f=="ingot" or f=="ingotHot" or hot then
    if opt.heat=="molten" and has(t,"fluidsolidifier") and (has(t,"vacuumfreezer") or has(t,"blastfurnace")) then
      return by(t,"fluidsolidifier")
    end
    for _,id in ipairs({"vacuumfreezer","blastfurnace","furnace"}) do
      if has(t,id) then return dustFeed(by(t,id),x) end
    end
  end
  if has(t,"fluidsolidifier") then
    if opt.form=="cast" then return by(t,"fluidsolidifier") end
    t=selectIf(t,function(r)return machine(r)~="fluidsolidifier" and not r.crafting end)
  end
  if has(t,"cuttingsaw") then
    t=selectIf(t,function(r)return machine(r)~="cuttingsaw" or r.cut=="lubricant" end)
  end
  for id in opt.prefer:gmatch("[^,]+") do if has(t,id) then return by(t,id) end end
  if has(t,"cable") then return by(t,"cable") end
  return t
end
local visiting,done,rows,stats={},{},{},{}
local function candidates(x,blastOnly)
  local groups,loop,count={},false,0
  local bestDust,ingotLoop=math.huge,false
  local cable,cableRank
  local f=form(x)
  local function accept(r)
    local m=machine(r)
    if m=="assemblyline" then r.assembly=true end
    if r.complete==false then return end
    if blastOnly and m~="blastfurnace" then return end
    local out=product(r,x)
    if not out or out.slot and out.slot~=1 or not r.outputs[1] then return end
    if key(r.outputs[1])~=key(x) and not (m=="fog_molten" and x.type=="fluid" and out.slot==1) then return end
    if m=="macerator" and (f~="dust" or (out.chance or 10000)~=10000) then return end
    if m=="orewasher" or m=="thermalcentrifuge" or m=="sifter" then return end
    local ingot=m=="macerator" and ingotFeed(r,x,out)
    local rank=f=="dust" and dustRank(m,ingot)
    if f=="dust" and not rank then return end
    if (f=="ingot" or f=="ingotHot") and (contains(r,"block") or contains(r,"nugget")) then loop=true;return end
    if m=="packager" or m=="unpackager" then return end
    if m=="fluidextractor" and x.type=="fluid" and not contains(r,"ingot") then return end
    for _,s in ipairs(r.inputs) do
      if ore(s) then return end
      -- A damaged/warm copy of the same item is a reset recipe. Wildcard
      -- damage (32767) otherwise bypasses the exact-stack cycle check.
      if m=="vacuumfreezer" and x.type~="fluid" and s.name==x.name
          and (s.damage==32767 or s.wildcard) and not s.reusable then loop=true;return end
      if s.name and visiting[key(s)] and not s.reusable then
        loop=true
        if ingot then ingotLoop=true end
        return
      end
    end
    stats[m]=(stats[m] or 0)+1
    if m=="cable" then
      local order=cableOrder(r,out)
      if order and laterCable(order,cableRank) then cable,cableRank=r,order end
      return
    end
    -- Discard lower-ranked dust routes before the recipe cap. Hundreds of
    -- scrap recipes must never hide a valid alloy mixer or matching ingot.
    if rank then
      if rank>bestDust then return end
      if rank<bestDust then groups={};count=0;bestDust=rank end
    end
    if count<256 then group(groups,r,x) end
    count=count+1
  end
  local all=pages(me.getGTRecipes,x,accept,true)
  local t,blocked=variants(groups)
  if cable then
    cable.machineName="L.A.T.E.X."
    cable.suggestedLabel=cable.machineName..((cable.suggestedLabel or ""):match("^[Cc]able( .*)$") or "")
    t[#t+1]=cable
  end
  if ingotLoop and bestDust~=1 then
    print(name(x)..": ingot would loop back to this dust.")
    -- If this dust feeds its own ingot, a rod or block made from that
    -- material is not an independent source unless explicitly supplied.
    t=only(t,function(r)
      if machine(r)~="macerator" then return true end
      for _,s in ipairs(consumed(r)) do
        local part=form(s)
        if s.material==x.material and part~="" and part~="gem" and part~="crystal"
            and not bases[key(s)] then return false end
      end
      return true
    end)
  end
  -- A crafting grid is a fallback. Never mix it into machine choices or
  -- let a large number of hand recipes consume the machine candidate limit.
  if #t==0 and not blastOnly and f~="dust" and x.type~="fluid"
      and not f:match("^plate") and f~="ingot" and f~="ingotHot" then
    all=pages(me.getTableRecipes,x,accept) and all
    t,blocked=variants(groups)
    if has(t,"dire_crafting") then t=by(t,"dire_crafting") end
  end
  if not all or count>256 then return {},"many recipes" end
  if #t==0 then return {},blocked and "gas above ceiling" or loop and "loop" or nil end
  -- Separate plasma BEFORE machine preferences. It must never win as the
  -- sole candidate or through the generic Vacuum Freezer fallback.
  local cooling={}
  local material=x.type=="fluid" and x.name:match("^molten%.(.+)$")
  if material then
    t=only(t,function(r)
      local route=coolingRoute(r,x,material)
      if route=="plasma" then cooling[#cooling+1]=r end
      return route=="normal"
    end)
  end
  local routes,casting=prioritize(t,x)
  local function order(a,b)return machine(a)..text(a.inputs)<machine(b)..text(b.inputs) end
  table.sort(routes,order);table.sort(cooling,order)
  if casting then table.sort(casting,order) end
  return routes,nil,cooling,casting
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
  local result,packed={},{}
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
      chosen=ask(choices.entries,name,x)
      if chosen==once or chosen==always then return chosen end
      if not chosen then return end
    end
    if chosen.hasContainer or not identifiable(chosen) then return end
    -- Only Dire Crafting is sent to an external crafter as a processing pattern.
    -- Preserve all 3x3 slots when AE2 itself will be crafting the item.
    local id=key(chosen)
    if r.dire and packed[id] then
      packed[id].size=packed[id].size+1
    else
      chosen=copy(chosen,1);chosen.slot=s.slot;result[#result+1]=chosen
      packed[id]=chosen
    end
  end
  return result
end
local function describeRecipe(r,x)
  return (r.suggestedLabel or machine(r)).." | "..text(consumed(r)).." -> "..text({product(r,x)})
end
local function chooseCooling(x,normal,cooling)
  local saved=plasmaChoices[x.name]
  if saved or opt.quiet then
    local use=saved=="allow"
    local reason=use and "using saved plasma choice" or saved and "avoiding plasma (saved)" or "skipping plasma (quiet)"
    print(x.name..": "..reason)
    return use and cooling or normal
  end
  print("Use plasma for "..name(x).."? (per recipe)")
  print("1) "..describeRecipe(cooling[1],x))
  if #cooling>1 then print("   "..#cooling.." plasma variants available") end
  if #normal==0 then print("2) No other route. Skip this output.")
  elseif #normal==1 then print("2) "..describeRecipe(normal[1],x))
  else print("2) Choose from "..#normal.." non-plasma recipes") end
  print("A always use plasma / N never use plasma for "..name(x))
  print("B base this run / R remember base / Q abort")
  while true do
    io.write("1 plasma, 2 avoid [Enter], A/N, B/R, Q: ")
    local a=io.read()
    if not a then error("Cancelled before writing",0) end
    a=a:lower()
    if a=="q" then error("Cancelled before writing",0) end
    if a=="b" then return once end
    if a=="r" then return always end
    if a=="a" or a=="n" then
      local old=plasmaChoices[x.name]
      plasmaChoices[x.name]=a=="a" and "allow" or "avoid"
      local ok,why=pcall(savePlasma)
      if not ok then
        plasmaChoices[x.name]=old
        error("Cancelled before writing. Cannot save plasma choice: "..tostring(why),0)
      end
      print("Saved for "..x.name..". See auto plasma list.")
    end
    if a=="1" or a=="a" then return cooling end
    if a=="2" or a=="" or a=="n" then return normal end
  end
end
local function lineInputs(x,r)
  local inputs=consumed(r)
  local occupied,counts,aliases={},{},{}
  for _,s in ipairs(inputs) do
    if not identifiable(s) then return end
    occupied[key(s)]=true
  end
  for i,s in ipairs(inputs) do
    if s.type~="fluid" then
      local id=key(s)
      local n=counts[id] or 0
      counts[id]=n+1
      if n>0 then
        local label=opt.alias..(n==1 and "" or tostring(n-1))
        local alias=assert(me.renamedItem(s,label))
        if not identifiable(alias) or alias.customName~=label or occupied[key(alias)] then
          warn("Cannot distinguish "..label.." from another line input.")
          return
        end
        occupied[key(alias)]=true
        alias=copy(alias,s.size);alias.slot=s.slot;inputs[i]=alias
        aliases[#aliases+1]="slot "..(s.slot or i).." "..name(s).." -> "..label
      end
    end
  end
  if cmd=="rules" then return inputs,false end
  print("Assembly Line for "..name(x))
  for _,msg in ipairs(aliases) do print(msg) end
  while true do
    io.write("N normal x1 [Enter], A advanced x"..opt.multiply..", Q abort: ")
    local answer=io.read()
    if not answer or answer:lower()=="q" then error("Cancelled before writing",0) end
    answer=answer:lower()
    if answer=="n" or answer=="" or answer=="normal" then return inputs,false end
    if answer=="a" or answer=="advanced" then return inputs,true end
  end
end
local function resolve(x,root)
  -- Network/interface proxies were simulated before expansion. Only missing
  -- item identities arrive here. A rename always consumes one original.
  if x.named and x.type~="fluid" then
    local base=assert(me.renamedItem(x,""))
    if not identifiable(base) or base.named or base.name~=x.name or base.damage~=x.damage then
      return placeholder(x,"check rename")
    end
    if visiting[key(base)] then return loopDraft(x) end
    local label=lineSuffix(x.customName) and x.customName or (#name(x)<=60 and "Rename "..name(x) or "Rename")
    return {inputs={copy(base,1)},outputs={copy(x,1)},machine="rename",label=label}
  end
  local t,why,cooling,casting=candidates(x)
  if casting then
    print("Choose how to make "..name(x))
    t=ask({t,casting},function(routes)
      if #routes==1 then return describeRecipe(routes[1],x) end
      local label=routes==casting and "Fluid Solidifier" or "Furnace"
      return label.." ("..#routes.." recipes)"
    end,x,2)
    if t==once or t==always then return t end
    if not t then return placeholder(x,"ingot route") end
  end
  if cooling and #cooling>0 then
    t=chooseCooling(x,t,cooling)
    if t==once or t==always then return t end
    if #t==0 then return end
  end
  if #t==0 then
    if why=="loop" then return loopDraft(x) end
    if not why and (form(x)=="dust" or x.type=="fluid" and not root) then return end
    return placeholder(x,why or "unresolved")
  end
  if not root and form(x)=="dust" and not macerate and not has(t,"mixer") then return end
  if not root and x.type=="fluid" and not has(t,"fog_molten") and not has(t,"fluidextractor")
      and t~=cooling then
    local manual=false
    for _,r in ipairs(t) do if manualMachine(r) then manual=true end end
    if not manual then return end
  end
  local function choose(opts)
    return ask(opts,function(r)return describeRecipe(r,x) end,x)
  end
  local r=choose(t)
  if r==once or r==always then return r end
  if not r then return placeholder(x,#t.." choices") end
  if x.type~="fluid" and hotCooling(r) and opt.cool=="direct" then
    local routes,reason=direct(r,x)
    if not routes then return placeholder(x,reason or "check direct cooling") end
    r=choose(routes)
    if r==once or r==always then return r end
    if not r then return placeholder(x,"direct EBF choice") end
  end
  local out=product(r,x)
  local function manual(why) return placeholder(x,why,out.size) end
  if manualMachine(r) then return manual(manualMachine(r)) end
  if r.specialSlot then return manual("special slot") end
  if (out.chance or 10000)~=10000 or out.size<1 then return manual("check yield") end
  local inputs,advanced
  if r.assembly then inputs,advanced=lineInputs(x,r)
  elseif r.crafting or r.dire then inputs=tableInputs(x,r)
  else inputs=consumed(r) end
  if inputs==once or inputs==always then return inputs end
  if not inputs or #inputs==0 then return manual("check inputs") end
  local factor=(r.crafting or r.assembly and not advanced) and 1 or opt.multiply
  local scaled={}
  for _,s in ipairs(inputs) do
    if (s.chance or 10000)~=10000 or not identifiable(s) then return manual("check inputs") end
    if visiting[key(s)] then return loopDraft(x) end
    if s.size>math.floor(2147483647/factor) then return manual("batch too large") end
    scaled[#scaled+1]=copy(s,s.size*factor)
  end
  if out.size>math.floor(2147483647/factor) then return manual("batch too large") end
  local label=r.suggestedLabel or "Crafting Table"
  if r.assembly then label=advanced and "Advanced Assembly Line" or "Assembly Line" end
  if r.gas and not opt.includegas then label=label.." + "..r.gas end
  if r.cut=="lubricant" and not opt.lubricant then label=label.." + lubricant" end
  return {inputs=scaled,outputs={copy(out,out.size*factor)},label=label,machine=machine(r),machineName=r.machineName or label,crafting=r.crafting}
end
local function requestTarget()
  local request=assert(reader.patternRequest(opt.slot))
  for _,s in ipairs(request.outputs) do if s.slot==opt.output then return s,request.fingerprint,request.token end end
  error("No such request output. Check slot= and output=.",0)
end
assert(me.checkDraft,"Install OC Craft Planner on the server first.")
if not me.renamedItem then
  warn("Update the server addon to 0.8.1 to enable all features.")
end
local target,fingerprint,token=requestTarget()
if target.type=="unsupported" then
  warn("Cannot encode "..name(target)..". Select an item or fluid output.")
  return
end
local mode=opt.request
if mode=="auto" then mode=target.named and target.name=="minecraft:paper" and "interface" or "sample" end
local function unchanged()
  local x,stamp=requestTarget()
  return fingerprint==stamp and key(x)==key(target) and x.size==target.size
end
if cmd=="rules" then opt.quiet=true end
if identifiable(target) and bases[key(target)] then print("Saved base: "..name(target));return end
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
print("Dust: Mixer > Macerator"..(macerate and "" or " (matching ingots only)"))
local chain,checked
local scheduled={}
-- Report custom AE2 channels separately. Their labels are not item IDs.
local supplies={}
local function manualSupply(s)
  if s.type~="unsupported" then return false end
  local label=name(s)
  if not supplies[label] then
    supplies[label]=true
    local amount=s.exactMissing or s.missing
    print("Manual supply needed: "..label..(amount and " (missing "..amount..")" or ""))
  end
  return true
end
local function rawResource(s)
  return ore(s) or s.type=="fluid" and (gasTier[s.name] or s.name=="lubricant"
    or s.name=="water" or s.name=="ic2distilledwater")
end
-- The base file stores exact identities separated by NULs. The final field
-- can itself contain arbitrary binary NBT, including embedded NULs.
local function uploadBases()
  local batch={}
  local function flush()
    if #batch>0 then assert(me.chainBases(chain,table.unpack(batch)));batch={} end
  end
  for id in pairs(bases) do
    local kind,registry,damage,tag=id:match("^([^%z]+)%z([^%z]+)%z([^%z]+)%z(.*)$")
    assert(kind and tonumber(damage),"Invalid saved base identity")
    local b={type=kind,name=registry,damage=tonumber(damage),size=1}
    if tag:sub(1,5)=="name:" then
      b.nameOnly=true;b.customName=tag:sub(6);b.hasTag=true
    elseif tag~="" then b.tag=tag;b.hasTag=true end
    batch[#batch+1]=b
    if #batch==32 then flush() end
  end
  flush()
end
local function gaps(inputs)
  local args,list={},{}
  for _,s in ipairs(inputs or {}) do
    local k=key(s)
    if not done[k] and not bases[k] and not rawResource(s) then
      -- Process a previously queued sibling before the draft that needs it.
      if scheduled[k] then list[#list+1]=s
      else args[#args+1]=s end
    end
  end
  if inputs and #args==0 then return list end
  repeat
    local page=assert(me.chainPage(chain,table.unpack(args)))
    args={}
    checked=page.checked
    if page.cycle then warn("Existing AE2 cycle at "..name(page.cycle)..". Branch stopped.") end
    for _,s in ipairs(page.missing) do
      if not manualSupply(s) then
        scheduled[key(s)]=true
        list[#list+1]=s
      end
    end
    if page.done then return list end
    os.sleep(0)
  until false
end
local function seed()
  if opt.plan=="complete" and not (opt.root and mode=="sample") then
    assert(me.beginChain,"Complete chain requires the 0.8.0 addon. Update the server and restart.")
    print("Complete chain: ignoring stored amounts ("..mode..").")
    chain=assert(me.beginChain(token,opt.output,mode,opt.max))
    uploadBases()
    local list=gaps()
    if mode~="sample" then done[key(target)]=true end
    for i=#list,1,-1 do
      local x=list[i]
      if mode~="sample" and key(x)==key(target) then error("Missing network proxy pattern. Check mode and NBT.",0) end
      work[#work+1]={x=x,root=key(x)==key(target) or mode~="sample" and not rawResource(x)}
    end
    return
  end
  if mode=="sample" then work[1]={x=target,root=true}
  else
    print("Fast simulation: "..mode.." proxy")
    local list=fastMissing(target,true)
    done[key(target)]=true
    if #list==0 then print("Proxy is fully craftable.") end
    for i=#list,1,-1 do work[#work+1]={x=list[i],root=true} end
  end
end
-- Postorder traversal. In complete mode only unpatterned identities reach Lua.
local function expand(task)
  local x=task.x
  if manualSupply(x) then return end
  local k=key(x)
  if task.finish then
    if task.row then rows[#rows+1]=task.row end
    visiting[k]=nil;done[k]=true
    return
  end
  if done[k] then return end
  if visiting[k] then warn("Existing cycle at "..name(x)..". Branch stopped.");return end
  if not identifiable(x) then warn("Unidentified output. Skipping "..name(x));return end
  if bases[k] then print("Saved base: "..name(x));done[k]=true;return end
  if ore(x) or not task.root and rawResource(x) then print("Raw resource: "..name(x));done[k]=true;return end
  visited=visited+1
  if visited>opt.max then error("Graph limit reached before writing. Increase max or use root.",0) end
  if visited%16==0 then os.sleep(0) end
  visiting[k]=true
  local p=chain and {total=0} or known(x)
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
    if result==always then
      remember(x);saveBases()
      print("Saved base: "..name(x))
    elseif result==once or not result then print("Base resource: "..name(x))
    else row=check(result,x) end
    if row and not row.manual and not opt.root then children=chain and gaps(row.inputs) or row.inputs end
  end
  work[#work+1]={x=x,finish=true,row=row}
  if children then
    for i=#children,1,-1 do
      local s=children[i]
      if s.size>0 then work[#work+1]={x=s} end
    end
  end
end
local ok,err=pcall(function()
  seed()
  while #work>0 do expand(table.remove(work)) end
  if chain then
    assert(me.endChain(chain),"Production patterns changed during the check. Run again.")
    chain=nil
    print("Complete chain: "..checked.." distinct outputs checked, ignoring stock.")
  end
end)
if not ok then
  if chain then pcall(me.endChain,chain,true) end
  if tostring(err):find("IAEFluidStack",1,true) and tostring(err):find("cannot be cast",1,true) then
    warn("AE2 stack conversion failed. Install OC Craft Planner 0.8.1 or newer on the server and restart.")
    return
  end
  error(err,0)
end
if cmd=="rules" then
  local ids={}
  for m in pairs(stats) do ids[#ids+1]=m end
  table.sort(ids)
  for _,m in ipairs(ids) do print(m.." "..stats[m]) end
  print("Candidate counts in this request. No edits.")
  return
end
-- Sorting never changes recipe selection or the dependency walk.
if opt.sort=="machine" then sortMachines(rows) end
local manual=0
for i,r in ipairs(rows) do
  if r.manual then manual=manual+1 end
  print(i..". "..r.label.." | "..text(r.inputs).." -> "..text(r.outputs))
end
print(visited.." inspected, "..#rows.." drafts, "..manual.." manual.")
if next(supplies) then
  local labels={}
  for label in pairs(supplies) do labels[#labels+1]=label end
  table.sort(labels)
  print("Supply manually: "..table.concat(labels,", "))
end
if cmd~="apply" or #rows==0 then
  if not writer then print("Preview only. Attach a staging chest for encoding checks.") end
  print("No patterns written.");return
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
