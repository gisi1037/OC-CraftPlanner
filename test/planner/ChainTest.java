package planner;
import java.util.*;
import java.util.function.Function;

public final class ChainTest {
    private static void check(boolean value) { if(!value) throw new AssertionError(); }
    public static void main(String[] args) {
        ChainWalk<Integer> deep=new ChainWalk<>(16384);
        Set<Integer> seen=new HashSet<>();
        Function<Integer,List<Integer>> lookup=k->{
            check(seen.add(k)); // never walk the same dependency twice
            return k==0?null:Arrays.asList(k-1,k-1);
        };
        deep.add(5000);
        int pages=0;
        List<Integer> gaps=new ArrayList<>();
        while(!deep.done()) {
            gaps.addAll(deep.page(lookup));
            check(deep.cycle()==null && ++pages<100);
        }
        check(pages>1 && deep.count()==5001 && gaps.equals(Collections.singletonList(0)));
        deep.add(4100);
        check(deep.page(lookup).isEmpty() && deep.done());
        ChainWalk<String> walk=new ChainWalk<>(100);
        Map<String,List<String>> graph=new HashMap<>();
        graph.put("root",Arrays.asList("stocked","emitted","base","shared","cycle"));
        graph.put("stocked",Arrays.asList("shared","subcomponent"));
        graph.put("base",Arrays.asList("ignore"));
        graph.put("emitted",Collections.emptyList());
        graph.put("shared",Arrays.asList("fluid"));
        graph.put("cycle",Arrays.asList("root"));
        walk.base("base"); walk.add("root");
        check(walk.page(graph::get).equals(Arrays.asList("fluid","subcomponent")));
        check(walk.done() && "root".equals(walk.cycle()));
        walk.add("base");walk.add("shared");walk.add("newDraftInput");
        check(walk.page(graph::get).equals(Collections.singletonList("newDraftInput")));
        graph.put("other",Arrays.asList("irrelevant"));
        graph.put("stocked",Arrays.asList("subcomponent","shared"));
        check(walk.valid(graph::get));
        graph.put("fluid",Arrays.asList("new"));
        check(!walk.valid(graph::get));
        graph.remove("fluid");graph.remove("emitted");
        check(!walk.valid(graph::get));
        ChainWalk<Integer> wide=new ChainWalk<>(70);
        for(int i=0;i<70;i++) wide.add(i);
        check(wide.page(k->null).size()==32 && !wide.done());
        check(wide.page(k->null).size()==32 && !wide.done());
        check(wide.page(k->null).size()==6 && wide.done());
        wide.add(70);
        try {wide.page(k->null);throw new AssertionError("limit");}
        catch(IllegalStateException expected) {check(expected.getMessage().contains("limit"));}
        System.out.println("Complete chain: 5001 distinct keys, "+pages+" bounded pages, shared branches, cycles, bases, changes and limits passed");
    }
}
