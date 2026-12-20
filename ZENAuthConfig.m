# ZEN uses the Lovable Cloud Supabase project for customer authentication and entitlement APIs.
# This is a publishable client key, not a service-role/secret key.
#import "ZENAuthConfig.h"

NSString *ZENAuthSupabaseURL(void)
{
    return @"https://c--6c2f2040-a361-438a-a17a-421659ae9023-prod.lovable.cloud";
}

NSString *ZENAuthSupabaseAnonKey(void)
{
    return @"sb_publishable_6eMsb1wYof_uh2eGcoUmwQ_mEyrQ_Nk";
}

NSString *ZENAPIBaseURL(void)
{
    return @"https://api-zendashboard.lovable.app";
}

NSString *ZENAuthRedirectScheme(void)
{
    return @"zen";
}
