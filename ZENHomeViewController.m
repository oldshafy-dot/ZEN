#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import "ZENAuthService.h"

@interface ZENHomeViewController : UIViewController <UIDocumentPickerDelegate>
@end

@interface ZENHomeViewController () <UITableViewDelegate, UITableViewDataSource>
@property(nonatomic,strong) UISegmentedControl *tabs;
@property(nonatomic,strong) UITableView *table;
@property(nonatomic,strong) UILabel *status;
@property(nonatomic,strong) NSArray *categories;
@property(nonatomic,strong) NSArray *targets;
@property(nonatomic,strong) NSDictionary *account;
@property(nonatomic,strong) NSTimer *timer;
@end

@implementation ZENHomeViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.systemBackgroundColor;
    self.title = @"App Data";

    self.tabs = [[UISegmentedControl alloc] initWithItems:@[@"Categories", @"Account"]];
    self.tabs.selectedSegmentIndex = 0;
    [self.tabs addTarget:self action:@selector(tabChanged) forControlEvents:UIControlEventValueChanged];
    self.navigationItem.titleView = self.tabs;

    self.status = [UILabel new];
    self.status.textColor = UIColor.secondaryLabelColor;
    self.status.textAlignment = NSTextAlignmentCenter;
    self.status.numberOfLines = 0;
    self.status.translatesAutoresizingMaskIntoConstraints = NO;

    self.table = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleInsetGrouped];
    self.table.translatesAutoresizingMaskIntoConstraints = NO;
    self.table.delegate = self;
    self.table.dataSource = self;

    [self.view addSubview:self.status];
    [self.view addSubview:self.table];
    UILayoutGuide *g = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [self.status.topAnchor constraintEqualToAnchor:g.topAnchor constant:12],
        [self.status.leadingAnchor constraintEqualToAnchor:g.leadingAnchor constant:20],
        [self.status.trailingAnchor constraintEqualToAnchor:g.trailingAnchor constant:-20],
        [self.table.topAnchor constraintEqualToAnchor:self.status.bottomAnchor constant:8],
        [self.table.leadingAnchor constraintEqualToAnchor:g.leadingAnchor],
        [self.table.trailingAnchor constraintEqualToAnchor:g.trailingAnchor],
        [self.table.bottomAnchor constraintEqualToAnchor:g.bottomAnchor],
    ]];

    UIBarButtonItem *refresh = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemRefresh target:self action:@selector(loadData)];
    self.navigationItem.rightBarButtonItem = refresh;

    [self loadData];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self loadData];
    [self.timer invalidate];
    self.timer = [NSTimer scheduledTimerWithTimeInterval:1.0 target:self selector:@selector(updateAccountTimer) userInfo:nil repeats:YES];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self.timer invalidate];
    self.timer = nil;
}

- (void)tabChanged {
    self.status.text = @"";
    [self.table reloadData];
    if (self.tabs.selectedSegmentIndex == 1) [self loadAccount];
}

- (void)loadData {
    self.status.text = @"Loading ZEN…";
    __weak typeof(self) weakSelf = self;
    [[ZENAuthService shared] fetchSubscriptionEntitlement:^(NSDictionary *account, NSError *accountError) {
        if (accountError) {
            weakSelf.status.text = accountError.localizedDescription;
            return;
        }
        weakSelf.account = account ?: @{};
        [[ZENAuthService shared] fetchCategories:^(NSArray *categories, NSError *categoryError) {
            if (categoryError) {
                weakSelf.status.text = categoryError.localizedDescription;
                return;
            }
            weakSelf.categories = categories ?: @[];
            weakSelf.targets = nil;
            weakSelf.status.text = weakSelf.categories.count ? @"" : @"No categories are available yet.";
            [weakSelf.table reloadData];
        }];
    }];
}

- (void)loadAccount {
    [[ZENAuthService shared] fetchSubscriptionEntitlement:^(NSDictionary *result, NSError *error) {
        if (!error) {
            self.account = result ?: @{};
            [self.table reloadData];
        } else {
            self.status.text = error.localizedDescription;
        }
    }];
}

- (void)updateAccountTimer {
    if (self.tabs.selectedSegmentIndex == 1) [self.table reloadData];
}

- (NSString *)subscriptionExpiry {
    NSDictionary *subscription = [self.account[@"subscription"] isKindOfClass:NSDictionary.class] ? self.account[@"subscription"] : @{};
    NSString *expires = [subscription[@"expires_at"] isKindOfClass:NSString.class] ? subscription[@"expires_at"] : nil;
    if (!expires.length) expires = [self.account[@"expires_at"] isKindOfClass:NSString.class] ? self.account[@"expires_at"] : nil;
    if (!expires.length) expires = [[NSUserDefaults standardUserDefaults] stringForKey:@"ZENSubscriptionExpiresAt"];
    return expires ?: @"";
}

