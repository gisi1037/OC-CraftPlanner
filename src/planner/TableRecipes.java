package planner;

import appeng.api.storage.data.IAEItemStack;
import appeng.api.storage.data.IAEStack;
import java.lang.reflect.Field;
import fox.spiteful.avaritia.crafting.*;
import java.util.*;
import li.cil.oc.api.machine.Arguments;
import net.minecraft.item.ItemStack;
import net.minecraft.item.crafting.*;
import net.minecraftforge.oredict.*;
import static planner.Stacks.*;

/** Server crafting manager, separate from GT's machine maps. */
final class TableRecipes {
    private static final Map<Long,List<TableRecipes>> index=new HashMap<>();
    private final ItemStack output;
    private final Object[] cells;
    private final int width,height;
    private final boolean mirrored,custom,dire;
    private final String handler;

    static void clear() { index.clear(); }
    static void build() {
        clear();
        int count=0,unsupported=0;
        for(Object entry:CraftingManager.func_77594_a().func_77592_b()) {
            if(!(entry instanceof IRecipe)) continue;
            try {
                if(register((IRecipe)entry)) count++; else unsupported++;
            } catch(ReflectiveOperationException | RuntimeException ex) {
                if(unsupported++<5) System.err.println("[OC Craft Planner] Skipping "+entry.getClass()+": "+ex);
            }
        }
        int extreme=0;
        for(IRecipe entry:ExtremeCraftingManager.getInstance().getRecipeList()) {
            try {
                if(register(entry,true)) extreme++; else unsupported++;
            } catch(ReflectiveOperationException | RuntimeException ex) {
                if(unsupported++<5) System.err.println("[OC Craft Planner] Skipping "+entry.getClass()+": "+ex);
            }
        }
        System.out.println("[OC Craft Planner] Indexed "+extreme+" Dire Crafting recipes.");
        System.out.println("[OC Craft Planner] Indexed "+count+" table recipes for "+index.size()
            +" item/damage keys. Skipped "+unsupported+" special or unsupported recipes.");
    }
    static boolean register(IRecipe r) throws ReflectiveOperationException {
        return register(r,false);
    }
    static boolean register(IRecipe r,boolean dire) throws ReflectiveOperationException {
        if(!(dire && (r instanceof ExtremeShapedRecipe || r instanceof ExtremeShapedOreRecipe
            || r instanceof ExtremeShapelessRecipe) || r instanceof ShapedRecipes || r instanceof ShapelessRecipes
            || r instanceof ShapedOreRecipe || r instanceof ShapelessOreRecipe)) return false;
        ItemStack out=r.func_77571_b();
        if(out==null || out.func_77973_b()==null || out.field_77994_a<=0) return false;
        TableRecipes row=new TableRecipes(r,out,dire);
        int grid=dire?9:3;
        if(row.cells==null || row.cells.length==0 || row.cells.length>grid*grid) return false;
        if(row.width!=0 && (row.width<1 || row.width>grid || row.height<1 || row.height>grid
            || row.width*row.height!=row.cells.length)) return false;
        boolean occupied=false;
        for(Object cell:row.cells) if(cell!=null) {
            if(!(cell instanceof ItemStack || cell instanceof List)) return false;
            occupied=true;
        }
        if(!occupied) return false;
        index.computeIfAbsent(Recipes.itemKey(out),k->new ArrayList<>()).add(row);
        return true;
    }

