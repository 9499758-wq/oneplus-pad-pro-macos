// SPDX-License-Identifier: BSD-2-Clause-Patent
// 一加平板 Pro (OPD2404 / OPD2403) 桌面按需触控软键盘（InputMethodKit palette 输入法）。
// 与用户当前中英文输入法并存，通过 IMKInputController 感知任意应用输入框聚焦/失焦自动从底部滑出或收起，
// 通过 IOHIDUserDevice 发送真实 HID 按键；锁屏与物理键盘仲裁由 pad-osk 负责。
#import <AppKit/AppKit.h>
#import <Carbon/Carbon.h>
#import <InputMethodKit/InputMethodKit.h>
#import <IOKit/hid/IOHIDKeys.h>
#import <IOKit/hidsystem/IOHIDUserDevice.h>
#import <QuartzCore/QuartzCore.h>
#include <mach/mach_time.h>
#include <notify.h>
#include <unistd.h>
#include "TouchKeys.h"

#ifndef TOUCH_KEYBOARD_ID
#define TOUCH_KEYBOARD_ID "org.opd2404.inputmethod.touchkeyboard"
#endif
#ifndef TOUCH_KEYBOARD_PRODUCT
#define TOUCH_KEYBOARD_PRODUCT "PadTouchKeyboard"
#endif
#ifndef TOUCH_KEYBOARD_TOGGLE_NOTIFICATION
#define TOUCH_KEYBOARD_TOGGLE_NOTIFICATION "org.opd2404.touchkeyboard.toggle"
#endif
#ifndef TOUCH_KEYBOARD_INHIBIT_NOTIFICATION
#define TOUCH_KEYBOARD_INHIBIT_NOTIFICATION "org.opd2404.touchkeyboard.inhibit"
#endif

// 焦点在两个输入框间切换时的防抖延迟（秒）。
static const NSTimeInterval kNextField = 0.3;
// macOS IOHIDKeyboardFilter 会忽略短于 75 ms 的 Caps Lock 点击。
static const NSTimeInterval kCapsLockHold = 0.1;

@interface NSEvent (PadTouchKeyboard)
+ (id)addBackgroundTouchMonitorWithHandler:(void (^)(void))handler;
@end

static NSArray<NSString *> *legendsWith(UInt32 modifiers) {
    TISInputSourceRef source = TISCopyCurrentKeyboardLayoutInputSource();
    CFDataRef layout = source ? TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) : NULL;
    NSMutableArray *legends = [NSMutableArray arrayWithCapacity:kTouchKeyCount];
    for (unsigned key = 0; key < kTouchKeyCount; ++key) {
        UniChar text[4];
        UniCharCount length = 0;
        UInt32 dead = 0;
        if (layout && kTouchKeys[key].mac != kTouchNoCode) {
            UCKeyTranslate((const UCKeyboardLayout *)CFDataGetBytePtr(layout),
                           kTouchKeys[key].mac, kUCKeyActionDown, modifiers >> 8,
                           LMGetKbdType(), kUCKeyTranslateNoDeadKeysMask,
                           &dead, 4, &length, text);
        }
        [legends addObject:kTouchKeys[key].name
                               ? @(kTouchKeys[key].name)
                               : [NSString stringWithCharacters:text length:length]];
    }
    if (source) CFRelease(source);
    return legends;
}

// macOS 原生风皮肤（2026-12-28 老何：上一版不好看，要符合 macOS 性格与外观）。
// 参照系统辅助键盘 + Tahoe Liquid Glass + 系统拼音候选窗：中性毛玻璃面板、
// 灰阶分层（白/深灰字母键、灰功能键），不整片染色；强调色只给按下键、
// 锁定点与候选选中项，且取系统 controlAccentColor 跟随用户强调色设置。
// 浅色/深色跟随系统外观。
static NSColor *touchSkinColor(CGFloat r, CGFloat g, CGFloat b, CGFloat a) {
    return [NSColor colorWithSRGBRed:r / 255.0 green:g / 255.0 blue:b / 255.0 alpha:a];
}

static BOOL touchSkinDark(NSView *view) {
    NSAppearanceName match = [view.effectiveAppearance
        bestMatchFromAppearancesWithNames:@[NSAppearanceNameAqua, NSAppearanceNameDarkAqua]];
    return [match isEqualToString:NSAppearanceNameDarkAqua];
}

static NSString *symbolFallbackLabel(unsigned key) {
    switch (kTouchKeys[key].usage) {
        case kTouchGlobe: return @"🌐";
        case 0x50: return @"←";
        case kTouchUp: return @"↑";
        case 0x51: return @"↓";
        case kTouchRight: return @"→";
        case kTouchHide: return @"⌄";
        default: return @"";
    }
}

@interface KeyView : NSView
- (void)touches:(NSEvent *)event;
- (void)forgetFingers;
@end

@interface KeyTouches : NSGestureRecognizer
@end

@interface Keyboard : NSObject <CAAnimationDelegate>
- (void)press:(unsigned)key at:(NSTimeInterval)time;
- (void)lift:(unsigned)key at:(NSTimeInterval)time;
- (void)enter:(id)controller client:(id<IMKTextInput>)client;
- (void)leave:(id)controller;
- (BOOL)isOn:(unsigned)key;
- (BOOL)isLatched:(unsigned)key;
- (NSString *)legend:(unsigned)key;
- (void)toggle;
- (void)testTypePinyin;
- (void)testBugs;
- (void)fallbackDelete;
- (NSString *)pyBufferText;
- (NSArray<NSDictionary *> *)pyCandidateList;
- (BOOL)chineseModeOn;
- (BOOL)secureModeOn;
- (void)commitCandidateAtIndex:(NSUInteger)index;
- (NSUInteger)candidatePageStart;
- (void)setCandidatePageStart:(NSUInteger)start shown:(NSUInteger)shown;
- (void)pageCandidates:(NSInteger)dir;
- (BOOL)pinyinDictReady;
- (void)toggleChineseMode;
- (void)touchedElsewhere;
@end

@interface CandidateView : NSView
- (void)touches:(NSEvent *)event;
@end

static Keyboard *keyboard;

@interface TouchKeyboardController : IMKInputController
@end

@implementation TouchKeyboardController
- (void)activateServer:(id)sender {
    [keyboard enter:self client:sender];
}

- (void)deactivateServer:(id)sender {
    (void)sender;
    [keyboard leave:self];
}
@end

@implementation KeyTouches
- (void)touchesBeganWithEvent:(NSEvent *)event {
    [(KeyView *)self.view touches:event];
    if (self.state == NSGestureRecognizerStatePossible) self.state = NSGestureRecognizerStateBegan;
}

- (void)touchesEndedWithEvent:(NSEvent *)event {
    [(KeyView *)self.view touches:event];
    if (![event touchesMatchingPhase:NSTouchPhaseTouching inView:self.view].count) self.state = NSGestureRecognizerStateEnded;
}

- (void)touchesCancelledWithEvent:(NSEvent *)event {
    [self touchesEndedWithEvent:event];
}
@end

@implementation KeyView {
    NSMutableDictionary<id<NSCopying>, NSNumber *> *fingers;
    NSEvent *seen;
}

- (instancetype)initWithFrame:(NSRect)frame {
    self = [super initWithFrame:frame];
    fingers = [NSMutableDictionary new];
    self.wantsLayer = YES;
    KeyTouches *touches = [[KeyTouches alloc] initWithTarget:nil action:nil];
    touches.allowedTouchTypes = NSTouchTypeMaskDirect;
    [self addGestureRecognizer:touches];
    self.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    return self;
}

- (BOOL)isFlipped {
    return YES;
}

- (void)viewDidChangeEffectiveAppearance {
    [super viewDidChangeEffectiveAppearance];
    self.needsDisplay = YES;
}

- (void)forgetFingers {
    [fingers removeAllObjects];
}

- (void)lift:(id<NSCopying>)finger at:(NSTimeInterval)time {
    NSNumber *key = fingers[finger];
    if (!key) return;
    [fingers removeObjectForKey:finger];
    [keyboard lift:key.unsignedIntValue at:time];
}

- (void)press:(id<NSCopying>)finger point:(NSPoint)p at:(NSTimeInterval)time {
    const NSSize size = self.bounds.size;
    const unsigned key = touch_hit((float)p.x, (float)p.y, (float)size.width, (float)size.height);
    [self lift:finger at:time];
    if (key == kTouchKeyCount) return;
    fingers[finger] = @(key);
    [keyboard press:key at:time];
}

- (void)touches:(NSEvent *)event {
    if (event == seen) return;
    seen = event;
    for (NSTouch *t in [event touchesMatchingPhase:NSTouchPhaseEnded | NSTouchPhaseCancelled inView:self])
        [self lift:(id<NSCopying>)t.identity at:event.timestamp];
    for (NSTouch *t in [event touchesMatchingPhase:NSTouchPhaseBegan inView:self])
        [self press:(id<NSCopying>)t.identity point:[t locationInView:self] at:event.timestamp];
}

- (BOOL)acceptsFirstMouse:(NSEvent *)event {
    (void)event;
    return YES;
}

- (void)mouseDown:(NSEvent *)event {
    [self press:@"mouse" point:[self convertPoint:event.locationInWindow fromView:nil] at:event.timestamp];
}

- (void)mouseUp:(NSEvent *)event {
    [self lift:@"mouse" at:event.timestamp];
}

