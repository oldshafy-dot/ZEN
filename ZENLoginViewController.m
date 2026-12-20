#import "ZENLoginViewController.h"
#import "ZENAuthService.h"
#import "ZENAuthConfig.h"
#import "ZENSubscriptionGateViewController.h"

@interface ZENLoginViewController ()
@property(nonatomic,strong) UISegmentedControl *mode;
@property(nonatomic,strong) UITextField *email;
@property(nonatomic,strong) UITextField *password;
@property(nonatomic,strong) UITextField *phone;
@property(nonatomic,strong) UITextField *otp;
@property(nonatomic,strong) UILabel *message;
@property(nonatomic,strong) UIButton *primary;
@property(nonatomic,strong) UIButton *getOTP;
@property(nonatomic,strong) UIButton *verifyOTP;
@property(nonatomic,assign) BOOL otpSent;
@end

@implementation ZENLoginViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.systemBackgroundColor;
    self.title = @"ZEN";

    UILabel *logo = [UILabel new];
    logo.text = @"ZEN";
    logo.font = [UIFont systemFontOfSize:42 weight:UIFontWeightBold];
    logo.textColor = UIColor.systemRedColor;
    logo.textAlignment = NSTextAlignmentCenter;

    UILabel *subtitle = [UILabel new];
    subtitle.text = @"Sign in to continue";
    subtitle.textColor = UIColor.secondaryLabelColor;
    subtitle.textAlignment = NSTextAlignmentCenter;

    self.mode = [[UISegmentedControl alloc] initWithItems:@[@"Email", @"Phone"]];
    self.mode.selectedSegmentIndex = 0;
    [self.mode addTarget:self action:@selector(modeChanged) forControlEvents:UIControlEventValueChanged];

    self.email = [self field:@"Email" secure:NO];
    self.password = [self field:@"Password" secure:YES];
    self.phone = [self field:@"Phone (+92...)" secure:NO];
    self.otp = [self field:@"6-digit OTP" secure:NO];
    self.phone.hidden = YES;
    self.otp.hidden = YES;

    self.primary = [UIButton buttonWithType:UIButtonTypeSystem];
    self.primary.configuration = [UIButtonConfiguration filledButtonConfiguration];
    self.primary.configuration.title = @"Continue";
    self.primary.configuration.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
    self.primary.configuration.contentInsets = NSDirectionalEdgeInsetsMake(14, 20, 14, 20);
    self.primary.translatesAutoresizingMaskIntoConstraints = NO;
    [self.primary addTarget:self action:@selector(primaryTap) forControlEvents:UIControlEventTouchUpInside];

    self.getOTP = [UIButton buttonWithType:UIButtonTypeSystem];
    self.getOTP.configuration = [UIButtonConfiguration filledButtonConfiguration];
    self.getOTP.configuration.title = @"Get OTP";
    self.getOTP.configuration.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
    self.getOTP.configuration.contentInsets = NSDirectionalEdgeInsetsMake(14, 20, 14, 20);
    self.getOTP.hidden = YES;
    self.getOTP.translatesAutoresizingMaskIntoConstraints = NO;
    [self.getOTP addTarget:self action:@selector(getOTPTap) forControlEvents:UIControlEventTouchUpInside];

    self.verifyOTP = [UIButton buttonWithType:UIButtonTypeSystem];
    self.verifyOTP.configuration = [UIButtonConfiguration tintedButtonConfiguration];
    self.verifyOTP.configuration.title = @"Verify OTP";
    self.verifyOTP.configuration.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
    self.verifyOTP.configuration.contentInsets = NSDirectionalEdgeInsetsMake(14, 20, 14, 20);
    self.verifyOTP.hidden = YES;
    self.verifyOTP.translatesAutoresizingMaskIntoConstraints = NO;
    [self.verifyOTP addTarget:self action:@selector(verifyOTPTap) forControlEvents:UIControlEventTouchUpInside];

    UIButton *google = [UIButton buttonWithType:UIButtonTypeSystem];
    google.configuration = [UIButtonConfiguration tintedButtonConfiguration];
    google.configuration.title = @"Continue with Google";
    google.configuration.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
    google.configuration.contentInsets = NSDirectionalEdgeInsetsMake(12, 20, 12, 20);
    [google addTarget:self action:@selector(googleTap) forControlEvents:UIControlEventTouchUpInside];

    UIButton *signup = [UIButton buttonWithType:UIButtonTypeSystem];
    signup.configuration = [UIButtonConfiguration plainButtonConfiguration];
    signup.configuration.title = @"Create account with Email";
    [signup addTarget:self action:@selector(signupTap) forControlEvents:UIControlEventTouchUpInside];

    self.message = [UILabel new];
    self.message.textColor = UIColor.secondaryLabelColor;
    self.message.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    self.message.numberOfLines = 0;
    self.message.textAlignment = NSTextAlignmentCenter;

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[
        logo, subtitle, self.mode, self.email, self.password,
        self.phone, self.getOTP, self.otp, self.verifyOTP,
        self.primary, google, signup, self.message
    ]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 12;
    stack.translatesAutoresizingMaskIntoConstraints = NO;

    [self.view addSubview:stack];

    UILayoutGuide *g = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:g.topAnchor constant:28],
        [stack.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:24],
        [stack.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-24],
        [stack.bottomAnchor constraintLessThanOrEqualToAnchor:self.view.keyboardLayoutGuide.topAnchor constant:-16],
        [self.primary.heightAnchor constraintGreaterThanOrEqualToConstant:52],
        [self.getOTP.heightAnchor constraintGreaterThanOrEqualToConstant:52],
        [self.verifyOTP.heightAnchor constraintGreaterThanOrEqualToConstant:52]
    ]];
}