- (NSDate *)dateFromISO8601:(NSString *)value {
    if (!value.length) return nil;
    NSISO8601DateFormatter *formatter = [NSISO8601DateFormatter new];
    formatter.formatOptions = NSISO8601DateFormatWithInternetDateTime | NSISO8601DateFormatWithFractionalSeconds;
    NSDate *date = [formatter dateFromString:value];
    if (!date) {
        formatter.formatOptions = NSISO8601DateFormatWithInternetDateTime;
        date = [formatter dateFromString:value];
    }
    if (!date) {
        NSDateFormatter *fallback = [NSDateFormatter new];
        fallback.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
        fallback.dateFormat = @"yyyy-MM-dd'T'HH:mm:ss.SSSSSSXXXXX";
        date = [fallback dateFromString:value];
        if (!date) {
            fallback.dateFormat = @"yyyy-MM-dd'T'HH:mm:ssXXXXX";
            date = [fallback dateFromString:value];
        }
    }
    return date;
}

- (NSString *)remainingText:(NSString *)expires {
    NSDate *date = [self dateFromISO8601:expires];
    if (!date) return @"Unknown";
    NSTimeInterval s = [date timeIntervalSinceNow];
    if (s <= 0) return @"Expired";
    NSInteger total = (NSInteger)s;
    NSInteger days = total / 86400; total %= 86400;
    NSInteger hours = total / 3600; total %= 3600;
    NSInteger minutes = total / 60; NSInteger seconds = total % 60;
    if (days) return [NSString stringWithFormat:@"%ldd %02ldh %02ldm", (long)days, (long)hours, (long)minutes];
    return [NSString stringWithFormat:@"%02ldh %02ldm %02lds", (long)hours, (long)minutes, (long)seconds];
}

- (NSString *)formattedExpiry:(NSString *)expires {
    NSDate *date = [self dateFromISO8601:expires];
    if (!date) return expires.length ? expires : @"—";
    NSDateFormatter *formatter = [NSDateFormatter new];
    formatter.locale = [NSLocale currentLocale];
    formatter.dateStyle = NSDateFormatterMediumStyle;
    formatter.timeStyle = NSDateFormatterShortStyle;
    return [formatter stringFromDate:date];
}

