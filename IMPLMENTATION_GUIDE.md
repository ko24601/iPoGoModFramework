# iPoGoModFramework - Implementation Guide

This document explains the improvements made to the framework and provides guidance on how to complete the integration with actual iPoGo game functions.

## Overview of Improvements

The original framework contained several TODOs and simulation code that prevented actual functionality. This improved version provides:

1. **Better Hooking Architecture** - Clean method swizzling implementation templates
2. **Separation of Concerns** - Clearer code organization
3. **Configurable Behavior** - User preference system for catch rules
4. **Proper Memory Management** - Improved cleanup
5. **Extension Points** - Clear places to add actual game integration

## What Still Needs to be Done

To make this work with actual iPoGo, you need to:

### 1. Find the Actual iPoGo Functions to Hook

You'll need to identify these key functions in the iPoGo binary:

#### A. Pokemon Spawn Detection
Look for functions that:
- Are called when a Pokemon appears on the map
- Contain parameters like: species name, CP, IV values, shiny flag, gender
- Might be in classes like: `IPoyGoSpawnManager`, `MapController`, `EncounterManager`

Example signature to look for:
```objective-c
- (void)handlePokemonSpawn:(NSString *)speciesName 
                            cp:(int)cp 
                       ivAttack:(float)ivAttack 
                      ivDefense:(float)ivDefense 
                         ivHP:(float)ivHP 
                       isShiny:(BOOL)isShiny 
                       gender:(NSString *)gender;
```

#### B. Catch Sequence Execution
Look for functions that:
- Are called when the user throws a ball
- Contain parameters for berry type and ball type
- Actually perform the catch animation and communicate with servers

Example signature to look for:
```objective-c
- (void)performCatchWithBerry:(NSString *)berryType 
                        andBall:(NSString *)ballType;
```

#### C. Additional Functions for State Detection
To properly implement the state machine, you might want to hook:
- Walking/bewegung detection
- Battle start/end detection
- Buddy interaction detection
- Inventory events

### 2. Replace the Template Hooks

In `OverlayDylib_Improved.m`, replace the commented-out hook installation code in `installGameHooks()` with actual method swizzling.

Example:
```objective-c
static void installGameHooks(void) {
    if (hooksInstalled) return;

    // Find and hook spawn detection
    Class spawnDetectorClass = NSClassFromString(@"ActualIPoyGoSpawnClass");
    if (spawnDetectorClass) {
        Method originalSpawnMethod = class_getInstanceMethod(spawnDetectorClass, 
            @selector(actualSpawnMethodName:cp:ivAttack:ivDefense:ivHP:isShiny:gender:));
        if (originalSpawnMethod) {
            original_handlePokemonSpawn = (void (*)(id, SEL, NSString *, int, float, float, float, BOOL, NSString *))method_getImplementation(originalSpawnMethod);
            method_setImplementation(originalSpawnMethod, (IMP)handlePokemonSpawnHooked);
            NSLog(@"Successfully hooked spawn detection");
        }
    }

    // Find and hook catch sequence
    Class catchManagerClass = NSClassFromString(@"ActualIPoyGoCatchClass");
    if (catchManagerClass) {
        Method originalCatchMethod = class_getInstanceMethod(catchManagerClass, 
            @selector(actualCatchMethodWithBerry:andBall:));
        if (originalCatchMethod) {
            original_performCatchSequence = (void (*)(id, SEL, NSString *, NSString *))method_getImplementation(originalCatchMethod);
            method_setImplementation(originalCatchMethod, (IMP)performCatchSequenceHooked);
            NSLog(@"Successfully hooked catch sequence");
        }
    }

    hooksInstalled = YES;
}
```

### 3. Implement Actual State Detection

To make the state machine accurate, consider hooking additional functions:

- **Walking Detection**: Hook location update or step counting functions
- **Battle Detection**: Hook Team GO Rocket battle start/end functions
- **Buddy Care**: Hook buddy interaction completion functions
- **Inventory Events**: Hook item use/evolution events

### 4. Read Actual Game Data (Optional Enhancement)

For a truly advanced implementation, you could:
- Read player stats directly from game memory
- Observe iPoGo notifications for state changes
- Hook into inventory systems for accurate stardust/XP tracking

## Configuration System

The improved version includes a simple catch preference system:

```objective-c
typedef NS_ENUM(NSUInteger, CatchPreference) {
    CatchPreferenceMaxIV,     // Prioritize high IV Pokemon
    CatchPreferenceMaxCP,     // Prioritize high CP Pokemon
    CatchPreferenceCandy,     // Always use Pinap for candy farming
    CatchPreferenceShinyOnly  // Only catch shiny Pokemon
};

static CatchPreference userCatchPreference = CatchPreferenceMaxIV;
```

To make this user-configurable, you would:
1. Add a settings menu to the overlay
2. Save preferences to NSUserDefaults
3. Read the preference when making catch decisions

## Building Instructions

Once you have access to a macOS environment:

1. Replace `OverlayDylib.m` with `OverlayDylib_Improved.m`
2. Replace `OverlayDylib.h` with `OverlayDylib_Improved.h`
3. Update the build script if needed (should work with existing build_dylib.sh)
4. Build the dylib: `./build_dylib.sh`
5. Use the resulting dylib with `build_ipa.sh`

## Finding the Actual iPoGo Functions

Here are some strategies to find the functions you need to hook:

### Using Class-Dump or Similar Tools
1. Download a decrypted iPoGo IPA
2. Extract the executable from Payload/iPoGo.app/iPoGo
3. Use class-dump or similar to generate headers
4. Search for relevant method names

### Using Runtime Inspection
1. Create a simple debugging tweak that logs all classes/methods
2. Look for patterns in the logs when Pokemon appear or catches occur

### Common Patterns to Search For
- Method names containing: "Spawn", "Encounter", "Appear"
- Method names containing: "Catch", "Throw", "Ball"
- Parameters matching: species (string), cp (int), ivs (float), shiny (BOOL)
- Classes with names containing: "Map", "Encounter", "Spawn", "Catch", "Battle"

## Safety and stealth considerations

1. **Randomize Timing**: Add small random delays to avoid perfect automation patterns
2. **Human-like Behavior**: Occasionally skip catches or use different balls
3. **Rate Limiting**: Don't process spawns too quickly
4. **Error Handling**: Gracefully handle cases where hooks fail
5. **Version Compatibility**: Check game version and adapt hooks accordingly

## Testing Without Actual Hooks

The improved version still includes the spawn simulation for testing UI components:
- The simulation creates a fake spawn every 30 seconds
- This allows testing of the approval modal, HUD, and catch flow
- Remember to DISABLE this when implementing real hooks by commenting out `[self startSpawnSimulation];` in `initializeOverlay`

## Troubleshooting

If the dylib loads but nothing happens:
1. Check console logs for your NSLog statements
2. Verify hooks are being installed (look for "Successfully hooked" messages)
3. Ensure you're hooking the correct class/method names
4. Check that the dylib is properly injected into the executable
5. Make sure the device trusts your developer certificate

If you get crashes:
1. Verify method signatures match exactly
2. Ensure you're calling the original function when appropriate
3. Check for threading issues (all UI must be on main thread)
4. Validate that parameters aren't nil when expected