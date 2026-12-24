#import <UIKit/UIKit.h>
#import <objc/runtime.h>

static NSArray *gApps; // dicts: id,name,icon(UIImage or NSNull)

static UIImage *iconFor(NSString *bid){
    SEL sel = NSSelectorFromString(@"_applicationIconImageForBundleIdentifier:format:scale:");
    if(![UIImage respondsToSelector:sel]) return nil;
    UIImage *(*fn)(id,SEL,NSString*,NSInteger,CGFloat) = (void*)[UIImage methodForSelector:sel];
    return fn([UIImage class], sel, bid, 2, [UIScreen mainScreen].scale);
}
static void loadApps(void){
    NSMutableArray *out = [NSMutableArray array];
    Class wsCls = NSClassFromString(@"LSApplicationWorkspace");
    id ws = [wsCls performSelector:NSSelectorFromString(@"defaultWorkspace")];
    NSArray *proxies = [ws performSelector:NSSelectorFromString(@"allApplications")];
    for(id p in proxies){
        NSString *bid = [p valueForKey:@"bundleIdentifier"];
        if(!bid || [bid isEqualToString:@"com.kubik.bridge.launcher"]) continue;
        NSArray *tags = nil;
        @try{ tags = [p valueForKey:@"appTags"]; }@catch(id e){}
        if([tags containsObject:@"hidden"]) continue;
        NSString *name = [p valueForKey:@"localizedName"] ?: bid;
        UIImage *icon = iconFor(bid);
        if(!icon) continue;
        [out addObject:@{@"id":bid, @"name":name, @"icon":icon}];
    }
    [out sortUsingComparator:^NSComparisonResult(NSDictionary*a, NSDictionary*b){
        return [a[@"name"] localizedCaseInsensitiveCompare:b[@"name"]]; }];
    gApps = out;
}
static void launchApp(NSString *bid){
    Class wsCls = NSClassFromString(@"LSApplicationWorkspace");
    id ws = [wsCls performSelector:NSSelectorFromString(@"defaultWorkspace")];
    [ws performSelector:NSSelectorFromString(@"openApplicationWithBundleID:") withObject:bid];
}

@interface HoneyView : UIView
@property CGPoint offset; @property CGFloat zoom;
@end
@implementation HoneyView
- (instancetype)initWithFrame:(CGRect)f{
    self = [super initWithFrame:f];
    self.backgroundColor = [UIColor blackColor];
    _zoom = 1;
    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(onPan:)];
    [self addGestureRecognizer:pan];
    UIPinchGestureRecognizer *pinch = [[UIPinchGestureRecognizer alloc] initWithTarget:self action:@selector(onPinch:)];
    [self addGestureRecognizer:pinch];
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onTap:)];
    [self addGestureRecognizer:tap];
    UITapGestureRecognizer *dtap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onDoubleTap:)];
    dtap.numberOfTapsRequired = 2; [self addGestureRecognizer:dtap];
    [tap requireGestureRecognizerToFail:dtap];
    return self;
}
- (NSArray *)positions{
    NSMutableArray *pts = [NSMutableArray arrayWithObject:[NSValue valueWithCGPoint:CGPointZero]];
    CGFloat spacing = 88;
    for(int ring=1; (int)pts.count < (int)gApps.count; ring++){
        for(int side=0; side<6 && (int)pts.count < (int)gApps.count; side++){
            for(int i=0; i<ring && (int)pts.count < (int)gApps.count; i++){
                double a1 = side*M_PI/3, a2 = (side+1)*M_PI/3, t = (double)i/ring;
                double x = (cos(a1)*ring + (cos(a2)*ring-cos(a1)*ring)*t)*spacing;
                double y = (sin(a1)*ring + (sin(a2)*ring-sin(a1)*ring)*t)*spacing*0.92;
                [pts addObject:[NSValue valueWithCGPoint:CGPointMake(x,y)]];
            }
        }
    }
    return pts;
}
- (CGPoint)screenPoint:(CGPoint)p{
    return CGPointMake(self.bounds.size.width/2 + p.x*_zoom + _offset.x,
                       self.bounds.size.height/2 + p.y*_zoom + _offset.y);
}
- (void)drawRect:(CGRect)rect{
    NSArray *pts = [self positions];
    NSDictionary *attrs = @{NSFontAttributeName:[UIFont systemFontOfSize:9],
                            NSForegroundColorAttributeName:[UIColor whiteColor]};
    for(NSUInteger i=0;i<gApps.count;i++){
        CGPoint c = [self screenPoint:[pts[i] CGPointValue]];
        double dx = (c.x - self.bounds.size.width/2)/(self.bounds.size.width/2);
        double dy = (c.y - self.bounds.size.height/2)/(self.bounds.size.height/2);
        double dist = MIN(sqrt(dx*dx+dy*dy), 1.4);
        CGFloat s = MAX(0.35, 1.15 - dist*0.55) * _zoom;
        CGFloat d = 62*s;
        if(c.x < -d || c.y < -d || c.x > self.bounds.size.width+d || c.y > self.bounds.size.height+d) continue;
        CGRect r = CGRectMake(c.x-d/2, c.y-d/2, d, d);
        CGContextRef ctx = UIGraphicsGetCurrentContext();
        CGContextSaveGState(ctx);
        CGContextAddEllipseInRect(ctx, r); CGContextClip(ctx);
        [gApps[i][@"icon"] drawInRect:r];
        CGContextRestoreGState(ctx);
        NSString *name = gApps[i][@"name"];
        CGSize ts = [name sizeWithAttributes:attrs];
        [name drawAtPoint:CGPointMake(c.x-ts.width/2, c.y+d/2+2) withAttributes:attrs];
    }
}
- (void)onPan:(UIPanGestureRecognizer *)g{
    CGPoint t = [g translationInView:self];
    _offset.x += t.x; _offset.y += t.y;
    [g setTranslation:CGPointZero inView:self];
    [self setNeedsDisplay];
}
- (void)onPinch:(UIPinchGestureRecognizer *)g{
    _zoom = MIN(MAX(_zoom*g.scale, 0.45), 1.6); g.scale = 1;
    [self setNeedsDisplay];
}
- (void)onDoubleTap:(id)g{
    _offset = CGPointZero; _zoom = 1; [self setNeedsDisplay];
}
- (void)onTap:(UITapGestureRecognizer *)g{
    CGPoint loc = [g locationInView:self];
    NSArray *pts = [self positions];
    CGFloat best = 1e9; NSInteger bestIdx = -1;
    for(NSUInteger i=0;i<gApps.count;i++){
        CGPoint c = [self screenPoint:[pts[i] CGPointValue]];
        CGFloat d = hypot(c.x-loc.x, c.y-loc.y);
        if(d < best){ best = d; bestIdx = i; }
    }
    if(bestIdx >= 0 && best < 44*_zoom + 10) launchApp(gApps[bestIdx][@"id"]);
}
@end

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@property UIWindow *window;
@end
@implementation AppDelegate
- (BOOL)application:(UIApplication *)app didFinishLaunchingWithOptions:(NSDictionary *)opts{
    loadApps();
    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    UIViewController *vc = [[UIViewController alloc] init];
    vc.view = [[HoneyView alloc] initWithFrame:self.window.bounds];
    self.window.rootViewController = vc;
    [self.window makeKeyAndVisible];
    return YES;
}
@end
int main(int argc, char **argv){
    @autoreleasepool{ return UIApplicationMain(argc, argv, nil, NSStringFromClass([AppDelegate class])); }
}
