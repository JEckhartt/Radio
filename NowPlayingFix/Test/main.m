// Testapp voor de simulator. Doet zich voor als YouTube, zoals aangepaste versies dat ook doen.
#import <MediaPlayer/MediaPlayer.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

static NSString *fakeID(id self, SEL command) { return @"com.google.ios.youtube"; }

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@end

@implementation AppDelegate
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
        MPNowPlayingInfoCenter *center = MPNowPlayingInfoCenter.defaultCenter;
        center.nowPlayingInfo = @{MPMediaItemPropertyTitle: @"Een"};
        center.nowPlayingInfo = @{MPMediaItemPropertyTitle: @"Twee"};
        fprintf(stderr, "TEST bundle=%s title=%s\n", NSBundle.mainBundle.bundleIdentifier.UTF8String,
                [center.nowPlayingInfo[MPMediaItemPropertyTitle] UTF8String]);
        center.nowPlayingInfo = nil;
        fprintf(stderr, "TEST cleared=%d\n", center.nowPlayingInfo == nil);
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
            fprintf(stderr, "TEST done\n");
            exit(0);
        });
    });
    return YES;
}
@end

int main(int argc, char *argv[]) {
    @autoreleasepool {
        method_setImplementation(class_getInstanceMethod(NSBundle.class, @selector(bundleIdentifier)), (IMP)fakeID);
        return UIApplicationMain(argc, argv, nil, NSStringFromClass(AppDelegate.class));
    }
}