- (void)drawRect:(NSRect)dirty {
    const float width = (float)self.bounds.size.width, height = (float)self.bounds.size.height;
    const CGFloat unit = height / kTouchRows;
    const BOOL dark = touchSkinDark(self);

    // Neutral frosted material, like the system Accessibility Keyboard and
    // Tahoe glass panels: grey hierarchy only, accent reserved for state.
    NSColor *panelTop = dark ? touchSkinColor(44, 44, 48, 0.96) : touchSkinColor(248, 248, 250, 0.94);
    NSColor *panelBottom = dark ? touchSkinColor(32, 32, 36, 0.96) : touchSkinColor(238, 238, 242, 0.94);
    NSColor *keyFace = dark ? touchSkinColor(76, 76, 82, 0.98) : touchSkinColor(255, 255, 255, 0.98);
    NSColor *functionFace = dark ? touchSkinColor(56, 56, 62, 0.98) : touchSkinColor(224, 224, 230, 0.98);
    NSColor *latchedFace = dark ? touchSkinColor(92, 92, 100, 0.98) : touchSkinColor(208, 208, 216, 0.98);
    NSColor *accentFill = NSColor.controlAccentColor;
    NSColor *ink = dark ? touchSkinColor(255, 255, 255, 1) : touchSkinColor(28, 28, 30, 1);
    NSColor *functionInk = dark ? touchSkinColor(220, 220, 226, 1) : touchSkinColor(58, 58, 62, 1);
    NSColor *keyBorder = dark ? touchSkinColor(255, 255, 255, 0.10) : touchSkinColor(0, 0, 0, 0.08);
    NSColor *shadow = dark ? touchSkinColor(0, 0, 0, 0.45) : touchSkinColor(0, 0, 0, 0.10);

    NSBezierPath *card = [NSBezierPath bezierPathWithRoundedRect:self.bounds xRadius:20 yRadius:20];
    NSGradient *skin = [[NSGradient alloc] initWithStartingColor:panelTop endingColor:panelBottom];
    [skin drawInBezierPath:card angle:90];
    [(dark ? touchSkinColor(255, 255, 255, 0.14) : touchSkinColor(0, 0, 0, 0.12)) setStroke];
    card.lineWidth = 1;
    [card stroke];
    [NSGraphicsContext saveGraphicsState];
    [card addClip];
    [touchSkinColor(255, 255, 255, dark ? 0.18 : 0.65) setStroke];
    NSBezierPath *edge = [NSBezierPath bezierPath];
    [edge moveToPoint:NSMakePoint(20, 1.5)];
    [edge lineToPoint:NSMakePoint(width - 20, 1.5)];
    edge.lineWidth = 1;
    [edge stroke];
    [NSGraphicsContext restoreGraphicsState];

    for (unsigned key = 0; key < kTouchKeyCount; ++key) {
        const TouchRect r = touch_rect(key, width, height);
        const BOOL on = [keyboard isOn:key];
        const BOOL latched = [keyboard isLatched:key];
        const BOOL pressed = on && !latched;
        const BOOL named = kTouchKeys[key].name != NULL;
        const BOOL isReturn = kTouchKeys[key].usage == 0x28;
        const BOOL isSpace = kTouchKeys[key].usage == kTouchSpace;
        const CGFloat inset = unit * 0.06 + (pressed ? 1.2 : 0);
        NSRect cap = NSInsetRect(NSMakeRect(r.x, r.y, r.w, r.h), inset, inset);
        if (pressed) cap.origin.y += 1;
        if (!NSIntersectsRect(NSInsetRect(cap, -3, -3), dirty)) continue;

        const CGFloat radius = unit * 0.16;
        NSBezierPath *capPath = [NSBezierPath bezierPathWithRoundedRect:cap xRadius:radius yRadius:radius];
        if (!pressed) {
            [shadow setFill];
            [[NSBezierPath bezierPathWithRoundedRect:NSOffsetRect(cap, 0, 1.5)
                                             xRadius:radius yRadius:radius] fill];
        }
        (void)isReturn; // return is a plain function key, as on a Mac keyboard
        NSColor *face = pressed ? accentFill
                        : latched ? latchedFace
                        : named && !isSpace ? functionFace
                                            : keyFace;
        [face setFill];
        [capPath fill];
        if (!pressed) {
            [keyBorder setStroke];
            capPath.lineWidth = 0.7;
            [capPath stroke];
        }

        // A one-pixel top highlight gives the caps a glass edge without the
        // heavy outline/shadow that made the first skin look like toy tiles.
        [NSGraphicsContext saveGraphicsState];
        [capPath addClip];
        [touchSkinColor(255, 255, 255, dark ? 0.12 : 0.35) setStroke];
        NSBezierPath *highlight = [NSBezierPath bezierPath];
        [highlight moveToPoint:NSMakePoint(NSMinX(cap) + radius, NSMinY(cap) + 0.7)];
        [highlight lineToPoint:NSMakePoint(NSMaxX(cap) - radius, NSMinY(cap) + 0.7)];
        highlight.lineWidth = 1;
        [highlight stroke];
        [NSGraphicsContext restoreGraphicsState];

        if (latched) {
            [accentFill setFill];
            [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(NSMinX(cap) + 10, NSMinY(cap) + 9, 6, 6)] fill];
        }
        if (isSpace) continue;

        NSColor *labelInk = pressed ? NSColor.whiteColor
                            : named ? functionInk
                                    : ink;
        const BOOL symbol = touch_is_symbol(key);
        const CGFloat size = unit * (symbol ? 0.27 : named ? 0.19 : 0.30);
        NSImage *symbolImage = nil;
        if (symbol) {
            NSImage *raw = [NSImage imageWithSystemSymbolName:[keyboard legend:key] accessibilityDescription:nil];
            if (raw) {
                NSImageSymbolConfiguration *look =
                    [[NSImageSymbolConfiguration configurationWithPointSize:size weight:NSFontWeightMedium]
                        configurationByApplyingConfiguration:
                            [NSImageSymbolConfiguration configurationWithHierarchicalColor:labelInk]];
                symbolImage = [raw imageWithSymbolConfiguration:look] ?: raw;
            }
        }
        if (symbolImage) {
            const NSSize extent = symbolImage.size;
            [symbolImage drawInRect:NSMakeRect(NSMidX(cap) - extent.width / 2, NSMidY(cap) - extent.height / 2,
                                               extent.width, extent.height)
                           fromRect:NSZeroRect
                          operation:NSCompositingOperationSourceOver
                           fraction:1
                     respectFlipped:YES
                              hints:nil];
        } else {
            NSString *label = symbol ? symbolFallbackLabel(key) : [keyboard legend:key];
            NSFontWeight weight = named ? NSFontWeightMedium : NSFontWeightRegular;
            NSDictionary *look = @{NSFontAttributeName: [NSFont systemFontOfSize:size weight:weight],
                                   NSForegroundColorAttributeName: labelInk};
            const NSSize extent = [label sizeWithAttributes:look];
            [label drawAtPoint:NSMakePoint(NSMidX(cap) - extent.width / 2, NSMidY(cap) - extent.height / 2)
                withAttributes:look];
        }
    }
}
@end


@implementation CandidateView {
    NSMutableArray<NSValue *> *hitRects;
    NSRect toggleRect;
    NSRect prevRect;
    NSRect nextRect;
}
- (instancetype)initWithFrame:(NSRect)frame {
    self = [super initWithFrame:frame];
    hitRects = [NSMutableArray new];
    self.wantsLayer = YES;
    KeyTouches *touches = [[KeyTouches alloc] initWithTarget:nil action:nil];
    touches.allowedTouchTypes = NSTouchTypeMaskDirect;
    [self addGestureRecognizer:touches];
    return self;
}
- (BOOL)acceptsFirstMouse:(NSEvent *)event { (void)event; return YES; }
- (void)tapPoint:(NSPoint)pt {
    if (NSPointInRect(pt, toggleRect)) { [keyboard toggleChineseMode]; return; }
    if (NSPointInRect(pt, prevRect)) { [keyboard pageCandidates:-1]; return; }
    if (NSPointInRect(pt, nextRect)) { [keyboard pageCandidates:1]; return; }
    for (NSUInteger i = 0; i < hitRects.count; ++i)
        if (NSPointInRect(pt, hitRects[i].rectValue)) {
            [keyboard commitCandidateAtIndex:[keyboard candidatePageStart] + i]; return;
        }
}
- (void)mouseDown:(NSEvent *)event {
    [self tapPoint:[self convertPoint:event.locationInWindow fromView:nil]];
}
- (void)touches:(NSEvent *)event {
    for (NSTouch *t in [event touchesMatchingPhase:NSTouchPhaseBegan inView:self])
        [self tapPoint:[t locationInView:self]];
}
- (void)viewDidChangeEffectiveAppearance {
    [super viewDidChangeEffectiveAppearance];
    self.needsDisplay = YES;
}

