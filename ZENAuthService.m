#import "ZENAuthService.h"
#import "ZENAuthConfig.h"
#import <UIKit/UIKit.h>

static NSString *const kZENAccessToken = @"ZENAuthAccessToken";
static NSString *const kZENRefreshToken = @"ZENAuthRefreshToken";

@implementation ZENAuthService

+ (instancetype)shared {
    static ZENAuthService *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [ZENAuthService new]; });
    return s;
}

- (BOOL)isConfigured {
    NSString *base = ZENAuthSupabaseURL();
    NSString *key = ZENAuthSupabaseAnonKey();
    return base.length && key.length && ![base containsString:@"YOUR-ZEN-PROJECT"] && ![key containsString:@"YOUR_SUPABASE"];
}

- (void)requestAuth:(NSString *)path method:(NSString *)method body:(NSDictionary *)body completion:(void (^)(NSDictionary *, NSError *))completion {
    if (![self isConfigured]) {
        completion(nil, [NSError errorWithDomain:@"ZENAuth" code:1001 userInfo:@{NSLocalizedDescriptionKey:@"ZEN authentication is not configured."}]);
        return;
    }
    NSURL *url = [NSURL URLWithString:[ZENAuthSupabaseURL() stringByAppendingFormat:@"/auth/v1%@", path]];
    NSMutableURLRequest *r = [NSMutableURLRequest requestWithURL:url];
    r.HTTPMethod = method;
    [r setValue:ZENAuthSupabaseAnonKey() forHTTPHeaderField:@"apikey"];
    [r setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    NSString *token = [[NSUserDefaults standardUserDefaults] stringForKey:kZENAccessToken];
    if (token.length) [r setValue:[@"Bearer " stringByAppendingString:token] forHTTPHeaderField:@"Authorization"];
    if (body) r.HTTPBody = [NSJSONSerialization dataWithJSONObject:body options:0 error:nil];
    NSURLSessionDataTask *task = [[NSURLSession sharedSession] dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self finishAuthResponse:data response:response error:error completion:completion];
        });
    }];
    [task resume];
}

- (void)refreshAccessToken:(void (^)(NSError *_Nullable error))completion {
    NSString *refresh = [[NSUserDefaults standardUserDefaults] stringForKey:kZENRefreshToken];
    if (!refresh.length) {
        completion([NSError errorWithDomain:@"ZENAuth" code:401 userInfo:@{NSLocalizedDescriptionKey:@"Saved ZEN session has expired."}]);
        return;
    }
    // A refresh request must not send the expired access token as Authorization.
    // requestAuth normally attaches the saved access token, which can make
    // Supabase reject the refresh before it evaluates the refresh token.
    NSURL *url = [NSURL URLWithString:[ZENAuthSupabaseURL() stringByAppendingString:@"/auth/v1/token?grant_type=refresh_token"]];
    NSMutableURLRequest *r = [NSMutableURLRequest requestWithURL:url];
    r.HTTPMethod = @"POST";
    [r setValue:ZENAuthSupabaseAnonKey() forHTTPHeaderField:@"apikey"];
    [r setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    r.HTTPBody = [NSJSONSerialization dataWithJSONObject:@{@"refresh_token":refresh} options:0 error:nil];
    NSURLSessionDataTask *task = [[NSURLSession sharedSession] dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *response, NSError *networkError) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self finishAuthResponse:data response:response error:networkError completion:^(__unused NSDictionary *json, NSError *error) {
                completion(error);
            }];
        });
    }];
    [task resume];
}

