package planner;

public final class StagingTest {
    static void simulate(int expected,int... counts) {
        Staging first=new Staging(counts);
        int previous=-1;
        for(int n=expected;n>=0;n--) {
            Staging s=new Staging(counts);
            if(s.capacity!=n || s.blanks!=first.blanks-expected+n)
                throw new AssertionError("Expected "+n+" writable, got "+s.capacity);
            if(n==0) return;
            if(counts[s.source]<1 || s.destination<=previous)
                throw new AssertionError("out of order");
            previous=s.destination;
            s.changes(slot->counts[slot],count->count==1?null:count-1,-2).forEach((slot,value)->{
                if(counts[slot]<0) throw new AssertionError("would overwrite inventory");
                counts[slot]=value==null?0:value;
            });
            if(counts[s.destination]!=-2) throw new AssertionError("pattern missing");
        }
    }
    public static void main(String[] args) {
        java.util.Map<Integer,String> requested=new java.util.LinkedHashMap<>();
        requested.put(82,"A");requested.put(17,"B");requested.put(45,"C");
        java.util.Map<Integer,String> sorted=Staging.reorder(requested);
        if(sorted.size()!=3 || !"A".equals(sorted.get(17)) || !"B".equals(sorted.get(45)) || !"C".equals(sorted.get(82)))
            throw new AssertionError("existing pattern permutation");
        simulate(0,-1,0,0);
        simulate(0,-1,2,3);
        simulate(2,-1,1,1,2);
        simulate(4,64,-1,0,0,2,1);
        simulate(3,64,0,0,0,-1);
        int[] large=new int[243];
        large[9]=64;large[242]=51;large[144]=64;large[0]=64;
        simulate(243,large);
        simulate(4,4,0,0,0);
        simulate(2,64,2,0);
        simulate(1,64,-1,1);
        for(int v=0;v<15625;v++) {
            int[] slots=new int[6];
            for(int j=0,x=v;j<6;j++,x/=5) slots[j]=x%5-1;
            simulate(new Staging(slots).capacity,slots);
        }
        System.out.println("Ascending chest order, blank conservation and occupied slots passed for 15625 layouts and 243-pattern batch");
    }
}