- (void)drawRect:(NSRect)dirty {
    (void)dirty;
    [hitRects removeAllObjects];
    const NSRect b = self.bounds;
    const BOOL dark = touchSkinDark(self);
    NSColor *barFace = dark ? touchSkinColor(52, 52, 58, 0.92) : touchSkinColor(255, 255, 255, 0.88);
    NSColor *barBorder = dark ? touchSkinColor(255, 255, 255, 0.12) : touchSkinColor(0, 0, 0, 0.10);
    NSColor *ink = dark ? touchSkinColor(255, 255, 255, 1) : touchSkinColor(28, 28, 30, 1);
    NSColor *muted = dark ? touchSkinColor(174, 174, 178, 1) : touchSkinColor(110, 110, 116, 1);
    NSColor *accentFill = NSColor.controlAccentColor;

    NSBezierPath *card = [NSBezierPath bezierPathWithRoundedRect:b xRadius:12 yRadius:12];
    [barFace setFill];
    [card fill];
    [barBorder setStroke];
    card.lineWidth = 1;
    [card stroke];

    const BOOL zh = [keyboard chineseModeOn];
    const BOOL secure = [keyboard secureModeOn];
    NSString *buffer = [keyboard pyBufferText];
    NSArray<NSDictionary *> *cands = [keyboard pyCandidateList];
    CGFloat x = 14;
    const CGFloat midY = NSMidY(b);
    NSDictionary *bufLook = @{NSFontAttributeName: [NSFont systemFontOfSize:17 weight:NSFontWeightMedium],
                              NSForegroundColorAttributeName: muted};
    NSDictionary *headLook = @{NSFontAttributeName: [NSFont systemFontOfSize:15 weight:NSFontWeightMedium],
                               NSForegroundColorAttributeName: ink};
    NSDictionary *hintLook = @{NSFontAttributeName: [NSFont systemFontOfSize:13.5 weight:NSFontWeightRegular],
                               NSForegroundColorAttributeName: muted};
    NSString *head = secure ? @"密码框" : (buffer.length ? buffer : (zh ? @"拼音" : @"English"));
    // Long sentence buffers used to push every candidate off the bar.
    if (head.length > 20) head = [@"…" stringByAppendingString:[head substringFromIndex:head.length - 19]];
    NSDictionary *activeHeadLook = buffer.length ? bufLook : headLook;
    NSSize hs = [head sizeWithAttributes:activeHeadLook];
    [head drawAtPoint:NSMakePoint(x, midY - hs.height / 2) withAttributes:activeHeadLook];
    x += hs.width + 16;
    if (!buffer.length) {
        NSString *hint = secure ? @"数字/字母直进 · 不组拼音" : (zh ? ([keyboard pinyinDictReady] ? @"打字母选词 · 空格上屏" : @"词库加载中…") : @"tap globe for 中文拼音");
        NSSize s2 = [hint sizeWithAttributes:hintLook];
        [hint drawAtPoint:NSMakePoint(x, midY - s2.height / 2) withAttributes:hintLook];
    }

    const CGFloat toggleW = 64;
    toggleRect = NSMakeRect(NSMaxX(b) - toggleW - 8, 6, toggleW, b.size.height - 12);
    NSBezierPath *pill = [NSBezierPath bezierPathWithRoundedRect:toggleRect xRadius:10 yRadius:10];
    [(dark ? touchSkinColor(76, 76, 82, 0.98) : touchSkinColor(232, 232, 238, 0.98)) setFill];
    [pill fill];
    NSString *tlabel = zh ? @"中/EN" : @"EN/中";
    NSDictionary *tlook = @{NSFontAttributeName: [NSFont systemFontOfSize:13.5 weight:NSFontWeightMedium],
                            NSForegroundColorAttributeName: ink};
    NSSize ts = [tlabel sizeWithAttributes:tlook];
    [tlabel drawAtPoint:NSMakePoint(NSMidX(toggleRect) - ts.width / 2, midY - ts.height / 2) withAttributes:tlook];

    // Paging: candidates beyond the first screenful were unreachable
    // (bar shows <=9, digit keys only reach 1-9). ‹ › page through them.
    const NSUInteger pageStart = MIN([keyboard candidatePageStart], cands.count);
    const CGFloat pageW = 34;
    nextRect = NSMakeRect(NSMinX(toggleRect) - pageW - 4, 6, pageW, b.size.height - 12);
    prevRect = NSMakeRect(NSMinX(nextRect) - pageW - 4, 6, pageW, b.size.height - 12);
    if (cands.count > 9) {
        for (int i = 0; i < 2; ++i) {
            NSRect r = i ? nextRect : prevRect;
            NSBezierPath *pill2 = [NSBezierPath bezierPathWithRoundedRect:r xRadius:10 yRadius:10];
            [(dark ? touchSkinColor(76, 76, 82, 0.98) : touchSkinColor(232, 232, 238, 0.98)) setFill];
            [pill2 fill];
            NSString *glyph = i ? @"›" : @"‹";
            NSDictionary *glook = @{NSFontAttributeName: [NSFont systemFontOfSize:17 weight:NSFontWeightMedium],
                                    NSForegroundColorAttributeName: ink};
            NSSize gs = [glyph sizeWithAttributes:glook];
            [glyph drawAtPoint:NSMakePoint(NSMidX(r) - gs.width / 2, NSMidY(r) - gs.height / 2) withAttributes:glook];
        }
    } else { prevRect = nextRect = NSZeroRect; }
    const CGFloat candLimitX = cands.count > 9 ? NSMinX(prevRect) - 6 : NSMinX(toggleRect) - 6;
    NSUInteger shown = 0;
    for (NSUInteger ci = pageStart; ci < cands.count; ++ci) {
        NSDictionary *c = cands[ci];
        if (shown >= 9) break;
        NSString *number = [NSString stringWithFormat:@"%lu", (unsigned long)shown + 1];
        NSString *word = c[@"word"] ?: @"";
        NSDictionary *numberLook = @{NSFontAttributeName: [NSFont systemFontOfSize:12.5 weight:NSFontWeightRegular],
                                     NSForegroundColorAttributeName: shown == 0 ? touchSkinColor(255, 255, 255, 0.85) : muted};
        NSDictionary *wordLook = @{NSFontAttributeName: [NSFont systemFontOfSize:18
                                                                          weight:shown == 0 ? NSFontWeightMedium
                                                                                            : NSFontWeightRegular],
                                   NSForegroundColorAttributeName: shown == 0 ? NSColor.whiteColor : ink};
        const NSSize ns = [number sizeWithAttributes:numberLook];
        const NSSize ws = [word sizeWithAttributes:wordLook];
        const CGFloat w = ns.width + 7 + ws.width + 24;
        if (x + w > candLimitX) break;
        NSRect r = NSMakeRect(x, 5, w, b.size.height - 10);
        if (shown == 0) {
            NSBezierPath *sel = [NSBezierPath bezierPathWithRoundedRect:r xRadius:8 yRadius:8];
            [accentFill setFill];
            [sel fill];
        }
        [number drawAtPoint:NSMakePoint(x + 12, midY - ns.height / 2) withAttributes:numberLook];
        [word drawAtPoint:NSMakePoint(x + 12 + ns.width + 7, midY - ws.height / 2) withAttributes:wordLook];
        [hitRects addObject:[NSValue valueWithRect:r]];
        x += w + 4;
        ++shown;
    }
    [keyboard setCandidatePageStart:pageStart shown:shown];
}
@end

@implementation Keyboard {
    IMKServer *server;
    IOHIDUserDeviceRef device;
    id elsewhere;
    int toggleNotifyToken;
    int inhibitNotifyToken;
    dispatch_source_t secureTimer;
    TouchState state;
    NSTimeInterval since[kTouchKeyCount];
    BOOL capsLock;
    NSArray<NSString *> *legends;

    NSStatusItem *item;
    NSPanel *panel;
    KeyView *keys;
    CandidateView *candBar;
    BOOL chineseMode;
    NSMutableString *pyBuffer;
    NSArray<NSDictionary *> *pyCandidates;
    NSDictionary<NSString *, NSArray<NSDictionary *> *> *pyDict;
    NSArray<NSString *> *pyKeys;
    NSMutableDictionary<NSString *, NSNumber *> *pyLearn;
    NSUInteger candPageStart;
    NSUInteger candShownCount;
    BOOL pyDictFailed;
    NSTimer *keyRepeatTimer;
    BOOL repeatFired[kTouchKeyCount];
    BOOL shown, atTop;
    NSTimeInterval lastElsewhereTouch;
    int elsewhereTapCount;

    __weak id focus;
    id imkClient;
    NSTimer *deleteRepeatTimer;
    BOOL takesText;
    BOOL secureInput;
    NSTimeInterval secureHoldUntil;
    NSTimeInterval lastAssistiveRaise;
    BOOL chineseBeforeSecure;
    BOOL inhibited;
    NSRect caret;
    BOOL locked;
    enum { kNoChoice, kRaise, kLower } choice;
}

- (instancetype)init {
    self = [super init];
    toggleNotifyToken = -1;
    inhibitNotifyToken = -1;
    server = [[IMKServer alloc] initWithName:@TOUCH_KEYBOARD_ID "_Connection" bundleIdentifier:@TOUCH_KEYBOARD_ID];
    if (!server) {
        NSLog(@"PadTouchKeyboard: IMKServer 初始化失败");
        exit(1);
    }
    [self publish];
    panel = [[NSPanel alloc] initWithContentRect:NSZeroRect
                                       styleMask:NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel
                                         backing:NSBackingStoreBuffered
                                           defer:NO];
    panel.level = kCGAssistiveTechHighWindowLevel;
    panel.collectionBehavior = NSWindowCollectionBehaviorCanJoinAllSpaces | NSWindowCollectionBehaviorFullScreenAuxiliary |
                               NSWindowCollectionBehaviorStationary | NSWindowCollectionBehaviorIgnoresCycle;
    panel.hidesOnDeactivate = NO;
    panel.animationBehavior = NSWindowAnimationBehaviorNone;
    panel.opaque = NO;
    panel.hasShadow = YES;
    panel.backgroundColor = NSColor.clearColor;
    panel.contentView.wantsLayer = YES;
    keys = [[KeyView alloc] initWithFrame:panel.contentView.bounds];
    [panel.contentView addSubview:keys];
    candBar = [[CandidateView alloc] initWithFrame:NSZeroRect];
    [panel.contentView addSubview:candBar];
    chineseMode = YES;
    pyBuffer = [NSMutableString new];
    pyCandidates = @[];
    [self loadPyLearn];
    [self loadPinyinDict];

    NSString *name = [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleDisplayName"] ?: @"On-Screen Keyboard";
    item = [NSStatusBar.systemStatusBar statusItemWithLength:NSSquareStatusItemLength];
    item.button.image = [NSImage imageWithSystemSymbolName:@"keyboard" accessibilityDescription:name];
    if (!item.button.image) item.button.title = @"⌨";
    item.button.toolTip = name;
    item.button.target = self;
    item.button.action = @selector(toggle);

    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(screenChanged)
                                               name:NSApplicationDidChangeScreenParametersNotification object:nil];
    NSNotificationCenter *workspace = NSWorkspace.sharedWorkspace.notificationCenter;
    [workspace addObserver:self selector:@selector(letGo) name:NSWorkspaceWillSleepNotification object:nil];
    [workspace addObserver:self selector:@selector(letGo) name:NSWorkspaceSessionDidResignActiveNotification object:nil];
    [self listen:(__bridge NSString *)kTISNotifySelectedKeyboardInputSourceChanged with:@selector(relabel)];
    [self listen:@"com.apple.screenIsLocked" with:@selector(lock)];
    [self listen:@"com.apple.screenIsUnlocked" with:@selector(unlock)];

    __weak typeof(self) weakSelf = self;
    notify_register_dispatch(TOUCH_KEYBOARD_TOGGLE_NOTIFICATION, &toggleNotifyToken, dispatch_get_main_queue(), ^(int token) {
        (void)token;
        [weakSelf toggle];
    });
    notify_register_dispatch(TOUCH_KEYBOARD_INHIBIT_NOTIFICATION, &inhibitNotifyToken, dispatch_get_main_queue(), ^(int token) {
        uint64_t val = 0;
        if (notify_get_state(token, &val) == NOTIFY_STATUS_OK) {
            [weakSelf applyInhibit:(val != 0)];
        }
    });
    {
        int testToken = -1;
        notify_register_dispatch("org.opd2404.touchkeyboard.testinsert", &testToken, dispatch_get_main_queue(), ^(int token) {
            (void)token;
            [weakSelf testInsert];
        });
        int testMarkedToken = -1;
        notify_register_dispatch("org.opd2404.touchkeyboard.testmarked", &testMarkedToken, dispatch_get_main_queue(), ^(int token) {
            (void)token;
            [weakSelf testMarked];
        });
        int testDeleteToken = -1;
        notify_register_dispatch("org.opd2404.touchkeyboard.testdelete", &testDeleteToken, dispatch_get_main_queue(), ^(int token) {
            (void)token;
            [weakSelf fallbackDelete];
        });
        int testTypeToken = -1;
        notify_register_dispatch("org.opd2404.touchkeyboard.testtype", &testTypeToken, dispatch_get_main_queue(), ^(int token) {
            (void)token;
            [weakSelf testTypePinyin];
        });
        int testSentenceToken = -1;
        notify_register_dispatch("org.opd2404.touchkeyboard.testsentence", &testSentenceToken, dispatch_get_main_queue(), ^(int token) {
            (void)token;
            [weakSelf testSentence];
        });
        int testBugsToken = -1;
        notify_register_dispatch("org.opd2404.touchkeyboard.testbugs", &testBugsToken, dispatch_get_main_queue(), ^(int token) {
            (void)token;
            [weakSelf testBugs];
        });
        int testDoubleTapToken = -1;
        notify_register_dispatch("org.opd2404.touchkeyboard.testdoubletap", &testDoubleTapToken, dispatch_get_main_queue(), ^(int token) {
            (void)token;
            [weakSelf touchedElsewhere];
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 200 * NSEC_PER_MSEC),
                           dispatch_get_main_queue(), ^{ [weakSelf touchedElsewhere]; });
        });
    }
    {
        uint64_t val = 0;
        if (inhibitNotifyToken >= 0 && notify_get_state(inhibitNotifyToken, &val) == NOTIFY_STATUS_OK) {
            inhibited = (val != 0);
        }
    }
    secureTimer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
    if (secureTimer) {
        dispatch_source_set_timer(secureTimer, dispatch_time(DISPATCH_TIME_NOW, 350 * NSEC_PER_MSEC),
                                  350 * NSEC_PER_MSEC, 100 * NSEC_PER_MSEC);
        dispatch_source_set_event_handler(secureTimer, ^{
            [weakSelf checkSecureInput];
        });
        dispatch_activate(secureTimer);
    }

    [self relabel];
    if ([NSEvent respondsToSelector:@selector(addBackgroundTouchMonitorWithHandler:)]) {
        elsewhere = [NSEvent addBackgroundTouchMonitorWithHandler:^{ [weakSelf touchedElsewhere]; }];
    }
    return self;
}

