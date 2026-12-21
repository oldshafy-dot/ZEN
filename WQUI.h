//
//  WQUI.h
//  WQ Files shared UI helpers
//

#import <UIKit/UIKit.h>
#import "WQLocalization.h"

NS_ASSUME_NONNULL_BEGIN

static inline UIBarButtonItemStyle wq_primary_button_style(void)
{
    // The hosted Xcode SDK currently used by the build does not declare
    // UIBarButtonItemStyleProminent. @available cannot make an unknown enum
    // constant compile, so use the SDK-safe style here.
    return UIBarButtonItemStylePlain;
}

dispatch_queue_t wq_io(void);
void wq_alert(UIViewController *host, NSString *title, NSString *_Nullable message);
void wq_set_back_action(UIViewController *controller, void (^handler)(void));
UIViewController *wq_presentation_host(UIViewController *host);
BOOL wq_deleting_allowed(void);
void wq_set_deleting_allowed(BOOL allowed);
BOOL wq_keep_before_restore(void);
void wq_set_keep_before_restore(BOOL keep);
BOOL wq_refuse_if_deleting_off(UIViewController *host);
UIAlertController *wq_alert_controller(NSString *_Nullable title, NSString *_Nullable message, UIAlertControllerStyle style);
UIView *wq_empty_state_view(NSString *_Nullable symbol, NSString *_Nullable title, NSString *_Nullable subtitle);
static const NSInteger kWQBackActionItemTag = 0x4241434b;
CGFloat wq_content_bottom_inset(UIViewController *vc);
void wq_set_table_empty_state(UITableView *table, NSString *_Nullable symbol, NSString *_Nullable title, NSString *_Nullable subtitle);
UIAlertAction *wq_alert_action(NSString *title, UIAlertActionStyle style, void (^_Nullable handler)(UIAlertAction *));
NSString *wq_size_text(unsigned long long size);
NSString *wq_app_version_line(void);
NSString *wq_app_build_tag(void);
extern const CGFloat kWQDeviceStripHeight;
UIView *wq_device_header(CGFloat width);
BOOL wq_tab_bar_covers_prompt(UIViewController *vc);
NSString *wq_device_line(void);
UIImage *_Nullable wq_app_icon(NSString *_Nullable bundleID);
extern NSString *const WQStoreIconsChangedNotification;
BOOL wq_store_icons_enabled(void);
void wq_set_store_icons_enabled(BOOL enabled);
BOOL wq_has_chosen_icon(NSString *bundleID);
void wq_set_chosen_icon(NSString *bundleID, UIImage *_Nullable image, void (^_Nullable completion)(BOOL saved));
void wq_store_search(NSString *term, void (^completion)(NSArray<NSDictionary *> *_Nullable results));
UIImage *_Nullable wq_decode_icon_thumbnail(NSData *_Nullable data);
void wq_store_download_icon(NSURL *artwork, void (^completion)(UIImage *_Nullable image));
void wq_reload_visible_rows(UITableView *tableView);
extern NSNotificationName const WQExcludedAppsChangedNotification;
BOOL wq_app_excluded(NSString *_Nullable bundleID);
void wq_set_app_excluded(NSString *bundleID, NSString *_Nullable name, BOOL excluded);
NSArray<NSDictionary<NSString *, NSString *> *> *wq_excluded_apps(void);
UIViewController *wq_excluded_apps_controller(void);
BOOL wq_is_favorite(NSString *path);
void wq_set_favorite(NSString *path, NSString *_Nullable title, BOOL readOnly, BOOL add);
UIView *wq_prism_background_view(void);
void wq_prism_install_background(UIViewController *vc);
BOOL wq_prism_enabled(void);
void wq_set_prism_enabled(BOOL enabled);
BOOL wq_prism_plain_background(void);
void wq_set_prism_plain_background(BOOL plain);
UIColor *_Nullable wq_prism_background_color(void);
void wq_set_prism_background_color(UIColor *_Nullable color);
@interface WQPrismPalette : NSObject
@property (nonatomic, strong) UIColor *baseTop, *baseBottom;
@property (nonatomic, copy) NSArray<UIColor *> *glows;
@end
WQPrismPalette *wq_prism_palette(BOOL dark);
void wq_scan_lifecycle_install(BOOL (*_Nullable keepRunning)(void));
void wq_scan_pause_for_background(void);
dispatch_queue_t wq_scan_queue(void);
void wq_scan_read(void (^work)(void));
typedef NS_ENUM(NSInteger, WQTabBusy) { WQTabBusyNone, WQTabBusyRunning, WQTabBusyWaiting };
@class WQScanTask;
BOOL wq_scan_task_waiting(WQScanTask *task);
@interface WQProgressHeaderView : UITableViewHeaderFooterView
- (void)setText:(nullable NSString *)text fraction:(float)fraction;
@end
void wq_set_tab_busy(UIViewController *tabRoot, NSString *title, WQTabBusy state);

NS_ASSUME_NONNULL_END
