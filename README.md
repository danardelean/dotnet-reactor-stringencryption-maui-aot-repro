# .NET Reactor v7.5 — String Encryption generates invalid IL on Mono FullAOT (Android MAUI)

Minimal reproduction of a `System.InvalidProgramException` that occurs when
`-stringencryption 1` is applied to a .NET 10 MAUI Android Release build.
Mono FullAOT rejects the IL Reactor emits for one of its string-decryption
helper methods (dead-code block with an unreachable stack state).

The **symbol-renaming only** build (`-obfuscation 1 -stringencryption 0`) works.
Adding `-stringencryption 1` (with or without `-obfuscation`, with or without
`-mono 1`) crashes the app during `MauiApplication.OnCreate` — before any
user code has a chance to run.

## Environment

| | |
|---|---|
| .NET SDK | 10.0.201 |
| Android SDK workload | `Microsoft.Android.Sdk.Darwin` 36.1.43 |
| MAUI | 10.0.51 |
| .NET Reactor | v7.5.0.0 — Full Version |
| Host | macOS 15 (Apple Silicon) |
| Device | Android emulator, Pixel_9, API 36, arm64-v8a |

## Project shape

Just a `dotnet new maui` template, trimmed to `net10.0-android`, with:

- **`MyOptions.cs`**: a class whose default ctor assigns three string literal
  fields (these get encrypted by Reactor).
- **`OptionsSingleton<T> where T : new()`**: a wrapper that calls
  `System.Activator.CreateInstance<T>()` in its ctor.
- **`MauiProgram.cs`**: registers `OptionsSingleton<MyOptions>` as a DI
  singleton.
- **`App.xaml.cs`**: takes `OptionsSingleton<MyOptions>` via constructor
  injection, so DI resolves it during `MauiApplication.OnCreate()`.

## How to reproduce

```bash
# 1. Baseline — works on emulator
dotnet publish -c Release -f net10.0-android \
    -p:DotNetReactorEnabled=false -p:AndroidPackageFormats=apk

# 2. Reactor build — crashes on emulator
dotnet publish -c Release -f net10.0-android \
    -p:DotNetReactorEnabled=true \
    -p:DotNetReactorCmd=/path/to/dotNET_Reactor.Console \
    -p:AndroidPackageFormats=apk

# Install + launch
adb install -r bin/Release/net10.0-android/publish/com.companyname.reactorrepro-Signed.apk
adb shell am start -n com.companyname.reactorrepro/crc64e8c8962d20e8f9c0.MainActivity
adb logcat -s AndroidRuntime
```

(The MainActivity class name uses the package-hash CRC; adjust if yours differs.
Run `aapt dump badging <apk> | grep launchable-activity` to find it.)

## Reactor flags used in the crashing build

See `dotnet_reactor.targets`:

```
-licensed
-mono 1                       ← Android targets Mono (FullAOT)
-stringencryption 1           ← THE FEATURE THAT TRIGGERS THE CRASH
-obfuscation 1
-obfuscate_public_types 0
-control_flow 0               ← disabled (also crashes if enabled, separate issue)
-antitamp 0
-suppressildasm 0             ← disabled (Mono AOT can't resolve SuppressIldasmAttribute)
-resourceencryption 0
-necrobit 0
-hide_calls 0
-virtualization 0
-nativeexe 0
-exclude_enums 1
-mapping_file 1
-compression 0
-invalid_metadata 0
-embed 0
-merge 0
-incremental_obfuscation 1
```

## Observed crash — the real root cause

In this minimal repro, Mono surfaces the true inner exception (in our large
app the `TargetInvocationException` wrapper obscures it):

```
FATAL EXCEPTION: main
android.runtime.JavaProxyThrowable: [System.InvalidProgramException]: Invalid IL code in
    LIKCEKLPJGFLBICDCNPHGANDLBGFGNJDEDPF.GFBGAMFPLEDLAABJKOIPOFFMKLLKJJDPOJLM
    :NFGICIGBCDHEMDLDMPEHJFBHIIBJAOMNAFKP (System.IO.Stream): IL_0064: stloc 5

    at LIKCEKLPJGFLBICDCNPHGANDLBGFGNJDEDPF.GFBGAMFPLEDLAABJKOIPOFFMKLLKJJDPOJLM.LGFICOJCEDNCDBGHPGKOJPBMAGHFKCMNGIEM
    at ReactorRepro.MauiProgram+<>c.IEDEMCOJHHLIDHJOKNDBAPLPCIOPMDGMFLFO
    at Microsoft.Maui.Hosting.FontsMauiAppBuilderExtensions+FontsRegistration.AddFonts
    at Microsoft.Maui.Hosting.FontsMauiAppBuilderExtensions+FontInitializer.Initialize
    at Microsoft.Maui.MauiContextExtensions.InitializeAppServices
    at Microsoft.Maui.Hosting.MauiAppBuilder.Build
    at ReactorRepro.MauiProgram.CreateMauiApp
    at ReactorRepro.MainApplication.CreateMauiApp
    at Microsoft.Maui.MauiApplication.OnCreate
    at Android.App.Application.n_OnCreate
    ...
```

### The real issue — dead code with unreachable stack state

