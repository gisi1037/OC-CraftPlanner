package planner;

import appeng.api.AEApi;
import appeng.api.config.Actionable;
import appeng.api.networking.*;
import appeng.api.networking.crafting.*;
import appeng.api.networking.security.*;
import appeng.api.storage.data.*;
import com.google.common.collect.*;
import java.util.*;
import java.util.concurrent.*;
import li.cil.oc.api.Network;
import li.cil.oc.api.machine.*;
import li.cil.oc.api.network.Visibility;
import li.cil.oc.api.prefab.ManagedEnvironment;
import net.minecraft.tileentity.TileEntity;
import net.minecraft.inventory.IInventory;
import net.minecraft.item.ItemStack;
import appeng.tile.misc.TileInterface;
import appeng.items.misc.ItemEncodedPattern;
import static planner.Stacks.*;

public final class Planner extends ManagedEnvironment {
    private final TileEntity tile;
    private final IActionHost host;
    private IGrid jobGrid;
    private Future<ICraftingJob> future;
    private String ticket,owner;
    private long started;
    private ImmutableMap<IAEStack<?>,ImmutableList<ICraftingPatternDetails>> snapshot;
    private String revision;
    private List<IAEStack<?>> plan;
    private int ticks;
    private long lastScan;

    // An abandoned future can retain the full ME storage snapshot.
    @Override public boolean canUpdate() { return true; }
    @Override public void update() {
        if(++ticks<100) return;
        ticks=0;
        long now=System.nanoTime();
        if(guard!=null && now-guardTime>TimeUnit.MINUTES.toNanos(5)) {guard=null;guardIndex=null;guardMarker=null;}
        if(chain!=null && now-chain.last>TimeUnit.MINUTES.toNanos(10)) chain=null;
        if(snapshot!=null && now-lastScan>TimeUnit.MINUTES.toNanos(2)) snapshot=null;
        if(future!=null && future.isDone() && now-started>TimeUnit.MINUTES.toNanos(5)) release();
    }
    private void release() {
        ticket=null; owner=null; future=null; jobGrid=null; plan=null;
    }

    Planner(TileEntity tile) {
        this.tile=tile;
        this.host=(IActionHost)tile;
        setNode(Network.newNode(this,Visibility.Network).withComponent("craft_planner").create());
    }
    private IGrid grid() {
        IGridNode n=host.getActionableNode();
        if(tile.func_145837_r() || n==null || !n.isActive() || n.getGrid()==null)
            throw new IllegalStateException("AE2 grid offline");
        return n.getGrid();
    }
    private ICraftingGrid crafting() { return grid().getCache(ICraftingGrid.class); }
    private static Object[] ok(Object value) {return new Object[]{value};}

    @Callback(doc="function(stack:table[, count:number]):string -- Start a read-only AE2 plan. Returns ticket.")
    public Object[] simulateCraft(Context c,Arguments a) {
        return start(c,target(a),a.optDouble(1,1),null,false);
    }
    // Pattern requests are scoped to the calling OC computer. No raw NBT passes
    // through Lua, and a request from an isolated interface never joins the grid.
    private static final Map<li.cil.oc.api.network.Node,Request> requests=new WeakHashMap<>();
    static void clearRequests(){requests.clear();}
    private static final class Request {
        final String token=UUID.randomUUID().toString();
        final long created=System.nanoTime();
        final ItemStack item;
        Request(ItemStack item) {this.item=item.func_77946_l();}
    }
    @Callback(doc="function():table -- Identify a main grid endpoint or a disconnected request interface.")
    public Object[] plannerStatus(Context c,Arguments a) {
        IGridNode n=host.getActionableNode();
        boolean online=!tile.func_145837_r() && n!=null && n.isActive() && n.getGrid()!=null;
        return ok(map("online",online,"reader",tile instanceof TileInterface,
            "block",tile instanceof TileInterface?"Interface":"Controller",
            "x",tile.field_145851_c,"y",tile.field_145848_d,"z",tile.field_145849_e));
    }
    private ICraftingPatternDetails readRequest(int slot) {
        ItemStack item=requestItem(slot).func_77946_l();
        ICraftingPatternDetails details=((ItemEncodedPattern)item.func_77973_b()).getPatternForItem(item,tile.func_145831_w());
        if(details==null) throw new IllegalArgumentException("Cannot decode request pattern");
        return details;
    }
    @Callback(doc="function(token:string, output:number, mode:string):string -- Fast plan an exact interface or network proxy output with server-side NBT.")
    public Object[] simulateRequest(Context c,Arguments a) {
        ICraftingPatternDetails marker=requestDetails(c,a);
        IAEStack<?> output=requestOutput(marker,a);
        String mode=a.checkString(2);
        if(!mode.equals("interface") && !mode.equals("network")) throw new IllegalArgumentException("Choose interface or network");
        return start(c,output.copy(),output.getStackSize(),marker,mode.equals("interface"));
    }
    private ICraftingPatternDetails requestDetails(Context c,Arguments a) {
        Request request=requests.get(c.node());
        if(request==null || !request.token.equals(a.checkString(0)) ||
           System.nanoTime()-request.created>TimeUnit.MINUTES.toNanos(2))
            throw new IllegalArgumentException("Request expired. Read the interface again.");
        ICraftingPatternDetails marker=((ItemEncodedPattern)request.item.func_77973_b())
            .getPatternForItem(request.item.func_77946_l(),tile.func_145831_w());
        if(marker==null) throw new IllegalArgumentException("Cannot decode proxy pattern");
        return marker;
    }
    private static IAEStack<?> requestOutput(ICraftingPatternDetails marker,Arguments a) {
        int i=a.checkInteger(1)-1;
        IAEStack<?>[] outputs=marker.getAEOutputs();
        if(i<0 || i>=outputs.length || outputs[i]==null) throw new IllegalArgumentException("Invalid output");
        return outputs[i];
    }

