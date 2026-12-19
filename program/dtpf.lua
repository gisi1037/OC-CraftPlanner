-- DTPF 1.0.0 | GTNH, OpenOS and OC Craft Planner 0.8.1
-- Recipe and rounding rules: MTEPlasmaForge.recipeAfterAdjustments /
-- calculateCatalystIncrease in GT5U 5.09.54.275 and 5.09.55.47.
local argv={...}
local cmd=argv[1] or "preview"
local path="/home/.dtpf.cfg"
local MAX=2147483647
local voltage={uhv=2097152,uev=8388608,uiv=33554432,umv=134217728,uxv=536870912,max=2147483640}
local fuel={dtcc=14514983,dtpc=66768460,dtrc=269326451,dtec=1073007393,dtsc=4276767521}
local fuels={"dtcc","dtpc","dtrc","dtec","dtsc"}
local fields={"tier","amps","multiply","catalyst","addr","source","chest"}
local opt={tier="",amps="",multiply=1,catalyst="dtcc",addr="",source="",chest="",slot=1,output=1}
local function fail(msg) error(msg,0) end
local function need(cond,msg) if not cond then fail(msg) end return cond end
local function whole(v,lo,hi,k)
  local n=tonumber(v)
  need(n and n>=lo and n<=hi and n==math.floor(n),k.." must be an integer in "..lo..".."..hi)
  return n
end
local function num(x) return string.format("%.0f",x) end
local function ask(s)
  io.write(s.." ")
  return io.read()
