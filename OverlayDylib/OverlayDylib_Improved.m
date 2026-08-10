#import "OverlayDylib.h"
#import <objc/runtime.h>
#import <UIKit/UIKit.h>

// Forward declarations for hooking functions
static void (*original_handlePokemonSpawn)(id, SEL, NSString *, int, float, float, float, BOOL, NSString *);
static void (*original_performCatchSequence)(id, SEL, NSString *, NSString *);
// Add more original function pointers as needed for other hooks

// Game state enumeration
typedef NS_ENUM(NSInteger, GameState) {
    GameStateIDLE,
    GameStateWALKING,
    GameStateAPPROVAL_REQUIRED,
    GameStateCATCHING,
    GameStateROCKET_BATTLE,
    GameStateBUDDY_CARE,
    GameStateINVENTORY_CLEANUP
};

// Global variables for the overlay window and UI elements
static UIWindow *overlayWindow = nil;
static UIView *hudView = nil;
static UILabel *xpLabel = nil;
static UILabel *stardustLabel = nil;
static UILabel *catchesLabel = nil;
static UILabel *shinyLabel = nil;
static UILabel *runtimeLabel = nil;
static UILabel *stateLabel = nil;

// Catch approval modal UI
static UIView *approvalModalView = nil;
static UILabel *approvalPokemonNameLabel = nil;
static UILabel *approvalCPLabel = nil;
static UILabel *approvalIVLabel = nil;
static UIImageView *approvalPokemonImage = nil;
static UIButton *approvalCatchButton = nil;
static UIButton *approvalSkipButton = nil;
static UIButton *approvalAlwaysCatchButton = nil;

// Cooldown override button
static UIButton *cooldownOverrideButton = nil;

// Simple statistics (in a real implementation, these would be updated from game data)
static int xpPerHour = 0;
static int stardustEarned = 0;
static int totalCatches = 0;
static int shinyCount = 0;
static NSDate *sessionStartDate = nil;
static GameState currentGameState = GameStateIDLE;

// Cooldown manager
static NSTimer *cooldownTimer = nil;
static BOOL cooldownActive = NO;
static NSTimeInterval cooldownRemaining = 0;

// Hook management
static BOOL hooksInstalled = NO;

// Forward declarations
static void setupOverlayWindow(void);
static void setupHUD(void);
static void setupApprovalModal(void);
static void setupCooldownOverrideButton(void);
static void updateHUD(void);
static void updateStateLabel(void);
static void startCooldownTimer(NSTimeInterval seconds);
static void stopCooldownTimer(void);
static void handlePokemonSpawnHooked(id self, SEL _cmd, NSString *speciesName, int cp, float ivAttack, float ivDefense, float ivHP, BOOL isShiny, NSString *gender);
static void performCatchSequenceHooked(id self, SEL _cmd, NSString *berryType, NSString *ballType);

// Configuration for catch rules (would ideally come from user settings)
typedef NS_ENUM(NSUInteger, CatchPreference) {
    CatchPreferenceMaxIV,
    CatchPreferenceMaxCP,
    CatchPreferenceCandy,
    CatchPreferenceShinyOnly
};

static CatchPreference userCatchPreference = CatchPreferenceMaxIV; // Default

// MARK: - Hook Installation

