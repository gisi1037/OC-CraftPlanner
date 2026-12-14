package planner;

import java.util.*;
import java.util.function.Function;

/** Each accepted recipe adds edges from all outputs to all inputs.
 * A new cycle requires a path back to one of those outputs. */
final class CycleGuard<K> {
    private final Map<K,List<K>> drafts=new HashMap<>();
    private final Function<K,List<K>> existing;
    CycleGuard(Function<K,List<K>> existing) { this.existing=existing; }

    boolean accept(Set<K> outputs,List<K> inputs) {
        Set<K> seen=new HashSet<>();
        Deque<K> queue=new ArrayDeque<>(inputs);
        while(!queue.isEmpty()) {
            K k=queue.removeFirst();
            if(outputs.contains(k)) return false;
            if(!seen.add(k)) continue;
            if(seen.size()>100000) throw new IllegalStateException("dependency safety limit");
            List<K> proposed=drafts.get(k);
            if(proposed!=null) queue.addAll(proposed);
            queue.addAll(existing.apply(k));
        }
        if(drafts.size()+outputs.size()>16384) throw new IllegalStateException("draft limit");
        for(K out:outputs) drafts.computeIfAbsent(out,k->new ArrayList<>()).addAll(inputs);
        return true;
    }
}