- (void)listen:(NSString *)name with:(SEL)selector {
    [NSDistributedNotificationCenter.defaultCenter addObserver:self selector:selector name:name object:nil
                                            suspensionBehavior:NSNotificationSuspensionBehaviorDeliverImmediately];
}

#pragma mark Keys

- (void)publish {
    NSDictionary *properties = @{
        @kIOHIDReportDescriptorKey: [NSData dataWithBytes:kTouchDescriptor length:sizeof(kTouchDescriptor)],
        @kIOHIDProductKey: @TOUCH_KEYBOARD_PRODUCT,
        @kIOHIDSerialNumberKey: @(getuid()).stringValue,
        @kIOHIDBuiltInKey: @YES,
        @"AppleVendorSupported": @YES,
    };
    device = IOHIDUserDeviceCreateWithProperties(NULL, (__bridge CFDictionaryRef)properties, IOHIDUserDeviceOptionsCreateOnActivate);
    if (!device) {
        NSLog(@"PadTouchKeyboard: virtual HID refused, IMK insertText fallback");
        return;
    }
    IOHIDUserDeviceRegisterSetReportBlock(device, ^(IOHIDReportType type, uint32_t identifier, const uint8_t *report, CFIndex length) {
        (void)type, (void)identifier;
        const BOOL lit = length > 0 && (report[0] & 1);
        dispatch_async(dispatch_get_main_queue(), ^{
            self->capsLock = lit;
            [self relabel];
        });
        return kIOReturnSuccess;
    });
    IOHIDUserDeviceSetDispatchQueue(device, dispatch_queue_create(TOUCH_KEYBOARD_ID, DISPATCH_QUEUE_SERIAL));
    IOHIDUserDeviceActivate(device);
}

- (void)send:(TouchReports)out {
    if (!device) return;
    for (unsigned i = 0; i < out.count; ++i)
        IOHIDUserDeviceHandleReportWithTimeStamp(device, mach_absolute_time(),
                                                 (const uint8_t *)&out.report[i], sizeof(TouchReport));
}

- (void)press:(unsigned)key at:(NSTimeInterval)time {
    since[key] = time;
    if (kTouchKeys[key].usage == kTouchHide) return;
    const uint8_t before = state.now.modifiers;
    [self send:touch_down(&state, key)];
    [self redraw:key from:before];
    // Fallback (no virtual HID): delete fires on press and repeats while
    // held, like a real keyboard. Tap-only-on-lift made delete feel dead
    // and long-press did nothing at all.
    if (!device && kTouchKeys[key].usage != 0x2a && !touch_modifier(key) &&
        kTouchKeys[key].usage != kTouchCapsLock && kTouchKeys[key].usage != kTouchGlobe &&
        kTouchKeys[key].usage != kTouchHide) {
        // Key repeat like a real keyboard. Before this, holding any key
        // longer than doubleClickInterval typed nothing at all (tapped
        // gate in lift), so a slow press felt dead.
        repeatFired[key] = NO;
        [keyRepeatTimer invalidate];
        __weak typeof(self) weakSelf = self;
        keyRepeatTimer = [NSTimer scheduledTimerWithTimeInterval:0.09 repeats:YES block:^(NSTimer *timer) {
            (void)timer;
            typeof(self) strongSelf = weakSelf;
            if (!strongSelf) return;
            strongSelf->repeatFired[key] = YES;
            [strongSelf fallbackType:key];
        }];
        keyRepeatTimer.fireDate = [NSDate dateWithTimeIntervalSinceNow:0.45];
    }
    if (!device && kTouchKeys[key].usage == 0x2a) {
        [self fallbackDelete];
        [deleteRepeatTimer invalidate];
        __weak typeof(self) weakSelf = self;
        deleteRepeatTimer = [NSTimer scheduledTimerWithTimeInterval:0.09 repeats:YES block:^(NSTimer *timer) {
            (void)timer;
            [weakSelf fallbackDelete];
        }];
        deleteRepeatTimer.fireDate = [NSDate dateWithTimeIntervalSinceNow:0.45];
    }
}

- (void)lift:(unsigned)key at:(NSTimeInterval)time {
    [keyRepeatTimer invalidate];
    keyRepeatTimer = nil;
    if (kTouchKeys[key].usage == 0x2a) {
        [deleteRepeatTimer invalidate];
        deleteRepeatTimer = nil;
        if (!device) {
            [self send:touch_up(&state, key, YES)];
            [self redraw:key from:state.now.modifiers];
            return;
        }
    }
    const NSTimeInterval held = time - since[key];
    if (kTouchKeys[key].usage == kTouchHide) {
        choice = kLower;
        elsewhereTapCount = 0;
        lastElsewhereTouch = 0;
        [self settleAfter:0];
        return;
    }
    const BOOL tapped = held < NSEvent.doubleClickInterval;
    if (kTouchKeys[key].usage == kTouchCapsLock && held < kCapsLockHold) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((kCapsLockHold - held) * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{ [self up:key tapped:tapped]; });
    } else {
        [self up:key tapped:tapped];
    }
}

- (void)up:(unsigned)key tapped:(BOOL)tapped {
    const uint8_t before = state.now.modifiers;
    if (!device && !repeatFired[key]) [self fallbackType:key];
    repeatFired[key] = NO;
    [self send:touch_up(&state, key, tapped)];
    [self redraw:key from:before];
}

// Synthetic key events go through the current input method (WeType /
// system pinyin composition), unlike insertText which bypasses it.
// Needs Accessibility trust for this app; without it CGEventPost is
// silently dropped, so only use it when trusted and prompt once.
- (BOOL)postKeyEvent:(unsigned)key {
    if (!AXIsProcessTrusted()) {
        static BOOL prompted = NO;
        if (!prompted && !secureInput) {
            prompted = YES;
            NSDictionary *opts = @{(__bridge NSString *)kAXTrustedCheckOptionPrompt: @YES};
            NSLog(@"PadTouchKeyboard: AX not trusted, prompting (CGEvent channel off, insertText fallback)");
            AXIsProcessTrustedWithOptions((__bridge CFDictionaryRef)opts);
        }
        return NO;
    }
    unsigned usage = kTouchKeys[key].usage;
    CGKeyCode code;
    if (kTouchKeys[key].mac != kTouchNoCode) code = kTouchKeys[key].mac;
    else switch (usage) {
        case 0x29: code = 53; break;  // esc
        case 0x2a: code = 51; break;  // delete
        case 0x2b: code = 48; break;  // tab
        case 0x28: code = 36; break;  // return
        case kTouchSpace: code = 49; break;
        case kTouchCapsLock: code = 57; break;
        case kTouchGlobe: code = 63; break;  // fn/globe
        case 0x50: code = 123; break; // left
        case kTouchRight: code = 124; break;
        case 0x51: code = 125; break; // down
        case kTouchUp: code = 126; break;
        default: return NO;           // pure modifiers: flags only
    }
    CGEventFlags flags = 0;
    uint8_t mods = state.now.modifiers;
    if (mods & 0x11) flags |= kCGEventFlagMaskControl;    // 0xe0/0xe4
    if (mods & 0x22) flags |= kCGEventFlagMaskShift;      // 0xe1/0xe5
    if (mods & 0x44) flags |= kCGEventFlagMaskAlternate;  // 0xe2/0xe6
    if (mods & 0x88) flags |= kCGEventFlagMaskCommand;    // 0xe3/0xe7
    if (usage == kTouchGlobe) flags |= kCGEventFlagMaskSecondaryFn;
    CGEventRef down = CGEventCreateKeyboardEvent(NULL, code, true);
    CGEventRef up = CGEventCreateKeyboardEvent(NULL, code, false);
    if (!down || !up) { if (down) CFRelease(down); if (up) CFRelease(up); return NO; }
    CGEventSetFlags(down, flags);
    CGEventSetFlags(up, flags);
    CGEventPost(kCGSessionEventTap, down);
    CGEventPost(kCGSessionEventTap, up);
    CFRelease(down);
    CFRelease(up);
    NSLog(@"PadTouchKeyboard: CGEvent keycode=%d usage=%#x flags=%#llx", code, usage, (unsigned long long)flags);
    return YES;
}


