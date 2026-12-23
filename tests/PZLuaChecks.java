import java.io.Reader;
import java.lang.reflect.Method;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Arrays;

/** Runs the mod's Lua with the compiler and VM from the installed PZ JAR. */
public class PZLuaChecks {
    public static void main(String[] args) throws Exception {
        Path project = Path.of(args[0]);
        Path mod = project.resolve("src/PZClickDragBuilding/42/media/lua/client/PZClickDragBuilding");
        Class<?> platformInterface = Class.forName("se.krka.kahlua.vm.Platform");
        Class<?> platformType = Class.forName("se.krka.kahlua.j2se.J2SEPlatform");
        Class<?> tableType = Class.forName("se.krka.kahlua.vm.KahluaTable");
        Class<?> threadType = Class.forName("se.krka.kahlua.threading.BlockingKahluaThread");
        Class<?> compiler = Class.forName("se.krka.kahlua.luaj.compiler.LuaCompiler");
        Class<?> random = Class.forName("zombie.core.random.RandStandard");
        random.getMethod("init").invoke(random.getField("INSTANCE").get(null));

        Object platform = platformType.getMethod("getInstance").invoke(null);
        Object environment = platformType.getMethod("newEnvironment").invoke(platform);
        Object thread = threadType.getConstructor(platformInterface, tableType).newInstance(platform, environment);
        threadType.getField("debugOwnerThread").set(thread, Thread.currentThread());
        Method set = tableType.getMethod("rawset", Object.class, Object.class);
        Method load = compiler.getMethod("loadis", Reader.class, String.class, tableType);
        Method call = threadType.getMethod("pcall", Object.class, Object[].class);

        set.invoke(environment, "testRow", run(mod.resolve("Row.lua"), environment, thread, load, call)[1]);
        set.invoke(environment, "testMaterials", run(mod.resolve("Materials.lua"), environment, thread, load, call)[1]);
        set.invoke(environment, "testFloorPreview", run(mod.resolve("FloorPreview.lua"), environment, thread, load, call)[1]);
        run(Path.of("media/lua/server/BuildRecipeCode/buildRecipeCode.lua"), environment, thread, load, call);
        run(project.resolve("tests/PlacementChecks.lua"), environment, thread, load, call);
        run(mod.resolve("Placement.lua"), environment, thread, load, call);
        run(project.resolve("tests/CheckGestures.lua"), environment, thread, load, call);
        try (Reader notice = Files.newBufferedReader(mod.resolve("SupportMessage.lua"))) {
            set.invoke(environment, "testNoticeLoader", load.invoke(null, notice, "SupportMessage.lua", environment));
        }
        run(project.resolve("tests/CheckSupportMessage.lua"), environment, thread, load, call);
        System.out.println("PZ Kahlua checks passed for row geometry, carried stock, upper-floor support, sequencing, cancellation and chat.");
    }

    private static Object[] run(Path path, Object env, Object thread, Method load, Method call) throws Exception {
        try (Reader reader = Files.newBufferedReader(path)) {
            Object code = load.invoke(null, reader, path.toString(), env);
            Object[] result = (Object[]) call.invoke(thread, code, new Object[0]);
            if (!Boolean.TRUE.equals(result[0])) {
                throw new AssertionError(path.getFileName() + ": " + Arrays.toString(result));
            }
            return result;
        }
    }
}
