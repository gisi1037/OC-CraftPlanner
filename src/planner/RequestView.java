package planner;

import appeng.api.networking.IGrid;
import appeng.api.networking.crafting.*;
import appeng.api.storage.data.IAEStack;
import com.google.common.collect.*;
import java.lang.reflect.*;
import java.util.*;
import net.minecraft.item.ItemStack;

/** A view of the pattern snapshot for a single simulation. No live index is edited. */
final class RequestView {
    static boolean same(ItemStack left,ItemStack right) {
        if(left==null || right==null) return false;
        if(ItemStack.func_77989_b(left,right)) return true;
        if(!left.func_77969_a(right)) return false;
        return ItemStack.func_77989_b(normalized(left),normalized(right));
    }
    private static ItemStack normalized(ItemStack item) {
        ItemStack copy=item.func_77946_l();
        if(copy.func_77978_p()!=null) {
            copy.func_77978_p().func_82580_o("author");
            copy.func_77978_p().func_82580_o("encodedAt");
        }
        return copy;
    }
    private static Object forward(Object base,Method method,Object[] args) throws Throwable {
        try { return method.invoke(base,args); }
        catch(InvocationTargetException e) {throw e.getCause();}
    }
    static IGrid filtered(IGrid grid,ICraftingGrid service,ICraftingPatternDetails marker,IAEStack<?> target,boolean local) {
        ImmutableMap<IAEStack<?>,ImmutableList<ICraftingPatternDetails>> source=service.getCraftingMultiPatterns();
        if(!local) {
            if(!source.containsKey(target)) throw new IllegalArgumentException("No main-network pattern for this exact proxy output. Check mode and NBT.");
            return grid;
        }
        // Only the requested output gets a temporary source. All its dependencies
        // still resolve against the real grid's normal recipe snapshot.
        ImmutableMap.Builder<IAEStack<?>,ImmutableList<ICraftingPatternDetails>> result=ImmutableMap.builder();
        for(Map.Entry<IAEStack<?>,ImmutableList<ICraftingPatternDetails>> e:source.entrySet())
            if(!e.getKey().equals(target)) result.put(e);
        result.put(target,ImmutableList.of(marker));
        ImmutableMap<IAEStack<?>,ImmutableList<ICraftingPatternDetails>> patterns=result.build();
        ClassLoader loader=RequestView.class.getClassLoader();
        ICraftingGrid view=(ICraftingGrid)Proxy.newProxyInstance(loader,new Class<?>[]{ICraftingGrid.class},
            (p,m,args)->m.getName().equals("getCraftingMultiPatterns")?patterns:forward(service,m,args));
        return (IGrid)Proxy.newProxyInstance(loader,new Class<?>[]{IGrid.class},
            (p,m,args)->m.getName().equals("getCache") && args[0]==ICraftingGrid.class?view:forward(grid,m,args));
    }
}
