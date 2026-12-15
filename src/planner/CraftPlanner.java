package planner;

import appeng.tile.misc.TileInterface;
import appeng.tile.networking.TileController;
import cpw.mods.fml.common.Mod;
import cpw.mods.fml.common.event.*;
import li.cil.oc.api.Driver;
import li.cil.oc.api.driver.SidedBlock;
import net.minecraft.tileentity.TileEntity;
import net.minecraft.world.World;
import net.minecraftforge.common.util.ForgeDirection;

@Mod(modid="occraftplanner", name="OC Craft Planner", version="0.8.0",
     dependencies="required-after:appliedenergistics2;required-after:OpenComputers;required-after:gregtech;required-after:Avaritia",
     acceptableRemoteVersions="*")
public final class CraftPlanner implements SidedBlock {
    @Mod.EventHandler public void init(FMLInitializationEvent event) { Driver.add(this); }
    @Mod.EventHandler public void start(FMLServerStartedEvent event) { Recipes.build(); TableRecipes.build(); }
    @Mod.EventHandler public void stop(FMLServerStoppedEvent event) { Recipes.clear(); TableRecipes.clear(); Planner.clearRequests(); }

    public boolean worksWith(World w,int x,int y,int z,ForgeDirection side) {
        TileEntity t=w.func_147438_o(x,y,z);
        return Writer.supports(t) || t instanceof TileController || t instanceof TileInterface;
    }
    public li.cil.oc.api.network.ManagedEnvironment createEnvironment(World w,int x,int y,int z,ForgeDirection side) {
        TileEntity t=w.func_147438_o(x,y,z);
        return Writer.supports(t) ? new Writer(t):new Planner(t);
    }
}
