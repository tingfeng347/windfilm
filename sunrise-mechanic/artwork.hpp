#pragma once
#import <CoreText/CoreText.h>
// A single-channel die-cut stencil atlas. Coordinates are in bottom-left origin 512 px squares.
std::vector<uint8_t> labels(){
    std::vector<uint8_t> pixels(2048*2048);
    CGColorSpaceRef gray=CGColorSpaceCreateDeviceGray();
    auto c=CGBitmapContextCreate(pixels.data(),2048,2048,8,2048,gray,kCGImageAlphaNone);
    CGColorSpaceRelease(gray);
    if(!c)abort();
    auto tint=[&](float v){CGContextSetGrayFillColor(c,v,1);CGContextSetGrayStrokeColor(c,v,1);};
    auto rect=[&](float x,float y,float w,float h){CGContextFillRect(c,CGRectMake(x,y,w,h));};
    auto line=[&](float x,float y,float a,float b,float w){
        CGContextSetLineWidth(c,w);CGContextMoveToPoint(c,x,y);CGContextAddLineToPoint(c,a,b);CGContextStrokePath(c);
    };
    auto circle=[&](float x,float y,float r,float w=0.f){
        auto box=CGRectMake(x-r,y-r,2*r,2*r);
        if(w){CGContextSetLineWidth(c,w);CGContextStrokeEllipseInRect(c,box);}
        else CGContextFillEllipseInRect(c,box);
    };
    auto lettering=[&](NSString *text,float x,float y,float width,float h,NSString *family=@"DINAlternate-Bold"){
        auto font=CTFontCreateWithName((__bridge CFStringRef)family,150,nil);
        NSDictionary *attrs=@{(__bridge NSString*)kCTFontAttributeName:(__bridge id)font,
                              (__bridge NSString*)kCTForegroundColorFromContextAttributeName:@YES};
        auto str=[[NSAttributedString alloc]initWithString:text attributes:attrs];
        CTLineRef row=CTLineCreateWithAttributedString((__bridge CFAttributedStringRef)str);
        CGRect box=CTLineGetBoundsWithOptions(row,kCTLineBoundsUseGlyphPathBounds);
        CGContextSaveGState(c);CGContextTranslateCTM(c,x,y);CGContextScaleCTM(c,width/box.size.width,h/box.size.height);
        CGContextSetTextMatrix(c,CGAffineTransformIdentity);
        CGContextSetTextPosition(c,-box.origin.x,-box.origin.y);CTLineDraw(row,c);
        CGContextRestoreGState(c);CFRelease(row);CFRelease(font);
    };
    auto horizon=[&](){
        for(int i=0;i<11;i++){
            float a=(i+1)*Pi/12;
            line(256+156*cosf(a),224+156*sinf(a),256+200*cosf(a),224+200*sinf(a),19);
        }
        circle(256,225,128);tint(0);rect(0,0,512,230);tint(1);
        rect(39,189,434,19); rect(83,146,346,17);rect(132,105,248,14);
    };
    for(int id=0;id<16;id++){
        CGContextSaveGState(c);CGContextTranslateCTM(c,(id%4)*512,1536-(id/4)*512);
        CGContextClipToRect(c,CGRectMake(4,4,504,504));tint(1);
        switch(id){
            case 0:horizon();circle(256,256,235,11);break;
            case 1:lettering(@"07",32,62,448,388);break;
            case 2:lettering(@"M–07",19,142,474,256);break;
            case 3:lettering(@"高压",46,48,420,416,@"PingFangSC-Semibold");break;
            case 4:lettering(@"主回路",22,56,468,390,@"PingFangSC-Medium");break;
            case 5:lettering(@"Ⅰ",150,66,212,366);break;
            case 6:lettering(@"闭",53,50,405,411,@"PingFangSC-Bold");break;
            case 7:
                circle(256,256,241,5);
                for(int k=0;k<=50;k++){
                    float a=Pi*(1.18f-1.36f*k/50);auto p=radial(a);
                    float h=k%5==0?49.f:21.f;
                    line(256+213*p.x,244+213*p.y,256+(213-h)*p.x,244+(213-h)*p.y,k%5?3.4f:7);
                    if(k%10==0)lettering([NSString stringWithFormat:@"%d",k*2],228+131*p.x,230+131*p.y,48,32);
                }
                lettering(@"kV",222,123,68,51);rect(178,91,156,4);break;
            case 8:
                for(int k=0;k<20;k++)rect(14+k*24,31,k%3==0?17:8,301);
                lettering(@"SX  41   070813",13,367,482,96);break;
            case 9:
                line(44,71,256,441,34);line(256,441,468,71,34);line(27,71,485,71,32);
                line(280,325,218,218,36);line(202,218,301,218,30);line(289,218,235,123,27);break;
            case 10:lettering(@"检修",46,48,420,416,@"PingFangSC-Medium");break;
            case 11:lettering(@"合",52,48,408,414,@"PingFangSC-Semibold");break;
            case 12:lettering(@"分",52,48,408,414,@"PingFangSC-Semibold");break;
            case 13:lettering(@"K  07   /   3A",21,74,470,364);break;
            case 14:lettering(@"DAWN",18,104,476,304,@"AvenirNext-DemiBold");break;
            case 15:horizon();break;
        }
        CGContextRestoreGState(c);
    }
    CGContextRelease(c);
    return pixels;
}
