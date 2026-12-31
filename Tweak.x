#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>

static BOOL gOn, gDock, gIsland, gGarland, gButton, gPress, gBall, gRed;
static NSHashTable *gIslands;
static void placeButton(void);

static UIImage *flakeImage(void) {
    UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(8, 8)];
    return [r imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        [UIColor.whiteColor setFill];
        CGContextFillEllipseInRect(ctx.CGContext, CGRectMake(0, 0, 8, 8));
    }];
}

// Снег на Dynamic Island и кружке: тонкая шапка по форме острова, снежинки сыплются с краёв.
// Под iPhone 8 Plus: компактный остров высотой 37 pt, раскрытый примерно 387x230.
static UIBezierPath *capPath(CGSize s) {
    CGFloat w = s.width, rad = s.height < 60 ? s.height / 2 : 28;
    UIBezierPath *p = [UIBezierPath bezierPath];
    for (int i = 0; i <= 97; i++) {
        int k = i <= 48 ? i : 97 - i;
        CGFloat x = 3 + (w - 6) * k / 48;
        CGFloat e = MAX(0, MIN(MIN(x, w - x), rad));
        CGFloat top = rad - sqrt(MAX(0, rad * rad - (rad - e) * (rad - e)));
        CGFloat h = MAX(0, MIN(4.5, MIN(x, w - x) * 0.4) + 0.8 * sin(x / 7));
        CGPoint pt = CGPointMake(x, i <= 48 ? top - h : top + 1.5);
        if (i) [p addLineToPoint:pt]; else [p moveToPoint:pt];
    }
    [p closePath];
    return p;
}

static CAEmitterLayer *makeFlakes(float rate, CGFloat angle, float life) {
    CAEmitterCell *c = [CAEmitterCell emitterCell];
    c.contents = (__bridge id)flakeImage().CGImage;
    c.birthRate = rate;
    c.lifetime = life;
    c.velocity = 48;
    c.velocityRange = 8;
    c.emissionLongitude = angle;
    c.emissionRange = 0.25;
    c.scale = 0.18;
    c.scaleRange = 0.08;
    c.alphaSpeed = -0.9 / life;
    CAEmitterLayer *e = [CAEmitterLayer layer];
    e.emitterCells = @[c];
    e.beginTime = CACurrentMediaTime();
    return e;
}

// остров сузился: снег за новыми краями падает
static void shed(CALayer *host, CGRect r, CGFloat oldW) {
    CGFloat side = (oldW - r.size.width) / 2;
    for (int i = 0; i < 2; i++) {
        CAEmitterLayer *e = makeFlakes(70, M_PI, 5);
        e.emitterShape = kCAEmitterLayerLine;
        e.emitterSize = CGSizeMake(side, 1);
        e.emitterPosition = CGPointMake(i ? CGRectGetMaxX(r) + side / 2 : CGRectGetMinX(r) - side / 2, CGRectGetMinY(r) + 4);
        [host addSublayer:e];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ e.birthRate = 0; });
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [e removeFromSuperlayer]; });
    }
}

@interface _SBSystemApertureContainerViewContentView : UIView
@property (nonatomic, retain) CAShapeLayer *snowCap;
@property (nonatomic, retain) CAEmitterLayer *snowLeft;
@property (nonatomic, retain) CAEmitterLayer *snowRight;
@end

%hook _SBSystemApertureContainerViewContentView
%property (nonatomic, retain) CAShapeLayer *snowCap;
%property (nonatomic, retain) CAEmitterLayer *snowLeft;
%property (nonatomic, retain) CAEmitterLayer *snowRight;

- (void)layoutSubviews {
    %orig;
    [gIslands addObject:self];
    placeButton();
    UIWindow *win = self.window;
    if (!win || !gIsland) return;
    CGRect r = [self convertRect:self.bounds toView:win];
    if (r.size.width < 30) return;
    if (!self.snowCap) {
        self.snowCap = [CAShapeLayer layer];
        self.snowCap.fillColor = UIColor.whiteColor.CGColor;
        self.snowLeft = makeFlakes(3, M_PI_2, 5);
        self.snowRight = makeFlakes(3, M_PI_2, 5);
    }
    if (self.snowCap.superlayer != win.layer) {
        [win.layer addSublayer:self.snowLeft];
        [win.layer addSublayer:self.snowRight];
        [win.layer addSublayer:self.snowCap];
    }
    CGFloat old = [[self.snowCap valueForKey:@"snowW"] doubleValue];
    if (old > 0 && fabs(old - r.size.width) > 1) {
        CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:@"path"];
        a.fromValue = (__bridge id)self.snowCap.path;
        a.duration = 0.4;
        [self.snowCap addAnimation:a forKey:@"stretch"];
        if (r.size.width < old) shed(win.layer, r, old);
    }
    [self.snowCap setValue:@(r.size.width) forKey:@"snowW"];
    CGFloat ey = CGRectGetMinY(r) + MIN(r.size.height, 60) * 0.35;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    self.snowCap.path = capPath(r.size).CGPath;
    self.snowCap.position = r.origin;
    self.snowLeft.emitterPosition = CGPointMake(CGRectGetMinX(r) + 2, ey);
    self.snowRight.emitterPosition = CGPointMake(CGRectGetMaxX(r) - 2, ey);
    [CATransaction commit];
}

