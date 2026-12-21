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
                    if (refreshError) completion(nil, refreshError);
                    else [self requestZENAPI:path method:method body:body completion:completion];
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
    completion(nil, [NSError errorWithDomain:@"ZENAuth" code:401 userInfo:@{NSLocalizedDescriptionKey:@"Please sign in before activating a subscription key."}]);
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
        completion([result isKindOfClass:NSDictionary.class] ? result : e ? nil : @{}, e);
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
        NSDictionary *subscription = [account[@"subscription"] isKindOfClass:NSDictionary.class] ? account[@"subscription"] : @{};
        NSString *expires = [subscription[@"expires_at"] isKindOfClass:NSString.class] ? subscription[@"expires_at"] : nil;
        if (!expires.length && [account[@"expires_at"] isKindOfClass:NSString.class]) expires = account[@"expires_at"];
        if (expires.length) {
            [[NSUserDefaults standardUserDefaults] setObject:expires forKey:@"ZENSubscriptionExpiresAt"];
        }
        [self verifyDevice:deviceID completion:^(NSDictionary *verification, NSError *verifyError) {
            if (verifyError) { completion(nil, verifyError); return; }
            BOOL explicitlyInactive =
                ([verification[@"active"] respondsToSelector:@selector(boolValue)] && ![verification[@"active"] boolValue]) ||
                ([verification[@"device_active"] respondsToSelector:@selector(boolValue)] && ![verification[@"device_active"] boolValue]);
            if (explicitlyInactive) {
                completion(nil, [NSError errorWithDomain:@"ZENAuth" code:403 userInfo:@{NSLocalizedDescriptionKey:@"This subscription is not active on this device."}]);
                return;
            }
            [[NSUserDefaults standardUserDefaults] synchronize];
            completion(@{@"account":account, @"verification":verification ?: @{}, @"expires_at":expires ?: @""}, nil);
        }];
    }];
}
- (void)migrateDevice:(NSString *)deviceID completion:(void (^)(NSDictionary *, NSError *))completion {
    [self requestZENAPI:@"/api/devices/migrate" method:@"POST" body:@{@"device_id":deviceID ?: @""} completion:^(id result, NSError *e) { completion([result isKindOfClass:NSDictionary.class] ? result : nil, e); }];
}
- (void)fetchCategories:(void (^)(NSArray *, NSError *))completion {
    [self requestZENAPI:@"/api/categories" method:@"GET" body:nil completion:^(id result, NSError *e) {
        if (e) { completion(nil, e); return; }
        if ([result isKindOfClass:NSArray.class]) { completion(result, nil); return; }
        if ([result isKindOfClass:NSDictionary.class]) {
            NSDictionary *json = result;
            NSArray *items = nil;
            for (NSString *key in @[@"categories", @"data", @"items", @"results"]) {
                if ([json[key] isKindOfClass:NSArray.class]) { items = json[key]; break; }
            }
            completion(items ?: @[], nil);
            return;
        }
        completion(@[], nil);
    }];
}
- (void)fetchTargetsForCategory:(NSString *)categoryID completion:(void (^)(NSArray *, NSError *))completion {
    NSString *escaped = [categoryID stringByAddingPercentEncodingWithAllowedCharacters:NSCharacterSet.URLPathAllowedCharacterSet];
    NSString *path = [NSString stringWithFormat:@"/api/categories/%@/targets", escaped ?: @""];
    [self requestZENAPI:path method:@"GET" body:nil completion:^(id result, NSError *e) {
        if (e) { completion(nil, e); return; }
        if ([result isKindOfClass:NSArray.class]) { completion(result, nil); return; }
        if ([result isKindOfClass:NSDictionary.class]) {
            NSDictionary *json = result;
            NSArray *items = nil;
            for (NSString *key in @[@"targets", @"data", @"items", @"results"]) {
                if ([json[key] isKindOfClass:NSArray.class]) { items = json[key]; break; }
            }
            completion(items ?: @[], nil);
            return;
        }
        completion(@[], nil);
    }];
}

