#import <UIKit/UIKit.h>
#import <Preferences/PSListController.h>
#import <spawn.h>

@interface SnowDockRootListController : PSListController
@end

@implementation SnowDockRootListController
- (NSArray *)specifiers {
    if (!_specifiers) _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
    return _specifiers;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Respring" style:UIBarButtonItemStylePlain target:self action:@selector(respring)];
}
- (void)respring {
    pid_t pid;
    char *args[] = {"sbreload", NULL};
    posix_spawn(&pid, "/var/jb/usr/bin/sbreload", NULL, NULL, args, NULL);
}
@end