    // Coverage never creates a crafting job, storage snapshot or real craft.
    private ChainSession chain;
    private static final class ChainSession {
        final String id=UUID.randomUUID().toString(),owner;
        final IGrid grid;
        final ChainWalk<IAEStack<?>> walk;
        final IAEStack<?> root;
        final ICraftingPatternDetails local;
        long last=System.nanoTime();
        ChainSession(String owner,IGrid grid,int max,IAEStack<?> root,ICraftingPatternDetails local) {
            this.owner=owner;this.grid=grid;this.root=root;this.local=local;
            walk=new ChainWalk<>(max);
            walk.add(root);
        }
        List<IAEStack<?>> inputs(IAEStack<?> key,ICraftingGrid cg,Map<IAEStack<?>,ImmutableList<ICraftingPatternDetails>> index) {
            ICraftingPatternDetails recipe=null;
            if(local!=null && root.equals(key)) recipe=local;
            else {
                if(cg.canEmitFor(key)) return Collections.emptyList();
                List<ICraftingPatternDetails> options=index.get(key);
                // Same precise first matching route as AE2 fast crafting.
                if(options!=null) outer: for(ICraftingPatternDetails p:options) {
                    for(IAEStack<?> out:p.getCondensedAEOutputs()) if(key.equals(out)) {recipe=p;break outer;}
                }
            }
            if(recipe==null) return null;
            List<IAEStack<?>> result=new ArrayList<>();
            for(IAEStack<?> in:recipe.getCondensedAEInputs())
                if(in!=null && in.getStackSize()>0) result.add(in);
            return result;
        }
    }
    private ChainSession currentChain(Context c,Arguments a) {
        if(chain==null || !chain.id.equals(a.checkString(0)) || !chain.owner.equals(c.node().address()) || chain.grid!=grid())
            throw new IllegalStateException("Complete chain expired or grid changed. Run again.");
        chain.last=System.nanoTime();
        return chain;
    }
    @Callback(doc="function(token:string, output:number, mode:string, max:number):string -- Check production coverage without using stock.")
    public Object[] beginChain(Context c,Arguments a) {
        ICraftingPatternDetails marker=requestDetails(c,a);
        IAEStack<?> root=requestOutput(marker,a);
        String mode=a.checkString(2);
        if(!mode.equals("sample") && !mode.equals("interface") && !mode.equals("network"))
            throw new IllegalArgumentException("invalid request mode");
        if(mode.equals("network") && !crafting().getCraftingMultiPatterns().containsKey(root))
            throw new IllegalArgumentException("No main-network pattern for this exact proxy output. Check mode and NBT.");
        if(chain!=null && !chain.owner.equals(c.node().address()) && System.nanoTime()-chain.last<TimeUnit.SECONDS.toNanos(60))
            throw new IllegalStateException("another computer is checking production");
        chain=new ChainSession(c.node().address(),grid(),a.checkInteger(3),root,mode.equals("interface")?marker:null);
        return ok(chain.id);
    }
    @Callback(doc="function(id:string, ...stacks):boolean -- Stop the coverage walk at supplied bases.")
    public Object[] chainBases(Context c,Arguments a) {
        ChainSession s=currentChain(c,a);
        if(s.walk.count()!=0 || a.count()>65) throw new IllegalArgumentException("send bases before checking, up to 64 at a time");
        for(int i=1;i<a.count();i++) s.walk.base(target(a,i));
        return ok(true);
    }
    @Callback(doc="function(id:string[, ...inputs]):table -- Page unmatched outputs, optionally adding a new draft's inputs.")
    public Object[] chainPage(Context c,Arguments a) {
        ChainSession s=currentChain(c,a);
        if(a.count()>82 || a.count()>1 && !s.walk.done()) throw new IllegalArgumentException("finish current page before adding inputs");
        for(int i=1;i<a.count();i++) s.walk.add(target(a,i));
        ICraftingGrid cg=crafting();
        ImmutableMap<IAEStack<?>,ImmutableList<ICraftingPatternDetails>> index=cg.getCraftingMultiPatterns();
        List<IAEStack<?>> gaps=s.walk.page(k->s.inputs(k,cg,index));
        List<Object> rows=new ArrayList<>();
        for(IAEStack<?> gap:gaps) rows.add(detail(gap));
        Map<String,Object> result=map("missing",rows.toArray(),"done",s.walk.done(),"checked",s.walk.count());
        if(s.walk.cycle()!=null) result.put("cycle",detail(s.walk.cycle()));
        return ok(result);
    }
    @Callback(doc="function(id:string[, cancel:boolean]):boolean -- Recheck relevant dependencies and release this coverage walk.")
    public Object[] endChain(Context c,Arguments a) {
        ChainSession s=currentChain(c,a);
        chain=null;
        if(a.count()>1 && a.checkBoolean(1)) return ok(true);
        ICraftingGrid cg=crafting();
        ImmutableMap<IAEStack<?>,ImmutableList<ICraftingPatternDetails>> index=cg.getCraftingMultiPatterns();
        return ok(s.walk.valid(k->s.inputs(k,cg,index)));
    }
    private Object[] start(Context c,IAEStack<?> output,double q,ICraftingPatternDetails marker,boolean local) {
        IGrid g=grid();
        ICraftingGrid cg=g.getCache(ICraftingGrid.class);
        if(future!=null && !future.isDone() && g==jobGrid)
            return new Object[]{null,"planner busy"};
        if(future!=null && !owner.equals(c.node().address()) && g==jobGrid
            && System.nanoTime()-started<TimeUnit.SECONDS.toNanos(60))
            return new Object[]{null,"another computer has a result"};
        if(!(q>=1 && q<=9007199254740991L && q==Math.floor(q)))
            throw new IllegalArgumentException("expected positive exact integer");
        output.setStackSize((long)q);
        if(!(cg instanceof appeng.me.cache.CraftingGridCache))
            return new Object[]{null,"Fast crafting unavailable"};
        IGrid view=marker==null?g:RequestView.filtered(g,cg,marker,output,local);
        future=((appeng.me.cache.CraftingGridCache)cg).beginCraftingJob(tile.func_145831_w(),view,
            new MachineSource(host),output,appeng.api.config.CraftingMode.STANDARD,true,null);
        jobGrid=g; plan=null;
        owner=c.node().address();
        started=System.nanoTime();
        ticket=UUID.randomUUID().toString();
        return ok(ticket);
    }

