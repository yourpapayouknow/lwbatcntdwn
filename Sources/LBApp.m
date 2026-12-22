#import "LBHead.h"
#import "LowBat-Swift.h"

@implementation LBApp
@end

@implementation LBAppDel

// 创建 SwiftUI 主窗口并恢复监控。
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    (void)application;
    (void)options;
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController = [LBRootCtl mkroot];
    [self.window makeKeyAndVisible];

#if !TARGET_OS_SIMULATOR
    if ([lb_ldcfg()[@"enabled"] boolValue]) lb_spawn();
#endif
    return YES;
}

@end
