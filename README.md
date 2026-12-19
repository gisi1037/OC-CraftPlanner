# OC Craft Planner 0.8.1 with AutoPattern 0.8.8

For GTNH 2.9.1 with AE2 rv3-beta-1104-GTNH, OpenComputers 1.12.71-GTNH, GT5U 5.09.54.275 and Avaritia 1.100. This is a test build. Use a test world first. Planning never submits crafts. Encoding only occurs after confirmation.

## Setup

Install [OC-CraftPlanner-0.8.1.jar](https://raw.githubusercontent.com/gisi1037/OC-CraftPlanner/main/dist/OC-CraftPlanner-0.8.1.jar) in place of any older version in the server mods folder, or the instance mods folder for single player. Restart the server. Use a trusted OC computer with a writable OpenOS disk and three Adapters on its OC cable network.

| Endpoint | Connection | Contents |
| --- | --- | --- |
| Request reader | Full ME Interface disconnected from the main AE2 grid | Encoded pattern in slot 1. The item to request goes in output 1. |
| Main network | Active ME Controller or full ME Interface on the main grid | Provides existing patterns and fast simulation |
| Staging chest | Avaritiaddons Compressed Chest, Iron Chests (except Dirt), or vanilla single/double chest | AE2 blank patterns in any slots. Multiple stacks work. |

The reader can be unpowered. Do not connect it to the main AE2 grid. The program leaves the request in place. Keep the chest and AE2 pattern registry idle while applying. Use the **Compressed Chest** for 243 slots. For 243 drafts, put in three stacks of 64 blanks and one stack of 51. Leave the other slots empty. The Infinity Chest uses a special insertion slot and is unsupported. Do not install the test harness jar in a normal game.

## DTPF convergence patterns

The separate [dtpf.lua](program/dtpf.lua) command works with the existing 0.8.1 addon and the three adapters above. It reads AutoPattern's saved address prefixes the first time you configure it. It stores its own settings in `/home/.dtpf.cfg` and leaves AutoPattern unchanged.

~~~sh
wget -f https://raw.githubusercontent.com/gisi1037/OC-CraftPlanner/main/program/dtpf.lua /bin/dtpf.lua
dtpf settings
dtpf preview
dtpf apply
~~~

1. Enter the tier and **working amperage** of the single laser target hatch, the number of crafts per pattern, and the forge controller's fallback catalyst. Read the amps configured in the hatch GUI. The computer does not read the physical hatch. For example, `dtpf set tier=UIV amps=256 multiply=64 catalyst=DTCC` saves those values without a menu. Run `dtpf list` to inspect adapters and `dtpf set addr=abcd source=1234 chest=5678` with your own prefixes to resolve ambiguous connections.
2. Put an encoded sample pattern in the disconnected interface with the desired item or fluid in output 1. The sample count and ingredients are ignored. Slot 1 is the default. Use `dtpf preview slot=all` or `dtpf apply slot=all` to scan the whole interface. You can also select a specific sample with `slot=3 output=2` and override settings for one run with e.g. `multiply=4`.
3. Choose a recipe if several match. Each command resolves the choices afresh. The preview shows heat, base EU/t, overclocks, catalyst before and after the discount, and the final pattern quantities. In apply, type `yes` to stage the displayed patterns. Apply works without a prior preview. The program checks the main grid for loops and consumes one blank per draft. It keeps the sample patterns, omits reusable tools and byproducts, and encodes only the selected product. It does not recursively pattern ingredients or replace installed patterns.

**Use only with Convergence active at the full 50% fuel discount.** Check the forge's heat and maintain the discount. A cold forge or a different power setting can consume a different amount. Recreate patterns after changing laser settings. If the recipe already takes excited catalyst, that type wins. Otherwise match the controller setting in the table.

| Controller | Code | Excited catalyst |
| --- | --- | --- |
| 1 | DTCC | Crude |
| 2 | DTPC | Prosaic |
| 3 | DTRC | Resplendent |
| 4 | DTEC | Exotic |
| 5 | DTSC | Stellar |

The [GT5U calculation](https://github.com/GTNewHorizons/GT5-Unofficial/blob/5.09.55.47/src/main/java/gregtech/common/tileentities/machines/multi/MTEPlasmaForge.java#L894-L934) counts full 4× power steps from recipe EU/t up to hatch voltage × working amps, including fractional-tick overclocks. The script adds the extra catalyst to the recipe amount, halves it, and rounds up for a built-in catalyst or down for an appended catalyst. Only then does it scale the pattern. The extra in the scanner is the undiscounted increase.

To check a recipe without adapters, run `dtpf calc tier=UIV amps=256 eut=2000000000 ticks=400 catalyst=DTCC multiply=64`. This example has no built-in catalyst and gives 27,557 L per craft, or 1,763,648 L per pattern. For a recipe with an existing catalyst specify its code and its NEI quantity with e.g. `catalyst=DTSC base=1000`.

## Install or update AutoPattern

**Already on addon 0.8.1?** Use the wget command below for AutoPattern 0.8.8. This Lua update labels Assembly Line rename patterns with the exact alias, adds the furnace or casting prompt for ingots and excludes both Packager and Unpackager recipes. The bundled installer still contains 0.8.3.

**Upgrading from 0.8.0 or earlier?** Replace the addon, restart the server, run `reboot` in OpenOS and update AutoPattern. The fix for `AEEssentiaStack cannot be cast to IAEFluidStack` requires the 0.8.1 JAR. Existing settings are preserved.

**Thaumic Energistics.** AutoPattern reports missing essentia by aspect and continues with the remaining items and fluids. Supply the listed aspects separately. Fast checks show the shortage from the first plan that reports each aspect. Complete checks ignore stock and only report missing production routes. AutoPattern cannot encode essentia outputs. It leaves patterns with unsupported outputs untouched during base import. Scripts reading AE2 rows should check for `type="unsupported"` and use `label` for display. The registry name is empty on these rows.

AE2 can rebuild its pattern index while a plan is running. The addon compares the inputs of recipes reached by the loop check, including items that had no producer. Equivalent rebuilds, reordered providers and unrelated changes preserve the checked drafts. When dependencies actually change or a check expires, the script rechecks the drafts. It stops on a newly detected loop or after three unsuccessful retries. Review previously staged patterns before restarting an interrupted write.

With an Internet Card, run this at the OpenOS shell. The -f flag replaces the installed script. Saved settings live in a separate file.

~~~sh
wget -f https://raw.githubusercontent.com/gisi1037/OC-CraftPlanner/main/program/auto.lua /bin/auto.lua
~~~

For an offline install of AutoPattern 0.8.3 from the 0.8.1 JAR, type lua at the OpenOS prompt and run the following line.

~~~lua
local c=require("component"); for a in c.list() do if c.methods(a).autoPattern~=nil then local s=c.proxy(a).autoPattern();assert(load(s))("install",s);return end end;print("No planner found")
~~~

The bundled installer verifies the staged bytes and saves any previous /bin/auto.lua to a numbered backup. No Internet Card is needed. Exit the interpreter with Ctrl+D. You can also copy program/auto.lua from the source archive directly to /bin/auto.lua.

## Pair the adapters

Place each Adapter directly against its target block. Connect all three Adapters to the same OC computer with OC cable. Only the main endpoint needs the live AE2 grid. Use a full block for the reader, not a cable-mounted panel.

~~~sh
auto list
auto setup
auto settings
auto preview
auto apply
~~~

With one match per role the program auto-detects them. To pin a particular setup, run **auto setup**. Match each block by its X, Y, Z coordinates, choose a number if prompted, and type yes to save. The coordinates refer to the attached blocks. Pairing never writes a pattern. Run setup again after replacing an Adapter. Without a chest you can still preview.

If nothing appears in **auto list**, check that the addon is installed on the server, restart it after updating, and reconnect the Adapters. The listing checks OC component methods, so a generic inventory component alone is insufficient. For a temporary override use the unique prefixes from your own list, using this format.

~~~sh
auto preview addr=1234abcd source=5678abcd chest=90abcdef
~~~

In settings, enter a number to change it. N changes page, S saves, D loads defaults and Q discards. The settings file is /home/.auto-pattern.cfg. Existing saved choices take precedence over new defaults. On page 2, settings 15, 16 and 18 control the main grid, chest and request reader respectively. Clear an address with Enter to restore automatic detection. The reader defaults to an offline interface. If the reader happens to be on an independent powered subnet, choose both its source prefix and the main addr explicitly.

## Requests

| Mode | What happens |
| --- | --- |
| Auto | Named Minecraft paper selects Interface proxy. Other outputs select Sample. |
| Sample | Use the output as a target item or fluid. The request ingredients are ignored. |
| Interface proxy | The isolated pattern has the actual inputs. AutoPattern reads its inputs for the check without installing the recipe. It uses the main grid to resolve ingredients. |
| Network proxy | The isolated pattern points at an existing recipe on the main network. The main grid must have a pattern for the exact selected output including NBT. Missing-only mode simulates the selected quantity. No separate exact match means a stop with a message. |

For a proxy, encode the same renamed paper as the output. The server passes the exact stack from the reader to the planner using a short-lived token tied to the OC computer. The paper itself is never a draft. In missing-only mode, a fully supplied proxy produces no drafts. Choosing network mode also works with non-paper targets. For an ordinary target with hidden NBT, the Lua recipe APIs still require OC to expose the tag. A hidden tag is not silently discarded.

~~~sh
auto preview request=interface slot=1 output=1
auto preview request=network
auto preview request=sample form=cast heat=molten
auto apply multiply=16 includegas=false
auto rules
~~~

Switches override saved settings for that invocation. Preview and apply each recompute the plan. The root option limits planning to the requested pattern, or to the first set of missing ingredients for a proxy. The rules command counts candidate machine IDs for this request. Recipe choices made during preview last for that run. R saves a base resource immediately, even during preview.

## Planning mode

Setting **20** on page 3 of `auto settings` switches between two ways of finding missing patterns. Leave setting 7 on Recursive to follow newly generated patterns too. The default stays **Missing only**.

| Mode | What it checks |
| --- | --- |
| `plan=missing` | AE2 fast simulation uses available stock. If a stocked component fully covers the request, ingredients further upstream need no work for that request. |
| `plan=complete` | Ignore amounts in storage. Walk the installed patterns reachable from the request, even when AE2 could fill it today. Look up recipes for uncovered outputs and repeat for the inputs of new drafts. |

For example, if a machine needs four circuits and AE2 has ten, a complete check still follows the installed circuit recipe. If a wire in that recipe has no producer, the planner looks up how to make the wire. It does not scan unrelated recipes in your network.

~~~sh
auto preview plan=complete root=false
auto apply plan=complete root=false
auto preview plan=missing
~~~

The complete check runs in the addon and returns gaps to Lua in pages. It checks each distinct identity once during discovery and rechecks dependencies at the end. It uses the first matching exact recipe, ignores substitutions and alternate routes, and treats externally supplied items and saved bases as stopping points. It reports existing cycles. The separate draft cycle check still examines all registered routes. Review any skipped inputs and EDIT drafts. Coverage does not guarantee machines are available, ingredients are in stock or a craft can run.

The graph limit in setting 14 counts installed dependencies too in complete mode. If the default 4096 is too low, use `max=16384`. Only the selected request is checked. The request count does not change coverage or the batch multiplier. With `root` alone, a sample checks the requested output only and a proxy stops at the first set of uncovered outputs.

## Chest sorting

New drafts default to **machine name A-Z**. Preview and apply use the same order. Within a machine, labels group circuits and molds, then outputs sort by name. Manual EDIT drafts go last. Setting **21 Chest order** on page 3 restores dependency order, or use `auto apply sort=dependency` for one run. The writer fills the lowest writable slots and may relocate blank stacks. It leaves existing encoded patterns and unrelated items alone.

To regroup patterns already in the staging chest, run `auto sort`. Only the chest adapter is needed. Keep the chest idle and type `yes` at the prompt. It uses the labels on processing patterns and groups ordinary crafting patterns under Crafting Table. Unnamed processing patterns, unreadable stacks, blanks and other items stay in place. The command permutes whole pattern stacks among their original slots without re-encoding them. If a selected stack changes or the preview expires, run the command again.

## Base resources

A base resource is something you supply independently. AutoPattern leaves the ingredient in its parent pattern and skips generating a pattern or visiting dependencies for that resource. AE2 can still report it as missing until you supply it. This list controls AutoPattern, not AE2's own internal simulation of installed patterns.

When several recipes or crafting ingredients are offered, choose a number, press Enter for a placeholder, **B** to skip the named output for this run, **R** to remember it on this computer, or **Q** to cancel. The prompt identifies the output being skipped. Quiet mode still honors saved bases.

| Command | Effect |
| --- | --- |
| `auto base add` | Save one output from the disconnected request interface. Leave the pattern intact. |
| `auto base add slot=2 output=1` | Save the first output of the second request pattern. |
| `auto base list` | Show the numbered list of saved bases. |
| `auto base remove 3` | Forget entry 3. List numbers can change after edits. |
| `auto base import slot=4` | Preview only slot 4 of the staging chest for import and clearing. |
| `auto base import` | Preview all supported encoded patterns in the staging chest for import and clearing. |

The list is stored separately in /home/.auto-pattern-bases. Matching uses the registry name, item or fluid type, item damage and visible NBT. Counts are ignored. Hidden NBT, tagged fluids and wildcard damage cannot be imported safely.

### Bulk import

1. Move any drafts you want to keep out of your staging chest. Put in encoded AE2 patterns whose outputs are the base resources. To use a separate chest, specify its address prefix with `auto base import chest=1234abcd`.
2. Run `auto base import` and check the chest coordinates, slots and outputs. This command scans the whole chest unless you pass an explicit slot. It ignores the request slot setting. Every identifiable output is included, even secondary outputs and fluids. An unreadable output skips its whole pattern.
3. Type **wipe** to save the list and replace every listed pattern with a blank, including duplicates and already saved bases. Any other answer cancels. The original recipe information is lost. Inputs are ignored.
4. Run `auto base list` to check the result. The list is saved and read back before any slot is cleared. Changed or expired previews are skipped. If interrupted, the list may include patterns still in the chest. Review those slots before repeating the import.

### Component recipes

The planner checks machine recipes first. It queries crafting grids only when no eligible machine candidate remains and the material rules allow a crafting grid. A machine that requires manual editing still produces an EDIT draft. Loop checks still apply.

For the **1G Neutronium Heat Capacitor**, the Assembler uses eight dense Neutronium plates and four long Netherite rods. The Vacuum Freezer needs an existing capacitor. AutoPattern skips these wildcard reset recipes and only applies the direct blast shortcut when the freezer consumes a hot ingot.

For **insulated cables**, AutoPattern defaults to the last eligible **L.A.T.E.X.** recipe in GTNH 2.9.1 NEI order. The ranking uses EU/t, duration, special value, fluid slot count and item slot count, with registration order breaking ties. Circuit settings remain in the machine. An explicit machine preference in setting 11 can override the default. Use `auto preview prefer=cable` to force the L.A.T.E.X. route when available.

For Annealed Copper Bolts, open `auto settings`, enter `11`, enter `E` and then `S` to save. E moves Extruder to the front of Other priorities while preserving the rest of the list. This chooses the extruder over the cutting saw when both are available. One ingot produces eight bolts. The Extruder Shape stays in the machine. The specific rules for wire, plates, rods, blocks and casting are applied before Other priorities.

For a one-run override use `auto preview prefer=extruder,macerator`. A command-line list replaces the whole priority list for that run.

### Dust priorities

Run `auto settings`, select **11. Other priorities**, enter **M**, then **S** to save. M moves Macerator to the front and keeps your other enabled machine IDs in order. Enter keeps your current value. A dash clears it. You can also type the full comma-separated list. For one run use `auto preview prefer=macerator`.

Mixers take priority for alloys. For direct dust requests and proxy shortages, AutoPattern next looks for a Macerator recipe using the matching ingot. For example, Radox Polymer Pulp uses the Radox Polymer Ingot when available. Adding Macerator to the list enables other non-ore grinding recipes and continues through dust dependencies. Dusts obtainable only by packaging small or tiny piles are treated as base resources. Saved bases always stop planning.

The planner prints the effective dust order at startup. It excludes ore inputs, secondary products, chance-only maceration and recipes that feed back into the current dependency chain. If the ingot already needs the pulp, the planner will not use it to make that pulp.

### Plasma cooling

When the server offers a matching plasma-to-molten recipe, AutoPattern asks before selecting it. For example, for molten Fermium it can show the Vacuum Freezer using Fermium plasma alongside the Fluid Extractor using Fermium ingots. The prompt shows the unscaled recipe. Your multiplier still applies. Direct hot-ingot cooling does not change the plasma recipe.

| Input | Action |
| --- | --- |
| `1` | Use plasma for this run. |
| `2` or Enter | Use the regular route for this run. Skip the output if there is no alternative. |
| `A` | Use plasma whenever this material has a matching recipe. |
| `N` | Avoid plasma for this material. |
| `B` or `R` | Treat the molten output as a base this run or remember it as a base. |
| `Q` | Abort planning. |

A and N save immediately on this computer, including during preview. Run `auto plasma list` to see those choices. Run `auto plasma remove 1` to forget entry 1 and restore its prompt. Each choice is scoped to the exact molten fluid ID and stored in /home/.auto-pattern-plasma. A saved base takes precedence.

Quiet mode and `auto rules` honor saved choices and avoid unapproved plasma. To get prompts when setting 6 is quiet, use `auto apply quiet=false`. Neither a general machine preference nor having only one recipe grants permission to select plasma. AutoPattern cannot change recipes already installed in AE2.

A dust required to make its own ingot cannot be supplied by grinding that ingot. The planner also excludes same-material manufactured parts in that situation unless the input is a saved base resource.

## Assembly Line and Advanced Assembly Line

AutoPattern reads the GregTech Assembly Line registry, including the order and quantity of each item input and the recipe fluids. It leaves the research item and data stick out. Set up your data access and input buses separately.

For each selected Assembly Line recipe in preview or apply, choose **N** or Enter for normal, **A** for advanced, or **Q** to cancel before staging. This question also appears in quiet mode. Preview answers are not saved. Normal always encodes one recipe, even when setting 10 is 64. Advanced scales every consumed quantity and the output by setting 10.

| Four identical circuit slots | Normal | Advanced with multiply=64 |
| --- | --- | --- |
| First | 1 × Any ZPM Circuit | 64 × Any ZPM Circuit |
| Second | 1 × Assline | 64 × Assline |
| Third | 1 × Assline1 | 64 × Assline1 |
| Fourth | 1 × Assline2 | 64 × Assline2 |

Each repeated item starts its own sequence. A single slot with 32 items stays one slot. Fluid inputs keep their original identities. If a generated name would collide with another input of the same item, the planner leaves an EDIT draft. Change the case-sensitive prefix in **auto settings**, page 3, **19 Line name prefix**, then press **S**. To try another prefix for one run, use `auto preview alias=Line`. The generated names will be Line, Line1, Line2 and so on.

## Renamed items

Assembly Line rename patterns use the exact output alias as their label, starting with `Assline`, `Assline1`, `Assline2` and so on. Machine sorting groups them in numerical order using the prefix in setting 19. The `auto sort` command also recognizes older labels such as `Rename Assline2` and reorders them without rewriting them. Other custom names keep the `Rename` prefix.

When a missing item has a custom name, AutoPattern makes a one-for-one processing pattern from the original item to the exact named output. For example, a renamed dreamcraft:CircuitUIV called Assline2 consumes one Any UIV Circuit. Only the display name is removed from the input. Other readable NBT and damage are preserved. Simple custom names also work with raw OC NBT access disabled. Items with additional hidden data are skipped if they cannot be identified.

Recursive mode checks AE2 for each required name and generates missing rename patterns. Choose dependency order to stage them before their parent. Requested-pattern-only mode skips dependencies. Named paper in auto mode still acts as an interface proxy. Use `request=sample` to request a paper rename itself. **Route the rename patterns to your naming setup.** AE2 processing patterns describe a conversion and need an external machine or automation to produce the named stack.

## Dire Crafting

With no eligible machine recipe, AutoPattern checks Avaritia's Extreme Crafting registry before using a vanilla grid. Shaped, shapeless and ore dictionary recipes up to 9 × 9 are supported. Each occupied square contributes one unit. The program combines identical items, scales the quantities and yield, and encodes an AE2 Ultimate processing pattern labeled Dire Crafting. It supports up to 81 distinct inputs and validates the AE2 stack list before staging. Set up the 9 × 9 layout on your external crafter. The pattern supplies ingredients only. Unresolved tools, ambiguous variants above the prompt limit, and unsafe container inputs need manual review.

## Selection rules

* The defaults are metal forming, EBF, direct cooled ingots, xenon included, lubricant omitted, multiplication by one, and recursive planning. The request count controls simulation. The pattern multiplier controls the size of a processing recipe. Normal Assembly Line, renames, vanilla grids and manual drafts stay unscaled.
* Prefer eligible machine recipes over crafting grids. Use only GGFab single-use substitutes for supported crafting tools. If a tool cannot be safely replaced or a variant cannot be resolved, leave a manual pattern. Vanilla 3 × 3 results are checked against the crafting manager before staging.
* Prefer the wiremill in both forming modes. Within the wiremill, prefer ingots over rods, plates and other inputs. The bending machine also prefers ingots for double, triple, quadruple, quintuple and dense plates. Both machines keep other recipes available if no ingot recipe exists.
* AutoPattern ignores Packager and Unpackager recipes. It drops both IDs from older priority lists when you next save settings.
* Prefer an extruder or casting for rods according to mode. The lathe is a fallback. Blocks prefer casting in casting mode and otherwise compression. Prefer a mixer's alloy dust before smelting. Do not expand ore processing. Base dusts and base fluids are supply boundaries.
* Ordinary and dense plates use bending or casting. Superdense plates normally use 64 regular plates in a compressor. Casting mode still prefers an available Fluid Solidifier recipe. Special recipes such as Hexanite casting and Proto-Halkonite cooling use the inputs registered by GregTech.
* When an ingot has both a regular Furnace recipe and a Fluid Solidifier recipe, choose **1** for smelting or **2** for casting. The choice applies to this ingot for the current run. Enter creates a placeholder. B, R and Q work as usual. The recipe prompt limit applies to variants within the chosen machine. Quiet mode keeps the previous automatic priorities. If molten metal is already an ancestor in the chain, the planner excludes casting from that same fluid to prevent a loop.
* Direct cooling combines a hot-ingot blast with a matched 1:1 freezer step. It assumes the machine line cools automatically. Separate mode keeps a freezer pattern and a hot-ingot dependency. EBF molten production uses ingots plus fluid extraction. Godforge mode prefers direct molten outputs. No machine mode changes the requested product into a different form.
* Gas selection groups equivalent blast recipes. A sole required gas is allowed. Otherwise prefer the selected gas and then the lowest recipe time within the tier ceiling. The order is nitrogen, helium, argon, radon, neon, krypton, xenon, oganesson. Oganesson is reserved for required routes. A tier conflict becomes a manual draft. Cutters prefer lubricant. Omitted gas, lubricant, molds, circuits and other nonconsumed inputs must be supplied by the machine. The pattern label records the machine and nonconsumed tools.
* Only the primary target is encoded. The machine must have a destination for byproducts. Chemical reactors, chemical plants and fluid separation produce EDIT drafts. A single supported recipe is automatic, 2 to 4 choices prompt, and 5 or more create a placeholder by default. Use quiet to suppress ambiguous recipe prompts. Manual drafts use bedrock as the placeholder input. Never install them before replacing the input. Missing or unreadable outputs are skipped or reported.
* In missing-only mode the fast planner returns only shortages to AutoPattern. Already craftable branches stop immediately. A second server-side dependency check examines exact AE2 inputs across registered alternatives and proposed recipes. Explicit cycles are reported and become placeholders. If even the placeholder would loop the row is skipped. Dynamic substitutions, externally changed patterns or manually edited drafts require separate review. The programmable graph limit defaults to 4096 distinct targets. Raise max to at most 16384 if needed. A single target with more than 256 candidate rows can become a placeholder to bound OC memory.

Apply checks all drafts before requesting yes. Each successful write spends one blank and creates one encoded pattern in an empty slot or in the slot of the last blank in a stack. When full, move completed drafts to separate storage, top up blanks and press Enter. Do not install the patterns until the run finishes. If interrupted, earlier writes remain. Re-running without installing or setting aside existing drafts may duplicate patterns.

## Addon API additions

* beginChain(token, output, mode, max) starts a read-only coverage walk. Send saved stacks with chainBases(id, ...stacks) before the first chainPage(id). Drain each page until done. Pass new draft inputs to chainPage(id, ...inputs) to extend the same walk. endChain(id) verifies dependencies and releases the walk. Pass true as its second argument to cancel. An idle walk expires after ten minutes.
* reorderPatterns accepts a comma-separated list of unique nextBasePattern preview tokens. It reorders the unchanged stacks into the selected slots in ascending slot order.

* plannerStatus() reports reader and online capability. patternRequest(slot) works offline and returns outputs, a fingerprint and a server-side token. Use simulateRequest(token, output, mode) from the main adapter in interface or network mode within two minutes. The token is superseded by a new read from that OC computer.
* craftStatus(stack) reports total and emittable without sending full recipe descriptions. simulateCraft and simulateRequest always select AE2 fast mode. getCraftPlan(ticket, offset, limit, true) omits complete branches and pages only shortages. Use releaseCraftPlan when finished.
* checkDraft(reset, 0, outputCount, ...stacks) checks the virtual dependency graph without editing patterns. Outputs precede inputs. Pass count zero to start or recheck an audit. The audit expires after five minutes of inactivity. A change to the dependencies it checked requires a fresh audit.
* nextBasePattern(start, last) previews the next supported encoded stack in the inclusive chest range. wipeBasePattern(slot, token) requires the same computer, same slot and unchanged stack within ten minutes.
* The chest provides patternCapacity and stagePattern. The bundled program uses stagePattern in validation mode first and rechecks the AE2 encoding before consuming a blank.
* getGTRecipes includes vanilla furnace recipes and Assembly Line recipes. With the fourth argument true, quick mode filters ore and recycling routes. Pass a fifth argument true to include Assembly Line rows in quick mode. Each has assembly=true and ordered item slots.
* renamedItem(stack, name) returns a copy with the supplied custom name. An empty string removes the name. It never edits an inventory. The script applies the original slot quantities separately.
* getTableRecipes(stack, offset, limit, true) includes Dire Crafting rows with dire=true, crafting=false, and machine=dire_crafting. Use getTableChoices with the returned recipe number and 1-based slot, up to 81 for a shaped Dire grid.

## Verification scope

The Java addon and the separate test harness compiled against the local pack. The OC LuaJ test suite uses simulated adapters. Offline Java tests cover chains 5,000 edges deep, 15,625 small inventory layouts and a 243-pattern batch. The new build has not been verified in a live GTNH world. In particular, verify the disconnected interface, proxy simulation and chest encoding against your own server before batch use.

## Check from the OpenOS Lua prompt

~~~lua
local c = require("component")
for addr, kind in c.list() do
  if c.methods(addr).scanCraftPatterns ~= nil then print(kind,addr) end
end
~~~

In a Lua program keep the component variable in scope. At the interactive prompt, use global assignments across separate lines. Use the full address printed above. Methods use dot calls. A stack is a table with name and damage for items, or type="fluid" and the fluid registry name. Returned stacks can be passed back as queries. Hidden NBT beyond a simple custom name is rejected. Tagged fluid lookups are unsupported.

~~~lua
local me = c.proxy("ADDRESS")
local key = {name="minecraft:iron_ingot", damage=0}
local page = me.scanCraftPatterns(0, 16)
local known = me.getCraftPatterns(key)
local recipes = me.getGTRecipes(key)
~~~

All pages return entries, next and done. Start at zero and pass next back as the offset until done. Default page size is 8, maximum 64. Use smaller pages on low-memory computers.

* scanCraftPatterns(offset, limit, revision) pages through distinct output keys in AE2's active crafting index. Each entry has an alternatives count. Pass the first page's revision to subsequent calls. Restart at zero if the network changed or the scan expired. This index excludes disconnected patterns and does not identify physical slots.
* getCraftPatterns(stack, offset, limit) returns registered alternatives with inputs, outputs, slot numbers, priority, crafting and substitution flags. Multi-output patterns may be reachable through several keys. Check emittable before treating zero alternatives as a gap.
* getGTRecipes(stack, offset, limit) looks up matching visible GregTech recipes by exact output, including fluids. Each row includes machine, suggestedLabel, inputs, outputs, ticks, eut, specialValue and flags for special slots and alternate ingredients. Chance units are out of 10,000. A zero-count tool is marked reusable. Keep these tools in the machine when appropriate. Review chances, special slots, alternate inputs, machine restrictions and custom recipe maps manually. A match is a candidate, not a guarantee the machine can run it. This reads server recipe maps, so NEI-only handlers and other mods' private recipes are outside its scope.

## Crafting table lookup

Use getTableRecipes alongside getGTRecipes when expanding a missing output. This is a separate crafting recipe source. Select an AE2 crafting pattern for these rows. The processing pattern label setter is unchanged.

~~~lua
local target = {name="minecraft:stick", damage=0}
local offset = 0
repeat
  local page = assert(me.getTableRecipes(target, offset, 8))
  for _, r in ipairs(page.entries) do
    print(r.recipe, r.shaped, r.outputs[1].size, r.requiresReview)
    for _, input in ipairs(r.inputs) do
      print(input.slot, input.name or "unresolved", input.choices)
      if input.choices > 1 then
        local pos = 0
        repeat
          local choices = assert(me.getTableChoices(target, r.recipe, input.slot, pos, 8))
          for _, choice in ipairs(choices.entries) do
            print(choice.name, choice.damage)
          end
          pos = choices.next
        until choices.done
      end
    end
  end
  offset = page.next
until page.done
~~~

* getTableRecipes(stack, offset, limit) returns exact item, damage and NBT matches. It reads the server crafting manager at startup. The supported layouts are vanilla shaped and shapeless, Forge ore shaped and shapeless, and compatible subclasses including GregTech. Dynamic recipes without a fixed output, unrelated custom handlers and grids larger than 3 by 3 are skipped by default. Pass true as the fourth argument to also search Avaritia. Restart the server to rebuild after changing recipes.
* Each ordinary entry has machine = "crafting_table", crafting = true, inputs, outputs, shaped, width, height, mirrored, handler and a recipe number. Use that number with the same output stack until the index is rebuilt. Each occupied square contributes one item. Shaped slots use the top-left of a 3 by 3 grid numbered 1 through 9 in row order. Blank squares are omitted. Shapeless slots are sequential and have no position requirement. The output size is the yield per craft.
* getTableChoices(stack, recipe, slot, offset, limit) returns all registered variants for one occupied square in pages. The representative on the input is one possible choice. Choose one variant per slot. Do not sum alternatives. A wildcard damage value (32767) requires selecting a concrete item. The list does not expand wildcard variants.
* Skip incomplete rows. An unresolved input can indicate an empty ore dictionary list. Review flagged rows for alternate ingredients, wildcard damage, NBT, container returns or special subclass behavior. hasContainer means the item reports a crafting remainder. It does not guarantee that a tool survives or that the same item comes back. Keep tools and buckets in the crafting grid. Recipe handlers can apply extra conditions or change output NBT at craft time, so verify a chosen layout before encoding it.

## Simulate a craft

~~~lua
local ticket = assert(me.simulateCraft(key, 64))
local plan
repeat
  os.sleep(0.2)
  plan = assert(me.getCraftPlan(ticket, 0, 16))
until plan.state ~= "pending"
while plan.state ~= "error" do
  for _, row in ipairs(plan.missing) do
    print(row.name, row.exactMissing, row.hasPattern, row.emittable)
  end
  if plan.done then break end
  plan = assert(me.getCraftPlan(ticket, plan.next, 16))
end
if plan.error then print(plan.error) end
me.releaseCraftPlan(ticket)
~~~

One outstanding job per adapter environment. A new request by the same computer replaces its completed result. Completed jobs expire after five minutes without polling. AE2 computes the job asynchronously. A ready plan reports material availability and does not reserve resources or guarantee a free CPU. A missing plan reports deficits from AE2's initial inventory snapshot. Available is the amount applied to that row, capped at required. Only the current page's shortages appear in missing. Large quantities have exactSize and exactMissing decimal strings. Requests are limited to positive integers up to 2^53 - 1.

To find deeper gaps, begin with getCraftPatterns on the target even when the network already has stock. Follow known inputs recursively. For an absent output consult getTableRecipes and getGTRecipes and choose an appropriate recipe before following its consumed inputs. Track visited keys including type, damage and NBT, detect cycles on the current path, and stop at raw materials or externally supplied resources. After adding patterns, rescan and replan. The Lua automation that chooses and installs patterns is a separate step.

## Label a processing pattern

~~~lua
local old = me.patternLabel(1)
local name, previous = me.patternLabel(1, "Assembler Circuit 4")
me.patternLabel(1, previous)
~~~

Use a trusted OC network and an idle full ME Interface. This changes an existing pattern name. The separate staging chest can also encode blanks. Slot numbers start at 1. Omit the second argument to read the custom name, or pass an empty string to remove it. The setter copies the encoded item and changes its display name, leaving recipe stacks and flags intact. Renaming changes the pattern item's identity for NBT comparisons. Avoid renaming while jobs are using it. A UI rendering the recipe output may still display the output name. Recipe suggestions never rename anything on their own. To apply one after confirming the candidate inputs, outputs, and machine, pass its suggestedLabel as the second argument. For example, an assembler recipe with a zero-count integrated circuit set to 4 suggests Assembler Circuit 4. The custom name is cosmetic. The assembler still needs its circuit.

## Build and tests

Run build.ps1 with PowerShell and JDK 17. Pass -Jdk with the JDK directory, -Instance with a GTNH 2.9.1 .minecraft path in PrismLauncher, and -SrgJar with a merged Forge 1.7.10 SRG (searge) jar from Unimined if it is not detected automatically. The build uses the installed mod jars and Prism's Guava 17. It compiles directly to Java 8 bytecode using SRG names. The pack itself was exercised on JDK 26.

Example from the source folder in PowerShell, with the Forge SRG jar already cached locally.

~~~powershell
.\build.ps1 -Instance 'D:\PrismLauncher\instances\GTNH\.minecraft' -Jdk 'C:\Program Files\Java\jdk-17'
~~~

The optional -Test switch builds a separate planner-test.jar. Only use it in a disposable copy of the pack with the addon and -Dplanner.test=true. It runs at load completion, logs PLANNER TEST PASS or FAIL, and exits the test client. Do not put the test jar on a live server.
Run test.ps1 with the same -Instance and -Jdk arguments to build and run the offline Java graph, chest capacity and LuaJ tests without starting Minecraft.
