#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface ZENAuthService : NSObject
+ (instancetype)shared;

- (void)signInWithEmail:(NSString *)email password:(NSString *)password completion:(void (^)(NSDictionary *_Nullable session, NSError *_Nullable error))completion;
- (void)signUpWithEmail:(NSString *)email password:(NSString *)password completion:(void (^)(NSDictionary *_Nullable session, NSError *_Nullable error))completion;
- (void)sendPhoneOTP:(NSString *)phone completion:(void (^)(NSError *_Nullable error))completion;
- (void)verifyPhoneOTP:(NSString *)phone token:(NSString *)token completion:(void (^)(NSDictionary *_Nullable session, NSError *_Nullable error))completion;
- (void)exchangeOAuthCode:(NSString *)code completion:(void (^)(NSDictionary *_Nullable session, NSError *_Nullable error))completion;

- (void)currentUserID:(void (^)(NSString *_Nullable userID, NSError *_Nullable error))completion;
- (void)redeemSubscriptionKey:(NSString *)key completion:(void (^)(NSDictionary *_Nullable result, NSError *_Nullable error))completion;
- (void)fetchSubscriptionEntitlement:(void (^)(NSDictionary *_Nullable result, NSError *_Nullable error))completion;
- (void)verifyDevice:(NSString *)deviceID completion:(void (^)(NSDictionary *_Nullable result, NSError *_Nullable error))completion;
- (void)migrateDevice:(NSString *)deviceID completion:(void (^)(NSDictionary *_Nullable result, NSError *_Nullable error))completion;
- (void)fetchCategories:(void (^)(NSArray *_Nullable categories, NSError *_Nullable error))completion;
- (void)fetchTargetsForCategory:(NSString *)categoryID completion:(void (^)(NSArray *_Nullable targets, NSError *_Nullable error))completion;
- (void)applyReplacementForTarget:(NSDictionary *)target completion:(void (^)(NSString *_Nullable destinationPath, NSError *_Nullable error))completion;

- (void)signOut;
- (void)restoreActiveSubscription:(NSString *)deviceID completion:(void (^)(NSDictionary *_Nullable result, NSError *_Nullable error))completion;
- (NSString *)deviceIdentifier;
- (BOOL)hasSession;
@end

NS_ASSUME_NONNULL_END