- (UITextField *)field:(NSString *)placeholder secure:(BOOL)secure {
    UITextField *f = [UITextField new];
    f.placeholder = placeholder;
    f.borderStyle = UITextBorderStyleRoundedRect;
    f.secureTextEntry = secure;
    f.autocorrectionType = UITextAutocorrectionTypeNo;
    f.autocapitalizationType = UITextAutocapitalizationTypeNone;
    f.returnKeyType = UIReturnKeyDone;
    f.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    f.translatesAutoresizingMaskIntoConstraints = NO;
    [f.heightAnchor constraintGreaterThanOrEqualToConstant:52].active = YES;
    return f;
}

- (void)modeChanged {
    BOOL phone = self.mode.selectedSegmentIndex == 1;
    self.email.hidden = phone;
    self.password.hidden = phone;
    self.phone.hidden = !phone;
    self.getOTP.hidden = !phone;
    self.otp.hidden = !phone || !self.otpSent;
    self.verifyOTP.hidden = !phone || !self.otpSent;
    self.primary.hidden = phone;
    self.otpSent = phone ? self.otpSent : NO;
    self.message.text = @"";
}

- (void)getOTPTap {
    if (!self.phone.text.length) {
        self.message.text = @"Enter your phone number in E.164 format.";
        [self.phone becomeFirstResponder];
        return;
    }

    self.getOTP.enabled = NO;
    self.message.text = @"Sending OTP…";

    [[ZENAuthService shared] sendPhoneOTP:self.phone.text completion:^(NSError *error) {
        self.getOTP.enabled = YES;
        if (error) {
            self.message.text = error.localizedDescription;
            return;
        }

        self.otpSent = YES;
        self.otp.hidden = NO;
        self.verifyOTP.hidden = NO;
        self.message.text = @"OTP sent. Enter the code and tap Verify OTP.";
        [self.otp becomeFirstResponder];
    }];
}

- (void)verifyOTPTap {
    if (!self.phone.text.length || !self.otp.text.length) {
        self.message.text = @"Enter the OTP you received.";
        return;
    }

    self.verifyOTP.enabled = NO;
    self.message.text = @"Verifying OTP…";

    [[ZENAuthService shared] verifyPhoneOTP:self.phone.text token:self.otp.text completion:^(__unused NSDictionary *session, NSError *error) {
        self.verifyOTP.enabled = YES;
        [self finish:session error:error];
    }];
}

- (void)primaryTap {
    if (!self.email.text.length || !self.password.text.length) {
        self.message.text = @"Enter your email and password.";
        return;
    }

    self.message.text = @"Signing in…";
    self.primary.enabled = NO;

    [[ZENAuthService shared] signInWithEmail:self.email.text password:self.password.text completion:^(NSDictionary *session, NSError *error) {
        self.primary.enabled = YES;
        [self finish:session error:error];
    }];
}

- (void)signupTap {
    if (!self.email.text.length || !self.password.text.length) {
        self.message.text = @"Enter email and password first.";
        return;
    }

    self.message.text = @"Creating account…";
    [[ZENAuthService shared] signUpWithEmail:self.email.text password:self.password.text completion:^(__unused NSDictionary *session, NSError *error) {
        self.message.text = error ? error.localizedDescription : @"Account created. Check your email if confirmation is enabled.";
    }];
}

- (void)googleTap {
    NSString *base = ZENAuthSupabaseURL();
    if ([base containsString:@"YOUR-ZEN-PROJECT"]) {
        self.message.text = @"Google login needs the ZEN Supabase project URL/configuration.";
        return;
    }

    NSString *redirect = [NSString stringWithFormat:@"%@://auth", ZENAuthRedirectScheme()];
    NSString *escaped = [redirect stringByAddingPercentEncodingWithAllowedCharacters:NSCharacterSet.URLQueryAllowedCharacterSet];
    NSString *u = [NSString stringWithFormat:@"%@/auth/v1/authorize?provider=google&redirect_to=%@", base, escaped];
    [[UIApplication sharedApplication] openURL:[NSURL URLWithString:u] options:@{} completionHandler:nil];
}

- (void)finish:(NSDictionary *)session error:(NSError *)error {
    if (error) {
        self.message.text = error.localizedDescription;
        return;
    }

    self.message.text = @"Signed in. Subscription activation is next.";
    UIWindow *window = self.view.window;
    if (window) {
        window.rootViewController = [[UINavigationController alloc] initWithRootViewController:[ZENSubscriptionGateViewController new]];
        [window makeKeyAndVisible];
    }
}

@end