- (void)requestZENAPI:(NSString *)path method:(NSString *)method body:(NSDictionary *)body completion:(void (^)(id _Nullable, NSError *_Nullable))completion {
    NSString *token = [[NSUserDefaults standardUserDefaults] stringForKey:kZENAccessToken];
    if (!token.length) {
        completion(nil, [NSError errorWithDomain:@"ZENAPI" code:401 userInfo:@{NSLocalizedDescriptionKey:@"Please sign in again."}]);
        return;
    }
    NSURL *url = [NSURL URLWithString:[ZENAPIBaseURL() stringByAppendingString:path]];
    if (!url) {
        completion(nil, [NSError errorWithDomain:@"ZENAPI" code:1001 userInfo:@{NSLocalizedDescriptionKey:@"Invalid ZEN API URL."}]);
        return;
    }
    NSMutableURLRequest *r = [NSMutableURLRequest requestWithURL:url];
    r.HTTPMethod = method;
    [r setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    [r setValue:[@"Bearer " stringByAppendingString:token] forHTTPHeaderField:@"Authorization"];
    NSString *deviceID = [self deviceIdentifier];
    if (deviceID.length) [r setValue:deviceID forHTTPHeaderField:@"X-Device-ID"];
    if (body) r.HTTPBody = [NSJSONSerialization dataWithJSONObject:body options:0 error:nil];
    NSURLSessionDataTask *task = [[NSURLSession sharedSession] dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (error) { completion(nil, error); return; }
            id json = data.length ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
            NSInteger status = [(NSHTTPURLResponse *)response statusCode];
            if (status == 401) {
                [self refreshAccessToken:^(NSError *refreshError) {
                    if (refreshError) {
                        completion(nil, refreshError);
                    } else {
                        [self requestZENAPI:path method:method body:body completion:completion];
                    }
                }];
                return;
            }
            if (status < 200 || status >= 300) {
                NSString *msg = nil;
                if ([json isKindOfClass:NSDictionary.class]) {
                    msg = [json[@"error"] isKindOfClass:NSString.class] ? json[@"error"] : nil;
                    if (!msg.length) msg = [json[@"message"] isKindOfClass:NSString.class] ? json[@"message"] : nil;
                }
                if (!msg.length) msg = [NSString stringWithFormat:@"ZEN API request failed (HTTP %ld).", (long)status];
                completion(nil, [NSError errorWithDomain:@"ZENAPI" code:status userInfo:@{NSLocalizedDescriptionKey:msg}]);
                return;
            }
            completion(json, nil);
        });
    }];
    [task resume];
}

- (void)finishAuthResponse:(NSData *)data response:(NSURLResponse *)response error:(NSError *)error completion:(void (^)(NSDictionary *, NSError *))completion {
    if (error) { completion(nil, error); return; }
    NSDictionary *json = data.length ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
    NSInteger status = [(NSHTTPURLResponse *)response statusCode];
    if (status < 200 || status >= 300) {
        NSString *msg = nil;
        if ([json isKindOfClass:NSDictionary.class]) {
            msg = [json[@"msg"] isKindOfClass:NSString.class] ? json[@"msg"] : nil;
            if (!msg.length) msg = [json[@"error_description"] isKindOfClass:NSString.class] ? json[@"error_description"] : nil;
            if (!msg.length) msg = [json[@"message"] isKindOfClass:NSString.class] ? json[@"message"] : nil;
        }
        if (!msg.length) msg = @"Authentication request failed.";
        completion(nil, [NSError errorWithDomain:@"ZENAuth" code:status userInfo:@{NSLocalizedDescriptionKey:msg}]);
        return;
    }
    if ([json isKindOfClass:NSDictionary.class] && json[@"access_token"]) {
        [[NSUserDefaults standardUserDefaults] setObject:json[@"access_token"] forKey:kZENAccessToken];
        if (json[@"refresh_token"]) [[NSUserDefaults standardUserDefaults] setObject:json[@"refresh_token"] forKey:kZENRefreshToken];
        [[NSUserDefaults standardUserDefaults] synchronize];
    }
    completion(json, nil);
}

