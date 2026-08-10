#import "OverlayDylib.h"
#import <objc/runtime.h>
#import <UIKit/UIKit.h>

// Forward declarations for hooking functions
static void (*original_handlePokemonSpawn)(id, SEL, NSString *, int, float, float, float, BOOL, NSString *);
static void (*original_performCatchSequence)(id, SEL, NSString *, NSString *);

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

// Statistics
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

// Configuration for catch rules
typedef NS_ENUM(NSUInteger, CatchPreference) {
    CatchPreferenceMaxIV,
    CatchPreferenceMaxCP,
    CatchPreferenceCandy,
    CatchPreferenceShinyOnly
};

static CatchPreference userCatchPreference = CatchPreferenceMaxIV;
static BOOL currentIsShinyContext = NO;

// Forward declarations of C helper functions
static void setupOverlayWindow(void);
static void setupHUD(void);
static void setupApprovalModal(void);
static void setupCooldownOverrideButton(void);
static void updateHUD(void);
static void updateStateLabel(void);
static void startCooldownTimer(NSTimeInterval seconds);
static void stopCooldownTimer(void);
static void showApprovalModalWithPokemonDetails(NSString *speciesName, int cp, float ivAttack, float ivDefense, float ivHP, BOOL isShiny, NSString *gender);
static void hideApprovalModal(void);
static void installGameHooks(void);
static void removeGameHooks(void);
static void startSpawnSimulation(void);
static void stopSpawnSimulation(void);
static void startHUDUpdates(void);
static void stopHUDUpdates(void);
static void startStateUpdates(void);
static void stopStateUpdates(void);
static void handlePokemonSpawnHooked(id self, SEL _cmd, NSString *speciesName, int cp, float ivAttack, float ivDefense, float ivHP, BOOL isShiny, NSString *gender);
static void performCatchSequenceHooked(id self, SEL _cmd, NSString *berryType, NSString *ballType);

// MARK: - Hook Installation

static void installGameHooks(void) {
    if (hooksInstalled) return;

    startSpawnSimulation();
    hooksInstalled = YES;
}

static void removeGameHooks(void) {
    if (!hooksInstalled) return;

    stopSpawnSimulation();
    hooksInstalled = NO;
}

// MARK: - Hooked Functions

static void handlePokemonSpawnHooked(id self, SEL _cmd, NSString *speciesName, int cp, float ivAttack, float ivDefense, float ivHP, BOOL isShiny, NSString *gender) {
    if (currentGameState == GameStateWALKING || currentGameState == GameStateIDLE) {
        currentGameState = GameStateAPPROVAL_REQUIRED;
        updateStateLabel();
        showApprovalModalWithPokemonDetails(speciesName, cp, ivAttack, ivDefense, ivHP, isShiny, gender);
    }
}

static void performCatchSequenceHooked(id self, SEL _cmd, NSString *berryType, NSString *ballType) {
    if (original_performCatchSequence) {
        original_performCatchSequence(self, _cmd, berryType, ballType);
    }

    totalCatches++;
    hideApprovalModal();
}

// MARK: - Initialization

__attribute__((constructor))
static void initializeDylib(void) {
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

+ (UIImage *)placeholderImage {
    static UIImage *placeholderImage = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        CGSize size = CGSizeMake(100, 100);
        UIGraphicsBeginImageContextWithOptions(size, NO, 0.0);
        CGContextRef context = UIGraphicsGetCurrentContext();
        CGContextSetFillColorWithColor(context, [UIColor lightGrayColor].CGColor);
        CGContextFillRect(context, CGRectMake(0, 0, size.width, size.height));
        placeholderImage = UIGraphicsGetImageFromCurrentImageContext();
        UIGraphicsEndImageContext();
    });
    return placeholderImage;
}

+ (OverlayManager *)sharedInstance {
    static OverlayManager *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[OverlayManager alloc] init];
    });
    return instance;
}

+ (void)initializeOverlay {
    @synchronized(self) {
        if (overlayWindow) return;

        sessionStartDate = [NSDate date];
        setupOverlayWindow();
        setupHUD();
        setupApprovalModal();
        setupCooldownOverrideButton();
        startHUDUpdates();
        startStateUpdates();

        installGameHooks();
    }
}

