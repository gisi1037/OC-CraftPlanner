package planner;

public final class StagingTest {
    static void simulate(int expected,int... counts) {
        Staging first=new Staging(counts);
        for(int n=expected;n>=0;n--) {
            Staging s=new Staging(counts);
            if(s.capacity!=n || s.blanks!=first.blanks-expected+n)
                throw new AssertionError("Expected "+n+" writable, got "+s.capacity);
            if(n==0) return;
            if(counts[s.source]<1 || (s.source!=s.destination && counts[s.destination]!=0))
                throw new AssertionError("Would overwrite inventory");
            counts[s.source]--;
            if(counts[s.destination]!=0) throw new AssertionError("Would lose blanks");
            counts[s.destination]=-1;
        }
    }
    public static void main(String[] args) {
        simulate(0,-1,0,0);
        simulate(0,-1,2,3);
        simulate(2,-1,1,1,2);
        simulate(4,64,-1,0,0,2,1);
        simulate(3,64,0,0,0,-1);
        int[] large=new int[243];
        large[9]=64;large[242]=51;large[144]=64;large[0]=64;
        simulate(243,large);
        System.out.println("Full chests, occupied slots, mixed blanks and 243 pattern batch passed");
    }
}
