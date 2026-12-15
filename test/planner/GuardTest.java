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
        // Every OC call can see a brand new registry, including reordered alternatives.
        // Only an edge reachable from the proposed drafts should require a replay.
        Map<Integer,List<Integer>> installed=new HashMap<>();
        installed.put(0,Arrays.asList(-1,-2));
        CycleGuard<Integer> busy=new CycleGuard<>(k->installed.getOrDefault(k,Collections.emptyList()));
        for(int i=1;i<=512;i++) {
            if(!busy.accept(Collections.singleton(i),Collections.singletonList(0)))
                throw new AssertionError("draft "+i);
            Map<Integer,List<Integer>> next=new HashMap<>();
            next.put(0,i%2==0 ? Arrays.asList(-2,-1,-1) : Arrays.asList(-1,-2));
            next.put(10000+i,Collections.singletonList(i));
            if(!busy.refresh(k->next.getOrDefault(k,Collections.emptyList())))
                throw new AssertionError("unrelated refresh "+i);
        }
        if(busy.accept(Collections.singleton(-1),Collections.singletonList(512)))
            throw new AssertionError("lost accepted draft");
        if(busy.refresh(k->k==-2?Collections.singletonList(1):installed.getOrDefault(k,Collections.emptyList())))
            throw new AssertionError("new path to proposed output went undetected");
        CycleGuard<Integer> replay=new CycleGuard<>(k->k==-2?Collections.singletonList(1):
            installed.getOrDefault(k,Collections.emptyList()));
        if(replay.accept(Collections.singleton(1),Collections.singletonList(0)))
            throw new AssertionError("new cycle allowed on replay");
        CycleGuard<Integer> fresh=new CycleGuard<>(k->Collections.emptyList());
        if(!fresh.refresh(k->k==50?Collections.singletonList(51):Collections.emptyList()) ||
           fresh.accept(Collections.singleton(51),Collections.singletonList(50)))
            throw new AssertionError("new lookups used stale registry");
        System.out.println("512 refreshes, reordered inputs, retained drafts, new dependencies and changed cycle passed");
        System.out.println("5000 deep graph, draft + network cycle, self-loop and valid path passed");
    }
}