+ (void)removeOverlay {
    @synchronized(self) {
        if (!overlayWindow) return;

        removeGameHooks();
        stopHUDUpdates();
        stopStateUpdates();
        stopCooldownTimer();

        [overlayWindow resignKeyWindow];
        overlayWindow.hidden = YES;
        overlayWindow = nil;

        [hudView removeFromSuperview];
        hudView = nil;
        xpLabel = nil;
        stardustLabel = nil;
        catchesLabel = nil;
        shinyLabel = nil;
        runtimeLabel = nil;
        stateLabel = nil;

        [approvalModalView removeFromSuperview];
        approvalModalView = nil;
        approvalPokemonNameLabel = nil;
        approvalCPLabel = nil;
        approvalIVLabel = nil;
        approvalPokemonImage = nil;
        approvalCatchButton = nil;
        approvalSkipButton = nil;
        approvalAlwaysCatchButton = nil;

        [cooldownOverrideButton removeFromSuperview];
        cooldownOverrideButton = nil;
    }
}

// MARK: - Button Actions

- (void)catchButtonPressed:(id)sender {
    NSString *berryType = @"Pinap Berry";
    NSString *ballType = @"Poké Ball";

    switch (userCatchPreference) {
        case CatchPreferenceMaxIV:
            berryType = @"Golden Razz Berry";
            ballType = @"Ultra Ball";
            break;
        case CatchPreferenceMaxCP:
            berryType = @"Razz Berry";
            ballType = @"Great Ball";
            break;
        case CatchPreferenceCandy:
            berryType = @"Pinap Berry";
            ballType = @"Poké Ball";
            break;
        case CatchPreferenceShinyOnly:
            if (currentIsShinyContext) {
                berryType = @"Golden Razz Berry";
                ballType = @"Ultra Ball";
            } else {
                [self skipButtonPressed:sender];
                return;
            }
            break;
    }

    [self performCatchSequenceWithBerry:berryType andBall:ballType];

    totalCatches++;
    if (currentIsShinyContext) {
        shinyCount++;
    }

    hideApprovalModal();
}

- (void)skipButtonPressed:(id)sender {
    hideApprovalModal();
}

- (void)alwaysCatchButtonPressed:(id)sender {
    [self catchButtonPressed:sender];
}

- (void)overrideCooldownPressed:(id)sender {
    if (cooldownActive) {
        stopCooldownTimer();
        cooldownActive = NO;
        [cooldownOverrideButton setTitle:@"CD Overridden" forState:UIControlStateNormal];
        [cooldownOverrideButton setBackgroundColor:[UIColor grayColor]];

        if (currentGameState == GameStateIDLE) {
            currentGameState = GameStateWALKING;
            updateStateLabel();
        }
    }
}

- (void)performCatchSequenceWithBerry:(NSString *)berryType andBall:(NSString *)ballType {
    NSLog(@"Attempting to catch with %@ and %@", berryType, ballType);
}

+ (void)updateHUDTimer:(NSTimer *)timer {
    updateHUD();
}

+ (void)updateStateLabelTimer:(NSTimer *)timer {
    updateStateLabel();
}

+ (void)updateCooldownTimer:(NSTimer *)timer {
    cooldownRemaining -= 1.0;
    if (cooldownRemaining <= 0) {
        stopCooldownTimer();
        cooldownActive = NO;
        [cooldownOverrideButton setTitle:@"Override CD" forState:UIControlStateNormal];
        [cooldownOverrideButton setBackgroundColor:[UIColor orangeColor]];

        if (currentGameState == GameStateIDLE) {
            currentGameState = GameStateWALKING;
            updateStateLabel();
        }
    } else {
        [cooldownOverrideButton setTitle:[NSString stringWithFormat:@"Override CD (%.0f)", cooldownRemaining] forState:UIControlStateNormal];
    }
}

+ (void)simulatedSpawn:(NSTimer *)timer {
    NSArray *species = @[@"Pikachu", @"Charmander", @"Bulbasaur", @"Squirtle", @"Eevee"];
    NSString *randomSpecies = species[arc4random() % (int)species.count];
    int randomCP = arc4random() % 1000 + 10;
    float ivA = arc4random() % 16;
    float ivD = arc4random() % 16;
    float ivH = arc4random() % 16;
    BOOL isShiny = (arc4random() % 100) < 5;
    NSString *gender = (arc4random() % 2) ? @"Male" : @"Female";

    handlePokemonSpawnHooked(nil, @selector(handlePokemonSpawnHooked:), randomSpecies, randomCP, ivA, ivD, ivH, isShiny, gender);
}

@end

// MARK: - Private Functions

