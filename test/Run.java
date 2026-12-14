import li.cil.repack.org.luaj.vm2.lib.jse.JsePlatform;
class Run {public static void main(String[] a){JsePlatform.standardGlobals().loadfile("test.lua").call();}}
