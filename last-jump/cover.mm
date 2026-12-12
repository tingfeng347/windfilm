// A separate title treatment. The movie itself has no burned-in typography.
#import <AppKit/AppKit.h>
#include <vector>
int main(){ @autoreleasepool {
    constexpr int w=2048,h=1080;
    std::vector<unsigned char> pixels(w*h*4);
    if(fread(pixels.data(),1,pixels.size(),stdin)!=pixels.size())return 2;
    CGColorSpaceRef srgb=CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef c=CGBitmapContextCreate(pixels.data(),w,h,8,w*4,srgb,kCGBitmapByteOrder32Little|kCGImageAlphaPremultipliedFirst);
    CGColorSpaceRelease(srgb);
    if(!c)return 3;
    NSGraphicsContext *context=[NSGraphicsContext graphicsContextWithCGContext:c flipped:NO];
    [NSGraphicsContext saveGraphicsState];[NSGraphicsContext setCurrentContext:context];
    auto centered=[](NSString *s,NSString *family,CGFloat size,CGFloat spacing,NSColor *color,CGFloat midX,CGFloat y){
        NSFont *font=[NSFont fontWithName:family size:size] ?: [NSFont systemFontOfSize:size weight:NSFontWeightLight];
        NSDictionary *attrs=@{NSFontAttributeName:font,NSKernAttributeName:@(spacing),NSForegroundColorAttributeName:color};
        NSSize dim=[s sizeWithAttributes:attrs];
        [s drawAtPoint:NSMakePoint(midX-(dim.width-spacing)*.5,y-dim.height*.5) withAttributes:attrs];
    };
    NSColor *cream=[NSColor colorWithSRGBRed:.976 green:.929 blue:.817 alpha:1];
    NSColor *gold=[NSColor colorWithSRGBRed:.892 green:.742 blue:.498 alpha:.98];
    centered(@"最后一次跃迁",@"PingFangSC-Light",66,19,cream,1586,203);
    centered(@"THE LAST JUMP",@"AvenirNext-Medium",20,13,gold,1586,124);
    [NSGraphicsContext restoreGraphicsState];
    CGImageRef img=CGBitmapContextCreateImage(c);
    NSBitmapImageRep *rep=[[NSBitmapImageRep alloc] initWithCGImage:img];
    NSData *data=[rep representationUsingType:NSBitmapImageFileTypeJPEG properties:@{NSImageCompressionFactor:@.96}];
    BOOL ok=[data writeToFile:@"out/cover.jpg" atomically:YES];
    CGImageRelease(img); CGContextRelease(c);
    return ok?0:1;
}}
