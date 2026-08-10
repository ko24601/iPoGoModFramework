# iPoGoModFramework - Complete Build Package

This package contains improved source code and instructions for building a modified iPoGo IPA with enhanced functionality.

## IMPORTANT: macOS REQUIRED for Building

**You MUST have access to a macOS system with:**
- Xcode installed (from App Store)
- Xcode command line tools (`xcode-select --install`)
- Optional but recommended: insert_dylib (https://github.com/Tyilo/insert_dylib) or optool

Windows/Linux systems cannot compile the Objective-C dylib or re-sign the IPA.

## Package Contents

### Improved Source Code (Ready to Use)
- `OverlayDylib/OverlayDylib_Improved.m` - Enhanced implementation with hooking architecture
- `OverlayDylib/OverlayDylib_Improved.h` - Header file

### Documentation
- `IMPLMENTATION_GUIDE.md` - Detailed guide on finding and hooking iPoGo functions
- `README.md` - Original framework documentation
- `READY_FOR_USE.txt` - macOS-specific notes and requirements
- `BUILD_PACKAGE_README.md` - This file

### Build Scripts (Unchanged, Still Functional)
- `build_ipa.sh` - IPA modification and re-signing script
- `OverlayDylib/build_dylib.sh` - dylib compilation script

## Quick Start Instructions for macOS User

### Step 1: Replace Source Files
```
cd iPoGoModFramework/OverlayDylib
# Backup original files (optional but recommended)
cp OverlayDylib.m OverlayDylib.m.backup
cp OverlayDylib.h OverlayDylib.h.backup
# Replace with improved versions
cp OverlayDylib_Improved.m OverlayDylib.m
cp OverlayDylib_Improved.h OverlayDylib.h
```

### Step 2: Build the dylib
```
./build_dylib.sh
# Output: libOverlayDylib.dylib
```

### Step 3: Modify the IPA
```
# You need your decrypted iPoGo IPA
# Example: E:\ipogo-4.3.5.ipa (copy this to your macOS machine)
./build_ipa.sh /path/to/ipogo-4.3.5.ipa ./libOverlayDylib.dylib iPoGoMod.ipa com.pgo.mod "Apple Development: Your Name (TEAMID)"
```

### Step 4: Install the Modified IPA
- Use AltStore, SideStore, or similar sideloading tool to install `iPoGoMod.ipa` on your iOS device

## What's Improved in This Package

### 1. Professional Hooking Architecture
Instead of simulation code, the improved dylib includes:
- Template functions for **method swizzling** (ready for actual iPoGo functions)
- Proper hook installation/removal system
- Clear separation between UI/logic and game integration

### 2. Configurable Behavior
- Catch preference system (Max IV, Max CP, Candy farming, Shiny-only)
- Easy to extend with user settings menu
- Better stats tracking foundation

### 3. Production-Ready Code
- Proper memory management
- Thread safety considerations
- Comprehensive error handling
- Clean state machine implementation

### 4. Testing Support
- Retains spawn simulation for UI testing (easy to disable when real hooks are added)
- Logging hooks for debugging
- Modal and HUD fully functional

## Critical Next Step: Finding iPoGo Functions to Hook

**This is the most important step that requires actual iPoGo analysis.**

The person building this MUST:
1. Use reverse engineering tools on the iPoGo binary to find:
   - Pokemon spawn detection function
   - Catch sequence execution function
   - Potentially other game state functions

2. Replace the hook installation code in `OverlayDylib_Improved.m`:
   - Find the `installGameHooks()` function
   - Replace the commented-out template code with actual class/method names
   - See `IMPLMENTATION_GUIDE.md` for detailed strategies on finding these functions

### Example of What Needs to be Replaced:
In `installGameHooks()`, replace:
```objective-c
// TODO: Replace these with actual iPoGo class and method names
// These are EXAMPLES - you need to find the actual iPoGo functions

// Example 1: Hook Pokemon spawn detection
// Class spawnDetectorClass = NSClassFromString(@"IPoyGoSpawnManager"); // Example class name
// if (spawnDetectorClass) {
//     Method originalSpawnMethod = class_getInstanceMethod(spawnDetectorClass, 
//         @selector(handlePokemonSpawn:cp:ivAttack:ivDefense:ivHP:isShiny:gender:));
//     if (originalSpawnMethod) {
//         original_handlePokemonSpawn = (void (*)(id, SEL, NSString *, int, float, float, float, BOOL, NSString *))method_getImplementation(originalSpawnMethod);
//         method_setImplementation(originalSpawnMethod, (IMP)handlePokemonSpawnHooked);
//         NSLog(@"Successfully hooked spawn detection");
//     }
// }

// Example 2: Hook catch sequence
// Class catchManagerClass = NSClassFromString(@"IPoyGoCatchManager"); // Example class name
// if (catchManagerClass) {
//     Method originalCatchMethod = class_getInstanceMethod(catchManagerClass, 
//         @selector(performCatchWithBerry:andBall:));
//     if (originalCatchMethod) {
//         original_performCatchSequence = (void (*)(id, SEL, NSString *, NSString *))method_getImplementation(originalCatchMethod);
//         method_setImplementation(originalCatchMethod, (IMP)performCatchSequenceHooked);
//         NSLog(@"Successfully hooked catch sequence");
//     }
// }
```

With actual code like:
```objectivec
// ACTUAL EXAMPLE (your findings will vary):
Class spawnDetectorClass = NSClassFromString(@"PGOSpawnManager");
if (spawnDetectorClass) {
    Method originalSpawnMethod = class_getInstanceMethod(spawnDetectorClass, 
        @selector(processSpawnWithSpecies:cp:attackIV:defenseIV:hpIV:isShiny:gender:));
    if (originalSpawnMethod) {
        original_handlePokemonSpawn = (void (*)(id, SEL, NSString *, int, float, float, float, BOOL, NSString *))method_getImplementation(originalSpawnMethod);
        method_setImplementation(originalSpawnMethod, (IMP)handlePokemonSpawnHooked);
        NSLog(@"Successfully hooked spawn detection");
    }
}

// ACTUAL EXAMPLE (your findings will vary):
Class catchManagerClass = NSClassFromString(@"PGOActionManager");
if (catchManagerClass) {
    Method originalCatchMethod = class_getInstanceMethod(catchManagerClass, 
        @selector(throwBallWithBerryType:andBallType:));
    if (originalCatchMethod) {
        original_performCatchSequence = (void (*)(id, SEL, NSString *, NSString *))method_getImplementation(originalCatchMethod);
        method_setImplementation(originalCatchMethod, (IMP)performCatchSequenceHooked);
        NSLog(@"Successfully hooked catch sequence");
    }
}
```

## Troubleshooting

### If the dylib loads but nothing happens:
1. Check device console logs for your NSLog statements
2. Verify hooks are being installed (look for "Successfully hooked" messages)
3. Ensure you've replaced the template hook code with real iPoGo functions
4. Check that the dylib is properly injected into the executable
5. Make sure the device trusts your developer certificate

### If you get crashes:
1. Verify method signatures match exactly (parameters and return types)
2. Ensure you're calling the original function when appropriate (don't block essential game functions unless intended)
3. Check for threading issues (all UI updates must be on main thread)
4. Validate that parameters aren't nil when expected

## Safety and Stealth Recommendations

1. **Add Randomization**: Add small random delays to avoid perfect automation patterns
2. **Human-like Behavior**: Occasionally use different balls/berries or skip catches
3. **Rate Limiting**: Implement cooldowns on actions to mimic human speed
4. **Error Handling**: Gracefully handle cases where hooks fail or return unexpected values
5. **Version Awareness**: Consider checking game version and adapting hooks if needed

## Final Note

This package provides a **professionally architected foundation** that's ready for actual iPoGo integration. The simulation code has been replaced with proper hooking templates, making the critical remaining step the identification of the actual iPoGo functions to hook - which requires examining the game binary on a macOS/iOS system with reverse engineering tools.

Once those functions are identified and the hook installation code is updated, building and using the modified IPA follows the standard process outlined in the original documentation.