// Prismatic — Liquid Glass theme for YouTube Music
//
// - iOS 26+: real UIGlassEffect (looked up at runtime, so it builds on older SDKs)
// - Older iOS: system material blur fallback
// - Optional "prism edge": a rainbow conic-gradient hairline that slowly shimmers
// - 3-finger long press anywhere: settings + view hierarchy dump

#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import "PrismaticTargets.h"

#pragma mark - Settings

static NSString *const kPROff     = @"prismatic.off";
static NSString *const kPRPrism   = @"prismatic.prismEdge";
static NSString *const kPRShimmer = @"prismatic.shimmer";
static NSString *const kPRLevel   = @"prismatic.level";   // 0 subtle, 1 medium, 2 strong
static NSString *const kPRChanged = @"PrismaticSettingsChanged";

static BOOL PRBool(NSString *key, BOOL fallback) {
    id v = [[NSUserDefaults standardUserDefaults] objectForKey:key];
    return v ? [v boolValue] : fallback;
}

static NSInteger PRLevel(void) {
    id v = [[NSUserDefaults standardUserDefaults] objectForKey:kPRLevel];
    return v ? MAX(0, MIN(2, [v integerValue])) : 1;
}

static void PRSet(NSString *key, id value) {
    [[NSUserDefaults standardUserDefaults] setObject:value forKey:key];
    [[NSNotificationCenter defaultCenter] postNotificationName:kPRChanged object:nil];
}

#pragma mark - Geometry (tune these)

static UIEdgeInsets PRInsets(PRRole role, UIEdgeInsets safe) {
    switch (role) {
        case PRRoleBar:        return UIEdgeInsetsMake(4, 12, 4 + safe.bottom, 12);
        case PRRoleMiniPlayer: return UIEdgeInsetsMake(3, 8, 3, 8);
        default:               return UIEdgeInsetsZero;
    }
}

static CGFloat PRRadius(PRRole role, CGRect r) {
    switch (role) {
        case PRRoleBar:        return r.size.height / 2.0;
        case PRRoleMiniPlayer: return MIN(r.size.height / 2.0, 26.0);
        default:               return MIN(r.size.height / 2.0, 22.0);
    }
}

#pragma mark - Effect factory

static UIVisualEffect *PRMakeEffect(NSInteger level) {
    Class glass = NSClassFromString(@"UIGlassEffect");   // iOS 26+
    if (glass) {
        // UIGlassEffectStyleRegular = 0, UIGlassEffectStyleClear = 1
        NSInteger style = (level == 0) ? 1 : 0;
        UIVisualEffect *effect = ((UIVisualEffect *(*)(Class, SEL, NSInteger))objc_msgSend)(
            glass, NSSelectorFromString(@"effectWithStyle:"), style);
        if (effect && level == 2) {
            @try { [effect setValue:[UIColor colorWithWhite:1.0 alpha:0.18] forKey:@"tintColor"]; }
            @catch (__unused NSException *e) {}
        }
        if (effect) return effect;
    }
    UIBlurEffectStyle blur = (level == 0) ? UIBlurEffectStyleSystemUltraThinMaterial
                           : (level == 1) ? UIBlurEffectStyleSystemThinMaterial
                                          : UIBlurEffectStyleSystemMaterial;
    return [UIBlurEffect effectWithStyle:blur];
}

#pragma mark - Glass host view

static void PRClearFills(UIView *view, UIView *skip) {
    if (!view) return;
    view.backgroundColor = UIColor.clearColor;
    CGRect b = view.bounds;
    for (UIView *sub in view.subviews) {
        if (sub == skip || sub.subviews.count > 0) continue;
        if ([sub isKindOfClass:[UILabel class]] ||
            [sub isKindOfClass:[UIImageView class]] ||
            [sub isKindOfClass:[UIControl class]]) continue;
        CGFloat r = 0, g = 0, bl = 0, a = 0;
        [sub.backgroundColor getRed:&r green:&g blue:&bl alpha:&a];
        if (a > 0.5 &&
            CGRectGetWidth(sub.frame)  >= b.size.width  * 0.9 &&
            CGRectGetHeight(sub.frame) >= b.size.height * 0.9) {
            sub.backgroundColor = UIColor.clearColor;   // opaque backdrop fill
        }
    }
}

@interface PRGlassHostView : UIView
- (instancetype)initWithRole:(PRRole)role;
- (void)reloadStyle;
@end

@implementation PRGlassHostView {
    PRRole _role;
    UIVisualEffectView *_effectView;
    CALayer *_edge;
    CAShapeLayer *_edgeMask;
    CAGradientLayer *_prism;
}

