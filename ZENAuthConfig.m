#import "ZENAuthConfig.h"

NSString *ZENAuthSupabaseURL(void)
{
    return @"https://YOUR-ZEN-PROJECT.supabase.co";
}

NSString *ZENAuthSupabaseAnonKey(void)
{
    return @"YOUR_SUPABASE_ANON_OR_PUBLISHABLE_KEY";
}

NSString *ZENAuthRedirectScheme(void)
{
    return @"zen";
}
