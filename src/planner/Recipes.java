package planner;

import java.util.*;
import appeng.api.storage.data.*;
import gregtech.api.recipe.RecipeMap;
import gregtech.api.recipe.RecipeMaps;
import gregtech.api.util.GTRecipe;
import li.cil.oc.api.machine.Arguments;
import net.minecraft.item.ItemStack;
import net.minecraftforge.fluids.FluidStack;
import static planner.Stacks.*;

// Build once after pack scripts run. Keep references, not copies of recipe NBT.
final class Recipes {
    private static final Map<Object,List<Recipes>> index=new HashMap<>();
    private final GTRecipe recipe;
    private ItemStack furnaceInput,furnaceOutput;
    private final String machine;
    private Recipes(String machine,GTRecipe recipe) {this.machine=machine;this.recipe=recipe;}
    static void clear() {index.clear();}
    static void build() {
        clear();
        // Furnace recipes are normally resolved dynamically, outside getAllRecipes().
        for(Object raw:net.minecraft.item.crafting.FurnaceRecipes.func_77602_a().func_77599_b().entrySet()) {
            Map.Entry<?,?> e=(Map.Entry<?,?>)raw;
            if(!(e.getKey() instanceof ItemStack) || !(e.getValue() instanceof ItemStack)) continue;
            Recipes ref=new Recipes("gt.recipe.furnace",null);
            ref.furnaceInput=(ItemStack)e.getKey();ref.furnaceOutput=(ItemStack)e.getValue();
            if(ref.furnaceOutput.func_77973_b()!=null) ref.add(itemKey(ref.furnaceOutput));
        }
        for(RecipeMap<?> m:new TreeMap<>(RecipeMap.ALL_RECIPE_MAPS).values()) {
            for(GTRecipe r:m.getAllRecipes()) {
                if(!r.mEnabled || r.mFakeRecipe || r.mHidden) continue;
                Recipes ref=new Recipes(m.unlocalizedName,r);
                for(ItemStack s:r.mOutputs) if(s!=null) ref.add(itemKey(s));
                for(FluidStack s:r.mFluidOutputs) if(s!=null) ref.add(s.getFluid());
            }
        }
    }
    static long itemKey(ItemStack s) {
        return ((long)net.minecraft.item.Item.func_150891_b(s.func_77973_b())<<32) | (s.func_77960_j() & 0xffffffffL);
    }
    private void add(Object key) {
        List<Recipes> rows=index.computeIfAbsent(key,k->new ArrayList<>());
        if(rows.isEmpty() || rows.get(rows.size()-1)!=this) rows.add(this);
    }
    private boolean matches(IAEStack<?> key) {
        if(key instanceof IAEItemStack) {
            ItemStack target=((IAEItemStack)key).getItemStack();
            if(furnaceOutput!=null) return furnaceOutput.func_77969_a(target) && ItemStack.func_77970_a(furnaceOutput,target);
            for(ItemStack s:recipe.mOutputs) if(s!=null && s.func_77969_a(target)
                && ItemStack.func_77970_a(s,target)) return true;
        } else {
            FluidStack target=((IAEFluidStack)key).getFluidStack();
            for(FluidStack s:recipe.mFluidOutputs) if(s!=null && s.isFluidEqual(target)) return true;
        }
        return false;
    }
    // Skip bulk recycling and secondary outputs before serializing them into OC.
    private boolean production(IAEStack<?> key) {
        if(furnaceInput!=null) return !raw(furnaceInput);
        if(key instanceof IAEItemStack) {
            if(recipe.mOutputs.length==0 || recipe.mOutputs[0]==null) return false;
            ItemStack target=((IAEItemStack)key).getItemStack(),primary=recipe.mOutputs[0];
            if(!primary.func_77969_a(target) || !ItemStack.func_77970_a(primary,target)) return false;
        } else {
            if(recipe.mFluidOutputs.length==0 || recipe.mFluidOutputs[0]==null ||
                !recipe.mFluidOutputs[0].isFluidEqual(((IAEFluidStack)key).getFluidStack())) return false;
            if(machine.equals("gt.recipe.fluidextractor")) {
                for(ItemStack s:recipe.mInputs) if(s!=null && hasOre(s,"ingot")) return true;
                return false;
            }
        }
        for(ItemStack s:recipe.mInputs) if(s!=null && raw(s)) return false;
        return true;
    }
    private static boolean hasOre(ItemStack s,String prefix) {
        for(int id:net.minecraftforge.oredict.OreDictionary.getOreIDs(s)) {
            String ore=net.minecraftforge.oredict.OreDictionary.getOreName(id);
            if(ore.startsWith(prefix) && ore.length()>prefix.length() && Character.isUpperCase(ore.charAt(prefix.length()))) return true;
        }
        return false;
    }
    private static boolean raw(ItemStack s) {
        return hasOre(s,"ore") || hasOre(s,"rawOre") || hasOre(s,"crushed");
    }
    static Map<String,Object> lookup(IAEStack<?> key,Arguments a) {
        Object id=key instanceof IAEItemStack ? (Object)itemKey(((IAEItemStack)key).getItemStack())
            : ((IAEFluidStack)key).getFluid();
        List<Recipes> rows=index.getOrDefault(id,Collections.emptyList());
        int i=offset(a,1,rows.size()),n=limit(a,2);
        boolean quick=a.count()>3 && a.checkBoolean(3);
        int stop=quick?Math.min(i+1024,rows.size()):rows.size();
        List<Object> page=new ArrayList<>();
        while(i<stop && page.size()<n) {
            Recipes ref=rows.get(i++);
            if(ref.matches(key) && (!quick || ref.production(key))) page.add(ref.describe());
        }
        return map("next",i,"done",i==rows.size(),"entries",page.toArray());
    }
    Map<String,Object> describe() {
        if(furnaceInput!=null) {
            Map<String,Object> input=item(furnaceInput);
            input.put("size",1);
            return map("machine",machine,"suggestedLabel","Furnace","inputs",new Object[]{input},
                "outputs",new Object[]{item(furnaceOutput)},"ticks",200);
        }
        GTRecipe r=recipe;
        return map("machine",machine,"chemicalPlant",machine.equals(RecipeMaps.chemicalPlantRecipes.unlocalizedName),"suggestedLabel",label(),"inputs",parts(true),"outputs",parts(false),
            "ticks",r.mDuration,"eut",r.mEUt,"specialValue",r.mSpecialValue,
            "specialSlot",r.mSpecialItems!=null,"alternateFluids",r.mAltFluidInputs!=null,
            "alternateItems",r instanceof GTRecipe.GTRecipe_WithAlt);
    }
    private String label() {
        String base=machine.substring(machine.lastIndexOf('.')+1).replace('_',' ');
        if(machine.equals(RecipeMaps.assemblerRecipes.unlocalizedName)) base="Assembler";
        else if(machine.equals(RecipeMaps.blastFurnaceRecipes.unlocalizedName)) base="EBF";
        else if(machine.equals(RecipeMaps.fluidSolidifierRecipes.unlocalizedName)) base="Fluid Solidifier";
        if(!base.isEmpty()) base=Character.toUpperCase(base.charAt(0))+base.substring(1);
        StringBuilder label=new StringBuilder(base);
        for(ItemStack s:recipe.mInputs) if(s!=null && s.field_77994_a==0) {
            if("gregtech:gt.integrated_circuit".equals(net.minecraft.item.Item.field_150901_e.func_148750_c(s.func_77973_b())))
                label.append(" Circuit ").append(s.func_77960_j());
            else label.append(" ").append(s.func_82833_r());
        }
        for(FluidStack s:recipe.mFluidInputs) if(s!=null && s.amount==0) label.append(" ").append(s.getFluid().getName());
        return label.length()>80 ? label.substring(0,77)+"..." : label.toString();
    }
    private Object[] parts(boolean input) {
        GTRecipe r=recipe;
        ItemStack[] items=input?r.mInputs:r.mOutputs;
        FluidStack[] fluids=input?r.mFluidInputs:r.mFluidOutputs;
        List<Object> rows=new ArrayList<>();
        for(int i=0;i<items.length;i++) if(items[i]!=null) {
            Map<String,Object> row=item(items[i]);
            row.put("slot",i+1);
            row.put("chance",input?r.getInputChance(i):r.getOutputChance(i));
            row.put("reusable",input && items[i].field_77994_a==0);
            rows.add(row);
        }
        for(int i=0;i<fluids.length;i++) if(fluids[i]!=null) {
            Map<String,Object> row=fluid(fluids[i]);
            row.put("slot",i+1);
            row.put("chance",input?r.getFluidInputChance(i):r.getFluidOutputChance(i));
            row.put("reusable",input && fluids[i].amount==0);
            rows.add(row);
        }
        return rows.toArray();
    }
}
