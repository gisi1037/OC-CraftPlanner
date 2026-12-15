package planner;

import appeng.api.AEApi;
import appeng.api.networking.*;
import appeng.api.networking.security.IActionHost;
import com.google.common.collect.ImmutableList;
import li.cil.oc.api.network.Component;
import li.cil.oc.api.machine.Context;
import net.minecraftforge.common.util.ForgeDirection;
import java.util.concurrent.CompletableFuture;
import appeng.api.config.Actionable;
import appeng.api.networking.crafting.*;
import appeng.api.storage.data.*;
import appeng.crafting.MECraftingInventory;
import appeng.helpers.PatternHelper;
import appeng.util.Platform;
import com.google.common.collect.ImmutableMap;
import cpw.mods.fml.common.Mod;
import cpw.mods.fml.common.event.FMLLoadCompleteEvent;
import java.util.*;
import java.lang.reflect.Proxy;
import li.cil.oc.api.machine.Arguments;
import net.minecraft.item.ItemStack;
import net.minecraft.init.Items;
import net.minecraft.nbt.*;

@Mod(modid="plannercheck",name="Planner tests",version="1",dependencies="after:*")
public class Check {
    static class Host extends net.minecraft.tileentity.TileEntity implements IActionHost {
        IGridNode n;
        public IGridNode getGridNode(ForgeDirection d){return n;}
        public IGridNode getActionableNode(){return n;}
        public appeng.api.util.AECableType getCableConnectionType(ForgeDirection d){return null;}
        public void securityBreak(){}
    }
    // OC converts callback tables into Scala maps before handing them to Lua.
    static Object value(Object map,String key) throws Exception {
        if(map instanceof Map) return ((Map)map).get(key);
        return map.getClass().getMethod("apply",Object.class).invoke(map,key);
    }
    static void check(boolean b,String m) {if(!b) throw new AssertionError(m);}
    static NBTTagList stack(ItemStack s) {
        NBTTagList l=new NBTTagList();
        l.func_74742_a(Platform.writeItemStackToNBT(s,new NBTTagCompound()));
        return l;
    }
    @Mod.EventHandler public void run(FMLLoadCompleteEvent event) {
        if(!Boolean.getBoolean("planner.test")) return;
        Thread worker=new Thread(this::test,"Server thread");
        worker.start();
        try {worker.join();} catch(InterruptedException e){throw new RuntimeException(e);}
        cpw.mods.fml.common.FMLCommonHandler.instance().exitJava(0,false);
    }
    private void test() {
        try {
            StackTest.main(new String[0]);
            ItemStack iron=new ItemStack(Items.field_151042_j,7);
            ItemStack gold=new ItemStack(Items.field_151043_k,1);
            ItemStack p=AEApi.instance().definitions().items().encodedPattern().maybeStack(1).get();
            NBTTagCompound tag=new NBTTagCompound();
            tag.func_74782_a("in",stack(iron)); tag.func_74782_a("out",stack(gold));
            tag.func_74757_a("crafting",false);
            p.func_77982_d(tag);
            ItemStack labeled=Planner.rename(p,"Assembler Circuit 4");
            PatternHelper after=new PatternHelper(labeled,null);
            check(!p.func_82837_s() && labeled.func_82833_r().equals("Assembler Circuit 4"),"name");
            check(after.getAEInputs()[0].getStackSize()==7 && after.getAEOutputs()[0].getStackSize()==1,"amounts");
            check(ItemStack.func_77970_a(p,Planner.rename(labeled,"")),"restore name");
            System.out.println("PLANNER TEST label passed");
            IAEItemStack key=AEApi.instance().storage().createItemStack(iron);
            Arguments a=(Arguments)Proxy.newProxyInstance(getClass().getClassLoader(),new Class[]{Arguments.class},
                (o,m,v)->m.getName().equals("count")?0:v[1]);
            Recipes.build();
            Map<String,Object> page=Recipes.lookup(key,a);
            check(((Object[])page.get("entries")).length>0,"missing recipes");
            System.out.println("PLANNER TEST recipes passed");
            MECraftingInventory inv=new MECraftingInventory();
            inv.injectItems(key.copy().setStackSize(2),Actionable.MODULATE);
            ICraftingJob<?> job=(ICraftingJob<?>)Proxy.newProxyInstance(getClass().getClassLoader(),new Class[]{ICraftingJob.class},
                (o,m,v)->{
                    switch(m.getName()) {
                    case "isSimulation":return true;
                    case "getByteTotal":return 3L;
                    case "getStorageAtBeginning":return inv;
                    case "getOutput":return key;
                    case "populatePlan":((IItemList)v[0]).addStorage(key.copy());return null;
                    default:return null;
                    }
                });
            ICraftingGrid cg=(ICraftingGrid)Proxy.newProxyInstance(getClass().getClassLoader(),new Class[]{ICraftingGrid.class},
                (o,m,v)->m.getName().equals("getCraftingMultiPatterns")?ImmutableMap.of():false);
            Map<String,Object> result=Planner.report(job,cg,null,a,Planner.collect(job));
            Map row=(Map)((Object[])result.get("missing"))[0];
            check(Long.valueOf(5).equals(row.get("missing")),"shortage "+row);
            check(inv.extractItems(key.copy(),Actionable.SIMULATE).getStackSize()==2,"inventory mutation");
            Host h=new Host();
            ImmutableMap patterns=ImmutableMap.of(key,ImmutableList.of(after));
            ICraftingGrid[] service=new ICraftingGrid[1];
            IGrid grid=(IGrid)Proxy.newProxyInstance(getClass().getClassLoader(),new Class[]{IGrid.class},(o,m,v)->service[0]);
            service[0]=new appeng.me.cache.CraftingGridCache(grid) {
                @Override public ImmutableMap getCraftingMultiPatterns(){return patterns;}
                @Override public boolean canEmitFor(IAEStack<?> k){return false;}
                @Override public java.util.concurrent.Future<ICraftingJob> beginCraftingJob(net.minecraft.world.World w,IGrid g,
                  appeng.api.networking.security.BaseActionSource src,IAEStack<?> k,appeng.api.config.CraftingMode mode,
                  boolean fast,ICraftingCallback cb) {
                    check(fast,"Must use fast crafting");
                    return CompletableFuture.completedFuture(job);
                }
            };
            h.n=(IGridNode)Proxy.newProxyInstance(getClass().getClassLoader(),new Class[]{IGridNode.class},
                (o,m,v)->m.getName().equals("isActive")?true:grid);
            Planner planner=new Planner(h);
            Component comp=(Component)planner.node();
            li.cil.oc.api.Network.joinNewNetwork(comp);
            Context ctx=(Context)Proxy.newProxyInstance(getClass().getClassLoader(),new Class[]{Context.class},(o,m,v)->comp);
            System.out.println("PLANNER METHODS "+comp.methods());
            Map input=Stacks.item(iron);
            Object scan=comp.invoke("scanCraftPatterns",ctx)[0];
            check(((Number)value(scan,"total")).intValue()==1,"index");
            Object options=comp.invoke("getCraftPatterns",ctx,input)[0];
            check(((Number)value(options,"total")).intValue()==1,"lookup "+options);
            String ticket=(String)comp.invoke("simulateCraft",ctx,input,7.0)[0];
            Object poll=comp.invoke("getCraftPlan",ctx,ticket)[0];
            check("missing".equals(value(poll,"state")),"poll");
            check((boolean)comp.invoke("releaseCraftPlan",ctx,ticket)[0],"release");
            boolean circuit=false;
            for(gregtech.api.util.GTRecipe recipe:gregtech.api.recipe.RecipeMaps.assemblerRecipes.getAllRecipes()) {
                if(recipe.mOutputs.length==0 || recipe.mOutputs[0]==null) continue;
                for(ItemStack s:recipe.mInputs) if(s!=null && s.field_77994_a==0 && s.func_77960_j()==4
                    && "gregtech:gt.integrated_circuit".equals(net.minecraft.item.Item.field_150901_e.func_148750_c(s.func_77973_b()))) {
                    Object resultPage=comp.invoke("getGTRecipes",ctx,Stacks.item(recipe.mOutputs[0]),0.0,64.0)[0];
                    check(value(resultPage,"entries")!=null,"GT page");
                    Object[] candidates=(Object[])Recipes.lookup(AEApi.instance().storage().createItemStack(recipe.mOutputs[0]),
                        (Arguments)Proxy.newProxyInstance(getClass().getClassLoader(),new Class[]{Arguments.class},
                            (o,m,v)->m.getName().equals("count")?0:((Integer)v[0])==2?64:0)).get("entries");
                    for(Object e:candidates)
                        if("Assembler Circuit 4".equals(value(e,"suggestedLabel"))) circuit=true;
                }
                if(circuit) break;
            }
            lineTest(comp,ctx,iron);
            tableTest(comp,ctx,iron,gold);
            check(circuit,"circuit 4 suggestion");
            System.out.println("PLANNER TEST PASS");
        } catch(Throwable t) {System.out.println("PLANNER TEST FAIL"); t.printStackTrace();}

    }
    static void lineTest(Component comp,Context ctx,ItemStack iron) throws Exception {
        ItemStack renamed=Planner.rename(iron,"Assline2");
        Map<String,Object> hidden=Stacks.item(renamed);
        check(Boolean.TRUE.equals(hidden.get("nameOnly")),"plain rename");
        hidden.remove("tag");
        Object base=comp.invoke("renamedItem",ctx,hidden,"")[0];
        check(Boolean.FALSE.equals(value(base,"hasTag")) && Boolean.FALSE.equals(value(base,"named")),"remove only name");
        Object named=comp.invoke("renamedItem",ctx,Stacks.item(iron),"Assline1")[0];
        check("Assline1".equals(value(named,"customName")),"set name");
        renamed.func_77978_p().func_74768_a("other",17);
        check(Boolean.FALSE.equals(Stacks.item(renamed).get("nameOnly")),"additional NBT");
        check(Planner.rename(renamed,"").func_77978_p().func_74762_e("other")==17,"keep additional NBT");
        boolean found=false;
        for(gregtech.api.util.GTRecipe.RecipeAssemblyLine line:gregtech.api.util.GTRecipe.RecipeAssemblyLine.sAssemblylineRecipes) {
            if(line.mOutput==null || line.mInputs.length<4) continue;
            Arguments quick=(Arguments)Proxy.newProxyInstance(Check.class.getClassLoader(),new Class[]{Arguments.class},
                (o,m,v)->{if(m.getName().equals("count")) return 5;
                    if(m.getName().equals("checkBoolean")) return true;
                    return v[1];});
            Object[] entries=(Object[])Recipes.lookup(AEApi.instance().storage().createItemStack(line.mOutput),quick).get("entries");
            for(Object e:entries) if(Boolean.TRUE.equals(value(e,"assembly"))) {
                Object[] cells=(Object[])value(e,"inputs");
                int slot=0;
                for(Object cell:cells) if("item".equals(value(cell,"type"))) {
                    int next=((Number)value(cell,"slot")).intValue();
                    check(next>slot,"line bus order");slot=next;
                }
                check(slot>0 && ((Object[])value(e,"outputs")).length==1,"consumed slots and yield");
                found=true;break;
            }
            if(found) break;
        }
        check(found,"real Assembly Line registry");
    }
    static void tableTest(Component comp,Context ctx,ItemStack iron,ItemStack gold) throws Exception {
        TableRecipes.build();
        Arguments defaults=(Arguments)Proxy.newProxyInstance(Check.class.getClassLoader(),new Class[]{Arguments.class},(o,m,v)->m.getName().equals("count")?0:v[1]);
        int checked=0;
        for(Object o:net.minecraft.item.crafting.CraftingManager.func_77594_a().func_77592_b()) {
            if(!(o instanceof net.minecraftforge.oredict.ShapedOreRecipe)) continue;
            ItemStack target=((net.minecraft.item.crafting.IRecipe)o).func_77571_b();
            if(target==null || target.func_77973_b()==null) continue;
            IAEItemStack key=AEApi.instance().storage().createItemStack(target);
            Object[] entries=(Object[])TableRecipes.lookup(key,defaults,false).get("entries");
            if(entries.length>0 && ++checked==100) break;
        }
        check(checked==100,"actual pack recipes");
        System.out.println("PLANNER TEST 100 table queries passed");
        TableRecipes.clear();
        ItemStack out=gold.func_77946_l();out.field_77994_a=3;
        check(TableRecipes.register(new net.minecraft.item.crafting.ShapedRecipes(2,2,
            new ItemStack[]{iron,null,null,iron},out)),"shaped");
        check(TableRecipes.register(new net.minecraft.item.crafting.ShapelessRecipes(out,Arrays.asList(iron,gold))),"shapeless");
        net.minecraftforge.oredict.ShapedOreRecipe ore=new net.minecraftforge.oredict.ShapedOreRecipe(out,"X",'X',iron);
        ore.getInput()[0]=Arrays.asList(iron,gold);
        check(TableRecipes.register(ore),"forge shaped");
        check(TableRecipes.register(new net.minecraftforge.oredict.ShapelessOreRecipe(out,iron,gold)),"forge shapeless");
        IAEItemStack key=AEApi.instance().storage().createItemStack(out);
        Object[] entries=(Object[])TableRecipes.lookup(key,defaults,false).get("entries");
        check(entries.length==4,"recipe count");
        Object[] inputs=(Object[])value(entries[0],"inputs");
        check(inputs.length==2 && value(inputs[1],"slot").equals(5) && value(inputs[0],"size").equals(1),"empty cells");
        check(value(((Object[])value(entries[0],"outputs"))[0],"size").equals(3),"output size");
        check(value(entries[1],"shaped").equals(false) && value(entries[3],"shaped").equals(false),"shapeless layouts");
        Map target=Stacks.item(out);
        Object first=comp.invoke("getTableRecipes",ctx,target,0.0,2.0)[0];
        check(value(first,"done").equals(false) && ((Number)value(first,"next")).intValue()==2,"table page");
        Object second=comp.invoke("getTableRecipes",ctx,target,2.0,2.0)[0];
        check(value(second,"done").equals(true),"last table page");
        Object options=comp.invoke("getTableChoices",ctx,target,3.0,1.0,0.0,1.0)[0];
        check(value(options,"done").equals(false),"ore page");
        check(value(comp.invoke("getTableChoices",ctx,target,3.0,1.0,1.0,1.0)[0],"done").equals(true),"ore last page");
        ItemStack tagged=out.func_77946_l().func_151001_c("different");
        check(((Object[])TableRecipes.lookup(AEApi.instance().storage().createItemStack(tagged),defaults,false).get("entries")).length==0,"NBT mismatch");
        ItemStack[] grid=new ItemStack[81];grid[0]=iron;grid[80]=gold;
        check(TableRecipes.register(new fox.spiteful.avaritia.crafting.ExtremeShapedRecipe(9,9,grid,out),true),"extreme shaped");
        check(TableRecipes.register(new fox.spiteful.avaritia.crafting.ExtremeShapelessRecipe(out,Arrays.asList(iron,gold)),true),"extreme shapeless");
        check(TableRecipes.register(new fox.spiteful.avaritia.crafting.ExtremeShapedOreRecipe(out,"XY",'X',iron,'Y',gold),true),"extreme ore");
        check(((Object[])TableRecipes.lookup(key,defaults,false).get("entries")).length==4,"legacy lookup");
        Arguments dire=(Arguments)Proxy.newProxyInstance(Check.class.getClassLoader(),new Class[]{Arguments.class},
            (o,m,v)->{if(m.getName().equals("count")) return 4;
                if(m.getName().equals("checkBoolean")) return true;
                return v[1];});
        entries=(Object[])TableRecipes.lookup(key,dire,false).get("entries");
        check(entries.length==7 && Boolean.TRUE.equals(value(entries[4],"dire")),"dire lookup");
        check(Boolean.FALSE.equals(value(entries[4],"crafting")) && Boolean.FALSE.equals(value(entries[5],"shaped")),"dire type");
        check(value(((Object[])value(entries[4],"inputs"))[1],"slot").equals(81),"bottom right dire slot");
        System.out.println("PLANNER TEST layouts, ore choices, NBT and paging passed");
    }
}