end
local function parse(k,v)
  v=v:lower()
  if k=="tier" then
    need(voltage[v],"Use tier=UHV, UEV, UIV, UMV, UXV or MAX")
  elseif k=="catalyst" then
    v=fuels[tonumber(v)] or v:gsub("^excited","")
    need(fuel[v],"Use catalyst=DTCC, DTPC, DTRC, DTEC or DTSC (1-5)")
  elseif k=="source" or k=="addr" or k=="chest" then
    need(#v<=36 and v:match("^[%x%-]*$"),"Invalid address prefix for "..k)
  elseif k=="slot" and v=="all" then
    return v
  else
    local caps={amps=MAX,multiply=MAX,slot=512,output=64,base=MAX,eut=MAX,ticks=MAX}
    need(caps[k],"Unknown option "..k)
    return whole(v,k=="base" and 0 or 1,caps[k],k)
  end
  return v
end
local function readConfig(file,auto)
  local f=io.open(file,"r")
  if not f then return end
  for line in f:lines() do
    local k,v=line:match("^(%a+)=(.*)$")
    if k and (not auto or k=="addr" or k=="source" or k=="chest") then
      if not auto and opt[k]==nil then fail("Unknown setting in "..file) end
      opt[k]=parse(k,v)
    end
  end
  f:close()
end
local function save()
  local fs=require("filesystem")
  local rows={}
  for _,k in ipairs(fields) do rows[#rows+1]=k.."="..tostring(opt[k]).."\n" end
  local data=table.concat(rows)
  local tmp,backup=path..".new",path..".old"
  local f=assert(io.open(tmp,"w"))
  assert(f:write(data))
  f:close()
  f=assert(io.open(tmp,"r"))
  local valid=f:read("*a")==data
  f:close()
  need(valid,"Settings verification failed")
  if fs.exists(path) then
    if fs.exists(backup) then assert(fs.remove(backup)) end
    assert(fs.rename(path,backup))
  end
  local ok,why=fs.rename(tmp,path)
  if not ok then
    if fs.exists(backup) then fs.rename(backup,path) end
    fail(why)
  end
  print("Saved "..path)
end
local function options()
  readConfig("/home/.auto-pattern.cfg",true)
  readConfig(path,false)
  for i=2,#argv do
    local k,v=argv[i]:match("^(%a+)=(.*)$")
    need(k,"Expected key=value, got "..argv[i])
    if k=="slot" or k=="output" then
      need(cmd=="preview" or cmd=="apply",k.." is for preview/apply")
    elseif k=="base" or k=="eut" or k=="ticks" then
      need(cmd=="calc",k.." is for calc")
    end
    opt[k]=parse(k,v)
  end
  if cmd=="settings" then
    local labels={"Laser tier (UHV/UEV/UIV/UMV/UXV/MAX)","Working amps","Pattern multiplier",
      "Controller fallback (1 DTCC, 2 DTPC, 3 DTRC, 4 DTEC, 5 DTSC)"}
    for i,label in ipairs(labels) do
      local k=fields[i]
      local v=ask(label.." ["..opt[k].."]")
      need(v,"Cancelled")
      if v~="" then opt[k]=parse(k,v) end
    end
  end
  if cmd=="list" then return end
  need(voltage[opt.tier] and opt.amps~="","Set your laser first. Run dtpf settings")
  opt.power=voltage[opt.tier]*opt.amps
  need(opt.power<2^53,"Laser power outside exact calculation range")
  print(opt.amps.."A "..opt.tier:upper().." ("..num(opt.power).." EU/t), x"..opt.multiply..
    ", fallback "..opt.catalyst:upper())
end

-- Force floating operations on native Lua 5.3 as well as OC's LuaJ.
-- GT uses the full EU/t budget and fractional ticks, even under one tick.
local function calculate(eut,ticks,id,base)
  need(eut and ticks and eut>0 and ticks>0,"Need positive eut and ticks")
  need(eut<=opt.power,"Underpowered, needs "..num(eut).." EU/t")
  local oc,draw=0,eut*1.0
  while draw*4<=opt.power do oc,draw=oc+1,draw*4 end
  local delta=(2^oc-1)*draw
  need(delta<2^63,"GT convergence calculation would overflow")
  local energy=delta*(ticks/4^oc)
  need(energy<2^63,"GT convergence energy too large")
  local extra=math.floor(energy/fuel[id])
  local total=(base or 0)+extra
  need(total<=MAX,"Catalyst exceeds the GT 2.9.1 fluid limit")
  -- Native excited fuel uses Math.round. The appended zero-base slot
  -- instead uses integer division. Neither rounds after multiplication.
  local per=math.floor((total+(base~=nil and 1 or 0))/2)
  need(per*opt.multiply<=MAX,"Reduce multiply, catalyst exceeds AE2 stack limit")
  return {id=id,oc=oc,base=base,extra=extra,per=per}
end
local function summary(c)
  return c.oc.." OC | "..c.id:upper().." "..(c.base and num(c.base) or "0 (fallback)")..
    " + "..num(c.extra).." extra before discount -> "..num(c.per).." L/craft, "..
    num(c.per*opt.multiply).." L/pattern"
end
local function key(s)
  return table.concat({s.type,s.name,tostring(s.damage or 0),s.tag or (s.nameOnly and s.customName) or ""},"\0")
end
local function name(s) return (s.label and s.label~="" and s.label) or s.name end
local function checkStack(s)
  need(s.type=="item" or s.type=="fluid","Unsupported AE2 stack")
  need(not s.hasTag or (s.type=="item" and (s.tag or s.nameOnly)),"Unavailable NBT for "..name(s))
end
local function scaled(s,n)
  checkStack(s)
  need(not s.chance or s.chance==10000,"Non-guaranteed stack "..name(s))
  local q=whole(n or s.size,1,MAX,name(s))
  need(q<=math.floor(MAX/opt.multiply),"Reduce multiply for "..name(s))
  local copy={}
  for k,v in pairs(s) do copy[k]=v end
  copy.size=q*opt.multiply
  return copy
end
local function describe(stacks)
  local t={}
  for _,s in ipairs(stacks) do
    t[#t+1]=num(s.size)..(s.type=="fluid" and " L " or "x ")..name(s)
  end
  return table.concat(t," + ")
end
local function draft(r,target)
  need(not r.specialSlot,"Unsupported special-slot recipe")
  local output,cat,base
  for _,s in ipairs(r.outputs) do
    if key(s)==key(target) then
      need(not output,"Duplicate target outputs")
      output=scaled(s)
    end
  end
  need(output,"Recipe output differs from sample")
  local inputs,tools={},{}
  for _,s in ipairs(r.inputs) do
    local id=s.type=="fluid" and s.name:lower():match("^excited(dt%ac)$")
    if id and fuel[id] and not cat then
      cat,base=id,s.size
      checkStack(s)
      need(not s.hasTag and (not s.chance or s.chance==10000),"Unsupported catalyst stack")
    elseif s.type=="fluid" and s.name:lower():find("exciteddt",1,true) and not fuel[id] then
      fail("Unknown catalyst "..s.name)
    elseif s.reusable or s.size==0 then
      tools[#tools+1]=name(s)
    else
      inputs[#inputs+1]=scaled(s)
    end
  end
  local c=calculate(r.eut,r.ticks,cat or opt.catalyst,base)
  if c.per>0 then inputs[#inputs+1]=scaled({type="fluid",name="excited"..c.id},c.per) end
  need(#inputs>0,"No consumed inputs")
  local label="DTPF"
  if #tools>0 then
    local suffix=(r.suggestedLabel or ""):gsub("^[^ ]+ *","")
    if suffix=="" then suffix=table.concat(tools," ") end
    label=label.." "..suffix
    if #label>80 or label:find("%c") then label="DTPF" end
  end
  return {out=output,inputs=inputs,c=c,label=label,heat=r.specialValue or 0,tools=tools,
    eut=r.eut,ticks=r.ticks}
end

local function adapters()
  local component=require("component")
  local groups={addr={},source={},chest={}}
  local function add(role,a,status)
    if cmd=="list" then
      print(role.."="..a.." "..status.block.." ("..status.x..","..status.y..","..status.z..")")
    end
    if a:sub(1,#opt[role])==opt[role] then table.insert(groups[role],a) end
  end
  for a in component.list() do
    local m=component.methods(a)
    if m and m.plannerStatus~=nil then
      local p=component.proxy(a)
      local status=p.plannerStatus()
      if status.online then add("addr",a,status)
      elseif status.reader then add("source",a,status) end
    elseif m and m.stagePattern~=nil then
      add("chest",a,cmd=="list" and component.proxy(a).patternCapacity() or {})
    end
  end
  if cmd=="list" then
    print("addr = active grid, source = offline interface, chest = writer")
    return
  end
  local function pick(role)
    local matches=groups[role]
    need(#matches==1,"Found "..#matches.." matches for "..role..". Run dtpf list and set "..role.."=prefix")
    return component.proxy(matches[1])
  end
  local writer
  if cmd=="apply" or #groups.chest==1 then writer=pick("chest") end
  return pick("addr"),pick("source"),writer
end
local function request(reader,slot)
  local req=assert(reader.patternRequest(slot))
  for _,s in ipairs(req.outputs) do
    if s.slot==opt.output then
      checkStack(s)
      need(s.name~="dimensionallytranscendentresidue","Use the product, not the variable residue output")
      return s,req.fingerprint
    end
  end
  fail("Missing request output "..opt.output)
end
local function show(d,prefix)
  print(prefix..describe(d.inputs).." -> "..describe({d.out}))
  print("   "..num(d.eut).." EU/t, "..d.ticks.." ticks, "..d.heat.." K | "..summary(d.c))
  if #d.tools>0 then print("   Leave in machine: "..d.label.." ("..table.concat(d.tools,", ")..")") end
end
local function choose(me,target)
  local choices,offset={},0
  repeat
    -- Full lookup is essential: many DTPF products follow residue in fluid slot 2.
    local page=assert(me.getGTRecipes(target,offset,8,false))
    for _,r in ipairs(page.entries) do
      if r.machine=="gt.recipe.plasmaforge" then
        local ok,d=pcall(draft,r,target)
        if ok then choices[#choices+1]=d
        else print("   Excluded: "..tostring(d)) end
      end
    end
    if page.done then break end
    need(page.next>offset,"Stalled recipe lookup")
    offset=page.next
  until false
  need(#choices>0,"No usable DTPF recipe for "..name(target))
  for i,d in ipairs(choices) do show(d,#choices>1 and i..") " or "   ") end
  if #choices==1 then return choices[1] end
  while true do
    local s=ask("Recipe 1-"..#choices..", Enter skip, Q abort:")
    if not s or s:lower()=="q" then fail("Cancelled") end
    if s=="" then return end
    if choices[tonumber(s)] then return choices[tonumber(s)] end
  end
end
local function collect(me,reader)
  local drafts,seen={},{}
  local all=opt.slot=="all"
  for slot=all and 1 or opt.slot,all and 512 or opt.slot do
    local ok,target,stamp=pcall(request,reader,slot)
    if not ok then
      local msg=tostring(target)
      if all and msg:find("invalid request slot",1,true) then break end
      if not all then fail(msg) end
      if not msg:find("put an encoded pattern",1,true) then
        if msg:find("Missing request output",1,true) or msg:find("variable residue",1,true) then
          print("Slot "..slot.." skipped: "..msg)
        else fail(msg) end
      end
    elseif not seen[key(target)] then
      print("Slot "..slot.." | "..name(target))
      local valid,d=pcall(choose,me,target)
      if not valid then
        if not all or not tostring(d):find("No usable DTPF recipe",1,true) then fail(d) end
        print("Skipped: "..d)
      elseif d then
        d.slot,d.stamp=slot,stamp
        drafts[#drafts+1]=d
        seen[key(target)]=true
      end
    else print("Slot "..slot.." duplicate, skipped") end
  end
  return drafts
end
local function stage(writer,d,write)
  return assert(writer.stagePattern(write,false,d.label,1,d.out,table.unpack(d.inputs)))
end
local function validate(me,reader,drafts)
  for _,d in ipairs(drafts) do
    local s,stamp=request(reader,d.slot)
    need(key(s)==key(d.out) and stamp==d.stamp,"Request changed in slot "..d.slot)
  end
  for attempt=1,4 do
    local complete=true
    for i,d in ipairs(drafts) do
      local ok,result,why=pcall(me.checkDraft,i==1,0,1,d.out,table.unpack(d.inputs))
      if not ok or result==nil then
        local err=tostring(ok and why or result)
        if not err:find("AE2 patterns changed",1,true) then fail(err) end
        complete=false
        break
      end
      need(result,"AE2 loop blocked for "..name(d.out))
    end
    if complete then return end
    os.sleep(0.1)
  end
  fail("AE2 patterns keep changing. Try again.")
end
local function help()
  print("dtpf settings | list | set tier=UIV amps=256 multiply=1 catalyst=DTCC")
  print("dtpf preview | apply [slot=1|all] [output=1] [multiply=N]")
  print("dtpf calc eut=2000000000 ticks=400 [base=N] [catalyst=DTCC]")
  print("Use addr=prefix source=prefix chest=prefix to override AutoPattern pairing.")
  print("Use Convergence at 50% discount. Match the laser and fallback catalyst.")
end
local written=0
local function main()
  if not ({settings=true,set=true,list=true,preview=true,apply=true,calc=true})[cmd] then help();return end
  options()
  if cmd=="set" or cmd=="settings" then save();return end
  if cmd=="calc" then print(summary(calculate(opt.eut,opt.ticks,opt.catalyst,opt.base)));return end
  local me,reader,writer=adapters()
  if cmd=="list" then return end
  print("Assuming active Convergence, full 50% discount. Check coil heat.")
  local drafts=collect(me,reader)
  if #drafts==0 then print("No drafts.");return end
  validate(me,reader,drafts)
  if writer then
    for _,d in ipairs(drafts) do stage(writer,d,false) end
    local cap=assert(writer.patternCapacity())
    print("Chest "..writer.address:sub(1,8)..": "..cap.capacity.." writable, "..#drafts.." needed")
    if cmd=="apply" then need(cap.capacity>=#drafts,"Add AE2 blanks or free chest slots") end
  else print("No unique chest. Encoding not checked.") end
  if cmd=="preview" then print(#drafts.." previewed. No changes.");return end
  if ask("Stage "..#drafts.." pattern(s)? Type yes:")~="yes" then print("No changes.");return end
  validate(me,reader,drafts)
  need(assert(writer.patternCapacity()).capacity>=#drafts,"Chest capacity changed")
  for _,d in ipairs(drafts) do
    local slot=stage(writer,d,true)
    written=written+1
    print("Chest slot "..slot.." | "..name(d.out))
  end
  print(written.." staged.")
end
local ok,err=pcall(main)
if not ok then
  if written>0 then print(written.." already staged. Check the chest before retrying.") end
  io.stderr:write("dtpf: "..tostring(err).."\n")
  return false
end
return true