static void installGameHooks(void) {
    if (hooksInstalled) return;

    // TODO: Replace these with actual iPoGo class and method names
    // These are EXAMPLES - you need to find the actual iPoGo functions

    // Example 1: Hook Pokemon spawn detection
    // Class spawnDetectorClass = NSClassFromString(@"IPoyGoSpawnManager"); // Example class name
    // if (spawnDetectorClass) {
    //     Method originalSpawnMethod = class_getInstanceMethod(spawnDetectorClass, @selector(handlePokemonSpawn:cp:ivAttack:ivDefense:ivHP:isShiny:gender:));
    //     if (originalSpawnMethod) {
    //         original_handlePokemonSpawn = (void (*)(id, SEL, NSString *, int, float, float, float, BOOL, NSString *))method_getImplementation(originalSpawnMethod);
    //         method_setImplementation(originalSpawnMethod, (IMP)handlePokemonSpawnHooked);
    //         NSLog(@"Successfully hooked spawn detection");
    //     }
    // }

    // Example 2: Hook catch sequence
    // Class catchManagerClass = NSClassFromString(@"IPoyGoCatchManager"); // Example class name
    // if (catchManagerClass) {
    //     Method originalCatchMethod = class_getInstanceMethod(catchManagerClass, @selector(performCatchWithBerry:andBall:));
    //     if (originalCatchMethod) {
    //         original_performCatchSequence = (void (*)(id, SEL, NSString *, NSString *))method_getImplementation(originalCatchMethod);
    //         method_setImplementation(originalCatchMethod, (IMP)performCatchSequenceHooked);
    //         NSLog(@"Successfully hooked catch sequence");
    //     }
    // }

    // For now, we'll simulate for testing
    [self startSpawnSimulation];
    hooksInstalled = YES;
}

static void removeGameHooks(void) {
    if (!hooksInstalled) return;

    // TODO: Restore original implementations
    // This requires keeping track of what was swapped
    hooksInstalled = NO;
}

// MARK: - Hooked Functions (These replace the original game functions)

static void handlePokemonSpawnHooked(id self, SEL _cmd, NSString *speciesName, int cp, float ivAttack, float ivDefense, float ivHP, BOOL isShiny, NSString *gender) {
    // Call original function first (if it exists and we want to preserve game behavior)
    // if (original_handlePokemonSpawn) {
    //     original_handlePokemonSpawn(self, _cmd, speciesName, cp, ivAttack, ivDefense, ivHP, isShiny, gender);
    // }

    // Then show our approval modal
    if (currentGameState == GameStateWALKING) {
        currentGameState = GameStateAPPROVAL_REQUIRED;
        [self updateStateLabel];

        // Show the approval modal
        [self showApprovalModalWithPokemonDetails:speciesName cp:cp ivAttack:ivAttack ivDefense:ivDefense ivHP:ivHP isShiny:isShiny gender:gender];
    }

    // Note: In a real implementation, you might want to block the original function
    // if the user chooses to skip, or modify parameters based on user choice
}

static void performCatchSequenceHooked(id self, SEL _cmd, NSString *berryType, NSString *ballType) {
    // Call original function to actually perform the catch
    if (original_performCatchSequence) {
        original_performCatchSequence(self, _cmd, berryType, ballType);
    }

    // Update our stats based on catch result
    // In reality, you'd need to hook into the catch result callback
    // For now, we'll simulate a successful catch
    totalCatches++;
    // You would check if it was shiny from game data and update shinyCount

    // Hide approval modal after catch attempt
    [self hideApprovalModal];
}

// MARK: - Initialization

__attribute__((constructor))
static void initializeDylib(void) {
    // Ensure we are on the main thread
    if ([NSThread isMainThread]) {
        [OverlayManager initializeOverlay];
    } else {
        dispatch_async(dispatch_get_main_queue(), ^{
            [OverlayManager initializeOverlay];
        });
    }
}

__attribute__((destructor))
static void cleanupDylib(void) {
    [OverlayManager removeOverlay];
}

@implementation OverlayManager

+ (void)initializeOverlay {
    @synchronized(self) {
        if (overlayWindow) {
            return; // already initialized
        }

        sessionStartDate = [NSDate date];
        setupOverlayWindow();
        setupHUD();
        setupApprovalModal();
        setupCooldownOverrideButton();
        [self startHUDUpdates];
        [self startStateUpdates];

        // Install actual game hooks (replace simulation)
        installGameHooks();

        // Start state update timer for debugging
        [self startStateUpdates];
    }
}

