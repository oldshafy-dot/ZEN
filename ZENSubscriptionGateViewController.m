#import "ZENSubscriptionGateViewController.h"
#import "ZENAuthService.h"
#import <QuartzCore/QuartzCore.h>

@interface ZENSubscriptionGateViewController ()
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic) BOOL restoreInProgress;
@end

@implementation ZENSubscriptionGateViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.systemBackgroundColor;
    self.title = @"Subscription Key";

    UILabel *logo = [UILabel new];
    logo.text = @"ZEN";
    logo.font = [UIFont systemFontOfSize:42 weight:UIFontWeightBold];
    logo.textColor = UIColor.systemRedColor;
    logo.textAlignment = NSTextAlignmentCenter;

    UILabel *title = [UILabel new];
    title.text = @"Activate your subscription";
    title.font = [UIFont preferredFontForTextStyle:UIFontTextStyleTitle2];
    title.textAlignment = NSTextAlignmentCenter;
    title.adjustsFontForContentSizeCategory = YES;

    UILabel *info = [UILabel new];
    info.text = @"Enter your Subscription Key to unlock Home and Account.";
    info.textColor = UIColor.secondaryLabelColor;
    info.numberOfLines = 0;
    info.textAlignment = NSTextAlignmentCenter;
    info.adjustsFontForContentSizeCategory = YES;
    self.statusLabel = info;

    UITextField *key = [UITextField new];
    key.placeholder = @"Subscription Key";
    key.borderStyle = UITextBorderStyleRoundedRect;
    key.autocapitalizationType = UITextAutocapitalizationTypeAllCharacters;
    key.autocorrectionType = UITextAutocorrectionTypeNo;
    key.smartQuotesType = UITextSmartQuotesTypeNo;
    key.smartDashesType = UITextSmartDashesTypeNo;
    key.returnKeyType = UIReturnKeyDone;
    key.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    key.translatesAutoresizingMaskIntoConstraints = NO;

    UIButton *activate = [UIButton buttonWithType:UIButtonTypeSystem];
    activate.configuration = [UIButtonConfiguration filledButtonConfiguration];
    activate.configuration.title = @"Activate Subscription";
    activate.configuration.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
    activate.configuration.contentInsets = NSDirectionalEdgeInsetsMake(14, 24, 14, 24);
    activate.titleLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleHeadline];
    activate.translatesAutoresizingMaskIntoConstraints = NO;

    UIButton *signOut = [UIButton buttonWithType:UIButtonTypeSystem];
    signOut.configuration = [UIButtonConfiguration plainButtonConfiguration];
    signOut.configuration.title = @"Sign Out";
    signOut.configuration.contentInsets = NSDirectionalEdgeInsetsMake(10, 20, 10, 20);
    signOut.translatesAutoresizingMaskIntoConstraints = NO;

    __weak typeof(self) weakSelf = self;
    __block void (^activateKey)(void);
    activateKey = ^{
        NSString *value = [key.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if (!value.length) {
            info.text = @"Enter your Subscription Key.";
            [key becomeFirstResponder];
            return;
        }

        [key resignFirstResponder];
        activate.enabled = NO;
        key.enabled = NO;
        info.text = @"Activating subscription…";

        [[ZENAuthService shared] redeemSubscriptionKey:value completion:^(NSDictionary * __unused result, NSError *error) {
            activate.enabled = YES;
            key.enabled = YES;
            if (error) {
                info.text = error.localizedDescription;
                return;
            }

            NSString *expires = [result[@"expires_at"] isKindOfClass:NSString.class] ? result[@"expires_at"] : nil;
            if (!expires.length) {
                info.text = @"Subscription response did not include an expiry date.";
                return;
            }

            [[NSUserDefaults standardUserDefaults] setObject:expires forKey:@"ZENSubscriptionExpiresAt"];
            [[NSUserDefaults standardUserDefaults] synchronize];
            info.text = @"Subscription activated.";

            dispatch_async(dispatch_get_main_queue(), ^{ [weakSelf openHome]; });
        }];
    };

    [activate addAction:[UIAction actionWithHandler:^(__unused UIAction *a) {
        activateKey();
    }] forControlEvents:UIControlEventTouchUpInside];

    [key addAction:[UIAction actionWithHandler:^(__unused UIAction *a) {
        activateKey();
    }] forControlEvents:UIControlEventEditingDidEndOnExit];

    [signOut addAction:[UIAction actionWithHandler:^(__unused UIAction *a) {
        [[ZENAuthService shared] signOut];
        UIWindow *window = weakSelf.view.window;
        if (window) {
            window.rootViewController = [[UINavigationController alloc] initWithRootViewController:[ZENSubscriptionGateViewController new]];
            [window makeKeyAndVisible];
        }
    }] forControlEvents:UIControlEventTouchUpInside];

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[logo, title, info, key, activate, signOut]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 16;
    stack.alignment = UIStackViewAlignmentFill;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:stack];

    UILayoutGuide *g = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:g.topAnchor constant:36],
        [stack.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:24],
        [stack.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-24],
        [key.heightAnchor constraintGreaterThanOrEqualToConstant:52],
        [activate.heightAnchor constraintGreaterThanOrEqualToConstant:52]
    ]];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (self.restoreInProgress || !ZENAuthService.shared.hasSession) return;

    self.restoreInProgress = YES;
    self.statusLabel.text = @"Restoring your subscription…";

    NSString *deviceID = ZENAuthService.shared.deviceIdentifier;
    [ZENAuthService.shared restoreActiveSubscription:deviceID completion:^(NSDictionary *result, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            self.restoreInProgress = NO;
            if (!error) {
                [self openHome];
                return;
            }

            // Never sign the user out just because device/subscription verification
            // failed. The saved session remains available for retry or re-auth.
            self.statusLabel.text = error.code == 403
                ? @"This subscription is not active on this device. Enter your Subscription Key to activate it."
                : error.localizedDescription;
        });
    }];
}

- (void)openHome {
    UIWindow *window = self.view.window;
    Class home = NSClassFromString(@"ZENHomeViewController");
    if (!window || !home) return;
    window.rootViewController = [[UINavigationController alloc] initWithRootViewController:[home new]];
    [window makeKeyAndVisible];
}
@end