    @Callback(doc="function(ticket:string[, offset:number[, limit:number[, missingOnly:boolean]]]):table -- Poll without waiting. Offsets start at zero.")
    public Object[] getCraftPlan(Context c,Arguments a) throws Exception {
        if(!a.checkString(0).equals(ticket) || !c.node().address().equals(owner) || grid()!=jobGrid)
            return new Object[]{null,"unknown or stale ticket"};
        if(!future.isDone()) return ok(map("state","pending"));
        ICraftingJob<?> job;
        try { job=future.get(); }
        catch(ExecutionException | CancellationException e) {
            return ok(map("state","error","error",String.valueOf(e.getCause()==null?e:e.getCause())));
        }
        started=System.nanoTime();
        if(a.count()>3 && a.checkBoolean(3) && !job.isSimulation()
            && (job.getErrorMessage()==null || job.getErrorMessage().isEmpty())) return ok(map("state","ready","done",true));
        if(plan==null) plan=collect(job);
        return ok(report(job,crafting(),new MachineSource(host),a,plan));
    }

    static List<IAEStack<?>> collect(ICraftingJob<?> job) {
        List<IAEStack<?>> rows=new ArrayList<>();
        if(job.getErrorMessage()==null || job.getErrorMessage().isEmpty()) {
            IItemList<IAEStack<?>> items=AEApi.instance().storage().createAEStackList();
            job.populatePlan(items);
            for(IAEStack<?> row:items) rows.add(row);
        }
        return rows;
    }
    static Map<String,Object> report(ICraftingJob<?> job,ICraftingGrid cg,MachineSource source,Arguments args,
                                     List<IAEStack<?>> plan) {
        String error=job.getErrorMessage();
        if(error!=null && !error.isEmpty()) return map("state","error","error",error);
        boolean compact=args.count()>3 && args.checkBoolean(3);
        int start=offset(args,1,plan.size()), limit=limit(args,2),next=start;
        List<Object> entries=new ArrayList<>(),missing=new ArrayList<>();
        boolean sim=job.isSimulation();
        if(sim && job.getStorageAtBeginning()==null)
            return map("state","error","error","AE2 did not return a storage snapshot");
        for(int index=start;index<plan.size();index++) {
            if(compact && index-start>=1024) break;
            next=index+1;
            IAEStack<?> stack=plan.get(index);
            long needed=stack.getStackSize(),available=needed;
            // Match ContainerCraftConfirm: query the original inventory, never live storage.
            if(sim && needed>0) {
                IAEStack<?> request=stack.copy();
                request.reset();
                request.setStackSize(needed);
                IAEStack<?> got=job.getStorageAtBeginning().extractItems(request,Actionable.SIMULATE,source);
                available=got==null?0:got.getStackSize();
            }
            long deficit=Math.max(0,needed-available);
            if(compact && deficit==0) continue;
            Map<String,Object> row=detail(stack);
            row.put("isRequested",stack.equals(job.getOutput())); row.put("required",needed); row.put("available",available);
            row.put("toCraft",stack.getCountRequestable());
            row.put("missing",deficit); row.put("exactMissing",Long.toString(deficit));
            row.put("hasPattern",cg.getCraftingMultiPatterns().containsKey(stack));
            row.put("emittable",cg.canEmitFor(stack));
            if(!compact) entries.add(row);
            if(deficit>0) missing.add(new LinkedHashMap<>(row));
            if((compact?missing:entries).size()==limit) break;
        }

        return map("state",sim?"missing":"ready","bytes",job.getByteTotal(),"output",detail(job.getOutput()),
            "entries",entries.toArray(),"missing",missing.toArray(),"next",next,"done",next>=plan.size());
    }