    // The four standard recipe implementations expose different subsets of their layout.
    private static Object read(Class<?> base,Object instance,String... names) throws ReflectiveOperationException {
        for(String name:names) {
            try {
                Field f=base.getDeclaredField(name);
                f.setAccessible(true);
                return f.get(instance);
            } catch(NoSuchFieldException ignored) { }
        }
        throw new NoSuchFieldException(base.getName()+"."+names[0]);
    }
    private TableRecipes(IRecipe r,ItemStack out,boolean dire) throws ReflectiveOperationException {
        this.dire=dire;
        output=out;
        handler=r.getClass().getName();
        custom=r.getClass()!=ShapedRecipes.class && r.getClass()!=ShapelessRecipes.class
            && r.getClass()!=ShapedOreRecipe.class && r.getClass()!=ShapelessOreRecipe.class;
        if(r instanceof ExtremeShapedOreRecipe) {
            ExtremeShapedOreRecipe ore=(ExtremeShapedOreRecipe)r;
            cells=ore.getInput(); width=ore.width; height=ore.height;
            mirrored=(Boolean)read(ExtremeShapedOreRecipe.class,r,"mirrored");
        } else if(r instanceof ExtremeShapedRecipe) {
            ExtremeShapedRecipe shape=(ExtremeShapedRecipe)r;
            cells=shape.recipeItems; width=shape.recipeWidth; height=shape.recipeHeight;
            mirrored=true;
        } else if(r instanceof ExtremeShapelessRecipe) {
            cells=((ExtremeShapelessRecipe)r).recipeItems.toArray();
            width=height=0; mirrored=false;
        } else if(r instanceof ShapedOreRecipe) {
            cells=((ShapedOreRecipe)r).getInput();
            width=(Integer)read(ShapedOreRecipe.class,r,"width");
            height=(Integer)read(ShapedOreRecipe.class,r,"height");
            mirrored=(Boolean)read(ShapedOreRecipe.class,r,"mirrored");
        } else if(r instanceof ShapedRecipes) {
            cells=(ItemStack[])read(ShapedRecipes.class,r,"field_77574_d","recipeItems");
            width=(Integer)read(ShapedRecipes.class,r,"field_77576_b","recipeWidth");
            height=(Integer)read(ShapedRecipes.class,r,"field_77577_c","recipeHeight");
            mirrored=true;
        } else {
            List<?> list=r instanceof ShapelessOreRecipe ? ((ShapelessOreRecipe)r).getInput()
                :(List<?>)read(ShapelessRecipes.class,r,"field_77579_b","recipeItems");
            cells=list.toArray();
            width=height=0;
            mirrored=false;
        }
    }
    private int slot(int i) { return 1+(width==0?i:i/width*(dire?9:3)+i%width); }
    private List<?> choices(int i) {
        return cells[i] instanceof List ? (List<?>)cells[i] : Collections.singletonList(cells[i]);
    }
    private static Map<String,Object> ingredient(ItemStack s) {
        Map<String,Object> stack=item(s);
        // One unit per occupied square, even for ore dictionary representatives.
        stack.put("size",1);
        stack.put("wildcard",s.func_77960_j()==OreDictionary.WILDCARD_VALUE);
        stack.put("hasContainer",s.func_77973_b().hasContainerItem(s));
        return stack;
    }
    private static boolean usable(Object s) {
        return s instanceof ItemStack && ((ItemStack)s).func_77973_b()!=null;
    }
    private static void toolInfo(Map<String,Object> info,List<?> variants) {
        String tool=null;
        for(Object variant:variants) if(usable(variant)) {
            ItemStack s=(ItemStack)variant;
            for(int id:OreDictionary.getOreIDs(s)) {
                String ore=OreDictionary.getOreName(id);
                if(ore.startsWith("craftingTool")) {tool=ore;break;}
            }
            if(tool!=null || !s.func_77973_b().hasContainerItem(s)) break;
        }
        if(tool==null) return;
        info.put("tool",tool);
        for(ggfab.items.SingleUseTool t:ggfab.items.SingleUseTool.values()) {
            if(!tool.equals(t.toolDictName.name()) || !t.tool.hasBeenSet()) continue;
            ItemStack use=t.tool.get(1L);
            for(Object v:variants) if(usable(v) && OreDictionary.itemMatches((ItemStack)v,use,false)) {
                info.put("singleUse",ingredient(use)); return;
            }
        }
    }
    private Map<String,Object> describe(int id) {
        List<Object> inputs=new ArrayList<>();
        boolean review=custom, complete=true;
        for(int i=0;i<cells.length;i++) if(cells[i]!=null) {
            List<?> variants=choices(i);
            Map<String,Object> row=null;
            for(Object s:variants) if(usable(s)) {row=ingredient((ItemStack)s);break;}
            if(row==null) {row=map("unresolved",true); complete=false;}
            if(row.containsKey("unresolved") || variants.size()>1 || Boolean.TRUE.equals(row.get("wildcard"))
                || Boolean.TRUE.equals(row.get("hasContainer")) || Boolean.TRUE.equals(row.get("hasTag"))) review=true;
            toolInfo(row,variants);
            row.put("slot",slot(i));
            row.put("choices",variants.size());
            inputs.add(row);
        }
        return map("recipe",id,"machine",dire?"dire_crafting":"crafting_table","crafting",!dire,
            "dire",dire,"suggestedLabel",dire?"Dire Crafting":"Crafting Table","shaped",width!=0,
            "width",width,"height",height,"mirrored",mirrored,"handler",handler,"complete",complete,
            "requiresReview",review,"inputs",inputs.toArray(),"outputs",new Object[]{item(output)});
    }
    private static boolean matches(TableRecipes row,ItemStack target) {
        return row.output.func_77969_a(target) && ItemStack.func_77970_a(row.output,target);
    }
    static Map<String,Object> lookup(IAEStack<?> key,Arguments a,boolean alternatives) {
        ItemStack target=key instanceof IAEItemStack?((IAEItemStack)key).getItemStack():null;
        List<TableRecipes> rows=target==null?Collections.emptyList():
            index.getOrDefault(Recipes.itemKey(target),Collections.emptyList());
        List<Object> page=new ArrayList<>();
        if(alternatives) {
            int id=a.checkInteger(1),slot=a.checkInteger(2);
            if(id<1 || id>rows.size() || !matches(rows.get(id-1),target)) throw new IllegalArgumentException("unknown recipe");
            TableRecipes row=rows.get(id-1);
            for(int i=0;i<row.cells.length;i++) if(row.slot(i)==slot && row.cells[i]!=null) {
                List<?> variants=row.choices(i);
                int n=offset(a,3,variants.size()),limit=limit(a,4);
                while(n<variants.size() && page.size()<limit) {
                    Object v=variants.get(n++);
                    if(usable(v)) page.add(ingredient((ItemStack)v));
                }
                return map("entries",page.toArray(),"next",n,"done",n==variants.size());
            }
            throw new IllegalArgumentException("empty or invalid slot");
        }
        boolean includeDire=a.count()>3 && a.checkBoolean(3);
        int n=offset(a,1,rows.size()),limit=limit(a,2);
        while(n<rows.size() && page.size()<limit) {
            TableRecipes row=rows.get(n++);
            if((!row.dire || includeDire) && matches(row,target)) page.add(row.describe(n));
        }
        return map("entries",page.toArray(),"next",n,"done",n==rows.size());
    }
}
