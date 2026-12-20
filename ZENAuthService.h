#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface ZENAuthService : NSObject
+ (instancetype)shared;
- (void)signInWithEmail:(NSString *)email password:(NSString *)password completion:(void (^)(NSDictionary *_Nullable session, NSError *_Nullable error))completion;
- (void)signUpWithEmail:(NSString *)email password:(NSString *)password completion:(void (^)(NSDictionary *_Nullable session, NSError *_Nullable error))completion;
- (void)sendPhoneOTP:(NSString *)phone completion:(void (^)(NSError *_Nullable error))completion;
- (void)verifyPhoneOTP:(NSString *)phone token:(NSString *)token completion:(void (^)(NSDictionary *_Nullable session, NSError *_Nullable error))completion;
- (void)signOut;
- (BOOL)hasSession;
@end

NS_ASSUME_NONNULL_END
