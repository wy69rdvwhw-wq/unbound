#import <Foundation/Foundation.h>
#import <AudioToolbox/AudioToolbox.h>
#import <AVFoundation/AVFoundation.h>
#import <objc/runtime.h>
#import <objc/message.h>

static const Float32 kUnboundHeadroomDB = -8.0f;

static void (*orig_setGlobalGain)(id, SEL, float);
static void hooked_setGlobalGain(id self, SEL _cmd, float gain) {
    float adjusted = (gain > kUnboundHeadroomDB) ? kUnboundHeadroomDB : gain;
    if (orig_setGlobalGain) {
        orig_setGlobalGain(self, _cmd, adjusted);
    }
}

static id (*orig_initWithNumberOfBands)(id, SEL, NSUInteger);
static id hooked_initWithNumberOfBands(id self, SEL _cmd, NSUInteger bands) {
    id instance = orig_initWithNumberOfBands(self, _cmd, bands);
    if (instance) {
        ((void (*)(id, SEL, float))objc_msgSend)(instance, @selector(setGlobalGain:), kUnboundHeadroomDB);
    }
    return instance;
}

__attribute__((constructor))
static void UnboundInit(void) {
    Class eqClass = objc_getClass("AVAudioUnitEQ");
    if (eqClass) {
        Method mSet = class_getInstanceMethod(eqClass, @selector(setGlobalGain:));
        if (mSet) {
            orig_setGlobalGain = (void (*)(id, SEL, float))method_getImplementation(mSet);
            method_setImplementation(mSet, (IMP)hooked_setGlobalGain);
        }
        Method mInit = class_getInstanceMethod(eqClass, @selector(initWithNumberOfBands:));
        if (mInit) {
            orig_initWithNumberOfBands = (id (*)(id, SEL, NSUInteger))method_getImplementation(mInit);
            method_setImplementation(mInit, (IMP)hooked_initWithNumberOfBands);
        }
    }
}