- (instancetype)initWithRole:(PRRole)role {
    if ((self = [super initWithFrame:CGRectZero])) {
        _role = role;
        self.userInteractionEnabled = NO;
        self.backgroundColor = UIColor.clearColor;
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;

        _effectView = [[UIVisualEffectView alloc] initWithEffect:nil];
        _effectView.clipsToBounds = YES;
        _effectView.layer.cornerCurve = kCACornerCurveContinuous;
        [self addSubview:_effectView];

        // Prism edge: oversized conic gradient (rotates) behind a static stroke mask.
        _edge = [CALayer layer];
        _edge.masksToBounds = YES;
        _edgeMask = [CAShapeLayer layer];
        _edgeMask.fillColor = nil;
        _edgeMask.strokeColor = UIColor.blackColor.CGColor;
        _edgeMask.lineWidth = 1.25;
        _edge.mask = _edgeMask;

        NSMutableArray *cols = [NSMutableArray array];
        for (int i = 0; i <= 8; i++) {   // hue 0 and 1 are both red, so the sweep wraps cleanly
            [cols addObject:(id)[UIColor colorWithHue:i / 8.0 saturation:0.5
                                           brightness:1.0 alpha:0.8].CGColor];
        }
        _prism = [CAGradientLayer layer];
        _prism.type = kCAGradientLayerConic;
        _prism.colors = cols;
        _prism.startPoint = CGPointMake(0.5, 0.5);
        _prism.endPoint = CGPointMake(0.5, 0.0);
        [_edge addSublayer:_prism];
        [self.layer addSublayer:_edge];

        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reloadStyle)
                                                     name:kPRChanged object:nil];
        [self reloadStyle];
    }
    return self;
}

- (void)reloadStyle {
    self.hidden = PRBool(kPROff, NO);
    _effectView.effect = PRMakeEffect(PRLevel());
    [self updateShimmer];
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    [self updateShimmer];
}

- (void)updateShimmer {
    BOOL showEdge = PRBool(kPRPrism, YES);
    _edge.hidden = !showEdge;
    BOOL animate = showEdge && PRBool(kPRShimmer, YES) &&
                   !UIAccessibilityIsReduceMotionEnabled() && self.window != nil;
    if (animate) {
        if (![_prism animationForKey:@"prismatic.spin"]) {
            CABasicAnimation *spin = [CABasicAnimation animationWithKeyPath:@"transform.rotation.z"];
            spin.fromValue = @0;
            spin.toValue = @(M_PI * 2);
            spin.duration = 14.0;
            spin.repeatCount = HUGE_VALF;
            spin.removedOnCompletion = NO;
            [_prism addAnimation:spin forKey:@"prismatic.spin"];
        }
    } else {
        [_prism removeAnimationForKey:@"prismatic.spin"];
    }
}

- (void)layoutSubviews {
    [super layoutSubviews];

    // Keep the host's backdrop transparent even if the app re-fills it.
    PRClearFills(self.superview, self);

    CGRect r = UIEdgeInsetsInsetRect(self.bounds, PRInsets(_role, self.safeAreaInsets));
    CGFloat radius = PRRadius(_role, r);
    _effectView.frame = r;
    _effectView.layer.cornerRadius = radius;

    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    _edge.frame = r;
    _edgeMask.frame = _edge.bounds;
    CGFloat lw = _edgeMask.lineWidth;
    _edgeMask.path = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(_edge.bounds, lw / 2, lw / 2)
                                                cornerRadius:MAX(0, radius - lw / 2)].CGPath;
    CGFloat side = hypot(r.size.width, r.size.height);
    _prism.bounds = CGRectMake(0, 0, side, side);
    _prism.position = CGPointMake(CGRectGetMidX(_edge.bounds), CGRectGetMidY(_edge.bounds));
    [CATransaction commit];
}

@end

#pragma mark - Attaching glass to target views

static const void *kPRHostKey = &kPRHostKey;

static PRRole PRRoleForView(UIView *view) {
    static NSMutableDictionary<NSString *, NSNumber *> *cache;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ cache = [NSMutableDictionary new]; });

    Class cls = object_getClass(view);
    NSString *name = NSStringFromClass(cls);
    NSNumber *hit = cache[name];
    if (hit) return (PRRole)hit.integerValue;

    PRRole role = PRRoleNone;
    NSDictionary *targets = PRTargetMap();
    for (Class c = cls; c; c = class_getSuperclass(c)) {
        NSNumber *r = targets[NSStringFromClass(c)];
        if (r) { role = (PRRole)r.integerValue; break; }
    }
    cache[name] = @(role);
    return role;
}

