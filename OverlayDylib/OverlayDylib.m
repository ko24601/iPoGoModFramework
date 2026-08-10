#import "OverlayDylib.h"
#import <objc/runtime.h>
#import <UIKit/UIKit.h>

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
static UILabel *stateLabel = nil; // To display current state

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

// Forward declarations
static void setupOverlayWindow(void);
static void setupHUD(void);
static void setupApprovalModal(void);
static void setupCooldownOverrideButton(void);
static void updateHUD(void);
static void updateStateLabel(void);
static void startCooldownTimer(NSTimeInterval seconds);
static void stopCooldownTimer(void);
static void handlePokemonSpawn(NSString *speciesName, int cp, float ivAttack, float ivDefense, float ivHP, BOOL isShiny, NSString *gender);
static void performCatchWithBerryAndBall(NSString *berryType, NSString *ballType);

// Constructor function to run when the dylib is loaded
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

// Destructor function (optional)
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

        // TODO: Install hooks to detect game events (spawns, etc.)
        // This would require method swizzling or fishhooking specific to iPoGo
        // For now, we'll simulate a spawn every 30 seconds for testing
        [self startSpawnSimulation];
    }
}

+ (void)removeOverlay {
    @synchronized(self) {
        if (!overlayWindow) {
            return;
        }

        [self stopSpawnSimulation];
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
    [approvalCatchButton.backgroundColor = [UIColor systemGreenColor];
    approvalCatchButton.layer.cornerRadius = 8;
    [approvalCatchButton addTarget:self action:@catchButtonPressed: forControlEvents:UIControlEventTouchUpInside];
    [approvalModalView addSubview:approvalCatchButton];

    approvalSkipButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [approvalSkipButton setFrame:CGRectMake(modalWidth - 20 - buttonWidth, buttonY, buttonWidth, buttonHeight)];
    [approvalSkipButton setTitle:@"Skip" forState:UIControlStateNormal];
    [approvalSkipButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [approvalSkipButton.backgroundColor = [UIColor systemRedColor];
    approvalSkipButton.layer.cornerRadius = 8;
    [approvalSkipButton addTarget:self action:@skipButtonPressed: forControlEvents:UIControlEventTouchUpInside];
    [approvalModalView addSubview:approvalSkipButton];

    buttonY += buttonHeight + 10;
    approvalAlwaysCatchButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [approvalAlwaysCatchButton setFrame:CGRectMake(20, buttonY, modalWidth - 40, buttonHeight)];
    [approvalAlwaysCatchButton setTitle:@"Always Catch Species" forState:UIControlStateNormal];
    [approvalAlwaysCatchButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [approvalAlwaysCatchButton.backgroundColor = [UIColor systemBlueColor];
    approvalAlwaysCatchButton.layer.cornerRadius = 8;
    [approvalAlwaysCatchButton addTarget:self action:@alwaysCatchButtonPressed: forControlEvents:UIControlEventTouchUpInside];
    [approvalModalView addSubview:approvalAlwaysCatchButton];
}

static void setupCooldownOverrideButton(void) {
    cooldownOverrideButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [cooldownOverrideButton setFrame:CGRectMake(10, [[UIScreen mainScreen] bounds].size.height - 60, 120, 40)];
    [cooldownOverrideButton setTitle:@"Override CD" forState:UIControlStateNormal];
    [cooldownOverrideButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [cooldownOverrideButton.backgroundColor = [UIColor orangeColor];
    cooldownOverrideButton.layer.cornerRadius = 8;
    [cooldownOverrideButton addTarget:self action:@overrideCooldownPressed: forControlEvents:UIControlEventTouchUpInside];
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

    // Set shiny indicator (we could change the name color or add a star)
    if (isShiny) {
        approvalPokemonNameLabel.textColor = [UIColor yellowColor];
        approvalPokemonNameLabel.text = [NSString stringWithFormat@"��⭐ %@", speciesName];
    } else {
        approvalPokemonNameLabel.textColor = [UIColor blackColor];
        approvalPokemonNameLabel.text = speciesName;
    }

    // Set pokemon image (placeholder - in real implementation, we'd load the actual sprite)
    approvalPokemonImage.image = [UIImage placeholderImage]; // TODO: implement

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

static void catchButtonPressed(id sender) {
    // When catch is pressed, we determine the berry and ball to use based on IV/shiny
    // For now, we'll use a simple matrix: shiny/100% IV -> Golden Razz + Ultra Ball
    // Otherwise, we'll use Pinap + Pokeball for candy farming (example)

    // TODO: Implement actual IV check and user-defined rules
    BOOL useGoldenRazzAndUltraBall = NO; // Placeholder

    NSString *berryType = useGoldenRazzAndUltraBall ? @"Golden Razz Berry" : @"Pinap Berry";
    NSString *ballType = useGoldenRazzAndUltraBall ? @"Ultra Ball" : @"Poké Ball";

    [self performCatchWithBerryAndBall:berryType ballType:ballType];

    // Update stats (in real implementation, these would come from game response)
    totalCatches++;
    if (/* shiny */) {
        shinyCount++;
    }
    // ... update XP, stardust, etc.

    [self hideApprovalModal];
}

static void skipButtonPressed(id sender) {
    [self hideApprovalModal];
}

static void alwaysCatchButtonPressed(id sender) {
    // TODO: Remember this species for auto-catch in future
    [self catchButtonPressed:sender];
}

static void overrideCooldownPressed(id sender) {
    if (cooldownActive) {
        [self stopCooldownTimer];
        cooldownActive = NO;
        // TODO: Update UI to indicate cooldown override
        [cooldownOverrideButton setTitle:@"CD Overridden" forState:UIControlStateNormal];
        [cooldownOverrideButton setBackgroundColor:[UIColor grayColor]];
        // After override, we might want to resume immediately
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
                                                     target:^(id) {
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
                                                     userInfo:nil
                                                      repeats:YES];
    [[NSRunLoop mainRunLoop] addTimer:cooldownTimer forMode:NSRunLoopCommonModes];
}

static void stopCooldownTimer(void) {
    if (cooldownTimer) {
        [cooldownTimer invalidate];
        cooldownTimer = nil;
    }
}

// MARK: - Catch Logic (Placeholder)

static void performCatchWithBerryAndBall(NSString *berryType, NSString *ballType) {
    // TODO: Implement actual catch logic by hooking into game functions
    // For now, we just log
    NSLog(@"Attempting to catch with %@ and %@", berryType, ballType);

    // Simulate catch animation skip
    // We would need to hook into the catch sequence and skip animations
}

// MARK: - Spawn Simulation (For Testing)

static NSTimer *spawnSimulationTimer = nil;

static void startSpawnSimulation(void) {
    // Simulate a pokemon spawn every 30 seconds for testing
    spawnSimulationTimer = [NSTimer scheduledTimerWithTimeInterval:30.0
                                                            target:^(id) {
                                                                // For testing, we'll spawn a random pokemon
                                                                NSArray *species = @[@"Pikachu", @"Charmander", @"Bulbasaur", @"Squirtle", @"Eevee"];
                                                                NSString *randomSpecies = species[arc4random() % (int)species.count];
                                                                int randomCP = arc4random() % 1000 + 10;
                                                                float ivA = arc4random() % 16;
                                                                float ivD = arc4random() % 16;
                                                                float ivH = arc4random() % 16;
                                                                BOOL isShiny = (arc4random() % 100) < 1; // 1% shiny
                                                                NSString *gender = (arc4random() % 2) ? @"Male" : @"Female";

                                                                // Trigger the approval modal
                                                                [self handlePokemonSpawn:randomSpecies cp:randomCP ivAttack:ivA ivDefense:ivD ivHP:ivH isShiny:isShiny gender:gender];
                                                            }
                                                            userInfo:nil
                                                             repeats:YES];
    [[NSRunLoop mainRunLoop] addTimer:spawnSimulationTimer forMode:NSRunLoopCommonModes];
}

static void stopSpawnSimulation(void) {
    if (spawnSimulationTimer) {
        [spawnSimulationTimer invalidate];
        spawnSimulationTimer = nil;
    }
}

static void handlePokemonSpawn(NSString *speciesName, int cp, float ivAttack, float ivDefense, float ivHP, BOOL isShiny, NSString *gender) {
    // When a spawn is detected, we pause the walking loop and show approval modal
    if (currentGameState == GameStateWALKING) {
        currentGameState = GameStateAPPROVAL_REQUIRED;
        [self updateStateLabel];

        // Show the approval modal
        [self showApprovalModalWithPokemonDetails:speciesName cp:cp ivAttack:ivAttack ivDefense:ivDefense ivHP:ivHP isShiny:isShiny gender:gender];
    }
}

// MARK: - HUD Updates Timer

static NSTimer *hudUpdateTimer = nil;
static NSTimer *stateUpdateTimer = nil;

static void startHUDUpdates(void) {
    [self stopHUDUpdates];
    hudUpdateTimer = [NSTimer scheduledTimerWithTimeInterval:1.0
                                                      target:^(id) {
                                                          dispatch_async(dispatch_get_main_queue(), ^{
                                                              updateHUD();
                                                          });
                                                      }
                                                      userInfo:nil
                                                       repeats:YES];
    [[NSRunLoop mainRunLoop] addTimer:hudUpdateTimer forMode:NSRunLoopCommonModes];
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
                                                      target:^(id) {
                                                          dispatch_async(dispatch_get_main_queue(), ^{
                                                              updateStateLabel();
                                                          });
                                                      }
                                                      userInfo:nil
                                                       repeats:YES];
    [[NSRunLoop mainRunLoop] addTimer:stateUpdateTimer forMode:NSRunLoopCommonModes];
}

static void stopStateUpdates(void) {
    if (stateUpdateTimer) {
        [stateUpdateTimer invalidate];
        stateUpdateTimer = nil;
    }
}

// Placeholder for UIImage from color (for placeholder image)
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