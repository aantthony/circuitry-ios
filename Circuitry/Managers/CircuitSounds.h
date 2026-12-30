#import <Foundation/Foundation.h>

typedef NS_ENUM(NSUInteger, CircuitSound) {
    CircuitSoundPlace,
    CircuitSoundSwitchOn,
    CircuitSoundSwitchOff,
    CircuitSoundWireOpen,
    CircuitSoundWireHover,
    CircuitSoundWireLeave,
    CircuitSoundWireComplete,
    CircuitSoundWireAbandon,
    CircuitSoundWireDisconnect,
    CircuitSoundTryAgain,
    CircuitSoundSolved,
    CircuitSoundCount
};

@interface CircuitSounds : NSObject
@property (class, nonatomic, getter=isEnabled) BOOL enabled;
+ (void)prepare;
+ (void)play:(CircuitSound)sound;
@end