// MARK: Built-in pinyin composition (2026-12-28: 中文输入修通)
// Why: insertText fallback bypasses the current IME, so WeType/system
// pinyin never compose; CGEvent channel needs Accessibility trust the
// user has not granted. So the panel composes pinyin itself (Luna
// dictionary, same engine as PadKeysIM): letters go to the candidate
// bar, space/number/tap commits Chinese via insertText. No AX trust,
// no IME switch needed. Globe key toggles 中/EN.
- (void)loadPinyinDict {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSString *path = [NSBundle.mainBundle pathForResource:@"pinyin" ofType:@"tsv"];
        if (!path) path = [NSHomeDirectory() stringByAppendingPathComponent:
            @"Library/Input Methods/PadKeysIM.app/Contents/Resources/pinyin.tsv"];
        NSString *text = [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil];
        if (!text) {
            NSLog(@"PadTouchKeyboard: pinyin dict missing at %@", path);
            dispatch_async(dispatch_get_main_queue(), ^{ self->pyDictFailed = YES; [self refreshCandidates]; });
            return;
        }
        NSMutableDictionary *map = [NSMutableDictionary new];
        NSUInteger loaded = 0;
        for (NSString *line in [text componentsSeparatedByString:@"\n"]) {
            NSArray<NSString *> *p = [line componentsSeparatedByString:@"\t"];
            if (p.count != 3) continue;
            NSMutableArray *arr = map[p[0]];
            if (!arr) { arr = [NSMutableArray new]; map[p[0]] = arr; }
            [arr addObject:@{@"word": p[1], @"weight": @([p[2] floatValue])}];
            ++loaded;
        }
        for (NSString *k in map.allKeys) {
            NSMutableArray *arr = map[k];
            [arr sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
                return [b[@"weight"] compare:a[@"weight"]];
            }];
            if (arr.count > 60) [arr removeObjectsInRange:NSMakeRange(60, arr.count - 60)];
        }
        NSArray *sorted = [map.allKeys sortedArrayUsingSelector:@selector(compare:)];
        dispatch_async(dispatch_get_main_queue(), ^{
            self->pyDict = map;
            self->pyKeys = sorted;
            NSLog(@"PadTouchKeyboard: pinyin dict loaded entries=%lu keys=%lu",
                  (unsigned long)loaded, (unsigned long)sorted.count);
            [self refreshCandidates];
        });
    });
}
- (NSString *)pyBufferText { return pyBuffer; }
- (NSArray<NSDictionary *> *)pyCandidateList { return pyCandidates; }
- (BOOL)chineseModeOn { return chineseMode; }
- (BOOL)secureModeOn { return secureInput; }
- (BOOL)pinyinDictReady { return pyDict != nil; }
- (NSUInteger)candidatePageStart { return candPageStart; }
- (void)setCandidatePageStart:(NSUInteger)start shown:(NSUInteger)shownCount {
    candPageStart = start;
    if (shownCount) candShownCount = shownCount;
}
- (void)pageCandidates:(NSInteger)dir {
    if (dir > 0) {
        NSUInteger step = candShownCount ? candShownCount : 9;
        if (candPageStart + step < pyCandidates.count) candPageStart += step;
    } else {
        NSUInteger step = candShownCount ? candShownCount : 9;
        candPageStart = candPageStart > step ? candPageStart - step : 0;
    }
    NSLog(@"PadTouchKeyboard: candidate page start=%lu total=%lu",
          (unsigned long)candPageStart, (unsigned long)pyCandidates.count);
    candBar.needsDisplay = YES;
}
- (void)toggleChineseMode {
    if (secureInput) return; // secure latch owns mode until it expires
    chineseMode = !chineseMode;
    if (!chineseMode) [pyBuffer setString:@""];
    [self refreshCandidates];
    NSLog(@"PadTouchKeyboard: chineseMode=%d", chineseMode);
}
- (NSString *)pyLearnPath {
    NSString *dir = [NSHomeDirectory() stringByAppendingPathComponent:@"Library/Application Support/PadTouchKeyboard"];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    return [dir stringByAppendingPathComponent:@"learn.json"];
}
- (void)loadPyLearn {
    pyLearn = [NSMutableDictionary new];
    NSData *data = [NSData dataWithContentsOfFile:[self pyLearnPath]];
    if (data) {
        id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        if ([obj isKindOfClass:NSDictionary.class]) [pyLearn addEntriesFromDictionary:obj];
    }
    NSLog(@"PadTouchKeyboard: pinyin learn loaded words=%lu", (unsigned long)pyLearn.count);
}
- (void)learnWord:(NSString *)word {
    if (!word.length) return;
    if (!pyLearn) pyLearn = [NSMutableDictionary new];
    pyLearn[word] = @(pyLearn[word].intValue + 1);
    NSDictionary *copy = pyLearn.copy;
    NSString *path = [self pyLearnPath];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        NSData *data = [NSJSONSerialization dataWithJSONObject:copy options:0 error:nil];
        [data writeToFile:path atomically:YES];
    });
}
// Sentence composition (2026-12-28, owner driving, cannot tap consent
// dialogs): DP over the dictionary so a whole sentence typed without
// spaces commits in one tap, like WeType. Score = sum(log10(freq)) -
// 9.5 per word; penalty tuned offline against the real dictionary
// (woyaoquchifan -> 我要去吃饭, wojintiankaichehuijia -> 我今天开车回家,
// zhegejianpanbuhaoyong -> 这个键盘不好用, shurufabuhaoyong -> 输入法不好用).
- (void)refreshCandidates {
    candPageStart = 0;
    NSMutableArray *out = [NSMutableArray new];
    NSMutableSet *seen = [NSMutableSet new];
    NSString *buffer = pyBuffer;
    if (buffer.length && pyDict) {
        void (^add)(NSString *, NSUInteger, float) = ^(NSString *word, NSUInteger consume, float w) {
            if ([seen containsObject:word]) return;
            [seen addObject:word];
            [out addObject:@{@"word": word, @"consume": @(consume), @"weight": @(w)}];
        };
        if (buffer.length >= 4) {
            NSUInteger n = buffer.length;
            NSMutableArray<NSNumber *> *dpScore = [NSMutableArray arrayWithCapacity:n + 1];
            NSMutableArray *dpWord = [NSMutableArray arrayWithCapacity:n + 1];
            for (NSUInteger i = 0; i <= n; ++i) { [dpScore addObject:@(-1e18)]; [dpWord addObject:NSNull.null]; }
            dpScore[0] = @0; dpWord[0] = @"";
            for (NSUInteger i = 1; i <= n; ++i) {
                double best = -1e18; NSString *bestWord = nil;
                NSUInteger j0 = i > 16 ? i - 16 : 0;
                for (NSUInteger j = j0; j < i; ++j) {
                    if (dpWord[j] == NSNull.null) continue;
                    NSString *seg = [buffer substringWithRange:NSMakeRange(j, i - j)];
                    NSArray *entries = pyDict[seg];
                    NSUInteger lim = MIN((NSUInteger)8, entries.count);
                    for (NSUInteger e = 0; e < lim; ++e) {
                        NSString *w = entries[e][@"word"];
                        double s = dpScore[j].doubleValue + log10([entries[e][@"weight"] doubleValue] + 1.0) - 9.5
                                 + 1.5 * log1p(pyLearn[w].doubleValue);
                        if (s > best) { best = s; bestWord = [dpWord[j] stringByAppendingString:w]; }
                    }
                }
                if (bestWord) { dpScore[i] = @(best); dpWord[i] = bestWord; }
            }
            // Longest completable prefix first (last syllable may be half-typed).
            for (NSInteger i = (NSInteger)n; i >= 4 && i >= (NSInteger)n - 6; --i) {
                if (dpWord[i] != NSNull.null && [dpWord[i] length]) {
                    add(dpWord[i], (NSUInteger)i, 1e9f);
                    break;
                }
            }
        }
        for (NSDictionary *e in [pyDict[buffer] subarrayWithRange:NSMakeRange(0, MIN((NSUInteger)30, pyDict[buffer].count))])
            add(e[@"word"], buffer.length, [e[@"weight"] floatValue]);
        if (buffer.length > 2) {
            for (NSInteger len = (NSInteger)buffer.length - 1; len >= 2; --len) {
                NSString *prefix = [buffer substringToIndex:len];
                NSArray *seg = pyDict[prefix];
                if (seg) {
                    for (NSDictionary *e in [seg subarrayWithRange:NSMakeRange(0, MIN((NSUInteger)10, seg.count))])
                        add(e[@"word"], len, [e[@"weight"] floatValue]);
                    break;
                }
            }
        }
        NSUInteger lo = 0, hi = pyKeys.count;
        while (lo < hi) {
            NSUInteger mid = (lo + hi) / 2;
            if ([pyKeys[mid] compare:buffer] == NSOrderedAscending) lo = mid + 1; else hi = mid;
        }
        NSMutableArray *completions = [NSMutableArray new];
        for (NSUInteger i = lo; i < pyKeys.count && completions.count < 200; ++i) {
            NSString *k = pyKeys[i];
            if (![k hasPrefix:buffer]) break;
            if ([k isEqualToString:buffer]) continue;
            NSArray *entries = pyDict[k];
            for (NSDictionary *e in [entries subarrayWithRange:NSMakeRange(0, MIN((NSUInteger)3, entries.count))])
                [completions addObject:@{@"word": e[@"word"], @"consume": @(buffer.length), @"weight": e[@"weight"]}];
        }
        [completions sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
            return [b[@"weight"] compare:a[@"weight"]];
        }];
        for (NSDictionary *c in [completions subarrayWithRange:NSMakeRange(0, MIN((NSUInteger)20, completions.count))])
            add(c[@"word"], [c[@"consume"] unsignedIntegerValue], [c[@"weight"] floatValue]);
    }
    pyCandidates = [out subarrayWithRange:NSMakeRange(0, MIN((NSUInteger)45, out.count))];
    candBar.needsDisplay = YES;
}
- (void)commitText:(NSString *)text {
    id<IMKTextInput> client = imkClient;
    if (!client) { NSLog(@"PadTouchKeyboard: commit no client [%@]", text); return; }
    [client insertText:text replacementRange:client.selectedRange];
    NSLog(@"PadTouchKeyboard: committed [%@] length=%ld", text, (long)client.length);
}
- (void)commitCandidateAtIndex:(NSUInteger)index {
    if (!pyBuffer.length) return;
    if (index >= pyCandidates.count) {
        [self commitText:pyBuffer.copy];
        [pyBuffer setString:@""];
    } else {
        NSDictionary *c = pyCandidates[index];
        [self learnWord:c[@"word"]];
        [self commitText:c[@"word"]];
        NSUInteger consume = MIN([c[@"consume"] unsignedIntegerValue], pyBuffer.length);
        [pyBuffer deleteCharactersInRange:NSMakeRange(0, consume)];
    }
    [self refreshCandidates];
}

