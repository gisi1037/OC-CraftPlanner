package planner;

import java.util.*;
import java.util.function.IntFunction;
import java.util.function.UnaryOperator;

/** Positive counts are blank stacks, zero means empty, negative means occupied. */
final class Staging {
    int source=-1, destination=-1, blanks, free, capacity;
    private int relocate=-1;
    Staging(int[] counts) {
        int empty=-1;
        int[] sizes=new int[counts.length];
        int n=0;
        for(int i=0;i<counts.length;i++) {
            if(counts[i]>=0 && destination<0) destination=i;
            if(counts[i]==0) {
                empty=i;
                free++;
            } else if(counts[i]>0) {
                blanks+=counts[i];
                sizes[n++]=counts[i];
                if(source<0 || counts[i]<counts[source]) source=i;
            }
        }
        // Keep final slot order ascending even when the last blank in a stack
        // frees an earlier slot. Only blank stacks may move, never other items.
        if(source>=0 && counts[destination]>0) {
            if(counts[source]>1) relocate=empty;
            else if(destination!=source) relocate=source;
        }
        Arrays.sort(sizes,0,n);
        int room=free;
        for(int i=0;i<n;i++) {
            if(sizes[i]>room+1) { capacity+=room; break; }
            capacity+=sizes[i];
            room-=sizes[i]-1;
        }
    }

    // Read originals before writing anything. The smallest stack still pays
    // for each pattern, preserving the calculated capacity in a full chest.
    <T> Map<Integer,T> changes(IntFunction<T> copy,UnaryOperator<T> consumeOne,T pattern) {
        if(capacity==0) throw new IllegalStateException("no writable slot");
        Map<Integer,T> result=new LinkedHashMap<>();
        T left=consumeOne.apply(copy.apply(source));
        if(source!=destination && source!=relocate) result.put(source,left);
        if(relocate>=0) result.put(relocate,source==destination?left:copy.apply(destination));
        result.put(destination,pattern);
        return result;
    }

    // Map iteration gives the requested order. Only the original slots take part.
    static <T> Map<Integer,T> reorder(Map<Integer,T> ordered) {
        Iterator<T> stacks=ordered.values().iterator();
        Map<Integer,T> changes=new LinkedHashMap<>();
        for(int slot:new TreeSet<>(ordered.keySet())) changes.put(slot,stacks.next());
        return changes;
    }
}