static void PRAttach(UIView *view, PRRole role) {
    PRGlassHostView *host = objc_getAssociatedObject(view, kPRHostKey);
    if (!host) {
        host = [[PRGlassHostView alloc] initWithRole:role];
        objc_setAssociatedObject(view, kPRHostKey, host, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (host.superview != view) {
        host.frame = view.bounds;
        [view insertSubview:host atIndex:0];
    }
    PRClearFills(view, host);
}

%hook UIView
- (void)didMoveToWindow {
    %orig;
    if (!self.window || PRBool(kPROff, NO)) return;
    PRRole role = PRRoleForView(self);
    if (role != PRRoleNone) PRAttach(self, role);
}
%end

#pragma mark - Settings menu + hierarchy dump

static UIViewController *PRTopViewController(void) {
    UIWindow *key = nil;
    for (UIScene *s in UIApplication.sharedApplication.connectedScenes) {
        if (![s isKindOfClass:[UIWindowScene class]] ||
            s.activationState != UISceneActivationStateForegroundActive) continue;
        for (UIWindow *w in ((UIWindowScene *)s).windows) {
            if (w.isKeyWindow) { key = w; break; }
        }
        if (key) break;
    }
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    if (!key) key = UIApplication.sharedApplication.windows.firstObject;
#pragma clang diagnostic pop
    UIViewController *vc = key.rootViewController;
    while (vc.presentedViewController) vc = vc.presentedViewController;
    return vc;
}

static void PRDump(UIView *v, NSInteger depth, NSMutableString *out) {
    if (depth > 14 || out.length > 150000) return;
    Class cls = object_getClass(v);
    Class sup = class_getSuperclass(cls);
    [out appendFormat:@"%@%@ : %@  %@\n",
        [@"" stringByPaddingToLength:depth * 2 withString:@" " startingAtIndex:0],
        NSStringFromClass(cls), NSStringFromClass(sup), NSStringFromCGRect(v.frame)];
    for (UIView *sub in v.subviews) PRDump(sub, depth + 1, out);
}

@interface PRMenu : NSObject
+ (instancetype)shared;
- (void)handle:(UILongPressGestureRecognizer *)g;
@end

@implementation PRMenu

+ (instancetype)shared {
    static PRMenu *m;
    static dispatch_once_t t;
    dispatch_once(&t, ^{ m = [PRMenu new]; });
    return m;
}

- (void)handle:(UILongPressGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateBegan) return;
    UIViewController *top = PRTopViewController();
    if (!top || [top isKindOfClass:[UIAlertController class]]) return;

    NSArray *levels = @[@"Subtle", @"Medium", @"Strong"];
    NSInteger level = PRLevel();
    BOOL off = PRBool(kPROff, NO);
    BOOL prism = PRBool(kPRPrism, YES);
    BOOL shimmer = PRBool(kPRShimmer, YES);
    UIView *root = g.view;

    UIAlertController *ac = [UIAlertController alertControllerWithTitle:@"Prismatic"
        message:@"Liquid Glass for YouTube Music" preferredStyle:UIAlertControllerStyleActionSheet];

    [ac addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"Glass intensity: %@", levels[level]]
        style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) { PRSet(kPRLevel, @((level + 1) % 3)); }]];
    [ac addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"Prism edge: %@", prism ? @"On" : @"Off"]
        style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) { PRSet(kPRPrism, @(!prism)); }]];
    [ac addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:@"Shimmer: %@", shimmer ? @"On" : @"Off"]
        style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) { PRSet(kPRShimmer, @(!shimmer)); }]];
    [ac addAction:[UIAlertAction actionWithTitle:off ? @"Turn Prismatic on" : @"Turn Prismatic off (relaunch to fully revert)"
        style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) { PRSet(kPROff, @(!off)); }]];
    [ac addAction:[UIAlertAction actionWithTitle:@"Copy view hierarchy"
        style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            NSMutableString *s = [NSMutableString string];
            PRDump(root, 0, s);
            UIPasteboard.generalPasteboard.string = s;
            dispatch_async(dispatch_get_main_queue(), ^{
                UIViewController *t = PRTopViewController();
                UIAlertController *done = [UIAlertController alertControllerWithTitle:@"Copied"
                    message:[NSString stringWithFormat:@"%lu characters of view hierarchy are on your clipboard.", (unsigned long)s.length]
                    preferredStyle:UIAlertControllerStyleAlert];
                [done addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
                [t presentViewController:done animated:YES completion:nil];
            });
        }]];
    [ac addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];

    ac.popoverPresentationController.sourceView = top.view;   // needed on iPad
    ac.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(top.view.bounds),
                                                             CGRectGetMidY(top.view.bounds), 1, 1);
    [top presentViewController:ac animated:YES completion:nil];
}

@end

static const void *kPRGestureKey = &kPRGestureKey;

static void PRInstallGesture(UIWindow *w) {
    if (w.windowLevel != UIWindowLevelNormal) return;
    if (objc_getAssociatedObject(w, kPRGestureKey)) return;
    UILongPressGestureRecognizer *g =
        [[UILongPressGestureRecognizer alloc] initWithTarget:[PRMenu shared] action:@selector(handle:)];
    g.numberOfTouchesRequired = 3;
    g.minimumPressDuration = 0.8;
    g.cancelsTouchesInView = NO;
    [w addGestureRecognizer:g];
    objc_setAssociatedObject(w, kPRGestureKey, g, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

%hook UIWindow
- (void)becomeKeyWindow {
    %orig;
    PRInstallGesture(self);
}
%end
