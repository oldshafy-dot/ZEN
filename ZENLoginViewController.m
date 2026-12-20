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
@end

@implementation ZENLoginViewController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor=UIColor.systemBackgroundColor;
    self.title=@"ZEN";
    UILabel *logo=[UILabel new]; logo.text=@"ZEN"; logo.font=[UIFont systemFontOfSize:42 weight:UIFontWeightBold]; logo.textColor=UIColor.systemRedColor; logo.textAlignment=NSTextAlignmentCenter;
    UILabel *subtitle=[UILabel new]; subtitle.text=@"Sign in to continue"; subtitle.textColor=UIColor.secondaryLabelColor; subtitle.textAlignment=NSTextAlignmentCenter;
    self.mode=[[UISegmentedControl alloc] initWithItems:@[@"Email",@"Phone"]]; self.mode.selectedSegmentIndex=0; [self.mode addTarget:self action:@selector(modeChanged) forControlEvents:UIControlEventValueChanged];
    self.email=[self field:@"Email" secure:NO]; self.password=[self field:@"Password" secure:YES]; self.phone=[self field:@"Phone (+92...)" secure:NO]; self.otp=[self field:@"6-digit OTP" secure:NO]; self.otp.hidden=YES; self.phone.hidden=YES;
    self.primary=[UIButton buttonWithType:UIButtonTypeSystem]; self.primary.configuration=[UIButtonConfiguration filledButtonConfiguration]; self.primary.configuration.title=@"Continue"; self.primary.configuration.cornerStyle=UIButtonConfigurationCornerStyleCapsule; [self.primary addTarget:self action:@selector(primaryTap) forControlEvents:UIControlEventTouchUpInside];
    UIButton *google=[UIButton buttonWithType:UIButtonTypeSystem]; google.configuration=[UIButtonConfiguration tintedButtonConfiguration]; google.configuration.title=@"Continue with Google"; google.configuration.cornerStyle=UIButtonConfigurationCornerStyleCapsule; [google addTarget:self action:@selector(googleTap) forControlEvents:UIControlEventTouchUpInside];
    UIButton *signup=[UIButton buttonWithType:UIButtonTypeSystem]; signup.configuration=[UIButtonConfiguration plainButtonConfiguration]; signup.configuration.title=@"Create account with Email"; [signup addTarget:self action:@selector(signupTap) forControlEvents:UIControlEventTouchUpInside];
    self.message=[UILabel new]; self.message.textColor=UIColor.secondaryLabelColor; self.message.font=[UIFont preferredFontForTextStyle:UIFontTextStyleFootnote]; self.message.numberOfLines=0; self.message.textAlignment=NSTextAlignmentCenter;
    UIStackView *s=[[UIStackView alloc] initWithArrangedSubviews:@[logo,subtitle,self.mode,self.email,self.password,self.phone,self.otp,self.primary,google,signup,self.message]]; s.axis=UILayoutConstraintAxisVertical; s.spacing=12; s.translatesAutoresizingMaskIntoConstraints=NO;
    [self.view addSubview:s]; UILayoutGuide *g=self.view.safeAreaLayoutGuide; [NSLayoutConstraint activateConstraints:@[[s.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:24],[s.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-24],[s.centerYAnchor constraintEqualToAnchor:g.centerYAnchor]]];
}
- (UITextField *)field:(NSString *)placeholder secure:(BOOL)secure { UITextField *f=[UITextField new]; f.placeholder=placeholder; f.borderStyle=UITextBorderStyleRoundedRect; f.secureTextEntry=secure; f.autocorrectionType=UITextAutocorrectionTypeNo; f.autocapitalizationType=UITextAutocapitalizationTypeNone; return f; }
- (void)modeChanged { BOOL phone=self.mode.selectedSegmentIndex==1; self.email.hidden=phone; self.password.hidden=phone; self.phone.hidden=!phone; self.otp.hidden=!phone; self.primary.configuration.title=phone?@"Send / Verify OTP":@"Continue"; self.message.text=@""; }
- (void)primaryTap {
    self.message.text=@"";
    if(self.mode.selectedSegmentIndex==0){ if(!self.email.text.length||!self.password.text.length){self.message.text=@"Enter your email and password.";return;} [[ZENAuthService shared] signInWithEmail:self.email.text password:self.password.text completion:^(NSDictionary *s,NSError *e){ [self finish:s error:e]; }]; }
    else { if(!self.phone.text.length){self.message.text=@"Enter your phone number in E.164 format.";return;} if(!self.otp.text.length){ [[ZENAuthService shared] sendPhoneOTP:self.phone.text completion:^(NSError *e){ self.message.text=e?e.localizedDescription:@"OTP sent. Enter the code to continue."; }]; } else { [[ZENAuthService shared] verifyPhoneOTP:self.phone.text token:self.otp.text completion:^(NSDictionary *s,NSError *e){ [self finish:s error:e]; }]; } }
}
- (void)signupTap { if(!self.email.text.length||!self.password.text.length){self.message.text=@"Enter email and password first.";return;} [[ZENAuthService shared] signUpWithEmail:self.email.text password:self.password.text completion:^(NSDictionary *s,NSError *e){ self.message.text=e?e.localizedDescription:(s?@"Account created. Check your email if confirmation is enabled.":@""); }]; }
- (void)googleTap { NSString *base=ZENAuthSupabaseURL(); if([base containsString:@"YOUR-ZEN-PROJECT"]){self.message.text=@"Google login needs the ZEN Supabase project URL/configuration.";return;} NSString *redirect=[NSString stringWithFormat:@"%@://auth",ZENAuthRedirectScheme()]; NSString *escaped=[redirect stringByAddingPercentEncodingWithAllowedCharacters:NSCharacterSet.URLQueryAllowedCharacterSet]; NSString *u=[NSString stringWithFormat:@"%@/auth/v1/authorize?provider=google&redirect_to=%@",base,escaped]; [[UIApplication sharedApplication] openURL:[NSURL URLWithString:u] options:@{} completionHandler:nil]; }
- (void)finish:(NSDictionary *)session error:(NSError *)error { if(error){self.message.text=error.localizedDescription;return;} self.message.text=@"Signed in. Subscription activation is next.";
    UIWindow *w=self.view.window; if(w){ w.rootViewController=[[UINavigationController alloc] initWithRootViewController:[ZENSubscriptionGateViewController new]]; [w makeKeyAndVisible]; } }
@end
