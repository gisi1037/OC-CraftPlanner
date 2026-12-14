package planner;
import java.util.*;
public final class GuardTest {
    public static void main(String[] a) {
        CycleGuard<Integer> guard=new CycleGuard<>(x->x>0 && x<=5000 ?
            Collections.singletonList(x-1): Collections.emptyList());
        if(guard.accept(Collections.singleton(0),Collections.singletonList(5000))) throw new AssertionError("deep loop");
        if(!guard.accept(Collections.singleton(0),Collections.singletonList(-1))) throw new AssertionError("valid edge");
        if(guard.accept(Collections.singleton(-1),Collections.singletonList(4000))) throw new AssertionError("mixed loop");
        if(guard.accept(Collections.singleton(17),Collections.singletonList(17))) throw new AssertionError("self loop");
        System.out.println("5000 deep graph, draft + network cycle, self-loop and valid path passed");
    }
}