- (void)didMoveToWindow {
    %orig;
    if (!self.window) {
        [self.snowCap removeFromSuperlayer];
        [self.snowLeft removeFromSuperlayer];
        [self.snowRight removeFromSuperlayer];
    }
}
%end

// Гирлянда под верхней кромкой дока
static void addGarland(CALayer *host, CGRect r) {
    CGFloat y = r.origin.y + 3, w = r.size.width;
    UIBezierPath *wire = [UIBezierPath bezierPath];
    [wire moveToPoint:CGPointMake(r.origin.x, y)];
    for (CGFloat x = 0; x < w; x += 46)
        [wire addQuadCurveToPoint:CGPointMake(r.origin.x + x + 46, y) controlPoint:CGPointMake(r.origin.x + x + 23, y + 7)];
    CAShapeLayer *line = [CAShapeLayer layer];
    line.path = wire.CGPath;
    line.fillColor = nil;
    line.lineWidth = 1.2;
    line.strokeColor = [UIColor colorWithRed:0.08 green:0.18 blue:0.14 alpha:0.9].CGColor;
    [host addSublayer:line];
    NSArray<UIColor *> *colors = @[UIColor.systemRedColor, UIColor.systemGreenColor, UIColor.systemBlueColor, UIColor.systemYellowColor];
    for (int i = 0; 11.5 + i * 23 < w; i++) {
        CALayer *b = [CALayer layer];
        b.frame = CGRectMake(r.origin.x + 8.5 + i * 23, y + 4, 6, 9);
        b.cornerRadius = 3;
        b.backgroundColor = colors[i % 4].CGColor;
        b.shadowColor = colors[i % 4].CGColor;
        b.shadowOpacity = 1;
        b.shadowRadius = 5;
        b.shadowOffset = CGSizeZero;
        CABasicAnimation *a = [CABasicAnimation animationWithKeyPath:@"opacity"];
        a.toValue = @0.35;
        a.duration = 0.8 + (i % 3) * 0.35;
        a.autoreverses = YES;
        a.repeatCount = HUGE_VALF;
        a.removedOnCompletion = NO;
        [b addAnimation:a forKey:@"blink"];
        [host addSublayer:b];
    }
}

#define COLS 208
static void box(CALayer *host, CGRect f, CGFloat rad, int rgb) {
    CALayer *l = [CALayer layer];
    l.frame = f;
    l.cornerRadius = rad;
    l.backgroundColor = [UIColor colorWithRed:(rgb >> 16) / 255.0 green:(rgb >> 8 & 255) / 255.0 blue:(rgb & 255) / 255.0 alpha:1].CGColor;
    [host addSublayer:l];
}

// x, y, ширина, высота, скругление, цвет
static CALayer *buildPlow(BOOL red) {
    static const float Y[][6] = {{-28,-36,24,5,2,0x4a4a4f},{-9,-36,7,35,2,0x4a4a4f},{-58,-46,34,18,4,0xf2b50f},{-54,-43,26,10,2,0x6f9ef0},{-72,-31,62,18,4,0xffc61a},{-69,-15,56,4,2,0x2c2c2e}};
    static const float R[][6] = {{-84,-66,50,32,6,0xe8542f},{-79,-61,40,19,3,0xe6f2ff},{-64,-71,10,6,2,0xf5a623},{-92,-40,84,26,5,0xe8542f},{-92,-25,84,3,0,0xfbe9e4},{-16,-36,6,6,3,0xffe08a},{-96,-15,94,15,7,0x4a4a52},{-7,-60,9,60,3,0xf5a623}};
    CALayer *c = [CALayer layer];
    const float (*t)[6] = red ? R : Y;
    for (int i = 0; i < (red ? 8 : 6); i++) box(c, CGRectMake(t[i][0], t[i][1], t[i][2], t[i][3]), t[i][4], (int)t[i][5]);
    CGFloat r = red ? 5 : 7;
    for (int i = 0; i < (red ? 5 : 4); i++) {
        CGFloat wx = red ? -88 + i * 19 : -61 + i * 14.3;
        box(c, CGRectMake(wx - r, -7 - r, 2 * r, 2 * r), r, 0x1c1c1e);
        box(c, CGRectMake(wx - r / 2, -7 - r / 2, r, r), r / 2, 0xd1d1d6);
    }
    return c;
}

