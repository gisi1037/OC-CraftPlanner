package planner;

import appeng.api.AEApi;
import appeng.api.storage.data.*;
import java.util.*;
import java.io.IOException;
import li.cil.oc.api.machine.Arguments;
import net.minecraft.item.Item;
import net.minecraft.item.ItemStack;
import net.minecraft.nbt.CompressedStreamTools;
import net.minecraft.nbt.NBTTagCompound;
import net.minecraftforge.fluids.*;

final class Stacks {
    static Map<String,Object> map(Object... kv) {
        Map<String,Object> m=new LinkedHashMap<>();
        for(int i=0;i<kv.length;i+=2) m.put((String)kv[i],kv[i+1]);
        return m;
    }
    static int limit(Arguments a,int index) {
        int n=a.optInteger(index,8);
        if(n<1 || n>64) throw new IllegalArgumentException("limit must be 1..64");
        return n;
    }
    static int offset(Arguments a,int index,int size) {
        int n=a.optInteger(index,0);
        if(n<0 || n>size) throw new IllegalArgumentException("invalid offset");
        return n;
    }
    static IAEStack<?> target(Arguments a) {
        return target(a,0);
    }
    static IAEStack<?> target(Arguments a,int position) {
        Map<?,?> t=a.checkTable(position);
        if("unsupported".equals(t.get("type"))) throw new IllegalArgumentException("Only items and fluids can be encoded");
        Object name=t.get("name");
        if(!(name instanceof String)) throw new IllegalArgumentException("need registry name");
        boolean fluid="fluid".equals(t.get("type")) || t.containsKey("amount");
        boolean nameOnly=!fluid && t.get("tag")==null && Boolean.TRUE.equals(t.get("nameOnly"))
            && t.get("customName") instanceof String;
        if(Boolean.TRUE.equals(t.get("hasTag")) && t.get("tag")==null && !nameOnly)
            throw new IllegalArgumentException("missing NBT data");
        if(fluid) {
            FluidStack f=FluidRegistry.getFluidStack((String)name,1);
            if(f==null) throw new IllegalArgumentException("unknown fluid");
            if(t.containsKey("tag")) throw new IllegalArgumentException("tagged fluid lookup unsupported");
            return AEApi.instance().storage().createFluidStack(f);
        }
        ItemStack s=a.checkItemStack(position);
        if(s==null || s.func_77973_b()==null || !name.equals(Item.field_150901_e.func_148750_c(s.func_77973_b())))
            throw new IllegalArgumentException("unknown item");
        if(t.containsKey("tag") && s.func_77978_p()==null) throw new IllegalArgumentException("invalid NBT");
        if(nameOnly) {
            String display=(String)t.get("customName");
            if(display.isEmpty() || display.length()>256 || display.chars().anyMatch(Character::isISOControl))
                throw new IllegalArgumentException("invalid custom name");
            s=Planner.rename(s,display);
        }
        s.field_77994_a=1;
        return AEApi.instance().storage().createItemStack(s);
    }
    static Map<String,Object> detail(IAEStack<?> x) {
        Map<String,Object> r;
        if(x instanceof IAEItemStack) r=item(((IAEItemStack)x).getItemStack());
        else if(x instanceof IAEFluidStack) r=fluid(((IAEFluidStack)x).getFluidStack());
        else {
            // AE2 also carries custom channels. Thaumic Energistics returns
            // "essentia" and the aspect tag. Never supply a fake registry ID.
            String label=x.getClass().getSimpleName();
            try {
                label=x.getStackType().getId()+" "+x.getUnlocalizedName();
            } catch(RuntimeException ignored) { /* A third-party label is optional. */ }
            r=map("type","unsupported","name","","label",label);
        }
        r.put("size",x.getStackSize());
        r.put("exactSize",Long.toString(x.getStackSize()));
        return r;
    }
    private static final java.util.regex.Pattern FORM=java.util.regex.Pattern.compile(
        "(ingotHot|ingot|dustTiny|dustSmall|dustImpure|dustPure|dustRefined|dust|plateDouble|plateTriple|plateQuadruple|plateQuintuple|plateDense|plate|stickLong|stick|wireFine|wireGt[0-9]+|block|nugget|ore|rawOre|crushed|crystal|gem|gearGtSmall|gearGt|rotor|bolt|screw|ring|foil|springSmall|spring|pipeTiny|pipeSmall|pipeMedium|pipeLarge|pipeHuge)([A-Z0-9].*)");
    static Map<String,Object> item(ItemStack s) {
        String label;
        try {label=s.func_82833_r();} catch(RuntimeException e){label="";}
        String form="",material="";
        for(int id:net.minecraftforge.oredict.OreDictionary.getOreIDs(s)) {
            String ore=net.minecraftforge.oredict.OreDictionary.getOreName(id);
            java.util.regex.Matcher match=FORM.matcher(ore);
            if(match.matches()) {form=match.group(1);material=match.group(2);break;}
        }
        Map<String,Object> row=tag(map("type","item","label",label,"form",form,"material",material,"hotIngot","ingotHot".equals(form),"named",s.func_82837_s(),"name",Item.field_150901_e.func_148750_c(s.func_77973_b()),
            "damage",s.func_77960_j(),"size",s.field_77994_a),s.func_77978_p());
        if(s.func_82837_s()) {
            row.put("customName",s.func_77978_p().func_74775_l("display").func_74779_i("Name"));
            // A display name alone is losslessly reconstructible without exposing raw NBT.
            row.put("nameOnly",Planner.rename(s,"").func_77978_p()==null);
        }
        return row;
    }
    static Map<String,Object> fluid(FluidStack s) {
        return tag(map("type","fluid","name",s.getFluid().getName(),"size",s.amount),s.tag);
    }
    private static Map<String,Object> tag(Map<String,Object> r,NBTTagCompound t) {
        r.put("hasTag",t!=null);
        if(t!=null && li.cil.oc.Settings.get().allowItemStackNBTTags()) {
            try { r.put("tag",CompressedStreamTools.func_74798_a(t)); }
            catch(IOException e) {throw new IllegalStateException("NBT compression failed",e);}
        }
        return r;
    }
    static Object[] list(IAEStack<?>[] stacks) {
        List<Object> r=new ArrayList<>();
        for(int i=0;i<stacks.length;i++) if(stacks[i]!=null) {
            Map<String,Object> row=detail(stacks[i]); row.put("slot",i+1); r.add(row);
        }
        return r.toArray();
    }
}
