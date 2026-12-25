// Losse dylib voor gesideloade audio-apps: laat een tik op het Dynamic Island de juiste app openen.
// Zelfde private aanroep als in Radio/Audio/NowPlayingCenter.swift, vlak voor elke update van Nu speelt.
// Ontbreekt er iets, dan doet dit bestand niets.
#import <MediaPlayer/MediaPlayer.h>
#import <dlfcn.h>
#import <mach-o/dyld.h>
#import <objc/runtime.h>

#ifdef NPF_LOG
#define LOG(...) do { fprintf(stderr, "NPF " __VA_ARGS__); fputc('\n', stderr); } while (0)
#else
#define LOG(...)
#endif

static void *(*getLocalOrigin)(void);
static void (*setParentApplication)(void *origin, CFStringRef bundleID);
static void (*originalSetInfo)(id, SEL, NSDictionary *);
static NSString *installedID;

/// Van schijf gelezen: aangepaste apps laten NSBundle soms de oorspronkelijke bundle-ID teruggeven.
static NSString *readInstalledID(void) {
    char path[4096];
    uint32_t size = sizeof(path);
    if (_NSGetExecutablePath(path, &size) != 0) return nil;
    NSString *plist = [[@(path) stringByDeletingLastPathComponent] stringByAppendingPathComponent:@"Info.plist"];
    NSData *data = [NSData dataWithContentsOfFile:plist];
    if (!data) return nil;
    id info = [NSPropertyListSerialization propertyListWithData:data options:0 format:NULL error:NULL];
    id value = [info isKindOfClass:NSDictionary.class] ? info[@"CFBundleIdentifier"] : nil;
    return [value isKindOfClass:NSString.class] && [value length] > 0 ? value : nil;
}

static void setInfo(id self, SEL command, NSDictionary *info) {
    if (info) {
        @try {
            void *origin = getLocalOrigin();
            if (origin) {
                setParentApplication(origin, (__bridge CFStringRef)installedID);
                LOG("call=%s", installedID.UTF8String);
            }
        } @catch (NSException *exception) {
            LOG("exception=%s", exception.description.UTF8String);
        }
    }
    originalSetInfo(self, command, info);
}

__attribute__((constructor)) static void start(void) {
    @autoreleasepool {
        void *framework = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_LAZY);
        if (!framework) return;
        getLocalOrigin = dlsym(framework, "MRMediaRemoteGetLocalOrigin");
        setParentApplication = dlsym(framework, "MRMediaRemoteSetParentApplication");
        installedID = readInstalledID();
        Method method = class_getInstanceMethod(MPNowPlayingInfoCenter.class, @selector(setNowPlayingInfo:));
        if (!getLocalOrigin || !setParentApplication || !installedID || !method) return;
        originalSetInfo = (void *)method_getImplementation(method);
        method_setImplementation(method, (IMP)setInfo);
        LOG("ready=%s", installedID.UTF8String);
    }
}
