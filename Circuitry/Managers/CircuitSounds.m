#import "CircuitSounds.h"
#import <AVFoundation/AVFoundation.h>

static NSString * const mutedKey = @"SoundEffectsMuted";
static NSString * const filenames[CircuitSoundCount] = {
    [CircuitSoundPlace] = @"place",
    [CircuitSoundSwitchOn] = @"switch-on",
    [CircuitSoundSwitchOff] = @"switch-off",
    [CircuitSoundWireOpen] = @"open",
    [CircuitSoundWireHover] = @"hover",
    [CircuitSoundWireLeave] = @"unhover",
    [CircuitSoundWireComplete] = @"complete",
    [CircuitSoundWireAbandon] = @"abandon",
    [CircuitSoundWireDisconnect] = @"disconnect",
    [CircuitSoundTryAgain] = @"try-again",
    [CircuitSoundSolved] = @"solved",
};

@implementation CircuitSounds

// Keep loading and playback off the gesture thread, in the order events arrived.
static dispatch_queue_t audioQueue;
static AVAudioPlayer *players[CircuitSoundCount];

+ (void)initialize {
    if (self == CircuitSounds.class) {
        audioQueue = dispatch_queue_create("io.circuitry.sounds", DISPATCH_QUEUE_SERIAL);
    }
}

+ (BOOL)isEnabled {
    return ![NSUserDefaults.standardUserDefaults boolForKey:mutedKey];
}

+ (void)setEnabled:(BOOL)enabled {
    [NSUserDefaults.standardUserDefaults setBool:!enabled forKey:mutedKey];
    if (enabled) {
        [self prepare];
    } else {
        dispatch_async(audioQueue, ^{
            for (NSUInteger i = 0; i < CircuitSoundCount; i++) {
                [players[i] stop];
                players[i] = nil;
            }
        });
    }
}

+ (NSURL *)urlForSound:(CircuitSound)sound {
    return [NSBundle.mainBundle URLForResource:filenames[sound] withExtension:@"wav" subdirectory:@"Sounds"];
}

// Called only on audioQueue. Retry on demand if audio was unavailable at launch.
+ (AVAudioPlayer *)playerForSound:(CircuitSound)sound {
    if (players[sound]) return players[sound];

    // Ambient respects silent mode and lets the user's music continue.
    AVAudioSession *session = AVAudioSession.sharedInstance;
    if (![session.category isEqualToString:AVAudioSessionCategoryAmbient] &&
        ![session setCategory:AVAudioSessionCategoryAmbient error:nil]) return nil;

    NSURL *url = [self urlForSound:sound];
    if (!url) return nil;
    AVAudioPlayer *player = [[AVAudioPlayer alloc] initWithContentsOfURL:url error:nil];
    player.volume = 0.74f;
    if ([player prepareToPlay]) players[sound] = player;
    return players[sound];
}

// Queue one sound at a time so a tap during launch can go ahead of the rest.
+ (void)prepareSoundAtIndex:(NSUInteger)index {
    if (index >= CircuitSoundCount) return;
    dispatch_async(audioQueue, ^{
        if (![self isEnabled]) return;
        [self playerForSound:index];
        [self prepareSoundAtIndex:index + 1];
    });
}

+ (void)prepare {
    if ([self isEnabled]) [self prepareSoundAtIndex:0];
}

+ (void)play:(CircuitSound)sound {
    if (![self isEnabled] || sound >= CircuitSoundCount) return;
    dispatch_async(audioQueue, ^{
        AVAudioPlayer *player = [self playerForSound:sound];
        // Avoid seeking before the first play.
        if (player.currentTime > 0) player.currentTime = 0;
        [player play];
    });
}

@end
