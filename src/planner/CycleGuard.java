package planner;

import java.util.*;
import java.util.function.Function;

/** Each accepted recipe adds edges from all outputs to all inputs.
 * A new cycle requires a path back to one of those outputs. */
final class CycleGuard<K> {
    private final Map<K,List<K>> drafts=new HashMap<>();
    private Function<K,List<K>> existing;
    private final Map<K,List<K>> observed=new HashMap<>();
    CycleGuard(Function<K,List<K>> existing) { this.existing=existing; }

    // An accepted draft has visited every key reachable from its inputs,
    // including leaves with no recipe. A new path back must change the
    // outgoing edges of at least one visited key. Unrelated index rebuilds
    // and changes to order or duplicate providers cannot introduce a loop.
    boolean refresh(Function<K,List<K>> next) {
        for(Map.Entry<K,List<K>> entry:observed.entrySet()) {
            List<K> before=entry.getValue(),after=next.apply(entry.getKey());
            if(before.equals(after)) continue;
            if(!new HashSet<>(before).equals(new HashSet<>(after))) return false;
        }
        existing=next;
        return true;
    }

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
            queue.addAll(observed.computeIfAbsent(k,existing));
        }
        if(drafts.size()+outputs.size()>16384) throw new IllegalStateException("draft limit");
        for(K out:outputs) drafts.computeIfAbsent(out,k->new ArrayList<>()).addAll(inputs);
        return true;
    }
}
