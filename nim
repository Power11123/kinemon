
name: Build Chunk Loss jars

on:
  push:
  workflow_dispatch:

jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/setup-java@v4
        with:
          distribution: temurin
          java-version: 21

      - uses: gradle/actions/setup-gradle@v4
        with:
          gradle-version: 8.8

      - name: Write project files
        run: |
          mkdir -p "$(dirname 'forge-mod/settings.gradle')"
          cat > 'forge-mod/settings.gradle' <<'CHUNKLOSS_EOF'
          pluginManagement {
              repositories {
                  gradlePluginPortal()
                  maven {
                      name = 'MinecraftForge'
                      url = 'https://maven.minecraftforge.net/'
                  }
              }
          }

          plugins {
              // Lets Gradle auto-download JDK 21 if you don't have it installed
              id 'org.gradle.toolchains.foojay-resolver-convention' version '0.7.0'
          }

          rootProject.name = 'chunkloss'
          CHUNKLOSS_EOF
          mkdir -p "$(dirname 'forge-mod/gradle.properties')"
          cat > 'forge-mod/gradle.properties' <<'CHUNKLOSS_EOF'
          org.gradle.jvmargs=-Xmx3G
          org.gradle.daemon=false

          minecraft_version=1.21.1
          mapping_channel=official
          mapping_version=1.21.1

          # Any 52.x Forge build works for 1.21.1. If Gradle says it can't find this one,
          # pick another from https://files.minecraftforge.net/net/minecraftforge/forge/index_1.21.1.html
          forge_version=52.1.0

          mod_id=chunkloss
          mod_name=Chunk Loss
          mod_version=1.0.0
          mod_group_id=com.chunkloss
          mod_license=MIT
          CHUNKLOSS_EOF
          mkdir -p "$(dirname 'forge-mod/build.gradle')"
          cat > 'forge-mod/build.gradle' <<'CHUNKLOSS_EOF'
          plugins {
              id 'eclipse'
              id 'idea'
              id 'net.minecraftforge.gradle' version '[6.0.24,6.2)'
          }

          version = mod_version
          group = mod_group_id

          base {
              archivesName = mod_id
          }

          java.toolchain.languageVersion = JavaLanguageVersion.of(21)

          minecraft {
              mappings channel: mapping_channel, version: mapping_version
              copyIdeResources = true

              runs {
                  configureEach {
                      workingDirectory project.file('run')
                      property 'forge.logging.markers', 'REGISTRIES'
                      property 'forge.logging.console.level', 'debug'
                      mods {
                          "${mod_id}" {
                              source sourceSets.main
                          }
                      }
                  }
                  client {
                  }
                  server {
                      args '--nogui'
                  }
              }
          }

          dependencies {
              minecraft "net.minecraftforge:forge:${minecraft_version}-${forge_version}"
          }

          tasks.named('processResources', ProcessResources).configure {
              var replaceProperties = [
                  minecraft_version: minecraft_version,
                  mod_id           : mod_id,
                  mod_name         : mod_name,
                  mod_version      : mod_version,
                  mod_license      : mod_license,
              ]
              inputs.properties replaceProperties

              filesMatching(['META-INF/mods.toml', 'pack.mcmeta']) {
                  expand replaceProperties
              }
          }

          tasks.named('jar', Jar).configure {
              manifest {
                  attributes([
                      'Specification-Title'     : mod_id,
                      'Specification-Vendor'    : 'Chunk Loss',
                      'Specification-Version'   : '1',
                      'Implementation-Title'    : project.name,
                      'Implementation-Version'  : project.jar.archiveVersion,
                      'Implementation-Vendor'   : 'Chunk Loss',
                  ])
              }
              // Forge 1.21.1 still maps names back to SRG for the final jar
              finalizedBy 'reobfJar'
          }

          tasks.withType(JavaCompile).configureEach {
              options.encoding = 'UTF-8'
          }
          CHUNKLOSS_EOF
          mkdir -p "$(dirname 'forge-mod/src/main/resources/META-INF/mods.toml')"
          cat > 'forge-mod/src/main/resources/META-INF/mods.toml' <<'CHUNKLOSS_EOF'
          modLoader="javafml"
          loaderVersion="[52,)"
          license="${mod_license}"

          [[mods]]
          modId="${mod_id}"
          version="${mod_version}"
          displayName="${mod_name}"
          description='''
          Whenever you take damage, the chunk you are standing in is erased, layer by layer, from the sky down to the void.
          Configurable in chunkloss-server.toml. Use /chunkloss pause to stop it.
          '''

          [[dependencies.${mod_id}]]
          modId="forge"
          mandatory=true
          versionRange="[52,)"
          ordering="NONE"
          side="BOTH"

          [[dependencies.${mod_id}]]
          modId="minecraft"
          mandatory=true
          versionRange="[${minecraft_version},1.22)"
          ordering="NONE"
          side="BOTH"
          CHUNKLOSS_EOF
          mkdir -p "$(dirname 'forge-mod/src/main/resources/pack.mcmeta')"
          cat > 'forge-mod/src/main/resources/pack.mcmeta' <<'CHUNKLOSS_EOF'
          {
            "pack": {
              "description": "${mod_name} resources",
              "pack_format": 34
            }
          }
          CHUNKLOSS_EOF
          mkdir -p "$(dirname 'forge-mod/src/main/java/com/chunkloss/ChunkLoss.java')"
          cat > 'forge-mod/src/main/java/com/chunkloss/ChunkLoss.java' <<'CHUNKLOSS_EOF'
          package com.chunkloss;

          import net.minecraftforge.fml.common.Mod;
          import net.minecraftforge.fml.config.ModConfig;
          import net.minecraftforge.fml.javafmlmod.FMLJavaModLoadingContext;

          /**
           * Chunk Loss: when something takes damage, the chunk it is standing in is erased.
           * All behaviour lives in {@link ChunkLossEvents} and {@link ChunkEraser}.
           */
          @Mod(ChunkLoss.MODID)
          public class ChunkLoss {
              public static final String MODID = "chunkloss";

              public ChunkLoss(FMLJavaModLoadingContext context) {
                  // Per-world config: <world>/serverconfig/chunkloss-server.toml
                  context.registerConfig(ModConfig.Type.SERVER, ChunkLossConfig.SPEC);
              }
          }
          CHUNKLOSS_EOF
          mkdir -p "$(dirname 'forge-mod/src/main/java/com/chunkloss/ChunkLossConfig.java')"
          cat > 'forge-mod/src/main/java/com/chunkloss/ChunkLossConfig.java' <<'CHUNKLOSS_EOF'
          package com.chunkloss;

          import net.minecraftforge.common.ForgeConfigSpec;

          public final class ChunkLossConfig {
              private static final ForgeConfigSpec.Builder B = new ForgeConfigSpec.Builder();

              public static final ForgeConfigSpec.BooleanValue ENABLED = B
                      .comment("Master switch. Set to false to disable the mod without removing it.")
                      .define("enabled", true);

              public static final ForgeConfigSpec.BooleanValue PLAYERS_ONLY = B
                      .comment("true = only damage to players erases chunks. false = damage to ANY living entity does (cows, zombies... very destructive).")
                      .define("playersOnly", true);

              public static final ForgeConfigSpec.DoubleValue MIN_DAMAGE = B
                      .comment("Damage must be MORE than this to trigger. 0 = any damage at all.")
                      .defineInRange("minDamage", 0.0D, 0.0D, 1000.0D);

              public static final ForgeConfigSpec.IntValue RADIUS_CHUNKS = B
                      .comment("0 = only the chunk you are standing in. 1 = that chunk plus its 8 neighbours (3x3), and so on.")
                      .defineInRange("radiusChunks", 0, 0, 4);

              public static final ForgeConfigSpec.IntValue LAYERS_PER_TICK = B
                      .comment("How many horizontal layers are erased per server tick, per chunk. Lower = smoother/less lag, higher = faster.",
                               "A full overworld chunk is 384 layers tall, so 16 takes about 1.2 seconds.")
                      .defineInRange("layersPerTick", 16, 1, 512);

              public static final ForgeConfigSpec.BooleanValue REMOVE_BEDROCK = B
                      .comment("false = bedrock is left behind, so you land on the bedrock floor instead of falling into the void.")
                      .define("removeBedrock", false);

              public static final ForgeConfigSpec SPEC = B.build();

              private ChunkLossConfig() {}
          }
          CHUNKLOSS_EOF
          mkdir -p "$(dirname 'forge-mod/src/main/java/com/chunkloss/ChunkEraser.java')"
          cat > 'forge-mod/src/main/java/com/chunkloss/ChunkEraser.java' <<'CHUNKLOSS_EOF'
          package com.chunkloss;

          import net.minecraft.core.BlockPos;
          import net.minecraft.resources.ResourceKey;
          import net.minecraft.server.level.ServerLevel;
          import net.minecraft.world.level.ChunkPos;
          import net.minecraft.world.level.Level;
          import net.minecraft.world.level.block.Block;
          import net.minecraft.world.level.block.Blocks;
          import net.minecraft.world.level.block.state.BlockState;

          import java.util.Iterator;
          import java.util.LinkedHashMap;
          import java.util.Map;

          /**
           * Erases chunks gradually (top layer first) so a 98,000-block chunk doesn't freeze the server in a single tick.
           * Everything here runs on the server thread.
           */
          public final class ChunkEraser {
              private record JobKey(ResourceKey<Level> dimension, long chunk) {}

              private static final class Job {
                  final ServerLevel level;
                  final ChunkPos pos;
                  int nextY;

                  Job(ServerLevel level, ChunkPos pos) {
                      this.level = level;
                      this.pos = pos;
                      this.nextY = level.getMaxBuildHeight() - 1;
                  }
              }

              // 2 = send to clients, 16 = skip neighbour shape updates (stops cascades), 32 = no item drops
              private static final int FLAGS = Block.UPDATE_CLIENTS | Block.UPDATE_KNOWN_SHAPE | Block.UPDATE_SUPPRESS_DROPS;

              private static final Map<JobKey, Job> JOBS = new LinkedHashMap<>();
              private static boolean paused = false;

              private ChunkEraser() {}

              public static boolean isPaused() { return paused; }
              public static void setPaused(boolean value) { paused = value; }
              public static int pendingCount() { return JOBS.size(); }
              public static void cancelAll() { JOBS.clear(); }

              public static void reset() {
                  JOBS.clear();
                  paused = false;
              }

              /** Queue a chunk for erasure. Queuing a chunk that is already being erased does nothing. */
              public static void enqueue(ServerLevel level, ChunkPos pos) {
                  JOBS.computeIfAbsent(new JobKey(level.dimension(), pos.toLong()), k -> new Job(level, pos));
              }

              public static void tick() {
                  if (JOBS.isEmpty() || paused) return;

                  final int layers = ChunkLossConfig.LAYERS_PER_TICK.get();
                  final boolean removeBedrock = ChunkLossConfig.REMOVE_BEDROCK.get();
                  final BlockState air = Blocks.AIR.defaultBlockState();
                  final BlockPos.MutableBlockPos cursor = new BlockPos.MutableBlockPos();

                  Iterator<Job> it = JOBS.values().iterator();
                  while (it.hasNext()) {
                      Job job = it.next();
                      ServerLevel level = job.level;

                      if (!level.hasChunk(job.pos.x, job.pos.z)) { // chunk unloaded: drop the job
                          it.remove();
                          continue;
                      }

                      final int minY = level.getMinBuildHeight();
                      int done = 0;
                      while (done < layers && job.nextY >= minY) {
                          for (int x = 0; x < 16; x++) {
                              for (int z = 0; z < 16; z++) {
                                  cursor.set(job.pos.getMinBlockX() + x, job.nextY, job.pos.getMinBlockZ() + z);
                                  BlockState state = level.getBlockState(cursor);
                                  if (state.isAir()) continue;
                                  if (!removeBedrock && state.is(Blocks.BEDROCK)) continue;
                                  level.setBlock(cursor, air, FLAGS);
                              }
                          }
                          job.nextY--;
                          done++;
                      }

                      if (job.nextY < minY) it.remove();
                  }
              }
          }
          CHUNKLOSS_EOF
          mkdir -p "$(dirname 'forge-mod/src/main/java/com/chunkloss/ChunkLossEvents.java')"
          cat > 'forge-mod/src/main/java/com/chunkloss/ChunkLossEvents.java' <<'CHUNKLOSS_EOF'
          package com.chunkloss;

          import com.mojang.brigadier.builder.LiteralArgumentBuilder;
          import net.minecraft.commands.CommandSourceStack;
          import net.minecraft.commands.Commands;
          import net.minecraft.network.chat.Component;
          import net.minecraft.server.level.ServerLevel;
          import net.minecraft.world.entity.LivingEntity;
          import net.minecraft.world.entity.player.Player;
          import net.minecraft.world.level.ChunkPos;
          import net.minecraftforge.event.RegisterCommandsEvent;
          import net.minecraftforge.event.TickEvent;
          import net.minecraftforge.event.entity.living.LivingDamageEvent;
          import net.minecraftforge.event.server.ServerStoppingEvent;
          import net.minecraftforge.eventbus.api.SubscribeEvent;
          import net.minecraftforge.fml.common.Mod;

          @Mod.EventBusSubscriber(modid = ChunkLoss.MODID)
          public final class ChunkLossEvents {
              private ChunkLossEvents() {}

              @SubscribeEvent
              public static void onDamage(LivingDamageEvent event) {
                  LivingEntity victim = event.getEntity();
                  if (!(victim.level() instanceof ServerLevel level)) return;
                  if (!ChunkLossConfig.ENABLED.get() || ChunkEraser.isPaused()) return;
                  if (ChunkLossConfig.PLAYERS_ONLY.get() && !(victim instanceof Player)) return;
                  if (event.getAmount() <= ChunkLossConfig.MIN_DAMAGE.get()) return;

                  ChunkPos center = new ChunkPos(victim.blockPosition());
                  int r = ChunkLossConfig.RADIUS_CHUNKS.get();
                  for (int dx = -r; dx <= r; dx++) {
                      for (int dz = -r; dz <= r; dz++) {
                          ChunkEraser.enqueue(level, new ChunkPos(center.x + dx, center.z + dz));
                      }
                  }
              }

              @SubscribeEvent
              public static void onServerTick(TickEvent.ServerTickEvent event) {
                  if (event.phase == TickEvent.Phase.END) {
                      ChunkEraser.tick();
                  }
              }

              @SubscribeEvent
              public static void onServerStopping(ServerStoppingEvent event) {
                  ChunkEraser.reset(); // statics survive between singleplayer worlds, so clean up
              }

              @SubscribeEvent
              public static void onRegisterCommands(RegisterCommandsEvent event) {
                  LiteralArgumentBuilder<CommandSourceStack> root = Commands.literal("chunkloss")
                          .requires(src -> src.hasPermission(2))
                          .then(Commands.literal("pause").executes(ctx -> {
                              ChunkEraser.setPaused(true);
                              ctx.getSource().sendSuccess(() -> Component.literal("Chunk Loss paused."), true);
                              return 1;
                          }))
                          .then(Commands.literal("resume").executes(ctx -> {
                              ChunkEraser.setPaused(false);
                              ctx.getSource().sendSuccess(() -> Component.literal("Chunk Loss resumed."), true);
                              return 1;
                          }))
                          .then(Commands.literal("cancel").executes(ctx -> {
                              int n = ChunkEraser.pendingCount();
                              ChunkEraser.cancelAll();
                              ctx.getSource().sendSuccess(() -> Component.literal("Cancelled " + n + " pending chunk erasure(s)."), true);
                              return n;
                          }))
                          .then(Commands.literal("status").executes(ctx -> {
                              String msg = "Chunk Loss is " + (ChunkEraser.isPaused() ? "PAUSED" : "active")
                                      + ", " + ChunkEraser.pendingCount() + " chunk(s) being erased.";
                              ctx.getSource().sendSuccess(() -> Component.literal(msg), false);
                              return 1;
                          }));
                  event.getDispatcher().register(root);
              }
          }
          CHUNKLOSS_EOF
          mkdir -p "$(dirname 'paper-plugin/settings.gradle.kts')"
          cat > 'paper-plugin/settings.gradle.kts' <<'CHUNKLOSS_EOF'
          plugins {
              // Lets Gradle auto-download JDK 21 if you don't have it installed
              id("org.gradle.toolchains.foojay-resolver-convention") version "0.7.0"
          }

          rootProject.name = "ChunkLoss"
          CHUNKLOSS_EOF
          mkdir -p "$(dirname 'paper-plugin/build.gradle.kts')"
          cat > 'paper-plugin/build.gradle.kts' <<'CHUNKLOSS_EOF'
          plugins {
              java
          }

          group = "com.chunkloss"
          version = "1.0.0"

          repositories {
              mavenCentral()
              maven("https://repo.papermc.io/repository/maven-public/")
          }

          dependencies {
              compileOnly("io.papermc.paper:paper-api:1.21.1-R0.1-SNAPSHOT")
          }

          java {
              toolchain.languageVersion.set(JavaLanguageVersion.of(21))
          }

          tasks.withType<JavaCompile> {
              options.encoding = "UTF-8"
          }

          tasks.processResources {
              inputs.property("version", project.version)
              filesMatching("plugin.yml") {
                  expand("version" to project.version)
              }
          }
          CHUNKLOSS_EOF
          mkdir -p "$(dirname 'paper-plugin/src/main/resources/plugin.yml')"
          cat > 'paper-plugin/src/main/resources/plugin.yml' <<'CHUNKLOSS_EOF'
          name: ChunkLoss
          version: '${version}'
          main: com.chunkloss.paper.ChunkLossPlugin
          api-version: '1.21'
          description: When a player takes damage, the chunk they are standing in is erased.
          commands:
            chunkloss:
              description: Control Chunk Loss
              usage: /chunkloss <pause|resume|cancel|status|reload>
              permission: chunkloss.admin
          permissions:
            chunkloss.admin:
              description: Use /chunkloss
              default: op
          CHUNKLOSS_EOF
          mkdir -p "$(dirname 'paper-plugin/src/main/resources/config.yml')"
          cat > 'paper-plugin/src/main/resources/config.yml' <<'CHUNKLOSS_EOF'
          # Master switch. Set to false to disable the plugin without removing it.
          enabled: true

          # true  = only damage to players erases chunks.
          # false = damage to ANY living entity does (cows, zombies... very destructive).
          players-only: true

          # Damage must be MORE than this to trigger. 0 = any damage at all.
          min-damage: 0.0

          # 0 = only the chunk you are standing in. 1 = that chunk plus its 8 neighbours (3x3), and so on.
          radius-chunks: 0

          # Horizontal layers erased per server tick, per chunk. Lower = smoother, higher = faster.
          # A full overworld chunk is 384 layers tall, so 16 takes about 1.2 seconds.
          layers-per-tick: 16

          # false = bedrock is left behind, so you land on the bedrock floor instead of falling into the void.
          remove-bedrock: false

          # Worlds where nothing is erased, e.g. ["world_nether"]
          disabled-worlds: []
          CHUNKLOSS_EOF
          mkdir -p "$(dirname 'paper-plugin/src/main/java/com/chunkloss/paper/ChunkLossPlugin.java')"
          cat > 'paper-plugin/src/main/java/com/chunkloss/paper/ChunkLossPlugin.java' <<'CHUNKLOSS_EOF'
          package com.chunkloss.paper;

          import org.bukkit.Chunk;
          import org.bukkit.Material;
          import org.bukkit.World;
          import org.bukkit.command.Command;
          import org.bukkit.command.CommandSender;
          import org.bukkit.entity.Entity;
          import org.bukkit.entity.LivingEntity;
          import org.bukkit.entity.Player;
          import org.bukkit.event.EventHandler;
          import org.bukkit.event.EventPriority;
          import org.bukkit.event.Listener;
          import org.bukkit.event.entity.EntityDamageEvent;
          import org.bukkit.plugin.java.JavaPlugin;

          import java.util.HashSet;
          import java.util.Iterator;
          import java.util.LinkedHashMap;
          import java.util.List;
          import java.util.Locale;
          import java.util.Map;
          import java.util.Set;
          import java.util.UUID;

          public final class ChunkLossPlugin extends JavaPlugin implements Listener {

              private record JobKey(UUID world, int cx, int cz) {}

              private static final class Job {
                  final World world;
                  final int cx, cz;
                  int nextY;

                  Job(World world, int cx, int cz) {
                      this.world = world;
                      this.cx = cx;
                      this.cz = cz;
                      this.nextY = world.getMaxHeight() - 1;
                  }
              }

              private final Map<JobKey, Job> jobs = new LinkedHashMap<>();
              private final Set<String> disabledWorlds = new HashSet<>();
              private boolean paused = false;

              private boolean enabled;
              private boolean playersOnly;
              private double minDamage;
              private int radius;
              private int layersPerTick;
              private boolean removeBedrock;

              @Override
              public void onEnable() {
                  saveDefaultConfig();
                  loadSettings();
                  getServer().getPluginManager().registerEvents(this, this);
                  getServer().getScheduler().runTaskTimer(this, this::tickJobs, 1L, 1L);
              }

              @Override
              public void onDisable() {
                  jobs.clear();
              }

              private void loadSettings() {
                  reloadConfig();
                  enabled = getConfig().getBoolean("enabled", true);
                  playersOnly = getConfig().getBoolean("players-only", true);
                  minDamage = Math.max(0.0, getConfig().getDouble("min-damage", 0.0));
                  radius = Math.max(0, Math.min(4, getConfig().getInt("radius-chunks", 0)));
                  layersPerTick = Math.max(1, Math.min(512, getConfig().getInt("layers-per-tick", 16)));
                  removeBedrock = getConfig().getBoolean("remove-bedrock", false);
                  disabledWorlds.clear();
                  List<String> list = getConfig().getStringList("disabled-worlds");
                  for (String name : list) disabledWorlds.add(name.toLowerCase(Locale.ROOT));
              }

              @EventHandler(priority = EventPriority.MONITOR, ignoreCancelled = true)
              public void onDamage(EntityDamageEvent event) {
                  if (!enabled || paused) return;
                  Entity entity = event.getEntity();
                  if (!(entity instanceof LivingEntity)) return;
                  if (playersOnly && !(entity instanceof Player)) return;
                  if (event.getFinalDamage() <= minDamage) return;

                  World world = entity.getWorld();
                  if (disabledWorlds.contains(world.getName().toLowerCase(Locale.ROOT))) return;

                  Chunk center = entity.getLocation().getChunk();
                  for (int dx = -radius; dx <= radius; dx++) {
                      for (int dz = -radius; dz <= radius; dz++) {
                          int cx = center.getX() + dx;
                          int cz = center.getZ() + dz;
                          jobs.computeIfAbsent(new JobKey(world.getUID(), cx, cz), k -> new Job(world, cx, cz));
                      }
                  }
              }

              private void tickJobs() {
                  if (jobs.isEmpty() || paused) return;

                  Iterator<Job> it = jobs.values().iterator();
                  while (it.hasNext()) {
                      Job job = it.next();
                      World world = job.world;

                      if (!world.isChunkLoaded(job.cx, job.cz)) { // chunk unloaded: drop the job
                          it.remove();
                          continue;
                      }

                      Chunk chunk = world.getChunkAt(job.cx, job.cz);
                      int minY = world.getMinHeight();
                      int done = 0;
                      while (done < layersPerTick && job.nextY >= minY) {
                          for (int x = 0; x < 16; x++) {
                              for (int z = 0; z < 16; z++) {
                                  org.bukkit.block.Block block = chunk.getBlock(x, job.nextY, z);
                                  Material type = block.getType();
                                  if (type.isAir()) continue;
                                  if (!removeBedrock && type == Material.BEDROCK) continue;
                                  block.setType(Material.AIR, false); // false = no physics updates
                              }
                          }
                          job.nextY--;
                          done++;
                      }

                      if (job.nextY < minY) it.remove();
                  }
              }

              @Override
              public boolean onCommand(CommandSender sender, Command command, String label, String[] args) {
                  String sub = args.length > 0 ? args[0].toLowerCase(Locale.ROOT) : "status";
                  switch (sub) {
                      case "pause" -> {
                          paused = true;
                          sender.sendMessage("Chunk Loss paused.");
                      }
                      case "resume" -> {
                          paused = false;
                          sender.sendMessage("Chunk Loss resumed.");
                      }
                      case "cancel" -> {
                          int n = jobs.size();
                          jobs.clear();
                          sender.sendMessage("Cancelled " + n + " pending chunk erasure(s).");
                      }
                      case "reload" -> {
                          loadSettings();
                          sender.sendMessage("Chunk Loss config reloaded.");
                      }
                      case "status" -> sender.sendMessage("Chunk Loss is " + (paused ? "PAUSED" : (enabled ? "active" : "disabled in config"))
                              + ", " + jobs.size() + " chunk(s) being erased.");
                      default -> {
                          sender.sendMessage("Usage: /" + label + " <pause|resume|cancel|status|reload>");
                          return false;
                      }
                  }
                  return true;
              }
          }
          CHUNKLOSS_EOF

      - name: Build Forge mod
        run: gradle -p forge-mod build --no-daemon

      - name: Build Paper plugin
        run: gradle -p paper-plugin build --no-daemon

      - uses: actions/upload-artifact@v4
        with:
          name: chunkloss-jars
          path: |
            forge-mod/build/libs/*.jar
            paper-plugin/build/libs/*.jar