- (void)applyReplacementForTarget:(NSDictionary *)target completion:(void (^)(NSString *, NSError *))completion {
    NSString *targetID = [target[@"id"] isKindOfClass:NSString.class] ? target[@"id"] : nil;
    NSString *filename = [target[@"target_filename"] isKindOfClass:NSString.class] ? target[@"target_filename"] : nil;
    if (!targetID.length || !filename.length) {
        completion(nil, [NSError errorWithDomain:@"ZENFile" code:400 userInfo:@{NSLocalizedDescriptionKey:@"Target is missing its ID or replacement filename."}]);
        return;
    }
    NSString *safeName = [filename lastPathComponent];
    if (!safeName.length || ![safeName isEqualToString:filename] || [safeName containsString:@".."]) {
        completion(nil, [NSError errorWithDomain:@"ZENFile" code:400 userInfo:@{NSLocalizedDescriptionKey:@"Invalid replacement filename."}]);
        return;
    }
    NSString *token = [[NSUserDefaults standardUserDefaults] stringForKey:kZENAccessToken];
    if (!token.length || ![self isConfigured]) {
        completion(nil, [NSError errorWithDomain:@"ZENFile" code:401 userInfo:@{NSLocalizedDescriptionKey:@"Please sign in before applying a replacement file."}]);
        return;
    }
    NSString *query = [NSString stringWithFormat:@"/rest/v1/replacement_files?target_id=eq.%@&active=eq.true&select=storage_path,original_name",
        [targetID stringByAddingPercentEncodingWithAllowedCharacters:NSCharacterSet.URLQueryAllowedCharacterSet] ?: @""];
    NSURL *metaURL = [NSURL URLWithString:[ZENAuthSupabaseURL() stringByAppendingString:query]];
    NSMutableURLRequest *metaRequest = [NSMutableURLRequest requestWithURL:metaURL];
    metaRequest.HTTPMethod = @"GET";
    [metaRequest setValue:ZENAuthSupabaseAnonKey() forHTTPHeaderField:@"apikey"];
    [metaRequest setValue:[@"Bearer " stringByAppendingString:token] forHTTPHeaderField:@"Authorization"];
    NSURLSessionDataTask *metaTask = [[NSURLSession sharedSession] dataTaskWithRequest:metaRequest completionHandler:^(NSData *data, NSURLResponse *response, NSError *networkError) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (networkError) { completion(nil, networkError); return; }
            NSInteger status = [(NSHTTPURLResponse *)response statusCode];
            NSArray *rows = data.length ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
            if (status < 200 || status >= 300 || ![rows isKindOfClass:NSArray.class] || !rows.count) {
                completion(nil, [NSError errorWithDomain:@"ZENFile" code:status ?: 404 userInfo:@{NSLocalizedDescriptionKey:@"No active replacement file is configured for this target."}]);
                return;
            }
            NSDictionary *row = [rows.firstObject isKindOfClass:NSDictionary.class] ? rows.firstObject : @{};
            NSString *storagePath = [row[@"storage_path"] isKindOfClass:NSString.class] ? row[@"storage_path"] : nil;
            if (!storagePath.length || [storagePath containsString:@".."]) {
                completion(nil, [NSError errorWithDomain:@"ZENFile" code:400 userInfo:@{NSLocalizedDescriptionKey:@"Replacement storage path is invalid."}]);
                return;
            }
            NSString *encodedPath = [storagePath stringByAddingPercentEncodingWithAllowedCharacters:NSCharacterSet.URLPathAllowedCharacterSet];
            NSURL *fileURL = [NSURL URLWithString:[ZENAuthSupabaseURL() stringByAppendingFormat:@"/storage/v1/object/authenticated/zen-files/%@", encodedPath ?: @""]];
            NSMutableURLRequest *fileRequest = [NSMutableURLRequest requestWithURL:fileURL];
            fileRequest.HTTPMethod = @"GET";
            [fileRequest setValue:ZENAuthSupabaseAnonKey() forHTTPHeaderField:@"apikey"];
            [fileRequest setValue:[@"Bearer " stringByAppendingString:token] forHTTPHeaderField:@"Authorization"];
            NSURLSessionDataTask *fileTask = [[NSURLSession sharedSession] dataTaskWithRequest:fileRequest completionHandler:^(NSData *fileData, NSURLResponse *fileResponse, NSError *fileError) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (fileError) { completion(nil, fileError); return; }
                    NSInteger fileStatus = [(NSHTTPURLResponse *)fileResponse statusCode];
                    if (fileStatus < 200 || fileStatus >= 300 || !fileData.length) {
                        completion(nil, [NSError errorWithDomain:@"ZENFile" code:fileStatus ?: 404 userInfo:@{NSLocalizedDescriptionKey:@"Replacement file could not be downloaded."}]);
                        return;
                    }
                    NSString *documents = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
                    NSString *folder = [[documents stringByAppendingPathComponent:@"Targets"] stringByAppendingPathComponent:targetID];
                    NSError *directoryError = nil;
                    if (![[NSFileManager defaultManager] createDirectoryAtPath:folder withIntermediateDirectories:YES attributes:nil error:&directoryError]) {
                        completion(nil, directoryError); return;
                    }
                    NSString *destination = [folder stringByAppendingPathComponent:safeName];
                    NSError *writeError = nil;
                    if (![fileData writeToFile:destination options:NSDataWritingAtomic error:&writeError]) {
                        completion(nil, writeError); return;
                    }
                    completion(destination, nil);
                });
            }];
            [fileTask resume];
        });
    }];
    [metaTask resume];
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
