#import <UIKit/UIKit.h>
#import "ZENAuthService.h"

@interface ZENHomeViewController : UIViewController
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
    // TEMPORARY LOCAL UI TEST MODE: keep the real API/device authorization intact,
    // but provide sample categories so the UI can be tested without an active device binding.
    self.status.text = @"Loading ZEN…";
    self.account = @{@"subscription": @{@"status": @"TEST MODE", @"expires_at": @""}, @"device": @{@"device_id": @"Local test device"}};
    self.categories = @[
        @{@"id": @"test-category-1", @"name": @"Category 1", @"description": @"Local UI test category"},
        @{@"id": @"test-category-2", @"name": @"Category 2", @"description": @"Local UI test category"},
        @{@"id": @"test-category-3", @"name": @"Category 3", @"description": @"Local UI test category"}
    ];
    self.targets = nil;
    self.status.text = @"TEST MODE — sample categories";
    [self.table reloadData];
    return;

    self.status.text = @"Loading ZEN…";
    __weak typeof(self) weakSelf = self;

    // Subscription/device restore is handled by the gate before Home is shown.
    // Do not immediately run restore again here; a second verification can race
    // the freshly restored session and incorrectly send the user back to the key screen.
    [[ZENAuthService shared] fetchSubscriptionEntitlement:^(NSDictionary *account, NSError *accountError) {
        if (accountError) {
            weakSelf.status.text = accountError.localizedDescription;
            return;
        }
        weakSelf.account = account;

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
            self.account = result;
            [self.table reloadData];
        } else {
            self.status.text = error.localizedDescription;
        }
    }];
}

- (void)updateAccountTimer {
    if (self.tabs.selectedSegmentIndex == 1) [self.table reloadData];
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

- (NSString *)remainingText:(NSString *)expires {
    NSDate *date = expires.length ? [[NSISO8601DateFormatter new] dateFromString:expires] : nil;
    if (!date) return @"Unknown";
    NSTimeInterval s = [date timeIntervalSinceNow];
    if (s <= 0) return @"Expired";
    NSInteger total = (NSInteger)s;
    NSInteger days = total / 86400; total %= 86400;
    NSInteger hours = total / 3600; total %= 3600;
    NSInteger minutes = total / 60; NSInteger seconds = total % 60;
    if (days) return [NSString stringWithFormat:@"%ldd %02ldh %02ldm", (long)days,(long)hours,(long)minutes];
    return [NSString stringWithFormat:@"%02ldh %02ldm %02lds",(long)hours,(long)minutes,(long)seconds];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;

    if (self.tabs.selectedSegmentIndex == 1) {
        cell.accessoryType = UITableViewCellAccessoryNone;
        NSDictionary *subscription = [self.account[@"subscription"] isKindOfClass:NSDictionary.class] ? self.account[@"subscription"] : @{};
        NSDictionary *device = [self.account[@"device"] isKindOfClass:NSDictionary.class] ? self.account[@"device"] : @{};
        NSArray *accountLabels = @[@"Subscription", @"Expires", @"Time remaining", @"Device"];
        NSArray *values = @[
            [subscription[@"status"] isKindOfClass:NSString.class] ? subscription[@"status"] : @"Inactive",
            [subscription[@"expires_at"] isKindOfClass:NSString.class] ? subscription[@"expires_at"] : @"—",
            [self remainingText:[subscription[@"expires_at"] isKindOfClass:NSString.class] ? subscription[@"expires_at"] : nil],
            [device[@"device_id"] isKindOfClass:NSString.class] ? device[@"device_id"] : @"—"
        ];
        cell.textLabel.text = accountLabels[indexPath.row];
        cell.detailTextLabel.text = values[indexPath.row];
        if (indexPath.row == 3) cell.detailTextLabel.textColor = UIColor.secondaryLabelColor;
        return cell;
    }

    if (!self.targets) {
        NSDictionary *row = self.categories[indexPath.row];
        cell.textLabel.text = row[@"name"] ?: @"Category";
        cell.detailTextLabel.text = row[@"description"] ?: @"";
    } else {
        NSDictionary *row = self.targets[indexPath.row];
        cell.textLabel.text = row[@"name"] ?: @"Target";
        cell.detailTextLabel.text = row[@"bundle_id"] ?: @"";
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (self.tabs.selectedSegmentIndex == 1) return;

    if (!self.targets) {
        NSDictionary *category = self.categories[indexPath.row];
        NSString *categoryID = category[@"id"];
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
    NSString *name = target[@"name"] ?: @"Target";
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:name
        message:@"Target selected. The server has verified your subscription and device. File application is handled by the app's supported data flow."
        preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

@end