static CAShapeLayer *gRing;

@interface DSSnow : UIView
- (void)summon;
@end

@implementation DSSnow {
    float pile[COLS];
    CAShapeLayer *drift, *ball;
    CALayer *plow;
    CADisplayLink *link;
    CGFloat x, mass;
}
- (instancetype)initWithWidth:(CGFloat)w {
    self = [super initWithFrame:CGRectMake(0, 0, w, 0)];
    self.userInteractionEnabled = NO;
    CGFloat fall = UIScreen.mainScreen.bounds.size.height - 96;
    if (gDock) {
        CAEmitterLayer *e = makeFlakes(9, M_PI, fall / 48);
        e.emitterShape = kCAEmitterLayerLine;
        e.emitterPosition = CGPointMake(w / 2, -fall);
        e.emitterSize = CGSizeMake(w, 1);
        [self.layer addSublayer:e];
    }
    drift = [CAShapeLayer layer];
    ball = [CAShapeLayer layer];
    for (CAShapeLayer *s in @[drift, ball]) {
        s.fillColor = UIColor.whiteColor.CGColor;
        s.strokeColor = [UIColor colorWithRed:0.72 green:0.8 blue:0.94 alpha:1].CGColor;
    }
    [self.layer addSublayer:drift];
    link = [CADisplayLink displayLinkWithTarget:self selector:@selector(tick)];
    link.preferredFramesPerSecond = 30;
    [link addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
    return self;
}
- (void)didMoveToWindow {
    [super didMoveToWindow];
    link.paused = !self.window;
}
- (void)summon {
    if (plow) return;
    x = -20;
    mass = 0;
    plow = buildPlow(gRed);
    [self.layer addSublayer:plow];
    if (gBall) [self.layer addSublayer:ball];
}
- (void)tick {
    CGFloat w = self.bounds.size.width, step = w / (COLS - 1), H = gRed ? 56 : 34, S = 0.85;
    if (gDock) for (int n = 0; n < 3; n++) {
        int c = arc4random_uniform(COLS);
        for (int k = -4; k <= 4; k++)
            if (c + k >= 0 && c + k < COLS) pile[c + k] = MIN(24, pile[c + k] + 0.12 * (5 - abs(k)) / 5);
    }
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    if (plow) {
        int j0 = MAX(0, (int)(x / step));
        x += 80.0 / 30;
        for (int j = j0; j < COLS && j * step <= x; j++) { mass += pile[j] * step; pile[j] = 0; }
        plow.position = CGPointMake(x, 0);
        if (gBall) {
            CGFloat r = MIN(70, 1.3 * sqrt(mass / M_PI)), cx = x + 3 + r;
            for (int j = 0; j < COLS; j++) {
                if (j * step < x) continue;
                CGFloat q = MIN(1, MAX(0, (j * step - cx) / 80)), m = 57 * q * q * (3 - 2 * q);
                if (pile[j] > m) { mass += (pile[j] - m) * step; pile[j] = m; }
            }
            UIBezierPath *b = [UIBezierPath bezierPathWithArcCenter:CGPointMake(cx, -r) radius:r startAngle:0 endAngle:2 * M_PI clockwise:YES];
            for (int k = 0; k < 3; k++) {
                CGFloat a = x / MAX(r, 1) + k * 2.3, q = r * (0.72 - k * 0.2);
                [b moveToPoint:CGPointMake(cx + q * cos(a), -r + q * sin(a))];
                [b addArcWithCenter:CGPointMake(cx, -r) radius:q startAngle:a endAngle:a + 1.7 clockwise:YES];
            }
            ball.path = b.CGPath;
        }
        if (x > w + 130) {
            [plow removeFromSuperlayer];
            [ball removeFromSuperlayer];
            plow = nil;
        }
    }
    CGFloat peak = MIN(H, sqrt(2 * S * mass)), end = x + MAX(0, (mass - H * H / (2 * S)) / H) + peak / S;
    UIBezierPath *p = [UIBezierPath bezierPath];
    [p moveToPoint:CGPointMake(0, 3)];
    for (int j = 0; j < COLS; j++) {
        CGFloat X = j * step, s = pile[j];
        if (plow && !gBall && X >= x - 3) {
            CGFloat h = MIN(peak, (end - X) * S);
            if (peak >= H) { CGFloat q = MAX(18 - fabs(peak - (end - X) * S), 0); h -= q * q / 72; }
            s = MAX(s, h);
        }
        [p addLineToPoint:CGPointMake(X, -s)];
    }
    [p addLineToPoint:CGPointMake(w, 3)];
    drift.path = p.CGPath;
    gRing.strokeEnd = plow ? MIN(1, MAX(0, x / w)) : 0;
    [CATransaction commit];
}
@end

static DSSnow *gSnow;
static UIWindow *gBtnWin;

static void placeButton(void) {
    if (!gBtnWin) return;
    CGFloat sw = UIScreen.mainScreen.bounds.size.width, right = sw / 2 + 63, top = 17;
    BOOL big = NO;
    for (UIView *v in gIslands) {
        if (!v.window || v.bounds.size.width < 30) continue;
        CGRect r = [v convertRect:v.bounds toCoordinateSpace:UIScreen.mainScreen.coordinateSpace];
        if (r.size.width > 300) big = YES;
        right = MAX(right, CGRectGetMaxX(r));
        top = CGRectGetMinY(r);
    }
    gBtnWin.hidden = big;
    gBtnWin.frame = CGRectMake(MIN(right + 8, sw - 41), top, 37, 37);
}

static void makeButton(UIWindowScene *scene) {
    gBtnWin = [[UIWindow alloc] initWithWindowScene:scene];
    gBtnWin.windowLevel = UIWindowLevelAlert + 100;
    gBtnWin.rootViewController = [UIViewController new];
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    b.frame = CGRectMake(0, 0, 37, 37);
    b.backgroundColor = UIColor.blackColor;
    b.layer.cornerRadius = 18.5;
    [b setTitle:@"❄️" forState:UIControlStateNormal];
    [b addAction:[UIAction actionWithHandler:^(UIAction *a) { [gSnow summon]; }] forControlEvents:UIControlEventTouchUpInside];
    gRing = [CAShapeLayer layer];
    gRing.path = [UIBezierPath bezierPathWithArcCenter:CGPointMake(18.5, 18.5) radius:15 startAngle:-M_PI_2 endAngle:1.5 * M_PI clockwise:YES].CGPath;
    gRing.fillColor = nil;
    gRing.strokeColor = UIColor.systemOrangeColor.CGColor;
    gRing.lineWidth = 3;
    gRing.strokeEnd = 0;
    [b.layer addSublayer:gRing];
    [gBtnWin.rootViewController.view addSubview:b];
    gBtnWin.hidden = NO;
    placeButton();
}

@interface SBDockView : UIView
@property (nonatomic, retain) DSSnow *snow;
@end

%hook SBDockView
%property (nonatomic, retain) DSSnow *snow;

- (void)layoutSubviews {
    %orig;
    if (!gOn) return;
    UIView *bg = nil;
    @try { bg = [self valueForKey:@"backgroundView"]; } @catch (NSException *e) {}
    CGRect r = bg ? bg.frame : self.bounds;
    if (r.size.width < 1) return;
    if (!self.snow) {
        self.snow = gSnow = [[DSSnow alloc] initWithWidth:r.size.width];
        [self addSubview:self.snow];
        if (gGarland) addGarland(self.layer, r);
        if (gPress) [self addGestureRecognizer:[[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(ds_press:)]];
    }
    if (gButton && !gBtnWin && self.window.windowScene) makeButton(self.window.windowScene);
    self.snow.frame = CGRectMake(r.origin.x, r.origin.y, r.size.width, 0);
}

%new
- (void)ds_press:(UILongPressGestureRecognizer *)g {
    if (g.state == UIGestureRecognizerStateBegan && [g locationInView:self].y < 10) [self.snow summon];
}

- (BOOL)pointInside:(CGPoint)point withEvent:(UIEvent *)event {
    if (gOn && gPress && point.y > -36 && point.y < 0) return YES;
    return %orig;
}
%end

%ctor {
    NSUserDefaults *d = [[NSUserDefaults alloc] initWithSuiteName:@"com.example.snowdock"];
    BOOL (^flag)(NSString *) = ^BOOL(NSString *k) { return [d objectForKey:k] ? [d boolForKey:k] : YES; };
    gOn = flag(@"on");
    gDock = flag(@"dock");
    gIsland = gOn && flag(@"island");
    gGarland = flag(@"garland");
    gButton = gOn && flag(@"button");
    gPress = flag(@"press");
    gRed = [d integerForKey:@"machine"] == 1;
    gBall = [d integerForKey:@"mode"] == 1;
    gIslands = [NSHashTable weakObjectsHashTable];
    %init;
}