    @Callback(doc="function(ticket:string):boolean -- Release a completed plan.")
    public Object[] releaseCraftPlan(Context c,Arguments a) {
        if(!a.checkString(0).equals(ticket) || !c.node().address().equals(owner) || !future.isDone())
            return ok(false);
        release();
        return ok(true);
    }

    @Callback(doc="function([offset:number[, limit:number[, revision:string]]]):table -- Page AE2 output keys. Pass revision for subsequent pages.")
    public Object[] scanCraftPatterns(Context c,Arguments a) {
        ICraftingGrid cg=crafting();
        ImmutableMap<IAEStack<?>,ImmutableList<ICraftingPatternDetails>> patterns=cg.getCraftingMultiPatterns();
        lastScan=System.nanoTime();
        if(patterns!=snapshot) {snapshot=patterns; revision=UUID.randomUUID().toString();}
        int start=offset(a,0,patterns.size()), end=Math.min(patterns.size(),start+limit(a,1));
        if(start>0 && !revision.equals(a.optString(2,""))) return new Object[]{null,"patterns changed; restart scan"};
        List<Object> entries=new ArrayList<>();
        for(int i=start;i<end;i++) {
            IAEStack<?> key=patterns.keySet().asList().get(i);
            Map<String,Object> row=detail(key);
            row.put("alternatives",patterns.get(key).size());
            entries.add(row);
        }
        return ok(map("entries",entries.toArray(),"revision",revision,"total",patterns.size(),"next",end,"done",end>=patterns.size()));
    }