`ikdasm` on the obfuscated assembly (see `ReactorRepro.il`, extract in
`invalid-il-snippet.txt`) shows the offending method:

```
.method private hidebysig static void
    NFGICIGBCDHEMDLDMPEHJFBHIIBJAOMNAFKP(IO.Stream ' ') cil managed noinlining
{
    // Code size 10477 (0x28ed)
    .maxstack 6
    .locals init (int32 V_0, int32 V_1, int32 V_2, int32 V_3, int32 V_4,
                  uint8[] V_5, int32 V_6, int32 V_7, uint8[] V_8,
                  uint8[] V_9, int32 V_10, uint8[] V_11, int32 V_12,
                  IO.BinaryReader V_13)

    IL_0000:  ldc.i4     0x2
    IL_0005:  stloc      V_7
    IL_0009:  ldloc      V_7
    IL_000d:  switch     ( IL_0031, IL_0032, IL_28cb )
    IL_001e:  ldloc      V_7
    IL_0022:  ldc.i4     0x3de
    IL_0027:  beq        IL_0009
    IL_002c:  br         IL_0032
    IL_0031:  ret
    IL_0032:  nop
    .try
    {
        IL_0033:  ldloc.s    V_13
        IL_0035:  callvirt   IO.BinaryReader::get_BaseStream()
        IL_003a:  ldc.i4.0
        IL_003b:  conv.i8
        IL_003c:  callvirt   IO.Stream::set_Position(int64)
        IL_0041:  ldc.i4     0xcf
        IL_0046:  br         IL_005d          ; jumps to IL_005d with [int32] on stack

        IL_004b:  br         IL_0059          ; ← no predecessor (dead)
        IL_0050:  ldc.i4     0x0              ; ← no predecessor (dead)
        IL_0055:  stloc      V_6              ; <-- "Invalid IL code ... stloc 6"
        IL_0059:  ldloc      V_6              ; branch target of IL_004b
        IL_005d:  switch     ( ... ~270 targets ... )
        ...
```

The instructions at IL_004b / IL_0050 / IL_0055 have no reachable
control-flow predecessor (IL_0046 is an unconditional `br IL_005d` and
nothing else jumps into IL_004b or IL_0050). Mono's FullAOT IL verifier
performs stack-state tracking per ECMA-335 §III.1.7.1; when it encounters
`stloc V_6` at IL_0055 with an empty inferred evaluation stack state, it
rejects the method as invalid.

RyuJIT on the .NET desktop host is more permissive — it silently drops
unreachable basic blocks — so the same assembly runs fine on a console host,
which is probably why this bug slipped through internal testing.

### Why our larger app showed a different (misleading) symptom

In our main TAMMMobileX application the crash happens inside a class ctor
that the DI container invokes via `Activator.CreateInstance<T>()`. The
reflection path wraps the `InvalidProgramException` in a
`TargetInvocationException`, and a Mono runtime assertion
(`mono_unhandled_exception_internal`, `object.c:4447`) fires before the
inner exception's details can be surfaced — so logcat only shows
`Arg_TargetInvocationException` with `member:(null)`. That made the bug look
like a problem specific to `Activator.CreateInstance<T>()`, when in fact
the invalid IL would fire from *any* call to an encrypted-string accessor
in FullAOT. The `ConfigureFonts` lambda in this minimal repro hits it
without going through reflection, so Mono surfaces the real exception.

## What we narrowed down

| Configuration | Outcome |
|---|---|
| No Reactor | ✅ Works |
| `-obfuscation 1`, everything else off | ✅ Works |
| `-stringencryption 1 -obfuscation 1 -mono 1` | ❌ `InvalidProgramException` |
| `-stringencryption 1 -obfuscation 0 -mono 1` | ❌ `InvalidProgramException` |
| `-stringencryption 1 -obfuscation 1` (no `-mono`) | ❌ `InvalidProgramException` |

Isolating to **just string encryption** is enough to trigger the crash —
the `-mono 1` flag makes no difference, nor does toggling `-obfuscation`.

Worth noting:
- The encrypted `.mresource` is present in the assembly.
- The assembly decompiles correctly with ILSpy (decompiler doesn't verify IL).
- The assembly runs fine on **net10.0** console host (RyuJIT is more
  permissive about the invalid IL pattern).
- `ikdasm`/`ildasm` confirm the `.locals init (…)` declaration is short by
  at least one slot relative to the `stloc N` instructions the method uses.

Running on the emulator is enough to reproduce; no specific device hardware
or Google Play Integrity behavior is involved.

## Files

```
ReactorRepro.csproj        .NET 10 MAUI Android project (net10.0-android only)
MauiProgram.cs             Registers OptionsSingleton<MyOptions> in DI
App.xaml.cs                Resolves it via ctor injection (triggers crash)
MyOptions.cs               The options class + OptionsSingleton<T>
dotnet_reactor.targets     MSBuild integration (AfterTargets="CopyFilesToOutputDirectory")
```

## Request

Is this a known incompatibility with Mono FullAOT? Is there a supported way
to keep `-stringencryption 1` enabled for Android MAUI Release builds while
still allowing types to be instantiated via `Activator.CreateInstance<T>()`?