- (void)showSubscriptionGate {
    Class gate = NSClassFromString(@"ZENSubscriptionGateViewController");
    if (!gate || !self.view.window) return;
    self.view.window.rootViewController = [[UINavigationController alloc] initWithRootViewController:[gate new]];
    [self.view.window makeKeyAndVisible];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (self.tabs.selectedSegmentIndex == 1) return 4;
    return self.targets ? self.targets.count : self.categories.count;
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 1; }

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;

    if (self.tabs.selectedSegmentIndex == 1) {
        cell.accessoryType = UITableViewCellAccessoryNone;
        NSDictionary *subscription = [self.account[@"subscription"] isKindOfClass:NSDictionary.class] ? self.account[@"subscription"] : @{};
        NSDictionary *device = [self.account[@"device"] isKindOfClass:NSDictionary.class] ? self.account[@"device"] : @{};
        NSString *expires = [self subscriptionExpiry];
        NSArray *accountLabels = @[@"Subscription", @"Expires", @"Time remaining", @"Device"];
        NSArray *values = @[
            [subscription[@"status"] isKindOfClass:NSString.class] ? subscription[@"status"] : @"Active",
            [self formattedExpiry:expires],
            [self remainingText:expires],
            [device[@"device_id"] isKindOfClass:NSString.class] ? device[@"device_id"] : @"—"
        ];
        cell.textLabel.text = accountLabels[indexPath.row];
        cell.detailTextLabel.text = values[indexPath.row];
        if (indexPath.row == 2) cell.detailTextLabel.textColor = UIColor.labelColor;
        if (indexPath.row == 3) cell.detailTextLabel.textColor = UIColor.secondaryLabelColor;
        return cell;
    }

    if (!self.targets) {
        NSDictionary *row = self.categories[indexPath.row];
        cell.textLabel.text = [row[@"name"] isKindOfClass:NSString.class] ? row[@"name"] : @"Category";
        cell.detailTextLabel.text = [row[@"description"] isKindOfClass:NSString.class] ? row[@"description"] : @"";
    } else {
        NSDictionary *row = self.targets[indexPath.row];
        cell.textLabel.text = [row[@"name"] isKindOfClass:NSString.class] ? row[@"name"] : @"Target";
        cell.detailTextLabel.text = [row[@"bundle_id"] isKindOfClass:NSString.class] ? row[@"bundle_id"] : @"";
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (self.tabs.selectedSegmentIndex == 1) return;

    if (!self.targets) {
        NSDictionary *category = self.categories[indexPath.row];
        NSString *categoryID = [category[@"id"] isKindOfClass:NSString.class] ? category[@"id"] : nil;
        if (!categoryID.length) {
            self.status.text = @"This category has no valid ID.";
            return;
        }
        self.status.text = @"Loading targets…";
        __weak typeof(self) weakSelf = self;
        [[ZENAuthService shared] fetchTargetsForCategory:categoryID completion:^(NSArray *targets, NSError *error) {
            if (error) { weakSelf.status.text = error.localizedDescription; return; }
            weakSelf.targets = targets ?: @[];
            weakSelf.status.text = weakSelf.targets.count ? @"Select a target" : @"No targets in this category.";
            [weakSelf.table reloadData];
        }];
        return;
    }

    NSDictionary *target = self.targets[indexPath.row];
    NSString *name = [target[@"name"] isKindOfClass:NSString.class] ? target[@"name"] : @"Target";
    self.status.text = [NSString stringWithFormat:@"Applying %@…", name];
    self.table.userInteractionEnabled = NO;
    __weak typeof(self) weakSelf = self;
    [[ZENAuthService shared] verifyDevice:[ZENAuthService shared].deviceIdentifier completion:^(NSDictionary *verification, NSError *verifyError) {
        if (verifyError) { weakSelf.table.userInteractionEnabled = YES; weakSelf.status.text = verifyError.localizedDescription; return; }
        BOOL inactive = ([verification[@"active"] respondsToSelector:@selector(boolValue)] && ![verification[@"active"] boolValue]) || ([verification[@"device_active"] respondsToSelector:@selector(boolValue)] && ![verification[@"device_active"] boolValue]);
        if (inactive) { weakSelf.table.userInteractionEnabled = YES; weakSelf.status.text = @"This subscription is not active on this device."; return; }
        [[ZENAuthService shared] applyReplacementForTarget:target completion:^(NSString *destinationPath, NSError *applyError) {
            weakSelf.table.userInteractionEnabled = YES;
            if (applyError) { weakSelf.status.text = applyError.localizedDescription; return; }
            weakSelf.status.text = @"Replacement downloaded. Choose the existing file in Files to replace it.";
            [weakSelf presentReplacementPickerForDownloadedPath:destinationPath targetName:name];
        }];
    }];
}

- (void)presentReplacementPickerForDownloadedPath:(NSString *)downloadedPath targetName:(NSString *)targetName {
    if (!downloadedPath.length) {
        self.status.text = @"Replacement file is missing.";
        self.table.userInteractionEnabled = YES;
        return;
    }
    UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[[UTType typeWithIdentifier:@"public.data"]]];
    picker.delegate = self;
    picker.allowsMultipleSelection = NO;
    objc_setAssociatedObject(picker, @"ZENDownloadedPath", downloadedPath, OBJC_ASSOCIATION_COPY_NONATOMIC);
    objc_setAssociatedObject(picker, @"ZENTargetName", targetName ?: @"Target", OBJC_ASSOCIATION_COPY_NONATOMIC);
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    NSString *downloadedPath = objc_getAssociatedObject(controller, @"ZENDownloadedPath");
    NSString *targetName = objc_getAssociatedObject(controller, @"ZENTargetName");
    NSURL *destinationURL = urls.firstObject;
    if (!downloadedPath.length || !destinationURL) {
        self.table.userInteractionEnabled = YES;
        self.status.text = @"No file selected.";
        return;
    }

    NSData *replacementData = [NSData dataWithContentsOfFile:downloadedPath options:0 error:NULL];
    if (!replacementData) {
        self.table.userInteractionEnabled = YES;
        self.status.text = @"Could not read the downloaded replacement file.";
        return;
    }

    BOOL accessed = [destinationURL startAccessingSecurityScopedResource];
    NSError *error = nil;
    BOOL wrote = [replacementData writeToURL:destinationURL options:NSDataWritingAtomic error:&error];
    if (accessed) [destinationURL stopAccessingSecurityScopedResource];

    self.table.userInteractionEnabled = YES;
    if (!wrote) {
        self.status.text = error.localizedDescription ?: @"Could not replace the selected file.";
        return;
    }

    self.status.text = @"Replacement completed successfully.";
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Replaced"
        message:[NSString stringWithFormat:@"%@ was replaced at the location you selected in Files.", targetName ?: @"File"]
        preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)controller {
    self.table.userInteractionEnabled = YES;
    self.status.text = @"Replacement cancelled.";
}

@end

