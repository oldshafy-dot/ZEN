#import "ZENAuthService.h"
#import "ZENAuthConfig.h"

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
    return base.length && key.length &&
           ![base containsString:@"YOUR-ZEN-PROJECT"] &&
           ![key containsString:@"YOUR_SUPABASE"];
}

- (void)requestAuth:(NSString *)path method:(NSString *)method body:(NSDictionary *)body completion:(void (^)(NSDictionary *, NSError *))completion {
    if (![self isConfigured]) {
        completion(nil, [NSError errorWithDomain:@"ZENAuth" code:1001 userInfo:@{NSLocalizedDescriptionKey:@"ZEN authentication is not configured. Add the Supabase project URL and publishable key."}]);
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

    [[NSURLSession sharedSession] dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self finishAuthResponse:data response:response error:error completion:completion];
        });
    }].resume;
}

- (void)requestREST:(NSString *)path method:(NSString *)method body:(NSDictionary *)body completion:(void (^)(id _Nullable result, NSError *_Nullable error))completion {
    if (![self isConfigured]) {
        completion(nil, [NSError errorWithDomain:@"ZENAPI" code:1001 userInfo:@{NSLocalizedDescriptionKey:@"ZEN API is not configured. Add the Supabase project URL and publishable key."}]);
        return;
    }
    NSURL *url = [NSURL URLWithString:[ZENAuthSupabaseURL() stringByAppendingFormat:@"/rest/v1%@", path]];
    NSMutableURLRequest *r = [NSMutableURLRequest requestWithURL:url];
    r.HTTPMethod = method;
    [r setValue:ZENAuthSupabaseAnonKey() forHTTPHeaderField:@"apikey"];
    [r setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    [r setValue:@"return=representation" forHTTPHeaderField:@"Prefer"];
    NSString *token = [[NSUserDefaults standardUserDefaults] stringForKey:kZENAccessToken];
    if (token.length) [r setValue:[@"Bearer " stringByAppendingString:token] forHTTPHeaderField:@"Authorization"];
    if (body) r.HTTPBody = [NSJSONSerialization dataWithJSONObject:body options:0 error:nil];

    [[NSURLSession sharedSession] dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (error) { completion(nil, error); return; }
            id json = data.length ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
            NSInteger status = [(NSHTTPURLResponse *)response statusCode];
            if (status < 200 || status >= 300) {
                NSString *msg = [json isKindOfClass:NSDictionary.class] ? json[@"message"] : nil;
                if (![msg isKindOfClass:NSString.class] || !msg.length) msg = @"ZEN API request failed.";
                completion(nil, [NSError errorWithDomain:@"ZENAPI" code:status userInfo:@{NSLocalizedDescriptionKey:msg}]);
                return;
            }
            completion(json, nil);
        });
    }].resume;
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
    [self requestAuth:@"/otp" method:@"POST" body:@{@"phone":phone} completion:^(NSDictionary *s, NSError *e) { completion(e); }];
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
    [self currentUserID:^(NSString *userID, NSError *error) {
        if (error) { completion(nil, error); return; }
        [self requestREST:@"/rpc/redeem_subscription_key" method:@"POST" body:@{@"p_customer_id":userID, @"p_key":key} completion:^(id result, NSError *e) {
            completion([result isKindOfClass:NSDictionary.class] ? result : ([result isKindOfClass:NSArray.class] ? [result firstObject] : nil), e);
        }];
    }];
}
- (void)fetchSubscriptionEntitlement:(void (^)(NSDictionary *, NSError *))completion {
    [self currentUserID:^(NSString *userID, NSError *error) {
        if (error) { completion(nil, error); return; }
        [self requestREST:@"/rpc/get_customer_entitlement" method:@"POST" body:@{@"p_customer_id":userID} completion:^(id result, NSError *e) {
            completion([result isKindOfClass:NSDictionary.class] ? result : ([result isKindOfClass:NSArray.class] ? [result firstObject] : nil), e);
        }];
    }];
}
- (void)migrateDevice:(NSString *)deviceID completion:(void (^)(NSDictionary *, NSError *))completion {
    [self currentUserID:^(NSString *userID, NSError *error) {
        if (error) { completion(nil, error); return; }
        [self requestREST:@"/rpc/migrate_customer_device" method:@"POST" body:@{@"p_customer_id":userID, @"p_new_device_id":deviceID} completion:^(id result, NSError *e) {
            completion([result isKindOfClass:NSDictionary.class] ? result : ([result isKindOfClass:NSArray.class] ? [result firstObject] : nil), e);
        }];
    }];
}
- (void)fetchCategories:(void (^)(NSArray *, NSError *))completion {
    [self requestREST:@"/categories?active=eq.true&order=created_at.desc" method:@"GET" body:nil completion:^(id result, NSError *error) {
        completion([result isKindOfClass:NSArray.class] ? result : nil, error);
    }];
}
- (void)fetchTargetsForCategory:(NSString *)categoryID completion:(void (^)(NSArray *, NSError *))completion {
    NSString *escaped = [categoryID stringByAddingPercentEncodingWithAllowedCharacters:NSCharacterSet.URLQueryAllowedCharacterSet];
    NSString *path = [NSString stringWithFormat:@"/targets?category_id=eq.%@&active=eq.true&order=created_at.desc", escaped ?: @""];
    [self requestREST:path method:@"GET" body:nil completion:^(id result, NSError *error) {
        completion([result isKindOfClass:NSArray.class] ? result : nil, error);
    }];
}
- (void)signOut {
    NSString *token = [[NSUserDefaults standardUserDefaults] stringForKey:kZENAccessToken];
    if (token.length && [self isConfigured]) [self requestAuth:@"/logout" method:@"POST" body:nil completion:^(__unused NSDictionary *s, __unused NSError *e) {}];
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:kZENAccessToken];
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:kZENRefreshToken];
    [[NSUserDefaults standardUserDefaults] removeObjectForKey:@"ZENSubscriptionExpiresAt"];
}
- (BOOL)hasSession {
    return [[[NSUserDefaults standardUserDefaults] stringForKey:kZENAccessToken] length] > 0;
}
@end