- (void)commitAllCandidates {
    // Punctuation / other keys used to be swallowed when the first
    // candidate only consumed part of the buffer (partial sentence).
    for (int guard = 0; pyBuffer.length && guard < 64; ++guard) {
        NSUInteger before = pyBuffer.length;
        [self commitCandidateAtIndex:0];
        if (pyBuffer.length >= before) break;
    }
}
- (void)fallbackType:(unsigned)key {
    // Preferred: real key event -> current IM (WeType/system pinyin) composes.
    if ([self postKeyEvent:key]) return;
    unsigned usage0 = kTouchKeys[key].usage;
    if (usage0 == kTouchGlobe) { if (!secureInput) [self toggleChineseMode]; return; }
    if (usage0 == kTouchCapsLock) {
        // Fallback never toggled caps before: legend is "caps lock", no
        // mac code, so the key was dead without virtual HID.
        capsLock = !capsLock;
        [self relabel];
        NSLog(@"PadTouchKeyboard: capsLock=%d", capsLock);
        return;
    }
    if (state.now.modifiers & 0x99) {
        // Command/Control held: without AX trust we cannot send the
        // shortcut; typing the bare letter (old behaviour) corrupts text.
        NSLog(@"PadTouchKeyboard: cmd/ctrl combo usage=%#x dropped (no AX trust)", usage0);
        return;
    }
    if (usage0 == 0x29) { // esc: cancel composition, else cancelOperation
        if (pyBuffer.length) {
            [pyBuffer setString:@""];
            [self refreshCandidates];
            NSLog(@"PadTouchKeyboard: esc cleared pinyin buffer");
            return;
        }
        id<IMKTextInput> c0 = imkClient;
        if ([(id)c0 respondsToSelector:@selector(doCommandBySelector:)])
            [(id)c0 doCommandBySelector:@selector(cancelOperation:)];
        return;
    }
    if (usage0 == 0x50 || usage0 == kTouchRight || usage0 == 0x51 || usage0 == kTouchUp) {
        // Arrows were dead in fallback (no mac code -> no text).
        if (pyBuffer.length && (usage0 == 0x50 || usage0 == kTouchRight)) {
            [self pageCandidates:usage0 == kTouchRight ? 1 : -1];
            return;
        }
        id<IMKTextInput> c1 = imkClient;
        SEL sel = usage0 == 0x50 ? @selector(moveLeft:)
                : usage0 == kTouchRight ? @selector(moveRight:)
                : usage0 == 0x51 ? @selector(moveDown:) : @selector(moveUp:);
        NSRange selBefore = c1.selectedRange;
        if ([(id)c1 respondsToSelector:@selector(doCommandBySelector:)]) {
            [(id)c1 doCommandBySelector:sel];
            NSLog(@"PadTouchKeyboard: arrow %@ sel=%@", NSStringFromSelector(sel),
                  NSStringFromRange(c1.selectedRange));
        }
        if (NSEqualRanges(c1.selectedRange, selBefore) &&
            (usage0 == 0x50 || usage0 == kTouchRight)) {
            NSRange r = c1.selectedRange;
            if (r.location != NSNotFound) {
                NSInteger loc = (NSInteger)r.location + (usage0 == kTouchRight ? (NSInteger)r.length + (r.length ? 0 : 1)
                                                                               : -1);
                if (loc < 0) loc = 0;
                if (loc > (NSInteger)c1.length) loc = c1.length;
                if ([(id)c1 respondsToSelector:@selector(setSelectedRange:)])
                    [(id)c1 setSelectedRange:NSMakeRange((NSUInteger)loc, 0)];
                // Measured 2026-12-28 in TextEdit: IMK proxy ignores both
                // doCommand moveLeft/Right and setSelectedRange, and a
                // marked-text round-trip only selects the next char.
                // Arrows therefore still need Accessibility trust (real
                // CGEvent channel); composition paging above works now.
                NSLog(@"PadTouchKeyboard: arrow fallback sel=%@ length=%ld",
                      NSStringFromRange(c1.selectedRange), (long)c1.length);
            }
        }
        return;
    }
    // Secure (password) fields: never compose pinyin. Measured 2026-12-28:
    // digits reached insertText but client length stayed 0 and letters were
    // eaten by the pinyin buffer, so the password could not be typed at all.
    // Force plain direct text here; checkSecureInput also raises Apple's
    // Accessibility Keyboard, which is signed to type into secure fields.
    if (chineseMode && !secureInput) {
        NSString *legend = [self legend:key];
        unichar c = legend.length == 1 ? [legend characterAtIndex:0] : 0;
        BOOL plainLetter = c >= 'a' && c <= 'z' && state.now.modifiers == 0 && !capsLock;
        if (plainLetter) {
            if (pyBuffer.length < 64) [pyBuffer appendString:legend];
            [self refreshCandidates];
            NSLog(@"PadTouchKeyboard: pinyin buffer=%@ candidates=%lu first=%@",
                  pyBuffer, (unsigned long)pyCandidates.count,
                  pyCandidates.count ? pyCandidates[0][@"word"] : @"-");
            return;
        }
        if (pyBuffer.length) {
            if (usage0 == kTouchSpace) {
                if (!pyDict && !pyDictFailed) {
                    NSLog(@"PadTouchKeyboard: space held, dict still loading buffer=%@", pyBuffer);
                    return;
                }
                [self commitCandidateAtIndex:0]; return;
            }
            if (usage0 == 0x28) { [self commitText:pyBuffer.copy]; [pyBuffer setString:@""]; [self refreshCandidates]; return; }
            if (c >= '1' && c <= '9' && candPageStart + (NSUInteger)(c - '1') < pyCandidates.count) {
                [self commitCandidateAtIndex:candPageStart + (NSUInteger)(c - '1')];
                return;
            }
            [self commitAllCandidates];
        }
        static NSDictionary *punct = nil;
        if (!punct) punct = @{@",": @"，", @".": @"。", @"?": @"？", @"!": @"！",
                              @";": @"；", @":": @"：", @"\\": @"、",
                              @"(": @"（", @")": @"）"};
        NSString *mapped = legend ? punct[legend] : nil;
        if (mapped) { [self commitText:mapped]; return; }
    }
    id<IMKTextInput> client = imkClient;
    if (!client) { NSLog(@"PadTouchKeyboard: fallback no client"); return; }
    unsigned usage = kTouchKeys[key].usage;
    NSString *text = nil;
    if (usage == kTouchSpace) text = @" ";
    else if (usage == 0x28) text = @"\n";
    else if (usage == 0x2b) text = @"\t";
    else if (usage == 0x2a) {
        [self fallbackDelete];
        return;
    } else if (kTouchKeys[key].mac != kTouchNoCode) {
        text = [self legend:key];
    }
    if (text.length) {
        [client insertText:text replacementRange:client.selectedRange];
        NSLog(@"PadTouchKeyboard: fallback inserted %@ length=%ld", text, (long)client.length);
    }
}
// Delete without virtual HID. Measured 2026-12-28: insertText:@"" with
// replacementRange {loc-1,1} is silently ignored by the IMK client proxy
// (length stayed 70 over 6 taps), so try channels in order and stop at the
// first one that actually shrinks the document / moves the caret back.
// Pinyin composition (marked text) is handled first: drop the last
// composed letter, never the committed character before it.
- (void)fallbackDelete {
    if (pyBuffer.length) {
        [pyBuffer deleteCharactersInRange:NSMakeRange(pyBuffer.length - 1, 1)];
        [self refreshCandidates];
        NSLog(@"PadTouchKeyboard: pinyin delete buffer=%@", pyBuffer);
        return;
    }
    // Trusted: real delete key event, the current IM deletes composition
    // first, then committed text, exactly like a hardware keyboard.
    if (AXIsProcessTrusted()) {
        for (unsigned k = 0; k < kTouchKeyCount; ++k)
            if (kTouchKeys[k].usage == 0x2a && [self postKeyEvent:k]) return;
    }
    id<IMKTextInput> client = imkClient;
    if (!client) { NSLog(@"PadTouchKeyboard: fallback delete no client"); return; }
    NSRange marked = client.markedRange;
    NSRange sel = client.selectedRange;
    long before = (long)client.length;
    NSLog(@"PadTouchKeyboard: fallback delete begin sel=%@ marked=%@ length=%ld",
          NSStringFromRange(sel), NSStringFromRange(marked), before);

    if (marked.location != NSNotFound && marked.length > 0) {
        NSAttributedString *attr = [client attributedSubstringFromRange:marked];
        NSString *text = attr.string ?: @"";
        if (text.length > 0) {
            NSRange last = [text rangeOfComposedCharacterSequenceAtIndex:text.length - 1];
            NSString *shortened = [text substringToIndex:last.location];
            [client setMarkedText:shortened
                   selectionRange:NSMakeRange(shortened.length, 0)
                 replacementRange:NSMakeRange(NSNotFound, 0)];
            NSLog(@"PadTouchKeyboard: fallback delete composition [%@]->[%@] marked=%@ length=%ld",
                  text, shortened, NSStringFromRange(client.markedRange), (long)client.length);
            return;
        }
    }
    if (sel.location == NSNotFound || (sel.length == 0 && sel.location == 0)) {
        NSLog(@"PadTouchKeyboard: fallback delete nothing before caret");
        return;
    }
    BOOL (^worked)(NSString *) = ^BOOL(NSString *how) {
        long now = (long)client.length;
        NSRange nowSel = client.selectedRange;
        BOOL ok = now < before || (nowSel.location != NSNotFound && sel.location != NSNotFound &&
                                   nowSel.location < sel.location);
        NSLog(@"PadTouchKeyboard: fallback delete %@ -> length=%ld sel=%@ %@",
              how, now, NSStringFromRange(nowSel), ok ? @"OK" : @"no-op");
        return ok;
    };
    // 1) selection replace (only when something is selected)
    if (sel.length > 0) {
        [client insertText:@"" replacementRange:sel];
        if (worked(@"selection-replace")) return;
    }
    // 2) standard command channel
    if ([(id)client respondsToSelector:@selector(doCommandBySelector:)]) {
        [(id)client doCommandBySelector:@selector(deleteBackward:)];
        if (worked(@"doCommand-deleteBackward")) return;
    } else {
        NSLog(@"PadTouchKeyboard: fallback delete client has no doCommandBySelector:");
    }
    // 3) mark the previous character away
    {
        NSRange prev = NSMakeRange(sel.location - 1, 1);
        [client setMarkedText:@"" selectionRange:NSMakeRange(0, 0) replacementRange:prev];
        if ([(id)client respondsToSelector:@selector(unmarkText)]) [(id)client performSelector:@selector(unmarkText)];
        if (worked(@"marked-replace")) return;
    }
    // 4) mark previous character, then commit empty over the mark
    {
        NSRange prev = NSMakeRange(sel.location - 1, 1);
        NSAttributedString *attr = [client attributedSubstringFromRange:prev];
        if (attr.string.length) {
            [client setMarkedText:attr.string selectionRange:NSMakeRange(attr.string.length, 0)
                 replacementRange:prev];
            [client insertText:@"" replacementRange:NSMakeRange(NSNotFound, 0)];
            if (worked(@"mark-then-commit-empty")) return;
        }
    }
    // 5) synthetic key event (needs Accessibility trust; log whether held)
    {
        
        NSLog(@"PadTouchKeyboard: fallback delete CGEvent trusted=%d", AXIsProcessTrusted());
        CGEventRef down = CGEventCreateKeyboardEvent(NULL, 51, true);
        CGEventRef up = CGEventCreateKeyboardEvent(NULL, 51, false);
        if (down) { CGEventPost(kCGSessionEventTap, down); CFRelease(down); }
        if (up) { CGEventPost(kCGSessionEventTap, up); CFRelease(up); }
        __weak typeof(self) weakSelf = self;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            (void)weakSelf;
            NSLog(@"PadTouchKeyboard: fallback delete CGEvent after length=%ld sel=%@",
                  (long)client.length, NSStringFromRange(client.selectedRange));
        });
    }
}
// Self-test: type n i h a o space through the same path as panel taps.
// With AX trust + a pinyin IM current, this composes and commits 你好;
// without trust it falls back to insertText letters. Log tells which.
- (void)testTypePinyin {
    NSLog(@"PadTouchKeyboard: testtype trusted=%d", AXIsProcessTrusted());
    const char *letters = "nihao";
    for (const char *p = letters; *p; ++p) {
        for (unsigned k = 0; k < kTouchKeyCount; ++k) {
            if ([[self legend:k] isEqualToString:[NSString stringWithFormat:@"%c", *p]]) {
                [self fallbackType:k];
                break;
            }
        }
    }
    for (unsigned k = 0; k < kTouchKeyCount; ++k)
        if (kTouchKeys[k].usage == kTouchSpace) { [self fallbackType:k]; break; }
    id<IMKTextInput> client = imkClient;
    NSLog(@"PadTouchKeyboard: testtype done length=%ld marked=%@ sel=%@",
          (long)client.length, NSStringFromRange(client.markedRange),
          NSStringFromRange(client.selectedRange));
}
- (void)testSentence {
    const char *letters = "woyaoquchifan";
    for (const char *p = letters; *p; ++p) {
        for (unsigned k = 0; k < kTouchKeyCount; ++k) {
            if ([[self legend:k] isEqualToString:[NSString stringWithFormat:@"%c", *p]]) {
                [self fallbackType:k];
                break;
            }
        }
    }
    NSLog(@"PadTouchKeyboard: testsentence buffer=%@ first=%@",
          pyBuffer, pyCandidates.count ? pyCandidates[0][@"word"] : @"-");
    for (unsigned k = 0; k < kTouchKeyCount; ++k)
        if (kTouchKeys[k].usage == kTouchSpace) { [self fallbackType:k]; break; }
    id<IMKTextInput> client = imkClient;
    NSLog(@"PadTouchKeyboard: testsentence done buffer=%@ length=%ld",
          pyBuffer, (long)client.length);
}
- (void)testBugs {
    // Batch self-test for 2026-12-28 bug fixes; run in a TextEdit doc.
    id<IMKTextInput> client = imkClient;
    NSLog(@"PadTouchKeyboard: testbugs begin length=%ld sel=%@ caps=%d",
          (long)client.length, NSStringFromRange(client.selectedRange), capsLock);
    unsigned capsKey = 0, leftKey = 0, escKey = 0;
    for (unsigned k = 0; k < kTouchKeyCount; ++k) {
        if (kTouchKeys[k].usage == kTouchCapsLock) capsKey = k;
        if (kTouchKeys[k].usage == 0x50) leftKey = k;
        if (kTouchKeys[k].usage == 0x29) escKey = k;
    }
    [self fallbackType:capsKey];
    NSLog(@"PadTouchKeyboard: testbugs caps after toggle=%d legendA=%@", capsLock, [self legend:0]);
    [self fallbackType:capsKey];
    NSLog(@"PadTouchKeyboard: testbugs caps restored=%d", capsLock);
    // arrows: caret should move left by one if document non-empty
    NSRange before = client.selectedRange;
    for (unsigned k = 0; k < kTouchKeyCount; ++k)
        if (kTouchKeys[k].usage == kTouchRight) { [self fallbackType:k]; break; }
    NSLog(@"PadTouchKeyboard: testbugs arrowRight sel %@ -> %@",
          NSStringFromRange(before), NSStringFromRange(client.selectedRange));
    before = client.selectedRange;
    [self fallbackType:leftKey];
    NSLog(@"PadTouchKeyboard: testbugs arrowLeft sel %@ -> %@",
          NSStringFromRange(before), NSStringFromRange(client.selectedRange));
    // esc clears composition without committing
    for (const char *p = "ni"; *p; ++p)
        for (unsigned k = 0; k < kTouchKeyCount; ++k)
            if ([[self legend:k] isEqualToString:[NSString stringWithFormat:@"%c", *p]]) {
                [self fallbackType:k]; break;
            }
    NSLog(@"PadTouchKeyboard: testbugs buffer before esc=%@", pyBuffer);
    [self fallbackType:escKey];
    NSLog(@"PadTouchKeyboard: testbugs buffer after esc=%@ length=%ld", pyBuffer, (long)client.length);
    // punctuation after partial-consume buffer must not be swallowed
    for (const char *p = "nihaoshijie"; *p; ++p)
        for (unsigned k = 0; k < kTouchKeyCount; ++k)
            if ([[self legend:k] isEqualToString:[NSString stringWithFormat:@"%c", *p]]) {
                [self fallbackType:k]; break;
            }
    for (unsigned k = 0; k < kTouchKeyCount; ++k)
        if (kTouchKeys[k].usage == 0x36) { [self fallbackType:k]; break; } // comma HID usage
    NSLog(@"PadTouchKeyboard: testbugs punct buffer=%@ length=%ld sel=%@",
          pyBuffer, (long)client.length, NSStringFromRange(client.selectedRange));
    // paging
    [self fallbackType:escKey];
    for (const char *p = "shi"; *p; ++p)
        for (unsigned k = 0; k < kTouchKeyCount; ++k)
            if ([[self legend:k] isEqualToString:[NSString stringWithFormat:@"%c", *p]]) {
                [self fallbackType:k]; break;
            }
    NSLog(@"PadTouchKeyboard: testbugs paging total=%lu start=%lu first=%@",
          (unsigned long)pyCandidates.count, (unsigned long)candPageStart,
          pyCandidates.count ? pyCandidates[0][@"word"] : @"-");
    [self pageCandidates:1];
    NSLog(@"PadTouchKeyboard: testbugs paging after next start=%lu", (unsigned long)candPageStart);
    [self pageCandidates:-1];
    [self fallbackType:escKey];
    NSLog(@"PadTouchKeyboard: testbugs done length=%ld buffer=%@", (long)client.length, pyBuffer);
}
- (void)testMarked {
    id<IMKTextInput> client = imkClient;
    if (!client) { NSLog(@"PadTouchKeyboard: testmarked no client"); return; }
    [client setMarkedText:@"nihao" selectionRange:NSMakeRange(5, 0)
         replacementRange:NSMakeRange(NSNotFound, 0)];
    NSLog(@"PadTouchKeyboard: testmarked marked=%@ length=%ld sel=%@",
          NSStringFromRange(client.markedRange), (long)client.length,
          NSStringFromRange(client.selectedRange));
}
- (void)testInsert {
    id<IMKTextInput> client = imkClient;
    NSLog(@"PadTouchKeyboard: testinsert client=%@ length=%ld sel=%@", client, (long)client.length, NSStringFromRange(client.selectedRange));
    if (client) {
        [client insertText:@"padtest123" replacementRange:client.selectedRange];
        NSLog(@"PadTouchKeyboard: testinsert done length=%ld", (long)client.length);
    }
}
- (void)letGo {
    [keys forgetFingers];
    [self send:touch_release(&state)];
    [self relabel];
}