    @Callback(doc="function(stack:table[, offset:number[, limit:number]]):table -- Find registered AE2 patterns by output.")
    public Object[] getCraftPatterns(Context c,Arguments a) {
        ICraftingGrid cg=crafting();
        IAEStack<?> key=target(a);
        List<ICraftingPatternDetails> patterns=cg.getCraftingMultiPatterns().get(key);
        if(patterns==null) patterns=Collections.emptyList();
        if(a.count()>3) {
            ItemStack marker=requestItem(a.checkInteger(3));
            patterns=new ArrayList<>(patterns);
            patterns.removeIf(p->RequestView.same(p.getPattern(),marker));
        }
        int start=offset(a,1,patterns.size()),end=Math.min(patterns.size(),start+limit(a,2));
        List<Object> rows=new ArrayList<>();
        for(ICraftingPatternDetails p:patterns.subList(start,end))
            rows.add(map("inputs",list(p.getAEInputs()),"outputs",list(p.getAEOutputs()),
                "crafting",p.isCraftable(),"substitute",p.canSubstitute(),"priority",p.getPriority()));
        return ok(map("entries",rows.toArray(),"emittable",cg.canEmitFor(key),"next",end,"done",end>=patterns.size(),"total",patterns.size()));
    }

    @Callback(doc="function(stack:table[, offset:number[, limit:number]]):table -- Find GT recipes by output. For quick lookups pass true as fifth argument for Assembly Line.")
    public Object[] getGTRecipes(Context c,Arguments a) {
        grid();
        return ok(Recipes.lookup(target(a),a));
    }
    @Callback(doc="function(stack:table[, offset:number[, limit:number]]):table -- Find table recipes. Fourth argument true includes Dire Crafting.")
    public Object[] getTableRecipes(Context c,Arguments a) {
        grid();
        return ok(TableRecipes.lookup(target(a),a,false));
    }

    @Callback(doc="function(stack:table, recipe:number, slot:number[, offset:number[, limit:number]]):table -- Page the choices for one crafting square.")
    public Object[] getTableChoices(Context c,Arguments a) {
        grid();
        return ok(TableRecipes.lookup(target(a),a,true));
    }

    @Callback(doc="function(stack:table, name:string):table -- Copy an item with a custom name. Empty name clears only display.Name.")
    public Object[] renamedItem(Context c,Arguments a) {
        grid();
        IAEStack<?> stack=target(a);
        String name=a.checkString(1);
        if(!(stack instanceof IAEItemStack) || name.length()>80 || name.chars().anyMatch(Character::isISOControl))
            throw new IllegalArgumentException("expected item and up to 80 printable characters");
        return ok(item(rename(((IAEItemStack)stack).getItemStack(),name)));
    }

