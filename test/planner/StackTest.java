package planner;

import appeng.api.storage.data.IAEStack;
import appeng.api.storage.data.IAEStackType;
import java.lang.reflect.Proxy;
import java.util.Map;

/** Exercise the real conversion without starting Minecraft or initializing AEApi. */
public final class StackTest {
    public static void main(String[] args) {
        ClassLoader loader=StackTest.class.getClassLoader();
        IAEStackType<?> type=(IAEStackType<?>)Proxy.newProxyInstance(loader,new Class[]{IAEStackType.class},
            (p,m,a)->{
                if(m.getName().equals("getId")) return "essentia";
                throw new AssertionError(m);
            });
        IAEStack<?> aspect=(IAEStack<?>)Proxy.newProxyInstance(loader,new Class[]{IAEStack.class},
            (p,m,a)->{
                switch(m.getName()) {
                case "getStackType": return type;
                case "getUnlocalizedName": return "ignis";
                case "getStackSize": return 9007199254740993L;
                default: throw new AssertionError(m);
                }
            });
        Map<String,Object> row=Stacks.detail(aspect);
        if(!"unsupported".equals(row.get("type")) || !"".equals(row.get("name"))
                || !"essentia ignis".equals(row.get("label"))
                || !"9007199254740993".equals(row.get("exactSize"))) throw new AssertionError(row);
        Object[] slots=Stacks.list(new IAEStack<?>[]{null,aspect});
        if(slots.length!=1 || !Integer.valueOf(2).equals(((Map<?,?>)slots[0]).get("slot")))
            throw new AssertionError("lost slot");
        System.out.println("Non-item AE2 stack, aspect tag, exact quantity and pattern slot passed");
    }
}
