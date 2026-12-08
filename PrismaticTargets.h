// PrismaticTargets.h
//
// Which YouTube Music views get the glass treatment.
//
// Maps a class name -> role. Subclasses match automatically.
// Names that don't exist in the app are simply ignored.
//
// !! These names are UNVERIFIED candidates. YouTube Music uses private
// !! classes that change between versions. Use the in-app "Copy view
// !! hierarchy" action (3-finger long press) to find the real names for
// !! your app version, then edit this list.

#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, PRRole) {
    PRRoleNone = 0,
    PRRoleBar,         // floating capsule (bottom tab bar)
    PRRoleMiniPlayer,  // rounded mini player
    PRRoleCard,        // generic rounded glass panel
};

static inline NSDictionary<NSString *, NSNumber *> *PRTargetMap(void) {
    return @{
        // Bottom tab bar
        @"YTPivotBarView":          @(PRRoleBar),
        @"YTMPivotBarView":         @(PRRoleBar),

        // Mini player
        @"YTMMiniPlayerView":       @(PRRoleMiniPlayer),
        @"YTWatchMiniBarView":      @(PRRoleMiniPlayer),

        // Add anything else you find in the hierarchy dump, e.g.:
        // @"YTMPlayerControlsView": @(PRRoleCard),
    };
}