- (void)redraw:(unsigned)key from:(uint8_t)modifiers {
    if (modifiers != state.now.modifiers) {
        [self relabel];
        return;
    }
    const TouchRect r = touch_rect(key, (float)keys.bounds.size.width, (float)keys.bounds.size.height);
    [keys setNeedsDisplayInRect:NSMakeRect(r.x, r.y, r.w, r.h)];
}

- (void)relabel {
    const uint8_t down = state.now.modifiers;
    legends = legendsWith((down & 0x22 ? shiftKey : 0) | (down & 0x44 ? optionKey : 0) | (capsLock ? alphaLock : 0));
    keys.needsDisplay = YES;
}

- (BOOL)isOn:(unsigned)key {
    return state.fingers[key] || (state.now.modifiers & touch_modifier(key)) ||
           (capsLock && kTouchKeys[key].usage == kTouchCapsLock);
}

- (BOOL)isLatched:(unsigned)key {
    return (state.latched & touch_modifier(key)) ||
           (capsLock && kTouchKeys[key].usage == kTouchCapsLock);
}

- (NSString *)legend:(unsigned)key {
    return legends[key];
}

#pragma mark Coming and going

- (void)applyInhibit:(BOOL)flag {
    if (inhibited == flag) return;
    inhibited = flag;
    if (inhibited) {
        choice = kNoChoice;
    }
    [self settleAfter:0];
}

- (void)checkSecureInput {
    // IsSecureEventInputEnabled flaps on/off every ~0.5s while the auth
    // dialog's password field is tapped (measured 2026-12-28 17:21-17:22:
    // secure on -> off 0.4-0.7s later, repeatedly). Reacting to every flap
    // re-opened Assistive Control (stealing focus, which itself drops
    // secure input) and hid our panel, so the keyboard popped up and
    // vanished ("弹出来自己就闪退", process never crashed). Latch secure
    // mode for 60s after the last secure-on, raise the system keyboard at
    // most once a minute without activating it, and let the system
    // Accessibility Keyboard own the password field (it is the only one
    // allowed to type digits into it; our insertText is rejected there).
    const BOOL raw = IsSecureEventInputEnabled() ? YES : NO;
    const NSTimeInterval now = CACurrentMediaTime();
    if (raw) {
        secureHoldUntil = now + 60;
        if (secureInput) return;
        secureInput = YES;
        chineseBeforeSecure = chineseMode;
        chineseMode = NO;
        [pyBuffer setString:@""];
        [self refreshCandidates];
        NSLog(@"PadTouchKeyboard: secure input on (latched 60s), plain digits/letters, system Accessibility Keyboard owns password field");
        NSUserDefaults *ua = [[NSUserDefaults alloc] initWithSuiteName:@"com.apple.universalaccess"];
        if (![ua boolForKey:@"virtualKeyboardOnOff"] || ![ua boolForKey:@"virtualKeyboardEnabledByAccessibility"]) {
            [ua setBool:YES forKey:@"virtualKeyboardOnOff"];
            [ua setBool:YES forKey:@"virtualKeyboardEnabledByAccessibility"];
            [ua synchronize];
        }
        if (now - lastAssistiveRaise > 60) {
            lastAssistiveRaise = now;
            NSURL *assistive = [NSURL fileURLWithPath:@"/System/Library/Input Methods/Assistive Control.app"];
            NSWorkspaceOpenConfiguration *config = [NSWorkspaceOpenConfiguration configuration];
            config.activates = NO;
            [NSWorkspace.sharedWorkspace openApplicationAtURL:assistive
                                                configuration:config
                                            completionHandler:nil];
        }
        choice = kNoChoice;
        [self settleAfter:0];
        return;
    }
    if (!secureInput) return;
    if (now < secureHoldUntil) return; // transient flap, stay latched
    secureInput = NO;
    chineseMode = chineseBeforeSecure;
    [self refreshCandidates];
    NSLog(@"PadTouchKeyboard: secure input off (latch expired), chineseMode=%d restored", chineseMode);
    [self settleAfter:kNextField];
}