static void setupOverlayWindow(void) {
    overlayWindow = [[UIWindow alloc] initWithFrame:[[UIScreen mainScreen] bounds]];
    overlayWindow.windowLevel = UIWindowLevelAlert + 1;
    overlayWindow.backgroundColor = [UIColor clearColor];
    overlayWindow.userInteractionEnabled = YES;
    overlayWindow.hidden = NO;
    [overlayWindow makeKeyWindow];
}

static void setupHUD(void) {
    hudView = [[UIView alloc] initWithFrame:CGRectMake(10, 40, 250, 180)];
    hudView.backgroundColor = [[UIColor blackColor] colorWithAlphaComponent:0.6];
    hudView.layer.cornerRadius = 10;
    hudView.layer.masksToBounds = YES;
    [overlayWindow addSubview:hudView];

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
    CGFloat modalWidth = 280;
    CGFloat modalHeight = 240;
    approvalModalView = [[UIView alloc] initWithFrame:CGRectMake(
        ([[UIScreen mainScreen] bounds].size.width - modalWidth) / 2,
        ([[UIScreen mainScreen] bounds].size.height - modalHeight) / 2,
        modalWidth,
        modalHeight
    )];
    approvalModalView.backgroundColor = [[UIColor whiteColor] colorWithAlphaComponent:0.95];
    approvalModalView.layer.cornerRadius = 15;
    approvalModalView.layer.masksToBounds = YES;
    approvalModalView.alpha = 0.0;
    [overlayWindow addSubview:approvalModalView];

    approvalPokemonImage = [[UIImageView alloc] initWithFrame:CGRectMake(20, 20, 80, 80)];
    approvalPokemonImage.backgroundColor = [UIColor lightGrayColor];
    approvalPokemonImage.layer.cornerRadius = 40;
    approvalPokemonImage.layer.masksToBounds = YES;
    [approvalModalView addSubview:approvalPokemonImage];

    approvalPokemonNameLabel = [[UILabel alloc] initWithFrame:CGRectMake(110, 20, 150, 25)];
    approvalPokemonNameLabel.backgroundColor = [UIColor clearColor];
    approvalPokemonNameLabel.textColor = [UIColor blackColor];
    approvalPokemonNameLabel.font = [UIFont boldSystemFontOfSize:18];
    approvalPokemonNameLabel.text = @"???";
    [approvalModalView addSubview:approvalPokemonNameLabel];

    approvalCPLabel = [[UILabel alloc] initWithFrame:CGRectMake(110, 45, 150, 20)];
    approvalCPLabel.backgroundColor = [UIColor clearColor];
    approvalCPLabel.textColor = [UIColor darkGrayColor];
    approvalCPLabel.font = [UIFont systemFontOfSize:14];
    approvalCPLabel.text = @"CP: ???";
    [approvalModalView addSubview:approvalCPLabel];

    approvalIVLabel = [[UILabel alloc] initWithFrame:CGRectMake(110, 65, 150, 35)];
    approvalIVLabel.backgroundColor = [UIColor clearColor];
    approvalIVLabel.textColor = [UIColor darkGrayColor];
    approvalIVLabel.font = [UIFont systemFontOfSize:12];
    approvalIVLabel.numberOfLines = 2;
    approvalIVLabel.text = @"IV: A?? / D?? / H??";
    [approvalModalView addSubview:approvalIVLabel];

    CGFloat buttonY = 115;
    CGFloat buttonHeight = 40;
    CGFloat buttonWidth = (modalWidth - 50) / 2;

    OverlayManager *manager = [OverlayManager sharedInstance];

    approvalCatchButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [approvalCatchButton setFrame:CGRectMake(20, buttonY, buttonWidth, buttonHeight)];
    [approvalCatchButton setTitle:@"Catch" forState:UIControlStateNormal];
    [approvalCatchButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [approvalCatchButton setBackgroundColor:[UIColor systemGreenColor]];
    approvalCatchButton.layer.cornerRadius = 8;
    [approvalCatchButton addTarget:manager action:@selector(catchButtonPressed:) forControlEvents:UIControlEventTouchUpInside];
    [approvalModalView addSubview:approvalCatchButton];

    approvalSkipButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [approvalSkipButton setFrame:CGRectMake(modalWidth - 20 - buttonWidth, buttonY, buttonWidth, buttonHeight)];
    [approvalSkipButton setTitle:@"Skip" forState:UIControlStateNormal];
    [approvalSkipButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [approvalSkipButton setBackgroundColor:[UIColor systemRedColor]];
    approvalSkipButton.layer.cornerRadius = 8;
    [approvalSkipButton addTarget:manager action:@selector(skipButtonPressed:) forControlEvents:UIControlEventTouchUpInside];
    [approvalModalView addSubview:approvalSkipButton];

    buttonY += buttonHeight + 10;
    approvalAlwaysCatchButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [approvalAlwaysCatchButton setFrame:CGRectMake(20, buttonY, modalWidth - 40, buttonHeight)];
    [approvalAlwaysCatchButton setTitle:@"Always Catch Species" forState:UIControlStateNormal];
    [approvalAlwaysCatchButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [approvalAlwaysCatchButton setBackgroundColor:[UIColor systemBlueColor]];
    approvalAlwaysCatchButton.layer.cornerRadius = 8;
    [approvalAlwaysCatchButton addTarget:manager action:@selector(alwaysCatchButtonPressed:) forControlEvents:UIControlEventTouchUpInside];
    [approvalModalView addSubview:approvalAlwaysCatchButton];
}

static void setupCooldownOverrideButton(void) {
    cooldownOverrideButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [cooldownOverrideButton setFrame:CGRectMake(10, [[UIScreen mainScreen] bounds].size.height - 60, 120, 40)];
    [cooldownOverrideButton setTitle:@"Override CD" forState:UIControlStateNormal];
    [cooldownOverrideButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [cooldownOverrideButton setBackgroundColor:[UIColor orangeColor]];
    cooldownOverrideButton.layer.cornerRadius = 8;
    [cooldownOverrideButton addTarget:[OverlayManager sharedInstance] action:@selector(overrideCooldownPressed:) forControlEvents:UIControlEventTouchUpInside];
    [overlayWindow addSubview:cooldownOverrideButton];
}

static void updateHUD(void) {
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
    currentIsShinyContext = isShiny;
    approvalCPLabel.text = [NSString stringWithFormat:@"CP: %d", cp];

    int ivATotal = (int)roundf(ivAttack);
    int ivDTotal = (int)roundf(ivDefense);
    int ivHTotal = (int)roundf(ivHP);
    approvalIVLabel.text = [NSString stringWithFormat:@"IV: A%d / D%d / H%d", ivATotal, ivDTotal, ivHTotal];

    if (isShiny) {
        approvalPokemonNameLabel.textColor = [UIColor systemYellowColor];
        approvalPokemonNameLabel.text = [NSString stringWithFormat:@"\u2B50 %@", speciesName];
    } else {
        approvalPokemonNameLabel.textColor = [UIColor blackColor];
        approvalPokemonNameLabel.text = speciesName;
    }

    approvalPokemonImage.image = [OverlayManager placeholderImage];

    [UIView animateWithDuration:0.3 animations:^{
        approvalModalView.alpha = 1.0;
    }];
}

static void hideApprovalModal(void) {
    [UIView animateWithDuration:0.3 animations:^{
        approvalModalView.alpha = 0.0;
    } completion:^(BOOL finished) {
        currentGameState = GameStateWALKING;
        updateStateLabel();
    }];
}

static void startCooldownTimer(NSTimeInterval seconds) {
    if (cooldownTimer) {
        [cooldownTimer invalidate];
    }

    cooldownRemaining = seconds;
    cooldownActive = YES;
    [cooldownOverrideButton setTitle:[NSString stringWithFormat:@"Override CD (%.0f)", cooldownRemaining] forState:UIControlStateNormal];

    cooldownTimer = [NSTimer scheduledTimerWithTimeInterval:1.0
                                                     target:[OverlayManager class]
                                                   selector:@selector(updateCooldownTimer:)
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

static NSTimer *spawnSimulationTimer = nil;

static void startSpawnSimulation(void) {
    spawnSimulationTimer = [NSTimer scheduledTimerWithTimeInterval:15.0
                                                             target:[OverlayManager class]
                                                           selector:@selector(simulatedSpawn:)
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

static NSTimer *hudUpdateTimer = nil;
static NSTimer *stateUpdateTimer = nil;

static void startHUDUpdates(void) {
    stopHUDUpdates();
    hudUpdateTimer = [NSTimer scheduledTimerWithTimeInterval:1.0
                                                       target:[OverlayManager class]
                                                     selector:@selector(updateHUDTimer:)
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
    stopStateUpdates();
    stateUpdateTimer = [NSTimer scheduledTimerWithTimeInterval:0.5
                                                         target:[OverlayManager class]
                                                       selector:@selector(updateStateLabelTimer:)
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