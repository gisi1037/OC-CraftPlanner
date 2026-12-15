package planner;

import appeng.api.AEApi;
import appeng.items.misc.ItemEncodedPattern;
import appeng.items.misc.ItemEncodedUltimatePattern;
import appeng.api.storage.data.*;
import appeng.api.implementations.ICraftingPatternItem;
import appeng.api.networking.crafting.ICraftingPatternDetails;
import java.util.*;
import li.cil.oc.api.Network;
import li.cil.oc.api.machine.*;
import li.cil.oc.api.network.Visibility;
import li.cil.oc.api.prefab.ManagedEnvironment;
import net.minecraft.entity.player.EntityPlayer;
import net.minecraft.inventory.Container;
import net.minecraft.inventory.IInventory;
import net.minecraft.inventory.InventoryLargeChest;
import net.minecraft.tileentity.TileEntity;
import net.minecraft.inventory.InventoryCrafting;
import net.minecraft.item.ItemStack;
import net.minecraft.item.crafting.CraftingManager;
import net.minecraft.nbt.*;
import net.minecraft.tileentity.TileEntityChest;
import net.minecraft.world.World;
import static planner.Stacks.*;

/** Only use local, addressable storage with ordinary slot replacement semantics. */
public final class Writer extends ManagedEnvironment {
    private final TileEntity tile;
    static boolean supports(TileEntity t) {
        if(!(t instanceof IInventory)) return false;
        String id=t.getClass().getName();
        return t.getClass()==TileEntityChest.class ||
            id.equals("wanion.avaritiaddons.block.chest.compressed.TileEntityCompressedChest") ||
            (id.startsWith("cpw.mods.ironchest.TileEntity") && id.endsWith("Chest") && !id.endsWith("DirtChest"));
    }
    Writer(TileEntity tile) {
        this.tile=tile;
        setNode(Network.newNode(this,Visibility.Network).withComponent("pattern_writer").create());
    }
    private IInventory inventory() {
        World world=tile.func_145831_w();
        int x=tile.field_145851_c,y=tile.field_145848_d,z=tile.field_145849_e;
        if(tile.func_145837_r() || world==null || world.func_147438_o(x,y,z)!=tile)
            throw new IllegalStateException("chest removed");
        IInventory single=(IInventory)tile;
        if(tile.getClass()==TileEntityChest.class) {
            for(int[] d:new int[][]{{-1,0},{1,0},{0,-1},{0,1}}) {
                int nx=x+d[0],nz=z+d[1];
                if(!world.func_72899_e(nx,y,nz) || world.func_147439_a(nx,y,nz)!=world.func_147439_a(x,y,z)) continue;
                TileEntity other=world.func_147438_o(nx,y,nz);
                if(other==null || other.func_145837_r() || other.getClass()!=TileEntityChest.class)
                    throw new IllegalStateException("double chest unavailable");
                IInventory half=(IInventory)other;
                boolean first=nx>x || nz>z;
                return new InventoryLargeChest("container.chestDouble",first?single:half,first?half:single);
            }
        }
        return single;
    }
    private Staging scan(IInventory inv) {
        int[] counts=new int[inv.func_70302_i_()];
        for(int i=0;i<counts.length;i++) {
            ItemStack s=inv.func_70301_a(i);
            if(s!=null) counts[i]=s.field_77994_a>0 && AEApi.instance().definitions().materials().blankPattern().isSameAs(s)
                ? s.field_77994_a:-1;
        }
        return new Staging(counts);
    }
    @Callback(doc="function():table -- Staging location, slot count, blanks, empty slots and writable patterns.")
    public Object[] patternCapacity(Context c, Arguments a) {
        IInventory inv=inventory();
        Staging s=scan(inv);
        String block=inv instanceof InventoryLargeChest?"DoubleChest":tile.getClass().getSimpleName().replace("TileEntity","");
        return new Object[]{map("blanks",s.blanks,"free",s.free,"capacity",s.capacity,"slots",inv.func_70302_i_(),
            "block",block,"x",tile.field_145851_c,"y",tile.field_145848_d,"z",tile.field_145849_e)};
    }
    // One short-lived snapshot per previewed slot, scoped to the calling computer.
    // A changed pattern must be previewed again, even if its output still matches.
    private static final class Preview {
        final String token=UUID.randomUUID().toString();
        final String owner;
        final ItemStack original;
        final long created=System.nanoTime();
        Preview(String owner,ItemStack original) {
            this.owner=owner;
            this.original=original;
        }
        boolean expired() { return System.nanoTime()-created>600_000_000_000L; }
    }
    private final Map<Integer,Preview> previews=new HashMap<>();
    private int ticks;
    @Override public boolean canUpdate() { return true; }
    @Override public void update() {
        if(++ticks>=200) {
            ticks=0;
            previews.values().removeIf(Preview::expired);
        }
    }
    @Callback(doc="function(start:number[, last:number]):table -- Preview the next AE2 pattern in this chest. Slots start at 1.")
    public Object[] nextBasePattern(Context c,Arguments a) {
        IInventory inv=inventory();
        int start=a.checkInteger(0),size=inv.func_70302_i_(),last=a.optInteger(1,size);
        if(start<1 || last>size || start>last+1) throw new IllegalArgumentException("invalid chest range");
        for(int i=start-1;i<last;i++) {
            ItemStack item=inv.func_70301_a(i);
            if(item==null) continue;
            Class<?> type=item.func_77973_b().getClass();
            if(type!=ItemEncodedPattern.class && type!=ItemEncodedUltimatePattern.class) continue;
            previews.remove(i);
            ItemStack original=item.func_77946_l();
            try {
                ICraftingPatternDetails details=((ItemEncodedPattern)item.func_77973_b())
                    .getPatternForItem(original.func_77946_l(),tile.func_145831_w());
                if(details==null || original.field_77994_a<1 || original.field_77994_a>64)
                    throw new IllegalArgumentException("unreadable pattern");
                IAEStack<?>[] outputs=details.getAEOutputs();
                Object[] rows=list(outputs);
                NBTTagList saved=original.func_77978_p().func_150295_c("out",10);
                int expected=0;
                for(int j=0;j<saved.func_74745_c();j++)
                    if(!saved.func_150305_b(j).func_82582_d()) expected++;
                if(rows.length==0 || rows.length!=expected) throw new IllegalArgumentException("unresolved output");
                for(IAEStack<?> out:outputs) if(out!=null && (out.getStackSize()<=0 ||
                        !(out instanceof IAEItemStack || out instanceof IAEFluidStack)))
                    throw new IllegalArgumentException("unsupported pattern output");
                Preview preview=new Preview(c.node().address(),original);
                previews.put(i,preview);
                String label=details.isCraftable()?"Crafting Table":original.func_82837_s()?original.func_82833_r():"";
                return new Object[]{map("slot",i+1,"count",original.field_77994_a,"outputs",rows,"token",preview.token,"label",label)};
            } catch(RuntimeException e) {
                return new Object[]{map("slot",i+1,"error","Cannot decode all outputs")};
            }
        }
        return new Object[]{map("done",true)};
    }
    @Callback(doc="function(slot:number, token:string):boolean -- Exchange one unchanged previewed stack for the same number of blank patterns.")
    public Object[] wipeBasePattern(Context c,Arguments a) {
        int i=a.checkInteger(0)-1;
        Preview preview=previews.get(i);
        if(preview==null || !preview.token.equals(a.checkString(1)) || !preview.owner.equals(c.node().address()))
            return new Object[]{null,"Preview missing or replaced"};
        previews.remove(i);
        IInventory inv=inventory();
        if(preview.expired() || i>=inv.func_70302_i_() || !ItemStack.func_77989_b(preview.original,inv.func_70301_a(i)))
            return new Object[]{null,"Pattern changed or preview expired"};
        ItemStack blank=AEApi.instance().definitions().materials().blankPattern().maybeStack(preview.original.field_77994_a).get();
        if(!inv.func_94041_b(i,blank) || blank.field_77994_a>Math.min(blank.func_77976_d(),inv.func_70297_j_()))
            return new Object[]{null,"Chest cannot hold those blanks"};
        try {
            inv.func_70299_a(i,blank.func_77946_l());
            inv.func_70296_d();
            if(!ItemStack.func_77989_b(blank,inv.func_70301_a(i)))
                throw new IllegalStateException("Blank pattern verification failed");
        } catch(RuntimeException e) {
            inv.func_70299_a(i,preview.original);
            inv.func_70296_d();
            throw e;
        }
        return new Object[]{true};
    }
    private static NBTTagList encodeList(IAEStack<?>[] cells) {
        NBTTagList list=new NBTTagList();
        for(IAEStack<?> s:cells) list.func_74742_a(s==null ? new NBTTagCompound():s.toNBTGeneric());
        return list;
    }
    private static void verify(IAEStack<?>[] expected,IAEStack<?>[] actual) {
        for(int i=0;i<Math.max(expected.length,actual.length);i++) {
            IAEStack<?> x=i<expected.length?expected[i]:null,y=i<actual.length?actual[i]:null;
            if(x==null ? y!=null : y==null || !x.equals(y) || x.getStackSize()!=y.getStackSize())
                throw new IllegalArgumentException("AE2 stack mismatch at "+(i+1));
        }
    }
    static ItemStack encode(World world,boolean crafting,String label,IAEStack<?>[] in,IAEStack<?>[] out) {
        if(crafting) {
            if(out.length!=1 || !out[0].isItem()) throw new IllegalArgumentException("one crafting output required");
            InventoryCrafting grid=new InventoryCrafting(new Container(){
                public boolean func_75145_c(EntityPlayer p){return false;}
            },3,3);
            for(int i=0;i<in.length;i++) if(in[i]!=null) {
                if(!in[i].isItem() || in[i].getStackSize()!=1) throw new IllegalArgumentException("invalid crafting input");
                grid.func_70299_a(i,((IAEItemStack)in[i]).getItemStack());
            }
            ItemStack result=CraftingManager.func_77594_a().func_82787_a(grid,world);
            if(result==null || !ItemStack.func_77989_b(result,((IAEItemStack)out[0]).getItemStack()))
                throw new IllegalArgumentException("crafting table result differs from requested output");
        }
        NBTTagCompound data=new NBTTagCompound();
        data.func_74782_a("in",encodeList(in)); data.func_74782_a("out",encodeList(out));
        data.func_74757_a("crafting",crafting);
        data.func_74757_a("substitute",false); data.func_74757_a("beSubstitute",false);
        appeng.api.definitions.IItems items=AEApi.instance().definitions().items();
        ItemStack p=(crafting ? items.encodedPattern():items.encodedUltimatePattern()).maybeStack(1).get();
        p.func_77982_d(data);
        if(!crafting && !label.isEmpty()) p=Planner.rename(p,label);
        ICraftingPatternDetails check=((ICraftingPatternItem)p.func_77973_b()).getPatternForItem(p,world);
        if(check==null || check.isCraftable()!=crafting) throw new IllegalArgumentException("pattern type mismatch");
        verify(in,check.getAEInputs()); verify(out,check.getAEOutputs());
        return p;
    }
    @Callback(doc="function(write:boolean, crafting:boolean, label:string, outputs:number, ...):number -- Validate or stage a pattern. Output stacks first.")
    public Object[] stagePattern(Context c, Arguments a) {
        boolean write=a.checkBoolean(0),craft=a.checkBoolean(1);
        String label=a.checkString(2);
        int no=a.checkInteger(3),ni=a.count()-4-no;
        if(no<1 || no>32 || ni<1 || ni>(craft?9:81) || label.length()>80 || label.chars().anyMatch(Character::isISOControl))
            throw new IllegalArgumentException("invalid pattern size or label");
        IAEStack<?>[] out=new IAEStack<?>[no],in=new IAEStack<?>[craft?9:ni];
        for(int i=4;i<a.count();i++) {
            Map<?,?> t=a.checkTable(i);
            IAEStack<?> stack=target(a,i);
            double q=((Number)t.get("size")).doubleValue();
            if(!(q>=1 && q<=Integer.MAX_VALUE && q==Math.floor(q))) throw new IllegalArgumentException("invalid stack size");
            stack.setStackSize((long)q);
            if(i<4+no) out[i-4]=stack;
            else {
                int pos=craft?((Number)t.get("slot")).intValue()-1:i-4-no;
                if(pos<0 || pos>=in.length || in[pos]!=null) throw new IllegalArgumentException("invalid grid slot");
                in[pos]=stack;
            }
        }
        IInventory chest=inventory();
        ItemStack p=encode(tile.func_145831_w(),craft,label,in,out);
        if(!write) return new Object[]{true};
        Staging slots=scan(chest);
        if(slots.capacity==0) return new Object[]{null,"need AE2 blanks and room for drafts"};
        int i=slots.destination;
        Map<Integer,ItemStack> changes=slots.changes(
            slot->chest.func_70301_a(slot).func_77946_l(),
            stack->--stack.field_77994_a==0?null:stack,p);
        replaceSlots(chest,changes);
        return new Object[]{i+1};
    }
    @Callback(doc="function(tokens:string):number -- Permute unchanged previewed pattern stacks in their original slots.")
    public Object[] reorderPatterns(Context c,Arguments a) {
        IInventory chest=inventory();
        String[] tokens=a.checkString(0).split(",",-1);
        if(tokens.length<2 || tokens.length>chest.func_70302_i_()) throw new IllegalArgumentException("invalid pattern count");
        Map<String,Integer> available=new HashMap<>();
        for(Map.Entry<Integer,Preview> e:previews.entrySet())
            if(e.getValue().owner.equals(c.node().address())) available.put(e.getValue().token,e.getKey());
        Map<Integer,ItemStack> ordered=new LinkedHashMap<>();
        for(String token:tokens) {
            Integer slot=available.remove(token);
            if(slot==null) throw new IllegalArgumentException("Unknown or duplicate pattern preview");
            Preview preview=previews.get(slot);
            if(preview.expired() || slot>=chest.func_70302_i_() ||
                !ItemStack.func_77989_b(preview.original,chest.func_70301_a(slot)))
                throw new IllegalStateException("Chest changed or preview expired. Run auto sort again.");
            ordered.put(slot,preview.original);
        }
        Map<Integer,ItemStack> changes=Staging.reorder(ordered);
        replaceSlots(chest,changes);
        for(int slot:changes.keySet()) previews.remove(slot);
        return new Object[]{changes.size()};
    }
    private static void replaceSlots(IInventory chest,Map<Integer,ItemStack> changes) {
        Map<Integer,ItemStack> before=new LinkedHashMap<>();
        for(Map.Entry<Integer,ItemStack> change:changes.entrySet()) {
            int slot=change.getKey();
            ItemStack next=change.getValue(),old=chest.func_70301_a(slot);
            if(next!=null && (!chest.func_94041_b(slot,next) || next.field_77994_a>chest.func_70297_j_()))
                throw new IllegalStateException("chest rejected pattern or blanks");
            before.put(slot,old==null?null:old.func_77946_l());
        }
        try {
            for(Map.Entry<Integer,ItemStack> change:changes.entrySet()) {
                ItemStack value=change.getValue();
                chest.func_70299_a(change.getKey(),value==null?null:value.func_77946_l());
            }
            for(Map.Entry<Integer,ItemStack> change:changes.entrySet())
                if(!ItemStack.func_77989_b(change.getValue(),chest.func_70301_a(change.getKey())))
                    throw new IllegalStateException("staged pattern or blank count changed");
            chest.func_70296_d();
        } catch(RuntimeException e) {
            for(Map.Entry<Integer,ItemStack> original:before.entrySet())
                chest.func_70299_a(original.getKey(),original.getValue());
            chest.func_70296_d();
            throw e;
        }
    }
}
