#import "ZENSubscriptionGateViewController.h"
#import "ZENAuthService.h"

@implementation ZENSubscriptionGateViewController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor=UIColor.systemBackgroundColor;

    UILabel *logo=[UILabel new];
    logo.text=@"ZEN";
    logo.font=[UIFont systemFontOfSize:42 weight:UIFontWeightBold];
    logo.textColor=UIColor.systemRedColor;
    logo.textAlignment=NSTextAlignmentCenter;

    UILabel *title=[UILabel new];
    title.text=@"Enter Subscription Key";
    title.font=[UIFont preferredFontForTextStyle:UIFontTextStyleTitle2];
    title.textAlignment=NSTextAlignmentCenter;

    UILabel *info=[UILabel new];
    info.text=@"Enter your key to activate your ZEN subscription.";
    info.textColor=UIColor.secondaryLabelColor;
    info.numberOfLines=0;
    info.textAlignment=NSTextAlignmentCenter;

    UITextField *key=[UITextField new];
    key.placeholder=@"Subscription Key";
    key.borderStyle=UITextBorderStyleRoundedRect;
    key.autocapitalizationType=UITextAutocapitalizationTypeAllCharacters;
    key.autocorrectionType=UITextAutocorrectionTypeNo;
    key.returnKeyType=UIReturnKeyDone;

    UIButton *activate=[UIButton buttonWithType:UIButtonTypeSystem];
    activate.configuration=[UIButtonConfiguration filledButtonConfiguration];
    activate.configuration.title=@"Activate";
    activate.configuration.cornerStyle=UIButtonConfigurationCornerStyleCapsule;

    __weak typeof(self) weakSelf=self;
    __block void (^activateKey)(void);
    activateKey = ^{
        NSString *value=[key.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if(!value.length){ info.text=@"Enter your Subscription Key."; return; }
        activate.enabled=NO;
        key.enabled=NO;
        info.text=@"Activating…";
        [[ZENAuthService shared] redeemSubscriptionKey:value completion:^(NSDictionary *result,NSError *error){
            activate.enabled=YES;
            key.enabled=YES;
            if(error){ info.text=error.localizedDescription; return; }

            NSString *expires=[result[@"expires_at"] isKindOfClass:NSString.class]?result[@"expires_at"]:nil;
            if(!expires.length){ info.text=@"Subscription response did not include an expiry date."; return; }

            [[NSUserDefaults standardUserDefaults] setObject:expires forKey:@"ZENSubscriptionExpiresAt"];
            [[NSUserDefaults standardUserDefaults] synchronize];
            info.text=@"Subscription activated.";

            dispatch_async(dispatch_get_main_queue(), ^{
                UIViewController *selfVC=weakSelf;
                if(!selfVC || !selfVC.view.window) return;
                Class home=NSClassFromString(@"WQPrismTabController");
                Class root=NSClassFromString(@"WQRootViewController");
                UIViewController *vc=home?[home new]:(root?[root new]:nil);
                if(vc) selfVC.view.window.rootViewController=vc;
                [selfVC.view.window makeKeyAndVisible];
            });
        }];
    };

    [activate addAction:[UIAction actionWithHandler:^(__unused UIAction *a){ activateKey(); }]
       forControlEvents:UIControlEventTouchUpInside];
    [key addAction:[UIAction actionWithHandler:^(__unused UIAction *a){ activateKey(); }]
       forControlEvents:UIControlEventEditingDidEndOnExit];

    UIStackView *s=[[UIStackView alloc] initWithArrangedSubviews:@[logo,title,info,key,activate]];
    s.axis=UILayoutConstraintAxisVertical;
    s.spacing=14;
    s.translatesAutoresizingMaskIntoConstraints=NO;
    [self.view addSubview:s];

    UILayoutGuide *g=self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [s.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:24],
        [s.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-24],
        [s.centerYAnchor constraintEqualToAnchor:g.centerYAnchor]
    ]];
}
@end
