#import "ZENAuthService.h"
#import "ZENAuthConfig.h"

static NSString *const kZENAccessToken = @"ZENAuthAccessToken";
static NSString *const kZENRefreshToken = @"ZENAuthRefreshToken";

@implementation ZENAuthService
+ (instancetype)shared { static ZENAuthService *s; static dispatch_once_t once; dispatch_once(&once, ^{ s=[ZENAuthService new]; }); return s; }

- (void)request:(NSString *)path method:(NSString *)method body:(NSDictionary *)body completion:(void (^)(NSDictionary *, NSError *))completion
{
    NSString *base = ZENAuthSupabaseURL();
    if ([base containsString:@"YOUR-ZEN-PROJECT"] || [ZENAuthSupabaseAnonKey() containsString:@"YOUR_SUPABASE"]) {
        NSError *e=[NSError errorWithDomain:@"ZENAuth" code:1001 userInfo:@{NSLocalizedDescriptionKey:@"ZEN authentication is not configured. Add the Supabase project URL and publishable/anon key in ZENAuthConfig.m."}];
        completion(nil,e); return;
    }
    NSURL *url=[NSURL URLWithString:[base stringByAppendingFormat:@"/auth/v1%@",path]];
    NSMutableURLRequest *r=[NSMutableURLRequest requestWithURL:url];
    r.HTTPMethod=method;
    [r setValue:ZENAuthSupabaseAnonKey() forHTTPHeaderField:@"apikey"];
    [r setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    NSString *token=[[NSUserDefaults standardUserDefaults] stringForKey:kZENAccessToken];
    if (token.length) [r setValue:[@"Bearer " stringByAppendingString:token] forHTTPHeaderField:@"Authorization"];
    if (body) r.HTTPBody=[NSJSONSerialization dataWithJSONObject:body options:0 error:nil];
    NSURLSessionDataTask *task=[[NSURLSession sharedSession] dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *response, NSError *error){
        dispatch_async(dispatch_get_main_queue(), ^{
            if(error){ completion(nil,error); return; }
            NSDictionary *json=nil; if(data.length) json=[NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            NSInteger status=((NSHTTPURLResponse *)response).statusCode;
            if(status<200 || status>=300){ NSString *msg=[json[@"msg"] isKindOfClass:NSString.class]?json[@"msg"]:[json[@"error_description"] isKindOfClass:NSString.class]?json[@"error_description"]:json[@"message"]; if(!msg.length) msg=@"Authentication request failed."; completion(nil,[NSError errorWithDomain:@"ZENAuth" code:status userInfo:@{NSLocalizedDescriptionKey:msg}]); return; }
            if(json[@"access_token"]) { [[NSUserDefaults standardUserDefaults] setObject:json[@"access_token"] forKey:kZENAccessToken]; if(json[@"refresh_token"]) [[NSUserDefaults standardUserDefaults] setObject:json[@"refresh_token"] forKey:kZENRefreshToken]; [[NSUserDefaults standardUserDefaults] synchronize]; }
            completion(json,nil);
        });
    }]; [task resume];
}

- (void)signInWithEmail:(NSString *)email password:(NSString *)password completion:(void (^)(NSDictionary *, NSError *))completion
{ [self request:@"/token?grant_type=password" method:@"POST" body:@{ @"email":email, @"password":password } completion:completion]; }

- (void)signUpWithEmail:(NSString *)email password:(NSString *)password completion:(void (^)(NSDictionary *, NSError *))completion
{ [self request:@"/signup" method:@"POST" body:@{ @"email":email, @"password":password } completion:completion]; }

- (void)sendPhoneOTP:(NSString *)phone completion:(void (^)(NSError *))completion
{ [self request:@"/otp" method:@"POST" body:@{ @"phone":phone } completion:^(NSDictionary *s,NSError *e){ completion(e); }]; }

- (void)verifyPhoneOTP:(NSString *)phone token:(NSString *)token completion:(void (^)(NSDictionary *, NSError *))completion
{ [self request:@"/verify" method:@"POST" body:@{ @"phone":phone, @"token":token, @"type":@"sms" } completion:completion]; }

- (void)signOut { [[NSUserDefaults standardUserDefaults] removeObjectForKey:kZENAccessToken]; [[NSUserDefaults standardUserDefaults] removeObjectForKey:kZENRefreshToken]; }
- (BOOL)hasSession { return [[[NSUserDefaults standardUserDefaults] stringForKey:kZENAccessToken] length] > 0; }
@end
