package planner;

import java.util.*;
import appeng.api.storage.data.*;
import gregtech.api.recipe.RecipeMap;
import gregtech.api.recipe.RecipeMaps;
import gregtech.api.util.GTRecipe;
import gregtech.api.util.GTRecipe.RecipeAssemblyLine;
import li.cil.oc.api.machine.Arguments;
import net.minecraft.item.ItemStack;
import net.minecraftforge.fluids.FluidStack;
import static planner.Stacks.*;

// Build once after pack scripts run. Keep references, not copies of recipe NBT.
final class Recipes {
    private static final Map<Object,List<Recipes>> index=new HashMap<>();
    private final GTRecipe recipe;
    private RecipeAssemblyLine line;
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
        // The NEI map is a visualization. Only the real registry preserves bus order
        // and distinguishes consumed stacks from the research item and data stick.
        for(RecipeAssemblyLine line:RecipeAssemblyLine.sAssemblylineRecipes) {
            if(line.mOutput==null || line.mOutput.func_77973_b()==null || line.mInputs==null) continue;
            Recipes ref=new Recipes("gt.recipe.assemblyline",null);
            ref.line=line;
            ref.add(itemKey(line.mOutput));
        }
        for(RecipeMap<?> m:new TreeMap<>(RecipeMap.ALL_RECIPE_MAPS).values()) {
            if(m==RecipeMaps.assemblylineVisualRecipes) continue;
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
            if(line!=null) return line.mOutput.func_77969_a(target) && ItemStack.func_77970_a(line.mOutput,target);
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
        if(line!=null) return true;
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
            // Legacy quick lookups cannot safely encode duplicate line slots.
            if(ref.line!=null && quick && (a.count()<5 || !a.checkBoolean(4))) continue;
            if(ref.matches(key) && (!quick || ref.production(key))) page.add(ref.describe());
        }
        return map("next",i,"done",i==rows.size(),"entries",page.toArray());
    }
    private ItemStack lineInput(int i) {
        ItemStack base=line.mInputs[i];
        // Use the pack's Any-tier circuit when offered as an actual alternative.
        if(line.mOreDictAlt!=null && i<line.mOreDictAlt.length && line.mOreDictAlt[i]!=null) {
            for(ItemStack alt:line.mOreDictAlt[i]) {
                if(alt==null || alt.func_77973_b()==null || alt.field_77994_a!=base.field_77994_a) continue;
                String id=net.minecraft.item.Item.field_150901_e.func_148750_c(alt.func_77973_b());
                if(id!=null && id.matches("dreamcraft:Circuit(ULV|LV|MV|HV|EV|IV|LuV|ZPM|UV|UHV|UEV|UIV|UMV|UXV|MAX)")) return alt;
            }
        }
        return base;
    }
    private Map<String,Object> describeLine() {
        List<Object> inputs=new ArrayList<>();
        for(int i=0;i<line.mInputs.length;i++) {
            if(line.mInputs[i]==null) continue;
            ItemStack s=lineInput(i);
            Map<String,Object> part=item(s);
            part.put("slot",i+1);
            part.put("reusable",s.field_77994_a==0);
            inputs.add(part);
        }
        if(line.mFluidInputs!=null) for(FluidStack f:line.mFluidInputs) if(f!=null) inputs.add(fluid(f));
        return map("machine",machine,"assembly",true,"suggestedLabel","Assembly Line",
            "inputs",inputs.toArray(),"outputs",new Object[]{item(line.mOutput)},
            "ticks",line.mDuration,"eut",line.mEUt);
    }
    Map<String,Object> describe() {
        if(line!=null) return describeLine();
        if(furnaceInput!=null) {
            Map<String,Object> input=item(furnaceInput);
            input.put("size",1);
            return map("machine",machine,"suggestedLabel","Furnace","inputs",new Object[]{input},
                "outputs",new Object[]{item(furnaceOutput)},"ticks",200);
        }
        GTRecipe r=recipe;
        return map("machine",machine,"chemicalPlant",machine.equals(RecipeMaps.chemicalPlantRecipes.unlocalizedName),"machineName",machineName(),"suggestedLabel",label(),"inputs",parts(true),"outputs",parts(false),
            "ticks",r.mDuration,"eut",r.mEUt,"specialValue",r.mSpecialValue,
            "specialSlot",r.mSpecialItems!=null,"alternateFluids",r.mAltFluidInputs!=null,
            "alternateItems",r instanceof GTRecipe.GTRecipe_WithAlt);
    }
    private String machineName() {
        String base=machine.substring(machine.lastIndexOf('.')+1).replace('_',' ');
        if(machine.equals(RecipeMaps.assemblerRecipes.unlocalizedName)) base="Assembler";
        else if(machine.equals(RecipeMaps.blastFurnaceRecipes.unlocalizedName)) base="EBF";
        else if(machine.equals(RecipeMaps.fluidSolidifierRecipes.unlocalizedName)) base="Fluid Solidifier";
        if(!base.isEmpty()) base=Character.toUpperCase(base.charAt(0))+base.substring(1);
        return base;
    }
    private String label() {
        StringBuilder label=new StringBuilder(machineName());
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