    @Callback(doc="function(slot:number[, label:string]):string -- Read or set a processing pattern name on this full interface. Empty label clears it.")
    public Object[] patternLabel(Context c,Arguments a) {
        if(!(tile instanceof TileInterface)) return new Object[]{null,"connect to a full interface"};
        grid();
        IInventory inv=((TileInterface)tile).getInventoryByName("patterns");
        int slot=a.checkInteger(0)-1;
        if(slot<0 || slot>=inv.func_70302_i_()) throw new IllegalArgumentException("invalid slot");
        ItemStack original=inv.func_70301_a(slot);
        if(original==null || !(original.func_77973_b() instanceof ItemEncodedPattern)
            || original.func_77978_p()==null || original.func_77978_p().func_74767_n("crafting"))
            return new Object[]{null,"expected encoded processing pattern"};
        String previous=original.func_82837_s()?original.func_82833_r():"";
        if(a.count()<2) return ok(previous);
        String name=a.checkString(1);
        if(name.length()>80 || name.chars().anyMatch(Character::isISOControl))
            throw new IllegalArgumentException("use up to 80 printable characters");
        if(!name.equals(previous)) {
            ItemStack named=rename(original,name);
            inv.func_70299_a(slot,named);
            tile.func_70296_d();
        }
        return new Object[]{name,previous};
    }
    static ItemStack rename(ItemStack original,String name) {
        ItemStack copy=original.func_77946_l();
        if(name.isEmpty()) copy.func_135074_t(); else copy.func_151001_c(name);
        return copy;
    }
    private ItemStack requestItem(int slot) {
        if(!(tile instanceof TileInterface)) throw new IllegalArgumentException("connect to a full ME interface");
        IInventory inv=((TileInterface)tile).getInventoryByName("patterns");
        if(slot<1 || slot>inv.func_70302_i_()) throw new IllegalArgumentException("invalid request slot");
        ItemStack item=inv.func_70301_a(slot-1);
        if(item==null || !(item.func_77973_b() instanceof ItemEncodedPattern))
            throw new IllegalArgumentException("put an encoded pattern in interface slot "+slot);
        return item;
    }
    @Callback(doc="function([slot:number]):table -- Read the outputs of the request pattern.")
    public Object[] patternRequest(Context c,Arguments a) {
        if(tile.func_145837_r()) throw new IllegalStateException("Interface removed");
        ICraftingPatternDetails details=readRequest(a.optInteger(0,1));
        Request request=new Request(details.getPattern());
        requests.put(c.node(),request);
        return ok(map("outputs",list(details.getAEOutputs()),"token",request.token,
            "fingerprint",request.item.func_77978_p().hashCode()));
    }
    private CycleGuard<IAEStack<?>> guard;
    private String guardOwner;
    private ImmutableMap<IAEStack<?>,ImmutableList<ICraftingPatternDetails>> guardIndex;
    private long guardTime;
    private ItemStack guardMarker;
    private static List<IAEStack<?>> dependencies(List<ICraftingPatternDetails> patterns,ItemStack marker) {
        if(patterns==null) return Collections.emptyList();
        List<IAEStack<?>> inputs=new ArrayList<>();
        for(ICraftingPatternDetails p:patterns) {
            if(marker!=null && RequestView.same(marker,p.getPattern())) continue;
            for(IAEStack<?> s:p.getCondensedAEInputs()) if(s!=null && s.getStackSize()>0) inputs.add(s);
        }
        return inputs;
    }
    @Callback(doc="function(reset:boolean, slot:number, outputCount:number, ...):boolean -- Reject cycles through installed or proposed patterns.")
    public Object[] checkDraft(Context c,Arguments a) {
        ICraftingGrid cg=crafting();
        ImmutableMap<IAEStack<?>,ImmutableList<ICraftingPatternDetails>> idx=cg.getCraftingMultiPatterns();
        if(a.checkBoolean(0)) {
            guardMarker=a.checkInteger(1)==0?null:requestItem(a.checkInteger(1)).func_77946_l();
            guardOwner=c.node().address();
            guardIndex=idx;
            guard=new CycleGuard<>(key->dependencies(idx.get(key),guardMarker));
        }
        if(guard==null || !c.node().address().equals(guardOwner))
            throw new IllegalStateException("AE2 patterns changed, check again");
        if(idx!=guardIndex) {
            if(!guard.refresh(key->dependencies(idx.get(key),guardMarker)))
                throw new IllegalStateException("AE2 patterns changed, check again");
            guardIndex=idx;
        }
        guardTime=System.nanoTime();
        int count=a.checkInteger(2);
        if(count==0 && a.count()==3) return ok(true);
        if(count<1 || count>32 || a.count()<=3+count || a.count()>99) throw new IllegalArgumentException("invalid draft");
        Set<IAEStack<?>> outputs=new HashSet<>();
        List<IAEStack<?>> inputs=new ArrayList<>();
        for(int i=3;i<a.count();i++) {
            IAEStack<?> stack=target(a,i);
            if(i<3+count) outputs.add(stack); else inputs.add(stack);
        }
        return ok(guard.accept(outputs,inputs));
    }
    @Callback(doc="function():string -- Read bundled AutoPattern for OpenOS.")
    public Object[] autoPattern(Context c,Arguments args) throws java.io.IOException {
        try(java.io.InputStream in=Planner.class.getResourceAsStream("/assets/occraftplanner/auto.lua")) {
            if(in==null) throw new java.io.IOException("Missing bundled program");
            java.io.ByteArrayOutputStream buf=new java.io.ByteArrayOutputStream();
            byte[] chunk=new byte[4096];
            for(int n;(n=in.read(chunk))!=-1;) buf.write(chunk,0,n);
            return ok(new String(buf.toByteArray(),java.nio.charset.StandardCharsets.UTF_8));
        }
    }
    @Callback(doc="function(stack:table):table -- Check availability without serializing recipe contents.")
    public Object[] craftStatus(Context c,Arguments args) {
        ICraftingGrid cg=crafting();
        IAEStack<?> key=target(args);
        List<ICraftingPatternDetails> matches=cg.getCraftingMultiPatterns().get(key);
        return ok(map("total",matches==null?0:matches.size(),"emittable",cg.canEmitFor(key)));
    }
}