- (void)touchedElsewhere {
    // Manual hide sticks (choice=kLower) and re-tapping the SAME input field
    // does not re-fire IMK activateServer, so the keyboard never came back
    // (老何 2026-12-28: 关掉以后双击输入框不弹). Double-tap outside the
    // panel while a text client still has focus = explicit "bring it back".
    const NSTimeInterval now = CACurrentMediaTime();
    const NSTimeInterval window = MAX(NSEvent.doubleClickInterval, 0.45);
    elsewhereTapCount = (now - lastElsewhereTouch <= window) ? elsewhereTapCount + 1 : 1;
    lastElsewhereTouch = now;
    NSLog(@"PadTouchKeyboard: elsewhere tap count=%d shown=%d focus=%d takesText=%d choice=%d",
          elsewhereTapCount, shown, focus != nil, takesText, (int)choice);
    if (elsewhereTapCount >= 2 && !shown && !locked && !inhibited && (focus || secureInput)) {
        elsewhereTapCount = 0;
        lastElsewhereTouch = 0;
        choice = kRaise;
        NSLog(@"PadTouchKeyboard: double tap -> raise keyboard");
        [self settleAfter:0];
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 150 * NSEC_PER_MSEC),
                   dispatch_get_main_queue(), ^{ [self checkSecureInput]; });
    for (NSNumber *after in @[@0.25, @(NSEvent.doubleClickInterval + 0.1)]) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(after.doubleValue * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            const pid_t front = NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier;
            NSAppleEventDescriptor *nothing = [NSAppleEventDescriptor
                appleEventWithEventClass:kASAppleScriptSuite eventID:kASLaunchEvent
                        targetDescriptor:[NSAppleEventDescriptor descriptorWithProcessIdentifier:front]
                                returnID:kAutoGenerateReturnID transactionID:kAnyTransactionID];
            [nothing sendEventWithOptions:NSAppleEventSendNoReply | NSAppleEventSendNeverInteract timeout:0 error:nil];
        });
    }
}

- (void)enter:(id)controller client:(id<IMKTextInput>)client {
    elsewhereTapCount = 0;
    lastElsewhereTouch = 0;
    focus = controller;
    imkClient = client;
    NSLog(@"PadTouchKeyboard: enter client=%@ length=%ld", client, (long)client.length);
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self->focus != controller) return;
        self->takesText = client.length != INT_MAX &&
                          ![client.validAttributesForMarkedText containsObject:@"__NSUsesFloatingInputWindow"];
        if (client.length != INT_MAX && self->secureInput) {
            // Real text field again: drop the secure latch immediately
            // instead of waiting out the 60s hold.
            self->secureHoldUntil = 0;
            [self checkSecureInput];
        }
        self->caret = NSZeroRect;
        [client attributesForCharacterIndex:0 lineHeightRectangle:&self->caret];
        self->choice = kNoChoice;
        [self settleAfter:0];
    });
}

- (void)leave:(id)controller {
    if (focus != controller) return;
    focus = nil;
    NSLog(@"PadTouchKeyboard: leave");
    takesText = NO;
    caret = NSZeroRect;
    [self settleAfter:kNextField];
}

- (void)toggle {
    choice = shown ? kLower : kRaise;
    elsewhereTapCount = 0;
    lastElsewhereTouch = 0;
    [self settleAfter:0];
}

- (void)lock {
    locked = YES;
    [self letGo];
    [self settleAfter:0];
}

- (void)unlock {
    locked = NO;
    [self settleAfter:0];
}

- (void)screenChanged {
    [self letGo];
    [self settleAfter:0];
}

- (void)settleAfter:(NSTimeInterval)delay {
    NSScreen *screen = nil;
    for (NSScreen *s in NSScreen.screens) {
        if (CGDisplayIsBuiltin([s.deviceDescription[@"NSScreenNumber"] unsignedIntValue])) screen = s;
    }
    if (!screen) screen = NSScreen.mainScreen;
    // In secure mode our panel yields to the system Accessibility Keyboard
    // (both bottom-center at assistive-tech level = z-order fight/flash);
    // only show ours there if Assistive Control is not running at all.
    const BOOL assistiveRunning =
        [NSRunningApplication runningApplicationsWithBundleIdentifier:@"com.apple.inputmethod.AssistiveControl"].count > 0;
    const BOOL wantText = (takesText || (secureInput && !assistiveRunning)) && !inhibited;
    const BOOL raise = screen && !locked && (choice == kNoChoice ? wantText : (choice == kRaise && !inhibited));
    if (raise) {
        // Compact floating card instead of full-width sheet: temporary typing
        // only, must not cover the whole bottom (老何 2026-12-28).
        // Landscape 1500pt -> 1020x~331 (was 1500x424); portrait nearly full
        // width since the screen itself is narrow. Keys stay ~62pt square.
        NSRect place = screen.frame;
        const CGFloat screenW = place.size.width, screenH = place.size.height;
        place.size.width = screenW < 1200 ? screenW * 0.94 : MIN(screenW * 0.68, 1040);
        place.size.height = MIN((place.size.width - 24) * (4.0 * kTouchRows) / kTouchRowQuarters + 20 + 52,
                                screenH * 0.42);
        place.origin.x = screen.frame.origin.x + (screenW - place.size.width) / 2;
        place.origin.y = screen.frame.origin.y + 16;
        atTop = !NSEqualRects(caret, NSZeroRect) && NSIntersectsRect(NSInsetRect(caret, -1, -1), place);
        if (atTop) place.origin.y = NSMaxY(screen.visibleFrame) - place.size.height - 16;
        [panel setFrame:place display:YES];
        NSRect cb = panel.contentView.bounds;
        candBar.frame = NSMakeRect(12, NSMaxY(cb) - 54, cb.size.width - 24, 44);
        keys.frame = NSMakeRect(12, 10, cb.size.width - 24, cb.size.height - 20 - 52);
        candBar.needsDisplay = YES;
        [panel invalidateShadow];
    }
    if (raise == shown) return;
    shown = raise;

    CALayer *layer = keys.layer;
    const CGFloat below = layer.superlayer.contentsAreFlipped ? panel.frame.size.height : -panel.frame.size.height;
    const CGFloat away = atTop ? -below : below;
    CABasicAnimation *slide = [CABasicAnimation animationWithKeyPath:@"transform.translation.y"];
    slide.fromValue = [layer animationForKey:@"slide"]
                          ? [layer.presentationLayer valueForKeyPath:slide.keyPath]
                          : @(shown ? away : 0);
    slide.toValue = @(shown ? 0 : away);
    slide.duration = NSAnimationContext.currentContext.duration;
    slide.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseInEaseOut];
    slide.beginTime = [layer convertTime:CACurrentMediaTime() fromLayer:nil] + delay;
    slide.fillMode = kCAFillModeBoth;
    slide.removedOnCompletion = shown;
    slide.delegate = self;
    [layer addAnimation:slide forKey:@"slide"];
    if (shown) [panel orderFrontRegardless];
}

- (void)animationDidStop:(CAAnimation *)slide finished:(BOOL)finished {
    (void)finished;
    if (slide.removedOnCompletion || shown) return;
    [panel orderOut:nil];
    [keys.layer removeAnimationForKey:@"slide"];
    [self letGo];
}
@end

static int printLayout(void) {
    CGDirectDisplayID displays[8];
    uint32_t count = 0;
    CGGetActiveDisplayList(8, displays, &count);
    for (uint32_t i = 0; i < count; ++i) {
        const CGRect r = CGDisplayBounds(displays[i]);
        if (!CGDisplayIsBuiltin(displays[i])) continue;
        printf("display %g %g %g %g rotation %g\n", r.origin.x, r.origin.y, r.size.width, r.size.height,
               CGDisplayRotation(displays[i]));
    }
    NSArray *plain = legendsWith(0), *shifted = legendsWith(shiftKey);
    for (NSDictionary *window in CFBridgingRelease(CGWindowListCopyWindowInfo(kCGWindowListOptionOnScreenOnly, kCGNullWindowID))) {
        const pid_t owner = [window[(__bridge id)kCGWindowOwnerPID] intValue];
        if ([window[(__bridge id)kCGWindowLayer] intValue] != kCGAssistiveTechHighWindowLevel ||
            ![[NSRunningApplication runningApplicationWithProcessIdentifier:owner].bundleIdentifier isEqual:@TOUCH_KEYBOARD_ID])
            continue;
        CGRect at = CGRectZero;
        CGRectMakeWithDictionaryRepresentation((__bridge CFDictionaryRef)window[(__bridge id)kCGWindowBounds], &at);
        printf("keyboard %g %g %g %g\n", at.origin.x, at.origin.y, at.size.width, at.size.height);
        for (unsigned key = 0; key < kTouchKeyCount; ++key) {
            const TouchRect r = touch_rect(key, (float)at.size.width, (float)at.size.height);
            printf("key %#x %.1f %.1f %s %s\n", kTouchKeys[key].usage, at.origin.x + r.x + r.w / 2,
                   at.origin.y + r.y + r.h / 2, [plain[key] UTF8String], [shifted[key] UTF8String]);
        }
        return 0;
    }
    puts("keyboard hidden");
    return 1;
}

int main(int argc, char **argv) {
    @autoreleasepool {
        if (argc == 2 && !strcmp(argv[1], "--layout")) return printLayout();
        [NSApplication sharedApplication];
        keyboard = [Keyboard new];
        [NSApp run];
    }
}
