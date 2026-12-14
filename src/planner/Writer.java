package planner;

import appeng.api.AEApi;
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
        if(no<1 || no>32 || ni<1 || ni>(craft?9:64) || label.length()>80 || label.chars().anyMatch(Character::isISOControl))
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
        int i=slots.destination,from=slots.source;
        if(!chest.func_94041_b(i,p)) return new Object[]{null,"chest rejected pattern"};
        ItemStack blank=chest.func_70301_a(from).func_77946_l();
        ItemStack left=blank.func_77946_l();
        left.field_77994_a--;
        try {
            if(from!=i) chest.func_70299_a(from,left.func_77946_l());
            chest.func_70299_a(i,p.func_77946_l());
            if(!ItemStack.func_77989_b(p,chest.func_70301_a(i)) ||
                (from!=i && !ItemStack.func_77989_b(left,chest.func_70301_a(from))))
                throw new IllegalStateException("staged pattern or blank count changed");
            chest.func_70296_d();
        } catch(RuntimeException e) {
            if(i!=from) chest.func_70299_a(i,null);
            chest.func_70299_a(from,blank);
            chest.func_70296_d();
            throw e;
        }
        return new Object[]{i+1};
    }
}
