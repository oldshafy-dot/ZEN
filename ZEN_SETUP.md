# ZEN customer app setup

This source has been branded as **ZEN** and now contains a native iOS authentication layer matching the supplied Lovable/Supabase flow:

- Email + password sign-in
- Email sign-up
- Phone + SMS OTP
- Google OAuth entry point
- Sign-out/session persistence
- Subscription activation gate after authentication
- Pay Now is visibly locked with: **Pay Now • Not available yet**

## Supabase configuration

The supplied JavaScript examples are Lovable/Supabase web SDK calls. This project is a native Objective-C iOS app, so the same Auth API is implemented with native `NSURLSession` calls.

Before building, edit `ZENAuthConfig.m` and set:

- `ZENAuthSupabaseURL()` to the ZEN Supabase project URL
- `ZENAuthSupabaseAnonKey()` to the project's anon/publishable key

Google OAuth also requires the Supabase Google provider to be enabled and an iOS redirect/deep-link configuration to be completed.

## Subscription API

The subscription-key endpoint was not included in the supplied authentication API response. The app therefore stops at the subscription gate after successful authentication until the ZEN subscription activation API is supplied. No fake subscription activation is included.

## Branding

The customer-facing bundle display/name is **ZEN**. Internal legacy source symbols remain unchanged so the existing build and signing structure are not unnecessarily broken.

ZEN additions:
ZENAuthConfig.h
ZENAuthConfig.m
ZENAuthService.h
ZENAuthService.m
ZENLoginViewController.h
ZENLoginViewController.m
ZENSubscriptionGateViewController.h
ZENSubscriptionGateViewController.m