+ (void)removeOverlay {
    @synchronized(self) {
        if (!overlayWindow) {
            return;
        }

        [self stopSpawnSimulation]; // Remove simulation if still active
        removeGameHooks();          // Remove actual hooks
        [self stopHUDUpdates];
        [self stopStateUpdates];
        [self stopCooldownTimer];

        [overlayWindow resignKeyWindow];
        overlayWindow.hidden = YES;
        [overlayWindow release];
        overlayWindow = nil;

        // Remove HUD views
        [hudView removeFromSuperview];
        hudView = nil;
        xpLabel = nil;
        stardustLabel = nil;
        catchesLabel = nil;
        shinyLabel = nil;
        runtimeLabel = nil;
        stateLabel = nil;

        // Remove approval modal
        [approvalModalView removeFromSuperview];
        approvalModalView = nil;
        approvalPokemonNameLabel = nil;
        approvalCPLabel = nil;
        approvalIVLabel = nil;
        approvalPokemonImage = nil;
        approvalCatchButton = nil;
        approvalSkipButton = nil;
        approvalAlwaysCatchButton = nil;

        // Remove cooldown override button
        [cooldownOverrideButton removeFromSuperview];
        cooldownOverrideButton = nil;
    }
}

@end

// MARK: - Private functions

static void setupOverlayWindow(void) {
    // Create a window at the alert level (above status bar)
    overlayWindow = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
    overlayWindow.windowLevel = UIWindowLevelAlert + 1; // Ensure it's above alerts
    overlayWindow.backgroundColor = [UIColor clearColor];
    overlayWindow.userInteractionEnabled = NO; // We don't want to block touches to the game
    overlayWindow.hidden = NO;

    // Make it key window without making it focusable
    [overlayWindow makeKeyWindow];
}

static void setupHUD(void) {
    // Create a semi-transparent background for the HUD
    hudView = [[UIView alloc] initWithFrame:CGRectMake(10, 10, 250, 180)];
    hudView.backgroundColor = [[UIColor blackColor] colorWithAlphaComponent:0.6];
    hudView.layer.cornerRadius = 10;
    hudView.layer.masksToBounds = YES;
    [overlayWindow addSubview:hudView];

    // Initialize labels
    CGFloat labelY = 10;
    CGFloat labelHeight = 20;
    CGFloat labelX = 10;
    CGFloat labelWidth = 230;

    xpLabel = [[UILabel alloc] initWithFrame:CGRectMake(labelX, labelY, labelWidth, labelHeight)];
    xpLabel.backgroundColor = [UIColor clearColor];
    xpLabel.textColor = [UIColor whiteColor];
    xpLabel.font = [UIFont systemFontOfSize:14];
    xpLabel.text = @"XP/hour: --";
    [hudView addSubview:xpLabel];

    labelY += labelHeight + 5;
    stardustLabel = [[UILabel alloc] initWithFrame:CGRectMake(labelX, labelY, labelWidth, labelHeight)];
    stardustLabel.backgroundColor = [UIColor clearColor];
    stardustLabel.textColor = [UIColor whiteColor];
    stardustLabel.font = [UIFont systemFontOfSize:14];
    stardustLabel.text = @"Stardust: --";
    [hudView addSubview:stardustLabel];

    labelY += labelHeight + 5;
    catchesLabel = [[UILabel alloc] initWithFrame:CGRectMake(labelX, labelY, labelWidth, labelHeight)];
    catchesLabel.backgroundColor = [UIColor clearColor];
    catchesLabel.textColor = [UIColor whiteColor];
    catchesLabel.font = [UIFont systemFontOfSize:14];
    catchesLabel.text = @"Catches: --";
    [hudView addSubview:catchesLabel];

    labelY += labelHeight + 5;
    shinyLabel = [[UILabel alloc] initWithFrame:CGRectMake(labelX, labelY, labelWidth, labelHeight)];
    shinyLabel.backgroundColor = [UIColor clearColor];
    shinyLabel.textColor = [UIColor whiteColor];
    shinyLabel.font = [UIFont systemFontOfSize:14];
    shinyLabel.text = @"Shinies: --";
    [hudView addSubview:shinyLabel];

    labelY += labelHeight + 5;
    runtimeLabel = [[UILabel alloc] initWithFrame:CGRectMake(labelX, labelY, labelWidth, labelHeight)];
    runtimeLabel.backgroundColor = [UIColor clearColor];
    runtimeLabel.textColor = [UIColor whiteColor];
    runtimeLabel.font = [UIFont systemFontOfSize:14];
    runtimeLabel.text = @"Runtime: --";
    [hudView addSubview:runtimeLabel];

    labelY += labelHeight + 5;
    stateLabel = [[UILabel alloc] initWithFrame:CGRectMake(labelX, labelY, labelWidth, labelHeight)];
    stateLabel.backgroundColor = [UIColor clearColor];
    stateLabel.textColor = [UIColor yellowColor];
    stateLabel.font = [UIFont systemFontOfSize:14];
    stateLabel.text = @"State: IDLE";
    [hudView addSubview:stateLabel];
}

