package planner;

import java.util.*;
import java.util.function.Function;

/** A coverage check needs only identities. Null means no producer, an empty
 * list means externally supplied or a producer with no inputs. */
final class ChainWalk<K> {
    private static final class Step<K> {
        final K key;
        final boolean finish;
        Step(K key,boolean finish) { this.key=key; this.finish=finish; }
    }
    private final Deque<Step<K>> pending=new ArrayDeque<>();
    private final Set<K> bases=new HashSet<>(),active=new HashSet<>();
    private final Map<K,List<K>> observed=new HashMap<>();
    private final int max;
    private K cycle;
    ChainWalk(int max) {
        if(max<1 || max>16384) throw new IllegalArgumentException("graph limit must be 1..16384");
        this.max=max;
    }
    void base(K key) {
        if(bases.size()>=100000) throw new IllegalArgumentException("too many bases");
        bases.add(key);
    }
    int count() { return observed.size(); }
    boolean done() { return pending.isEmpty(); }
    K cycle() { return cycle; }
    void add(K key) { pending.addLast(new Step<>(key,false)); }

    // Bound each server tick, even on very deep chains or long runs of duplicates.
    List<K> page(Function<K,List<K>> lookup) {
        List<K> gaps=new ArrayList<>();
        cycle=null;
        for(int n=0;n<512 && gaps.size()<32 && !pending.isEmpty();n++) {
            Step<K> step=pending.removeFirst();
            K key=step.key;
            if(step.finish) {active.remove(key);continue;}
            if(bases.contains(key)) continue;
            if(active.contains(key)) {cycle=key;continue;}
            if(observed.containsKey(key)) continue;
            if(observed.size()>=max) throw new IllegalStateException("Complete chain exceeds graph limit. Increase max or mark base resources.");
            List<K> inputs=lookup.apply(key);
            observed.put(key,inputs);
            if(inputs==null) {gaps.add(key);continue;}
            if(inputs.isEmpty()) continue;
            active.add(key);
            pending.addFirst(new Step<>(key,true));
            for(int i=inputs.size()-1;i>=0;i--) pending.addFirst(new Step<>(inputs.get(i),false));
        }
        return gaps;
    }
    // AE2 can replace the entire index without changing this chain.
    boolean valid(Function<K,List<K>> lookup) {
        if(!done()) return false;
        for(Map.Entry<K,List<K>> e:observed.entrySet()) {
            List<K> before=e.getValue(),after=lookup.apply(e.getKey());
            if(Objects.equals(before,after)) continue;
            if(before==null || after==null || !new HashSet<>(before).equals(new HashSet<>(after))) return false;
        }
        return true;
    }
}
