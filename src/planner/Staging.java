package planner;

import java.util.Arrays;

/** Positive counts are blank stacks, zero means empty, negative means occupied. */
final class Staging {
    int source=-1, destination=-1, blanks, free, capacity;
    Staging(int[] counts) {
        int[] sizes=new int[counts.length];
        int n=0;
        for(int i=0;i<counts.length;i++) {
            if(counts[i]==0) {
                if(destination<0) destination=i;
                free++;
            } else if(counts[i]>0) {
                blanks+=counts[i];
                sizes[n++]=counts[i];
                if(source<0 || counts[i]<counts[source]) source=i;
            }
        }
        // The last blank in each stack can be replaced in place.
        if(source>=0 && counts[source]==1) destination=source;
        Arrays.sort(sizes,0,n);
        int room=free;
        for(int i=0;i<n;i++) {
            if(sizes[i]>room+1) { capacity+=room; break; }
            capacity+=sizes[i];
            room-=sizes[i]-1;
        }
    }
}