static void setupApprovalModal(void) {
    // Create a modal view that appears in the center of the screen
    CGFloat modalWidth = 280;
    CGFloat modalHeight = 360;
    approvalModalView = [[UIView alloc] initWithFrame:CGRectMake(
        ([[UIScreen mainScreen] bounds].size.width - modalWidth) / 2,
        ([[UIScreen mainScreen] bounds].size.height - modalHeight) / 2,
        modalWidth,
        modalHeight
    )];
    approvalModalView.backgroundColor = [[UIColor whiteColor] colorWithAlphaComponent:0.95];
    approvalModalView.layer.cornerRadius = 15;
    approvalModalView.layer.masksToBounds = YES;
    approvalModalView.alpha = 0.0; // Start hidden
    [overlayWindow addSubview:approvalModalView];

    // Pokemon image
    approvalPokemonImage = [[UIImageView alloc] initWithFrame:CGRectMake(20, 20, 100, 100)];
    approvalPokemonImage.backgroundColor = [UIColor lightGrayColor];
    approvalPokemonImage.layer.cornerRadius = 50;
    approvalPokemonImage.layer.masksToBounds = YES;
    [approvalModalView addSubview:approvalPokemonImage];

    // Pokemon name
    approvalPokemonNameLabel = [[UILabel alloc] initWithFrame:CGRectMake(140, 20, 120, 25)];
    approvalPokemonNameLabel.backgroundColor = [UIColor clearColor];
    approvalPokemonNameLabel.textColor = [UIColor blackColor];
    approvalPokemonNameLabel.font = [UIFont boldSystemFontOfSize:18];
    approvalPokemonNameLabel.textAlignment = NSTextAlignmentLeft;
    approvalPokemonNameLabel.text = @"???";
    [approvalModalView addSubview:approvalPokemonNameLabel];

    // CP
    approvalCPLabel = [[UILabel alloc] initWithFrame:CGRectMake(140, 50, 120, 20)];
    approvalCPLabel.backgroundColor = [UIColor clearColor];
    approvalCPLabel.textColor = [UIColor darkGrayColor];
    approvalCPLabel.font = [UIFont systemFontOfSize:14];
    approvalCPLabel.textAlignment = NSTextAlignmentLeft;
    approvalCPLabel.text = @"CP: ???";
    [approvalModalView addSubview:approvalCPLabel];

    // IV
    approvalIVLabel = [[UILabel alloc] initWithFrame:CGRectMake(140, 80, 120, 40)];
    approvalIVLabel.backgroundColor = [UIColor clearColor];
    approvalIVLabel.textColor = [UIColor darkGrayColor];
    approvalIVLabel.font = [UIFont systemFontOfSize:12];
    approvalIVLabel.textAlignment = NSTextAlignmentLeft;
    approvalIVLabel.numberOfLines = 2;
    approvalIVLabel.text = @"IV: A?? / D?? / H??";
    [approvalModalView addSubview:approvalIVLabel];

    // Buttons
    CGFloat buttonY = 140;
    CGFloat buttonHeight = 40;
    CGFloat buttonWidth = (modalWidth - 40) / 2; // Two buttons per row with spacing

    approvalCatchButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [approvalCatchButton setFrame:CGRectMake(20, buttonY, buttonWidth, buttonHeight)];
    [approvalCatchButton setTitle:@"Catch" forState:UIControlStateNormal];
    [approvalCatchButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [approvalCatchButton setBackgroundColor:[UIColor systemGreenColor]];
    approvalCatchButton.layer.cornerRadius = 8;
    [approvalCatchButton addTarget:self action:@selector(catchButtonPressed:) forControlEvents:UIControlEventTouchUpInside];
    [approvalModalView addSubview:approvalCatchButton];

    approvalSkipButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [approvalSkipButton setFrame:CGRectMake(modalWidth - 20 - buttonWidth, buttonY, buttonWidth, buttonHeight)];
    [approvalSkipButton setTitle:@"Skip" forState:UIControlStateNormal];
    [approvalSkipButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [approvalSkipButton setBackgroundColor:[UIColor systemRedColor]];
    approvalSkipButton.layer.cornerRadius = 8;
    [approvalSkipButton addTarget:self action:@selector(skipButtonPressed:) forControlEvents:UIControlEventTouchUpInside];
    [approvalModalView addSubview:approvalSkipButton];

    buttonY += buttonHeight + 10;
    approvalAlwaysCatchButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [approvalAlwaysCatchButton setFrame:CGRectMake(20, buttonY, modalWidth - 40, buttonHeight)];
    [approvalAlwaysCatchButton setTitle:@"Always Catch Species" forState:UIControlStateNormal];
    [approvalAlwaysCatchButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [approvalAlwaysCatchButton setBackgroundColor:[UIColor systemBlueColor]];
    approvalAlwaysCatchButton.layer.cornerRadius = 8;
    [approvalAlwaysCatchButton addTarget:self action:@selector(alwaysCatchButtonPressed:) forControlEvents:UIControlEventTouchUpInside];
    [approvalModalView addSubview:approvalAlwaysCatchButton];
}

static void setupCooldownOverrideButton(void) {
    cooldownOverrideButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [cooldownOverrideButton setFrame:CGRectMake(10, [[UIScreen mainScreen] bounds].size.height - 60, 120, 40)];
    [cooldownOverrideButton setTitle:@"Override CD" forState:UIControlStateNormal];
    [cooldownOverrideButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [cooldownOverrideButton setBackgroundColor:[UIColor orangeColor]];
    cooldownOverrideButton.layer.cornerRadius = 8;
    [cooldownOverrideButton addTarget:self action:@selector(overrideCooldownPressed:) forControlEvents:UIControlEventTouchUpInside];
    [overlayWindow addSubview:cooldownOverrideButton];
}

static void updateHUD(void) {
    // Update labels with current stats
    [xpLabel setText:[NSString stringWithFormat:@"XP/hour: %d", xpPerHour]];
    [stardustLabel setText:[NSString stringWithFormat:@"Stardust: %d", stardustEarned]];
    [catchesLabel setText:[NSString stringWithFormat:@"Catches: %d", totalCatches]];
    [shinyLabel setText:[NSString stringWithFormat:@"Shinies: %d", shinyCount]];

    if (sessionStartDate) {
        NSTimeInterval seconds = [[NSDate date] timeIntervalSinceDate:sessionStartDate];
        int hours = (int)seconds / 3600;
        int minutes = ((int)seconds % 3600) / 60;
        int secs = (int)seconds % 60;
        [runtimeLabel setText:[NSString stringWithFormat:@"Runtime: %02d:%02d:%02d", hours, minutes, secs]];
    } else {
        [runtimeLabel setText:@"Runtime: --"];
    }

    updateStateLabel();
}

static void updateStateLabel(void) {
    NSString *stateString = @"UNKNOWN";
    switch (currentGameState) {
        case GameStateIDLE: stateString = @"IDLE"; break;
        case GameStateWALKING: stateString = @"WALKING"; break;
        case GameStateAPPROVAL_REQUIRED: stateString = @"APPROVAL_REQUIRED"; break;
        case GameStateCATCHING: stateString = @"CATCHING"; break;
        case GameStateROCKET_BATTLE: stateString = @"ROCKET_BATTLE"; break;
        case GameStateBUDDY_CARE: stateString = @"BUDDY_CARE"; break;
        case GameStateINVENTORY_CLEANUP: stateString = @"INVENTORY_CLEANUP"; break;
        default: stateString = @"UNKNOWN"; break;
    }
    [stateLabel setText:[NSString stringWithFormat:@"State: %@", stateString]];
}

static void showApprovalModalWithPokemonDetails(NSString *speciesName, int cp, float ivAttack, float ivDefense, float ivHP, BOOL isShiny, NSString *gender) {
    // Update UI with pokemon details
    approvalPokemonNameLabel.text = speciesName;
    approvalCPLabel.text = [NSString stringWithFormat:@"CP: %d", cp];

    // Format IVs as percentages
    int ivATotal = (int)roundf(ivAttack);
    int ivDTotal = (int)roundf(ivDefense);
    int ivHTotal = (int)roundf(ivHP);
    approvalIVLabel.text = [NSString stringWithFormat:@"IV: A%@ / D%@ / H%@",
                            @(ivATotal), @(ivDTotal), @(ivHTotal)];

    // Set shiny indicator
    if (isShiny) {
        approvalPokemonNameLabel.textColor = [UIColor yellowColor];
        approvalPokemonNameLabel.text = [NSString stringWithFormat:��⭐ %@", speciesName];
    } else {
        approvalPokemonNameLabel.textColor = [UIColor blackColor];
        approvalPokemonNameLabel.text = speciesName;
    }

    // Set pokemon image (placeholder - in real implementation, we'd load the actual sprite)
    approvalPokemonImage.image = [UIImage placeholderImage]; // TODO: implement actual sprite loading

    // Show the modal with animation
    [UIView animateWithDuration:0.3 animations:^{
        approvalModalView.alpha = 1.0;
    }];
}

static void hideApprovalModal(void) {
    [UIView animateWithDuration:0.3 animations:^{
        approvalModalView.alpha = 0.0;
    } completion:^(BOOL finished) {
        // Reset state after hiding
        currentGameState = GameStateWALKING; // Resume walking
        [self updateStateLabel];
    }];
}

// MARK: - Button Actions

- (void)catchButtonPressed:(id)sender {
    // Determine the berry and ball to use based on user preferences and IV/shiny
    NSString *berryType = @"Pinap Berry"; // Default
    NSString *ballType = @"Poké Ball";    // Default

    // Apply user catch preference logic
    switch (userCatchPreference) {
        case CatchPreferenceMaxIV:
            // Use best berries/balls for high IV Pokemon
            if (/* high IV check */) {
                berryType = @"Golden Razz Berry";
                ballType = @"Ultra Ball";
            }
            break;
        case CatchPreferenceMaxCP:
            // Focus on high CP
            if (/* high CP check */) {
                berryType = @"Razz Berry";
                ballType = @"Great Ball";
            }
            break;
        case CatchPreferenceCandy:
            // Always use Pinap for candy
            berryType = @"Pinap Berry";
            ballType = @"Poké Ball";
            break;
        case CatchPreferenceShinyOnly:
            // Only catch shinies with best resources
            if (isShiny) {
                berryType = @"Golden Razz Berry";
                ballType = @"Ultra Ball";
            } else {
                // Skip non-shinies if this preference is set
                [self skipButtonPressed:sender];
                return;
            }
            break;
    }

    // Perform the catch
    [self performCatchSequenceWithBerry:berryType andBall:ballType];

    // Update stats (would come from actual game response in real implementation)
    totalCatches++;
    if (isShiny) {
        shinyCount++;
    }
    // Update XP, stardust based on catch result

    [self hideApprovalModal];
}

- (void)skipButtonPressed:(id)sender {
    [self hideApprovalModal];
}

- (void)alwaysCatchButtonPressed:(id)sender {
    // Remember this species for auto-catch in future (would need persistence)
    [self catchButtonPressed:sender];
}

- (void)overrideCooldownPressed:(id)sender {
    if (cooldownActive) {
        [self stopCooldownTimer];
        cooldownActive = NO;
        [cooldownOverrideButton setTitle:@"CD Overridden" forState:UIControlStateNormal];
        [cooldownOverrideButton setBackgroundColor:[UIColor grayColor]];

        // After override, resume walking if we were waiting
        if (currentGameState == GameStateIDLE) {
            currentGameState = GameStateWALKING;
            [self updateStateLabel];
        }
    }
}

// MARK: - Cooldown Manager

static void startCooldownTimer(NSTimeInterval seconds) {
    if (cooldownTimer) {
        [cooldownTimer invalidate];
    }

    cooldownRemaining = seconds;
    cooldownActive = YES;
    [cooldownOverrideButton setTitle:[NSString stringWithFormat:@"Override CD (%.0f)", cooldownRemaining] forState:UIControlStateNormal];

    cooldownTimer = [NSTimer scheduledTimerWithTimeInterval:1.0
                                                 target:self
                                               @selector(updateCooldownTimer:)
                                               userInfo:nil
                                                  repeats:YES];
    [[NSRunLoop mainRunLoop] addTimer:cooldownTimer forMode:NSRunLoopCommonModes];
}

static void updateCooldownTimer:(NSTimer *)timer {
    // Update cooldown remaining
    cooldownRemaining -= 1.0;
    if (cooldownRemaining <= 0) {
        [self stopCooldownTimer];
        cooldownActive = NO;
        [cooldownOverrideButton setTitle:@"Override CD" forState:UIControlStateNormal];
        [cooldownOverrideButton setBackgroundColor:[UIColor orangeColor]];

        // If we were waiting due to cooldown, resume walking
        if (currentGameState == GameStateIDLE) {
            currentGameState = GameStateWALKING;
            [self updateStateLabel];
        }
    } else {
        [cooldownOverrideButton setTitle:[NSString stringWithFormat:@"Override CD (%.0f)", cooldownRemaining] forState:UIControlStateNormal];
    }
}

static void stopCooldownTimer(void) {
    if (cooldownTimer) {
        [cooldownTimer invalidate];
        cooldownTimer = nil;
    }
}

// MARK: - Spawn Simulation (For Testing/NON-PRODUCTION ONLY)

static NSTimer *spawnSimulationTimer = nil;

static void startSpawnSimulation(void) {
    // ONLY FOR TESTING - REMOVE WHEN REAL HOOKS ARE IMPLEMENTED
    // Simulate a pokemon spawn every 30 seconds for testing
    spawnSimulationTimer = [NSTimer scheduledTimerWithTimeInterval:30.0
                                                            target:self
                                                          @selector(simulatedSpawn:)
                                                          userInfo:nil
                                                               repeats:YES];
    [[NSRunLoop mainRunLoop] addTimer:spawnSimulationTimer forMode:NSRunLoopCommonModes];
}

static void simulatedSpawn:(NSTimer *)timer {
    // For testing, we'll spawn a random pokemon
    NSArray *species = @[@"Pikachu", @"Charmander", @"Bulbasaur", @"Squirtle", @"Eevee"];
    NSString *randomSpecies = species[arc4random() % (int)species.count];
    int randomCP = arc4random() % 1000 + 10;
    float ivA = arc4random() % 16;
    float ivD = arc4random() % 16;
    float ivH = arc4random() % 16;
    BOOL isShiny = (arc4random() % 100) < 1; // 1% shiny
    NSString *gender = (arc4random() % 2) ? @"Male" : @"Female";

    // Trigger the approval modal (using hooked function pattern)
    [self handlePokemonSpawnHooked:nil _cmd:@selector(handlePokemonSpawn:cp:ivAttack:ivDefense:ivHP:isShiny:gender:)
                       speciesName:randomSpecies
                               cp:randomCP
                        ivAttack:ivA
                     ivDefense:ivD
                        ivHP:ivH
                       isShiny:isShiny
                       gender:gender];
}

static void stopSpawnSimulation(void) {
    if (spawnSimulationTimer) {
        [spawnSimulationTimer invalidate];
        spawnSimulationTimer = nil;
    }
}

// MARK: - Catch Logic Helper

- (void)performCatchSequenceWithBerry:(NSString *)berryType andBall:(NSString *)ballType {
    // TODO: Implement actual catch logic by hooking into game functions
    // For now, we just log
    NSLog(@"Attempting to catch with %@ and %@", berryType, ballType);

    // In real implementation, this would call the hooked original function
    // if (original_performCatchSequence) {
    //     original_performCatchSequence(self, @selector(performCatchWithBerry:andBall:), berryType, ballType);
    // }

    // Simulate catch animation skip
    // We would need to hook into the catch sequence and skip animations
}

// MARK: - HUD Updates Timer

static NSTimer *hudUpdateTimer = nil;
static NSTimer *stateUpdateTimer = nil;

static void startHUDUpdates(void) {
    [self stopHUDUpdates];
    hudUpdateTimer = [NSTimer scheduledTimerWithTimeInterval:1.0
                                                      target:self
                                                    @selector(updateHUDTimer:)
                                                    userInfo:nil
                                                     repeats:YES];
    [[NSRunLoop mainRunLoop] addTimer:hudUpdateTimer forMode:NSRunLoopCommonModes];
}

static void updateHUDTimer:(NSTimer *)timer {
    [self updateHUD];
}

static void stopHUDUpdates(void) {
    if (hudUpdateTimer) {
        [hudUpdateTimer invalidate];
        hudUpdateTimer = nil;
    }
}

static void startStateUpdates(void) {
    [self stopStateUpdates];
    stateUpdateTimer = [NSTimer scheduledTimerWithTimeInterval:0.5
                                                      target:self
                                                    @selector(updateStateLabelTimer:)
                                                    userInfo:nil
                                                     repeats:YES];
    [[NSRunLoop mainRunLoop] addTimer:stateUpdateTimer forMode:NSRunLoopCommonModes];
}

static void updateStateLabelTimer:(NSTimer *)timer {
    [self updateStateLabel];
}

static void stopStateUpdates(void) {
    if (stateUpdateTimer) {
        [stateUpdateTimer invalidate];
        stateUpdateTimer = nil;
    }
}

// MARK: - Placeholder for UIImage from color (for placeholder image)

static UIImage *placeholderImage = nil;

+ (UIImage *)placeholderImage {
    if (!placeholderImage) {
        CGSize size = CGSizeMake(100, 100);
        UIGraphicsBeginImageContextWithOptions(size, NO, 0.0);
        CGContextRef context = UIGraphicsGetCurrentContext();
        CGContextSetFillColorWithColor(context, [UIColor lightGrayColor].CGColor);
        CGContextFillRect(context, CGRectMake(0, 0, size.width, size.height));
        UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
        UIGraphicsEndImageContext();
        placeholderImage = img;
    }
    return placeholderImage;
}

@end