- (void)signInWithEmail:(NSString *)email password:(NSString *)password completion:(void (^)(NSDictionary *, NSError *))completion {
    [self requestAuth:@"/token?grant_type=password" method:@"POST" body:@{@"email":email, @"password":password} completion:completion];
}
- (void)signUpWithEmail:(NSString *)email password:(NSString *)password completion:(void (^)(NSDictionary *, NSError *))completion {
    [self requestAuth:@"/signup" method:@"POST" body:@{@"email":email, @"password":password} completion:completion];
}
- (void)sendPhoneOTP:(NSString *)phone completion:(void (^)(NSError *))completion {
    [self requestAuth:@"/otp" method:@"POST" body:@{@"phone":phone} completion:^(NSDictionary *s, NSError *e) { (void)s; completion(e); }];
}
- (void)verifyPhoneOTP:(NSString *)phone token:(NSString *)token completion:(void (^)(NSDictionary *, NSError *))completion {
    [self requestAuth:@"/verify" method:@"POST" body:@{@"phone":phone, @"token":token, @"type":@"sms"} completion:completion];
}
- (void)currentUserID:(void (^)(NSString *, NSError *))completion {
    [self requestAuth:@"/user" method:@"GET" body:nil completion:^(NSDictionary *json, NSError *error) {
        NSString *uid = [json[@"id"] isKindOfClass:NSString.class] ? json[@"id"] : nil;
        if (!error && !uid.length) error = [NSError errorWithDomain:@"ZENAuth" code:1002 userInfo:@{NSLocalizedDescriptionKey:@"Authenticated user ID was not returned."}];
        completion(uid, error);
    }];
}
- (void)redeemSubscriptionKey:(NSString *)key completion:(void (^)(NSDictionary *, NSError *))completion {
    NSString *token = [[NSUserDefaults standardUserDefaults] stringForKey:kZENAccessToken];
    if (token.length) {
        [self requestZENAPI:@"/api/subscriptions/redeem" method:@"POST" body:@{@"key":key} completion:^(id result, NSError *e) {
            completion([result isKindOfClass:NSDictionary.class] ? result : nil, e);
        }];
        return;
    }

    [self requestAuth:@"/signup" method:@"POST" body:@{} completion:^(NSDictionary *session, NSError *e) {
        if (e) { completion(nil, e); return; }
        NSString *newToken = [[NSUserDefaults standardUserDefaults] stringForKey:kZENAccessToken];
        if (!newToken.length && [session[@"access_token"] isKindOfClass:NSString.class]) {
            [[NSUserDefaults standardUserDefaults] setObject:session[@"access_token"] forKey:kZENAccessToken];
            if ([session[@"refresh_token"] isKindOfClass:NSString.class])
                [[NSUserDefaults standardUserDefaults] setObject:session[@"refresh_token"] forKey:kZENRefreshToken];
            [[NSUserDefaults standardUserDefaults] synchronize];
            newToken = session[@"access_token"];
        }
        if (!newToken.length) {
            completion(nil, [NSError errorWithDomain:@"ZENAuth" code:1003 userInfo:@{NSLocalizedDescriptionKey:@"Anonymous ZEN sign-in is not enabled on the server."}]);
            return;
        }
        [self requestZENAPI:@"/api/subscriptions/redeem" method:@"POST" body:@{@"key":key} completion:^(id result, NSError *apiError) {
            completion([result isKindOfClass:NSDictionary.class] ? result : nil, apiError);
        }];
    }];
}
- (void)fetchSubscriptionEntitlement:(void (^)(NSDictionary *, NSError *))completion {
    [self requestZENAPI:@"/api/account" method:@"GET" body:nil completion:^(id result, NSError *e) { completion([result isKindOfClass:NSDictionary.class] ? result : nil, e); }];
}
- (NSString *)deviceIdentifier {
    NSString *value = UIDevice.currentDevice.identifierForVendor.UUIDString;
    return value.length ? value : @"";
}
- (void)verifyDevice:(NSString *)deviceID completion:(void (^)(NSDictionary *, NSError *))completion {
    [self requestZENAPI:@"/api/devices/verify" method:@"POST" body:@{@"device_id":deviceID ?: @""} completion:^(id result, NSError *e) {
        completion([result isKindOfClass:NSDictionary.class] ? result : nil, e);
    }];
}
- (void)restoreActiveSubscription:(NSString *)deviceID completion:(void (^)(NSDictionary *, NSError *))completion {
    if (!self.hasSession) {
        completion(nil, [NSError errorWithDomain:@"ZENAuth" code:401 userInfo:@{NSLocalizedDescriptionKey:@"No saved ZEN session."}]);
        return;
    }
    [self requestZENAPI:@"/api/account" method:@"GET" body:nil completion:^(id result, NSError *e) {
        if (e) { completion(nil, e); return; }
        NSDictionary *account = [result isKindOfClass:NSDictionary.class] ? result : @{};
        NSDictionary *subscription = [account[@"subscription"] isKindOfClass:NSDictionary.class] ? account[@"subscription"] : nil;
        NSString *expires = [subscription[@"expires_at"] isKindOfClass:NSString.class] ? subscription[@"expires_at"] : nil;
        // The server is the source of truth for subscription expiry. Do not reject
        // a valid session just because a client-side ISO-8601 parser cannot read
        // the server's timestamp format.
        if (expires.length) {
            [[NSUserDefaults standardUserDefaults] setObject:expires forKey:@"ZENSubscriptionExpiresAt"];
        }
        [self verifyDevice:deviceID completion:^(NSDictionary *verification, NSError *verifyError) {
            if (verifyError) { completion(nil, verifyError); return; }

            // A successful verify response is authoritative. Older API responses
            // may omit one of the boolean fields, so reject only explicit false.
            BOOL explicitlyInactive =
                ([verification[@"active"] respondsToSelector:@selector(boolValue)] && ![verification[@"active"] boolValue]) ||
                ([verification[@"device_active"] respondsToSelector:@selector(boolValue)] && ![verification[@"device_active"] boolValue]);
            if (explicitlyInactive) {
                completion(nil, [NSError errorWithDomain:@"ZENAuth" code:403 userInfo:@{NSLocalizedDescriptionKey:@"This subscription is not active on this device."}]);
                return;
            }
            [[NSUserDefaults standardUserDefaults] synchronize];
            completion(@{@"account":account, @"verification":verification, @"expires_at":expires}, nil);
        }];
    }];
}
- (void)migrateDevice:(NSString *)deviceID completion:(void (^)(NSDictionary *, NSError *))completion {
    [self requestZENAPI:@"/api/devices/migrate" method:@"POST" body:@{@"device_id":deviceID} completion:^(id result, NSError *e) { completion([result isKindOfClass:NSDictionary.class] ? result : nil, e); }];
}
- (void)fetchCategories:(void (^)(NSArray *, NSError *))completion {
    [self requestZENAPI:@"/api/categories" method:@"GET" body:nil completion:^(id result, NSError *e) {
        completion([result isKindOfClass:NSArray.class] ? result : (e ? nil : @[]), e);
    }];
}
- (void)fetchTargetsForCategory:(NSString *)categoryID completion:(void (^)(NSArray *, NSError *))completion {
    NSString *escaped = [categoryID stringByAddingPercentEncodingWithAllowedCharacters:NSCharacterSet.URLPathAllowedCharacterSet];
    NSString *path = [NSString stringWithFormat:@"/api/categories/%@/targets", escaped ?: @""];
    [self requestZENAPI:path method:@"GET" body:nil completion:^(id result, NSError *e) { completion([result isKindOfClass:NSArray.class] ? result : @[], e); }];
}
- (void)signOut {
    NSString *token = [[NSUserDefaults standardUserDefaults] stringForKey:kZENAccessToken];
    if (token.length && [self isConfigured]) [self requestAuth:@"/logout" method:@"POST" body:nil completion:^(__unused NSDictionary *s, __unused NSError *e) {}];
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:kZENAccessToken];
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:kZENRefreshToken];
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:@"ZENSubscriptionExpiresAt"];
}
- (void)exchangeOAuthCode:(NSString *)code completion:(void (^)(NSDictionary *, NSError *))completion {
    if (!code.length) {
        completion(nil, [NSError errorWithDomain:@"ZENAuth" code:1004 userInfo:@{NSLocalizedDescriptionKey:@"Google sign-in did not return an authorization code."}]);
        return;
    }
    NSURL *url = [NSURL URLWithString:[ZENAuthSupabaseURL() stringByAppendingString:@"/auth/v1/token?grant_type=authorization_code"]];
    NSMutableURLRequest *r = [NSMutableURLRequest requestWithURL:url];
    r.HTTPMethod = @"POST";
    [r setValue:ZENAuthSupabaseAnonKey() forHTTPHeaderField:@"apikey"];
    [r setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    r.HTTPBody = [NSJSONSerialization dataWithJSONObject:@{@"code":code} options:0 error:nil];
    NSURLSessionDataTask *task = [[NSURLSession sharedSession] dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *response, NSError *networkError) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self finishAuthResponse:data response:response error:networkError completion:completion];
        });
    }];
    [task resume];
}
- (BOOL)hasSession {
    return [[[NSUserDefaults standardUserDefaults] stringForKey:kZENAccessToken] length] > 0;
}
@end