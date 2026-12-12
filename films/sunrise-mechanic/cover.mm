// Separate theatrical key art. The title never covers a frame of the film.
#import <AppKit/AppKit.h>
#include <vector>
#include <cmath>
#include <algorithm>
int main(int argc,char**argv){ @autoreleasepool {
    const int w=argc>1?atoi(argv[1]):4096,h=w*135/256;
    if((w!=2048&&w!=4096))return 1;
    const CGFloat scale=w/2048.;
    std::vector<unsigned char> pixels(w*h*4);
    if(fread(pixels.data(),1,pixels.size(),stdin)!=pixels.size())return 2;
    CGColorSpaceRef srgb=CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef c=CGBitmapContextCreate(pixels.data(),w,h,8,w*4,srgb,kCGBitmapByteOrder32Little|kCGImageAlphaPremultipliedFirst);
    if(!c)return 3;
    CGContextScaleCTM(c,scale,scale);
    NSGraphicsContext *context=[NSGraphicsContext graphicsContextWithCGContext:c flipped:NO];
    [NSGraphicsContext saveGraphicsState];[NSGraphicsContext setCurrentContext:context];
    auto centered=[](NSString *s,NSString *family,CGFloat size,CGFloat spacing,NSColor *color,CGFloat midX,CGFloat y){
        NSFont *font=[NSFont fontWithName:family size:size] ?: [NSFont systemFontOfSize:size weight:NSFontWeightLight];
        NSDictionary *attrs=@{NSFontAttributeName:font,NSKernAttributeName:@(spacing),NSForegroundColorAttributeName:color};
        NSSize dim=[s sizeWithAttributes:attrs];
        [s drawAtPoint:NSMakePoint(midX-(dim.width-spacing)*.5,y-dim.height*.5) withAttributes:attrs];
    };
    CGFloat stops[]={0,.25,.63,1};
    CGFloat colors[]={.006,.031,.086,.83, .012,.039,.079,.674, .044,.075,.106,.314, .14,.083,.051,0};
    CGGradientRef tint=CGGradientCreateWithColorComponents(srgb,colors,stops,4);
    CGContextSaveGState(c);
    CGContextTranslateCTM(c,1414,87);CGContextScaleCTM(c,1.39,1);
    CGContextDrawRadialGradient(c,tint,CGPointZero,0,CGPointZero,631,kCGGradientDrawsBeforeStartLocation);
    CGContextRestoreGState(c);
    CGGradientRelease(tint);CGColorSpaceRelease(srgb);
    auto cream=[NSColor colorWithSRGBRed:1 green:.944 blue:.811 alpha:1];
    auto gold=[NSColor colorWithSRGBRed:1 green:.796 blue:.505 alpha:1];
    const CGFloat center=1379;
    CGContextSetShadowWithColor(c,CGSizeMake(0,-3*scale),17*scale,[NSColor colorWithSRGBRed:.139 green:.047 blue:.025 alpha:.73].CGColor);
    centered(@"日出维修员",@"STSongti-SC-Bold",130,27,cream,center,238);
    centered(@"THE SUNRISE MECHANIC",@"AvenirNext-Medium",22,10.8,gold,center,128);
    CGContextSetShadowWithColor(c,CGSizeZero,0,nullptr);
    auto line=[&](CGFloat x,CGFloat y,CGFloat X,CGFloat Y,CGFloat width){
        CGContextSetLineWidth(c,width);
        CGContextMoveToPoint(c,x,y);CGContextAddLineToPoint(c,X,Y);CGContextStrokePath(c);
    };
    // The small rising-sun insignia is also stitched onto his sleeve.
    CGContextTranslateCTM(c,center,358);
    CGContextSetStrokeColorWithColor(c,gold.CGColor);CGContextSetFillColorWithColor(c,gold.CGColor);
    CGContextAddArc(c,0,0,14.5,0,M_PI,0);
    CGContextClosePath(c);CGContextFillPath(c);
    for(int j=1;j<10;j++){
        CGFloat a=j*M_PI/10;
        line(19*cos(a),19*sin(a),25*cos(a),25*sin(a),1.85);
    }
    line(-24,-4,24,-4,2);
    line(-16,-9,16,-9,1.85);
    line(-9,-14,9,-14,1.75);
    for(int v:{-1,1})line(39*v,-4,164*v,-4,1.26);
    [NSGraphicsContext restoreGraphicsState];
    CGImageRef img=CGBitmapContextCreateImage(c);
    NSBitmapImageRep *rep=[[NSBitmapImageRep alloc] initWithCGImage:img];
    NSData *data=[rep representationUsingType:NSBitmapImageFileTypeJPEG properties:@{NSImageCompressionFactor:@.955}];
    BOOL ok=[data writeToFile:argc>2?[NSString stringWithUTF8String:argv[2]]:@"out/cover.jpg" atomically:YES];
    CGImageRelease(img); CGContextRelease(c);
    return ok?0:1;
}}
